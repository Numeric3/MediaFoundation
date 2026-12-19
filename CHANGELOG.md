# Version history

## 0.16.0 - 2026-12-17

The software video renderer.

### Added

* `_MF_RenderOpen($hWnd, $sFile[, $iFlags])`: opens a file for the software renderer (a normal
  reader handle with the video stream in RGB32 and the window remembered).
* `_MF_RenderFrame($h)` / `_MF_RenderDraw($h)`: decode the next frame and draw it, or redraw
  the frame still held.
* `_MF_RenderSetMode($h[, $iMode])` / `_MF_RenderGetMode($h)`: `$MF_RENDER_FIT` (letterbox,
  default) or `$MF_RENDER_STRETCH` - the UDF computes the destination rectangle itself, so
  the picture really changes (unlike the EVR aspect mode on this build).
* `_MF_RenderText($h, $sText[, $iSize])`: text over the picture (subtitles, OSD).
* The GDI stretch mode is chosen automatically: HALFTONE for upscales and mild reductions,
  COLORONCOLOR for heavy downscales (measured twice as fast at 1080p).
* `_MF_RenderInfo($h)`: `[width, height, position]`.
* `_MF_RenderClose($h)`.
* `Ex_15_SoftwarePlayer.au3`: a player on the renderer, with MCI audio as the master clock.

### Fixed

* An unreachable loopback URL is refused at once (a TCP pre-check) instead of waiting for
  Media Foundation's internal retries (measured: 128 s). The check is loopback only: a proxy
  can refuse a direct TCP connection to a host that WinHTTP still reaches, and refusing such
  a URL would be a regression.

### Validated

* 5 frames decoded and drawn (timestamps 0.04 s to 0.2 s), pixels read back from the window
  DC are the real picture colours (not black).
* fit and stretch modes applied; snapshot of the displayed frame saved as PNG; seek works.
* performance on a real 10-minute 640x360 24 fps movie: 3856 frames decoded and drawn in
  60 s (64 fps, 2.68x real time, 15.6 ms a frame); a 1080p clip: 43 fps with the automatic
  COLORONCOLOR downscale (23 fps with HALFTONE).
* 230 checks, 0 failure, x86 and x64; Ex_15 runs in `-auto` mode (exit 0).
* `Ex_16_AudioVisualizer.au3`: the audio read as PCM, a 256-point FFT written in AutoIt, 8 log bands driving physics particles and an animated L-System fractal drawn in a double-buffered DIB - `-auto` exit 0 on the reference clip.
* `MF_FuzzTest.au3` (new dev tool): 8 evil inputs (empty, text, truncated, corrupted, random,
  header only, mis-named, WAV header only) through `_MF_Open`, `_MF_Probe`, `_MF_RenderOpen`
  and `_MF_PlayOpen`: 34 checks, 0 failure, no crash, x86 and x64. It also documented that
  the reader sniffs the content while the session resolver goes by the extension (README §7).
* Embedded subtitles investigated and dropped: the Matroska test files of the official test
  suite (which carry subtitle tracks) expose only video and audio through the Windows reader
  on this build, so the subtitle streams cannot even be reached. The sidecar path covers
  subtitles in practice.

## 0.15.0 - 2026-12-17

Track selection at open.

### Added

* `_MF_PlayOpen($hWnd, $sFile[, $iVideo, $iAudio])` and
  `_MF_PlayFile($hWnd, $sFile[, $fSeconds, $iVideo, $iAudio])`: keep only the chosen video
  and/or audio track (`-1` = every stream of that kind, the previous behaviour). A track
  index that does not exist is an error (`E_INVALIDARG` through `$MF_ERR_HRESULT`), never a
  silent fallback.

### Validated

* A 1-video + 2-audio MP4 opened with audio track 1 (handle returned); audio track 5 is
  refused. 223 checks, 0 failure, x86 and x64.

## 0.14.1 - 2026-12-17

`_MF_PlayOpen` (and `_MF_PlayFile`) accept http(s) URLs too.

### Fixed

* `_MF_PlayOpen` still tested `FileExists` on its path, so a URL was refused with
  `$MF_ERR_NOTFOUND` even though `_MF_Open` has accepted URLs since 0.11.0. It now skips
  the test for an http(s) URL, exactly like `_MF_Open`.

### Validated

* `Aurora_MediaStudio.au3` opened `https://www.w3schools.com/html/mov_bbb.mp4` through its
  URL button: duration 10 s detected, the clip played to its end, the inspector read
  H.264 320x176 25 fps + AAC, and the window stayed responsive while the filmstrip
  generated its thumbnails over HTTP.

## 0.14.0 - 2026-12-16

The simple player, on the proven session path.

### Added

* `_MF_PlayFile($hWnd, $sFile[, $fSeconds])`: `_MF_PlayOpen` + `_MF_PlayStart` in one call; a
  failed start closes the handle, so no failure leaks one.
* `_MF_PlayState($h)`: condensed array `[state, position, duration, done]` (`$MF_PS_*`) over
  `_MF_PlayPoll`, with the events count in `@extended`.
* `Ex_14_SimplePlayer.au3`: a complete player window in two UDF calls.

### Validated

* `_MF_PlayFile` returns a playing handle; `_MF_PlayState` reports state 1, duration
  2.0053125 s and done = 0 after 600 ms; `_MF_PlayClose` closes it.
* 221 checks, 0 failure, x86 and x64.
* `MF_StressTest.au3` (new dev tool): 100 warm-up opens then 200 open/close with no handle
  growth, 30 playback cycles, 40 asynchronous samples, 20 writer cycles, the 64-slot table
  then `$MF_ERR_FULL`, invalid inputs, 3 camera captures - 16 checks, 0 failure.
* Handle accounting of playback: instrumented releases prove every object the UDF holds
  (session, clock, source, presentation descriptor, topology, renderer activates) reaches
  refcount 0; about 5 kernel handles per cycle stay owned by Media Foundation itself until
  process exit (measured linear, documented in README §7).

### Fixed

* `_MF_PlayState`: `@error` was read after `IsArray`, which resets it, so a failure was
  reported with error 0. It is now captured immediately (found by the stress test).
* Playback teardown calls `IMFActivate::ShutdownObject` on the renderers before releasing
  them.

### Investigated, not shipped

* An `IMFMediaEngine` wrapper was prototyped: the notify object (native QueryInterface,
  AddRef/Release, EventNotify) was validated in isolation, but `IMFMediaEngine::Play`
  crashes inside mfmediaengine.dll in an AutoIt process on this Windows build (x86 crash,
  x64 deadlock afterwards), with an inert callback, a correct QueryInterface and message
  pumping. The same wall the forum's Media Engine project hit: the engine path is ruled
  out, which is exactly why 0.14.0 provides the simple player on the session path instead.

## 0.13.0 - 2026-12-15

Early stop for a cooperative capture.

### Added

* `_MF_CaptureStop($h)`: asks a running capture to stop at the next poll and **keeps** the
  recorded file (finalized, moved onto the destination, `$MF_CAPTURE_DONE`).
  `_MF_CaptureCancel` still discards it. This is what a recorder's Stop button needs.
* `Ex_8_CaptureGui.au3`: the combo boxes are created empty then filled once (AutoIt's
  `GUICtrlSetData` appends, and a plain combo returns its whole text before any
  interaction), so the `-auto` mode selects the first device correctly.

### Validated

* A 10 s capture stopped after ~1 s: the poll reports `$MF_CAPTURE_DONE` and the file
  (279 674 B) is on disk. 218 checks, 0 failure.

## 0.12.0 - 2026-12-15

Playback API hardening, from the limits met while writing a real media-studio example.

### Added

* `_MF_PlayRateSupport($h)`: slowest/fastest rates accepted by the pipeline
  (`IMFRateSupport` on the clock, the session as a fallback), with thin support in
  `@extended`.

### Changed

* `_MF_PlaySetRate` pauses the session, sets the rate and resumes it: setting the rate
  while playing could stall the presentation clock (measured).
* `_MF_PlaySetAspectRatio` and `_MF_PlaySetFullscreen` return `$MF_ERR_STATE` before the
  first `_MF_PlayStart`: on a non-running EVR the call could prevent the session from ever
  starting (measured).
* `_MF_PlayPoll` reports the duration as the position once the presentation ended (the
  clock is back to 0 at that point).
* `_MF_PlaySetVolume` and `_MF_PlaySetMute` accept `S_FALSE` (the value was already the
  requested one) instead of reporting a failure.

### Validated

* `_MF_PlayRateSupport` = 0.125 .. 2 on the reference machine; a 2x request while playing
  leaves the session playing.
* Aspect ratio before start refused with `$MF_ERR_STATE`; the position at the end is the
  duration.
* 217 checks, 0 failure, x86 and x64.

### Known limits

* the rate is accepted but the EVR/SAR pipeline keeps real time (see 0.9.0);
* the EVR position methods crash on this Windows build, so they are not used.

## 0.11.0 - 2026-12-15

HTTP(S) URLs in _MF_Open.

### Added

* `_MF_Open` (and therefore `_MF_OpenAsync`, `_MF_Probe`, `_MF_Snapshot` and the other
  functions built on it) accepts an `http://` or `https://` URL: the scheme check replaces
  the local-file existence test, and the URL goes to `MFCreateSourceReaderFromURL`, which
  uses the Media Foundation network source (progressive download). Seeking depends on the
  server honouring range requests; HLS/DASH are not supported by MF here.
* `Ex_13_Http.au3`: serves a local file with a mini HTTP server written with the AutoIt TCP
  functions (child process), reads it back through the UDF by URL, probes it and writes a
  PNG snapshot; `-auto` mode for tests.
* `_MF_MetadataRead` / `_MF_MetadataWrite` refuse an http(s) URL with
  `$MF_ERR_NOT_SUPPORTED` (the Windows property handler needs a local file).

### Validated

* synth.mp4 served on 127.0.0.1: open through the URL, duration 2.0053125 s, first video
  frame read, PNG snapshot written, probe OK; x86 and x64.

### Known limits

* an unreachable URL blocks for about two minutes before failing (measured 128 s): the
  Media Foundation network source retries internally and a synchronous COM call cannot be
  interrupted by the UDF;
* no authentication, cookies, proxy settings or custom headers: MF network source defaults only;
* adaptive streaming (HLS/DASH) is out of scope.

## 0.10.0 - 2026-12-15

A GOP that really works, and playback mute.

### Added

* `_MF_WriterAddVideo(..., $iGop)`: the writer now forces a keyframe every `$iGop` frames
  through `CODECAPI_AVEncVideoForceKeyFrame` when `$iKeyframe` is `$MF_AUTO`. The Windows
  encoder ignores the plain GOP hints, so this is what makes a written clip seekable.
* `_MF_PlaySetMute($h[, $bMute])` / `_MF_PlayGetMute($h)`: through the renderer's
  `IMFSimpleAudioVolume`, then the WASAPI endpoint of the default playback device.

### Validated

* 50 frames written with `$gop = 10` and no explicit keyframe: 5 keyframes read back.
* Mute set then read back as 1, unmuted then read back as 0 (the previous state restored).
* Full self-test: 213 checks on x86 and on x64, 0 failure.

### Known limits

* the forced keyframe costs one `PlaceEncodingParameters` per keyframe (negligible);
* the GOP counter is per stream and starts at 0: the first frame is always a keyframe.

### Documentation

* MediaFoundation.chm rebuilt from the help sources (37 KB, the new topics included).
  The index pass of hhc.exe loops forever on this machine, so the CHM has the table of
  contents and the search but no Index tab (see help/README.txt).
* The Quick Start PDF regenerated from its HTML source (4 pages) with Chrome in headless
  mode (`--print-to-pdf`); the HTML source stays in the development tree.

## 0.9.0 - 2026-12-15

Playback polish, subtitles, writer extensions.

### Added

* `_MF_PlaySetVolume` falls back to the WASAPI endpoint volume
  (`IMMDeviceEnumerator` -> `IMMDevice::Activate` -> `IAudioEndpointVolume`) when the audio
  renderer has no `IMFSimpleAudioVolume`, and `_MF_PlayGetVolume` reads it back.
* `_MF_PlaySetRate($h[, $rate])`: playback speed through `IMFRateControl` on the
  presentation clock, returning the effective rate.
* `_MF_PlaySetAspectRatio($h[, $mode])` and `_MF_PlaySetFullscreen($h[, $fullscreen])`:
  EVR display control obtained through `MFGetService(sink, MR_VIDEO_RENDER_SERVICE, ...)`.
* `_MF_SubtitleLoad($file)` / `_MF_SubtitleAt($subs, $seconds)`: SRT and WebVTT sidecar
  subtitles, as a `[n][3]` array (`$MF_SUB_*`).
* `_MF_WriterAddAudio` takes `$sInput` ("PCM" or "FLOAT32") and `$sOutput` ("AAC" or "PCM"):
  a WAV sink (`_MF_WriterCreate("file.wav")`) now produces readable PCM or float WAV files.
* Asynchronous reader: the six `IMFSourceReaderCallback` methods are now **native machine
  code** (x86 and x64 stubs in `VirtualAlloc`ed executable memory, see `__MF_AsyncStubs`), so
  no AutoIt code runs on Media Foundation worker threads. The AutoIt callbacks remain as a
  fallback when the allocation fails.
* `Ex_10_Playback.au3`: subtitle display and the aspect-ratio button.
* `Ex_11_Async.au3`: the asynchronous reader on a safe native callback.
* `Ex_12_CameraPreview.au3`: live camera frames in a GUI (StretchDIBits), fps counter, snapshot.
* Constants for the WASAPI volume, the display control, `$MF_SUB_*` and the new columns.

### Fixed

* Playback kept a reference on the audio renderer activate but not on the video one:
  both are now kept and released at close, which the display control needs.
* The documented "audio seek does not reposition" limit was an artifact of the
  single-keyframe reference clip: on a multi-keyframe clip both video and audio seek
  correctly (audio: 0.5 s -> ts 0.4906 s; video lands on the preceding keyframe), and
  seeking past the duration is `MF_E_INVALID_POSITION` (`0xC00D36E5`), as Windows decides.

### Validated

* `_MF_PlaySetRate(2.0)` reads back 2 and back to 1; `_MF_PlaySetAspectRatio` reads back the
  requested mode; `_MF_PlaySetVolume(42)` then `_MF_PlayGetVolume` = 42 (endpoint), original
  volume restored.
* `_MF_PlaySetFullscreen` is accepted or refused by the EVR (`MF_E_INVALIDREQUEST`,
  0xC00D36B2) depending on its state: the return value is the state read back.
* Subtitles: 3-cue SRT (WebVTT-style time, no trailing blank line) -> 3 rows; cue lookup by
  time and between cues.
* WAV sink: PCM output written for 1 s and read back 2 ch 48 kHz 16 bits; float input ->
  readable 32-bit WAV; the AAC encoder refuses float input (`MF_E_INVALIDMEDIATYPE`).
* YUY2 writer input: 5 frames written, MP4 read back as H.264.
* Asynchronous reader with the native stubs: 20 reads in the full self-test (the large
  script that terminated 5 runs out of 5 with the AutoIt callbacks), x86 and x64; the sample
  pointer is AddRef'ed by the stub and the state arrays receive the right stream, flags and
  timestamp.
* The whole self-test suite passes on x86 and on x64: 211 checks each.

### Known limits

* the AAC encoder of this build accepts no float input: float goes with the PCM output;
* `IMFAudioEndpointVolume` changes the system volume, not a per-application one;
* EVR fullscreen depends on the renderer state;
* playback rate: the clock accepts it and reports it, but the EVR/SAR pipeline of this
  build keeps real time, and setting it WHILE PLAYING can stall the presentation clock
  (set it while paused). Thin mode is refused (`MF_E_UNSUPPORTED_RATE`);
* embedded subtitle streams stay unprovable here (no way to write the test media).

## 0.8.0 - 2026-12-14

Playback in a window (IMFMediaSession + EVR).

### Added

* `_MF_PlayOpen($hWnd, $file)`: resolves the file into an `IMFMediaSource`, builds a
  topology (one source node per stream, EVR output inside the window for video, audio
  renderer for audio) and sets it on a new `IMFMediaSession`.
* `_MF_PlayStart($h[, $seconds])`, `_MF_PlaySeek`, `_MF_PlayPause`, `_MF_PlayStop`: transport.
* `_MF_PlayPoll($h)`: cooperative event drain with `MF_EVENT_FLAG_NO_WAIT`; status array
  `$MF_PLAY_*` (state, position, duration, events, error, HRESULT). No COM callback runs on
  a Media Foundation worker thread.
* `_MF_PlaySetVolume($h[, $level])`: `IMFSimpleAudioVolume` on the audio renderer sink when
  it exposes it.
* `_MF_PlayClose($h)`: stop, close (bounded wait for `MESessionClosed`), shutdown, release.
* `$MF_KIND_PLAYER`, the `$MF_PLAY_*` constants and `Ex_10_Playback.au3`.

### Validated

* `synth.mp4` opened: duration 2.0053125 s from `MF_PD_DURATION`; the position advances
  past 2 s; seek to 1 s; pause; stop (position 0); close (a second close is `$MF_ERR_HANDLE`).
* The EVR renders inside a child window and the GUI stays responsive.
* Volume: the audio renderer of this Windows build answers `E_NOINTERFACE`, so the call
  returns `$MF_ERR_NOT_SUPPORTED`.

### Known limits

* the volume depends on the audio renderer exposing `IMFSimpleAudioVolume`;
* the EVR fills the window given to `_MF_PlayOpen` (no aspect-ratio control yet);
* playback is cooperative: poll from the thread that opened the handle.

## 0.7.0 - 2026-12-14

Capture extensions.

### Added

* `_MF_FindDevice($name[, $kind])`: a device identifier from a friendly-name substring
  (case-insensitive); the matched kind is returned in `@extended`.
* `_MF_CapturePhoto($videoId, $output[, $typeIndex])`: one still frame from the camera,
  written as BMP, PNG or JPEG according to the output extension (RGB32, the existing writers).
* `_MF_RecordWAV($audioId, $output[, $seconds, $typeIndex])`: the microphone recorded to
  16-bit PCM WAV for a given duration, with atomic replacement and RF64 when the duration
  cannot fit in RIFF.
* `_MF_CaptureToFile(...)`: the same recording as `_MF_CaptureToMP4`, but the container
  follows the destination extension. The temporary file now keeps that extension, so the
  sink writer picks the right container. `_MF_CaptureToMP4` remains as the alias.
* `_MF_CaptureStart` and `_MF_CaptureToFile` take optional `$iVideoBitrate` and `$iFps`
  (0 = computed bitrate / camera frame rate).
* `Ex_9_CaptureExt.au3`: photo, WAV, container and frame-rate options in one example.

### Validated

* `_MF_FindDevice`: both devices resolved by name on the reference machine; a bogus name
  returns `$MF_ERR_NOTFOUND`.
* `_MF_CapturePhoto`: PNG 505 292 B and BMP 1 228 854 B from the reference camera.
* `_MF_RecordWAV` 1 s: 192 000 PCM bytes (2 ch, 48 kHz, 16 bits), file 192 044 B, read back
  by the UDF as a 1 s WAV.
* Containers, 1 s each: `.mp4` H.264 640x480 at the declared 15 fps, `.3gp` H.264 640x480
  @30 fps, `.wmv` H.264 640x480 @30 fps, audio-only `.m4a` AAC 2 ch 48 kHz; every file probed
  back with the expected stream.
* Error paths: bad photo extension = `$MF_ERR_ARG`; unknown device = `$MF_ERR_NOTFOUND`
  for both capture and WAV.

### Known limits

* tested with one camera and one microphone; other hardware is not covered;
* the container must accept H.264/AAC: the Windows sink writer decides, and an unsupported
  extension fails with its HRESULT;
* microphone access depends on the Windows privacy settings;
* on the reference machine a microphone open/read blocked twice after repeated open/close
  cycles (a rerun always succeeded): the synchronous COM calls cannot be interrupted by the
  UDF, so a driver-level stall ends only with the process.

## 0.6.0 - 2026-12-11

Capture devices.

### Added

* `_MF_EnumDevices`: cameras and microphones through `MFEnumDeviceSources`, as `[n][3]`
  rows (friendly name, symbolic link, kind).
* `_MF_OpenDevice`: a capture device opened as a normal reader handle.
* `_MF_EnumDeviceFormats` / `_MF_SetDeviceFormat`: list and select the native modes of a device.
* `_MF_CaptureToMP4`: records the camera (RGB32 to H.264) and, when asked, the microphone
  (PCM to AAC) to MP4 for a given duration. The file is written under a temporary name and
  moved onto the destination only on success.
* `_MF_SetPCM` takes an optional bit depth (`$iBits = 0` keeps the announced depth); the AAC
  encoder only accepts 16-bit PCM, so capture asks for 16.
* `_MF_CaptureStart` / `_MF_CapturePoll` / `_MF_CaptureWait` / `_MF_CaptureCancel`: cooperative
  capture with progress, timeout and cancellation that preserves the destination.
* `_MF_EnumDeviceAudioFormats`: native microphone modes.
* Audio-only capture: an empty video identifier with a microphone records AAC only.
* `$MF_CAP_CAPTURE`, `$MF_ERR_TIMEOUT`, the `$MF_CAPTURE_*` status constants.

### Validated

* Integrated Camera: 66 native video modes; 2 s video-only and 2 s video + microphone
  captures read back as H.264 640x480 @30 fps and AAC 2 ch 48 kHz, duration 2.03 s on x86
  and 2.05 s on x64.
* Cooperative API: start, poll (running), wait with a 1 ms timeout (`$MF_ERR_TIMEOUT`),
  cancel, and the pre-existing destination still holds its old content.
* Microphone: one native mode listed (Float32, 2 ch, 48 kHz, 32 bits).
* RF64: full extraction of the 4.3 GB sparse fixture: 4 294 967 552 PCM bytes, output of
  4 294 967 632 bytes with a valid ds64 header (2 147 483 776 samples), read back with the UDF,
  and no measurable disk allocation.
* Audio-only capture of 1 s reads back as one AAC stream (1.05 s); video-only stays H.264.

### Known limits

* tested with one camera and one microphone; other hardware is not covered;
* capture is blocking: no cooperative poll / cancel API yet;
* microphone access depends on the Windows privacy settings.

## 0.5.0 - 2026-12-11

Merged edition: the two lines of the UDF are now one, keeping the best of each.
The check count is the merged regression suite.

### Added

* Generation-encoded, thread-affine handles: 64 slots, a stale handle never resolves to a
  new object, and using a handle from another thread returns `$MF_ERR_THREAD`.
* Structured per-handle errors: `_MF_GetErrorInfo`, `_MF_GetState`, `_MF_GetOwnerThreadId`,
  `_MF_GetStartupCount`, plus `_MF_GetVersion`, `_MF_GetCapabilities`, `_MF_IsSupported`
  and `_MF_HResultInfo`.
* Media type introspection: `_MF_MediaTypeAttribute`, `_MF_MediaTypeAttributes`,
  `_MF_GetPresentationAttribute`.
* `_MF_SetFloat32`, and WAV output with format tag 3 for float samples.
* Native RGB24 and MJPG samples; an MJPG sample is saved byte-identical by `_MF_SaveJPEG`.
* `_MF_ReleaseSample` and `_MF_Drain`.
* WAV extraction: RF64 beyond 4 GB, sparse holes on NTFS, atomic replacement of the
  destination (the previous file survives a failure).
* High-level helpers: `_MF_Probe`, `_MF_Snapshot`, `_MF_ExtractAudio`.
* New `@error` values: `$MF_ERR_THREAD` (12), `$MF_ERR_NOT_SUPPORTED` (13),
  `$MF_ERR_DRAINED` (14), `$MF_ERR_CAPACITY` (15).

### Fixed

* `__MF_GuidText` grouped the last eight GUID bytes as 4 + 4 instead of 2 + 6: every GUID
  printed by the library was malformed (`{1652C33D-D6B2-4012-B8347203-0849A37D}` instead of
  `{1652C33D-D6B2-4012-B834-72030849A37D}`).
* A `VT_CLSID` PROPVARIANT is decoded as the pointer the ABI defines, not as inline bytes.

### Validated

* RGB24 native: 9 216 B, stride 192; MJPG native: one 2 246-byte JPEG sample; both convert
  to RGB32 (12 288 B, stride 256).
* Float32: stereo, 48 kHz, 32 bits, WAV format tag 3.
* RF64: a 4 294 967 632-byte sparse input (duration 268 435.472 s) opens, and a tail
  extraction writes a valid RF64 output.
* `_MF_Probe`, `_MF_Snapshot` and `_MF_ExtractAudio` on the reference clip.

## 0.4.0 - 2026-12-11

The library becomes a small media toolkit: metadata, passthrough and JPEG.

### Added

* `_MF_MetadataRead($file[, $name])` / `_MF_MetadataWrite($file, $name, $value)`:
  title, artist, album, year, comment... through the Windows property system
  (`SHCreateItemFromParsingName` + `IPropertyStore`), the same store Explorer shows.
  Read one canonical name or enumerate every property of the file; write strings,
  numbers and booleans, with `Commit`.
* `_MF_WriterAddCopy($h, $hReader[, $stream])` / `_MF_WriterWriteCopy($h, $stream, $hReader)`:
  a compressed stream passes through untouched. The reader's native `IMFMediaType` is
  used as both writer output and input, and the reader's `IMFSample` is handed to
  `IMFSinkWriter::WriteSample`, so timestamps, duration and keyframes are the source ones.
* `_MF_Remux($in, $out[, $flags])`: opens a file, declares one passthrough stream per
  video/audio track, copies every sample and returns counters
  (`$MF_REMUX_SAMPLES/VIDEO/AUDIO/BYTES/SECONDS`).
* `_MF_SaveJPEG($h, $file[, $quality = 90])`: RGB32 frame to JPEG with a real quality
  setting (GDI+ `EncoderQuality`), 0..100.
* `Ex_5_MetadataRemux.au3`: tag a copy, remux it, export two JPEGs.
* Constants `$PS_*` (IPropertyStore slots), `$MF_META_*`, `$MF_REMUX_*`,
  `$MF_INPUT_COPY`, `$sCLSID_JpegEncoder`, `$sGUID_EncoderQuality`.

### Fixed

* `_MF_MetadataRead`/`_MF_MetadataWrite` canonicalize the path with `GetFullPathNameW` before
  `SHCreateItemFromParsingName`: the shell parser answers `E_INVALIDARG`
  (`0x80070057`) on `C:/dir/f.mp4` and on `dir\..\f.mp4`, while the rest of the library
  accepts those forms.
* `_MF_WriterWriteSample` now refuses a passthrough stream with `$MF_ERR_ARG` instead of
  feeding raw bytes to a writer stream that expects whole samples.
* `_MF_WriterStats` documents that a passthrough stream counts samples but has no
  input-byte column.

### Validated

* Property store of `synth.mp4`: 83 properties; `System.Media.Duration` = 20 053 125
  (100 ns); Title, Music.Artist, Music.AlbumTitle and Media.Year round-trip, and the
  tagged file still opens with a duration of 2.0053125 s.
* Remux of the synthetic clip: 144 samples (50 video, 94 audio), output 40 886 B for a
  40 850 B source, read back with H.264 320x240 + AAC and the same duration.
* JPEG quality: q90 = 5 040 B (x86) / 4 821 B (x64), q75 = 3 359 B, q20 = 2 100 B;
  signature `FFD8FF...FFD9`; both frames reload in GDI+ at 320x240.

### Documented limits

* Passthrough is covered for H.264 + AAC into MP4 only. H.265, AV1 and
  MP3 remux were not tested here.
* Metadata is covered on MP4 only. Other property handlers (MP3, WMA, JPEG) are
  installed by Windows but not exercised by the suite.
* JPEG has no alpha channel and no metadata block: it is a frame export, not a muxer.

## 0.3.3 - 2026-12-11

Asynchronous reader, experimental.

### Added

* `_MF_OpenAsync`, `_MF_ReadSampleAsync`, `_MF_WaitSample`: the library builds a COM
  object implementing `IMFSourceReaderCallback` (hand-made vtable + `DllCallbackRegister`
  thunks) and passes it through `MF_SOURCE_READER_ASYNC_CALLBACK`.

### Fixed

* Remaining French strings and comments removed from the examples;
  the `_MF_Version()` row and the check counts in the README now say 0.3.3 / 123.
* The last non-English parameter name is now `$pData` in `_MF_WriterWriteSample`.
* `Au3Check -w 5` reports 0 warning: the three COM callback thunks declare their
  ABI-only parameters with `#forceref`, exactly as the WebView2 UDF does.
* `_MF_Open` releases the Win32 event and the callback object when an asynchronous open
  fails after they were created (no handle leak on the error path).
* `_MF_OpenAsync` and the `"PCM"` shortcut of `_MF_SetFormat` now propagate
  `@error`/`@extended`; AutoIt resets both on `Return Func()`.
* The experimental async callback object now follows the COM rule that a successful
  `QueryInterface` returns an AddRef'ed pointer.
* Header scope, grammar and the README function count brought in line with 0.3.3.

### Known limits

* The callback does execute AutoIt code on a Media Foundation worker thread, but the
  AutoIt interpreter is not thread-safe: a short dedicated script is stable (10 runs out
  of 10), while inside a script the size of the suite the process terminates with no
  message (5 runs out of 5). Treated as experimental (README section 7); the suite only
  opens and closes an asynchronous reader.

## 0.3.2 - 2026-12-10

Forced keyframes that really work.

### Fixed

* `$iKeyframe` = 1 now forces a real IDR: the encoder ignores `CleanPoint` on the input
  sample, so the library places `CODECAPI_AVEncVideoForceKeyFrame` through
  `IMFSinkWriterEncoderConfig::PlaceEncodingParameters`: 5 IDRs over 50 frames
  with one forced keyframe every 10.

### Known limits

* `MF_MT_MAX_KEYFRAME_SPACING` and `CODECAPI_AVEncMPVGOPSize` are accepted (S_OK) but do not
  change the GOP of the Windows 10 H.264 encoder.
* Subtitles cannot be produced on this platform: the MP4 sink writer refuses TTML, WebVTT
  and SRT subtitle streams with MF_E_UNSUPPORTED_FORMAT (0xC00D3E98), using the exact
  GUIDs from mfapi.h.

## 0.3.1 - 2026-12-09

API ergonomics, without breaking 0.3.0.

### Changed

* Harmonized stream defaults: `_MF_StreamInfo($h)` targets the first video stream (instead
  of the real index 0, which may be the container's audio); `_MF_SetStreamSelection($h)`
  now targets the same stream as `_MF_GetStreamSelection($h)`.
* `_MF_WriterClose` reports a failed implicit finalization: `@error`/`@extended` carry the
  error, instead of a silent 1. `_MF_Close` is aligned.
* `_MF_Seek` no longer exposes the PROPVARIANT type: it is an internal detail (VT_I8).
* All identifiers (variables and internal functions) renamed to English across the
  library and the examples (`$sFichier` -> `$sFile`, `Verif` -> `Check`, ...).
  Behavior unchanged.

### Added

* Column constants: `$MF_INFO_*` (StreamInfo/CurrentInfo/NativeType*),
  `$MF_SAMPLE_*` (SampleInfo), `$MF_AUDIO_*` (AudioInfo), mirroring `$MF_STAT_*`.
* `$MF_AUTO` (-1) names the "automatic" sentinels of the writer times and keyframe.
* Extended coverage in the suite: multiple tracks (1 video + 2 audio written and read back,
  3 streams), hardware-transform flag path (write + finalize + read back).
* RF64 WAV output above 4 GB in `_MF_ExtractWAV` (decided from the announced duration):
  `RF64` header with a `ds64` chunk carrying 64-bit sizes; unit-tested header, real
  extraction above 4 GB not covered.

### Known limits

* Audio seek: `SetCurrentPosition` returns S_OK but does not reposition this audio stream
  (same PCM block as position 0, timestamp stays 0). Video seek works.

### Documentation

* Whole project translated to English (library, examples, README, this file).
* Duplicate `#FUNCTION#` headers merged; missing headers completed.

## 0.3.0 - 2026-12-09

Full hardening, without breaking 0.2.0.

### Added

* `_MF_Flush()`: drains the reader pipeline (`IMFSourceReader::Flush`).
* `_MF_SetStreamSelection()` / `_MF_GetStreamSelection()`: enable or disable a stream by
  hand, and read the state back.
* `_MF_WriterFrameSize()`: exact buffer size to prepare before `_MF_WriterWriteSample`.
* `_MF_WriterOutputSize()`: size of the produced file, read after `Finalize`.
* Writer: `RGB32`, `NV12` or `YUY2` video input; parameterizable `$iGop`
  (`MF_MT_MAX_KEYFRAME_SPACING`) and `$iProfile` (H.264 Baseline/Main/High); explicit
  keyframe per sample (`$iKeyframe` -> `MFSampleExtension_CleanPoint`).

### Changed

* Refcounted lifetime: `_MF_Startup`/`_MF_Shutdown` nest, `_MF_Shutdown` is idempotent and
  releases COM/MF once.
* The current format is tracked **per stream**: NV12 (video) and PCM (audio) coexist on the
  same reader; `_MF_CurrentFormat($h, $stream)` queries a specific stream.
* Extended HRESULT table: about fifty more MF codes are named by
  `_MF_ErrorText`/`_MF_LastErrorText`.

### Fixed

* `DllCallAddress` call of `Flush`: the parameter order caused a silent access violation
  (0xC0000005). Working form: `DllCallAddress($pFn, "long:stdcall", "ptr", $this)`.
* `_MF_WriterFinalize` fills the output size with an `IsNumber` guard.

### Known limits

* The software H.264 encoder of Windows 10 **ignores the GOP hints**:
  `MF_MT_MAX_KEYFRAME_SPACING` and the input `CleanPoint` are accepted without error but
  the clip comes out with a single IDR (confirmed in the MP4 `stss` table). `$iGop` and
  `$iKeyframe` remain hints, not guarantees.

## 0.2.0 - 2026-12-09

MP4 writer + unified error model.

* One error model, `$MF_ERR_*`; `@extended` carries the raw HRESULT; `_MF_LastErrorText()`,
  `_MF_ErrorText()`, `_MF_FormatName()`.
* Complete enumeration of native types (`_MF_NativeTypeCount/Info/Types`).
* Writer `IMFSinkWriter`: `_MF_WriterCreate/AddVideo/AddAudio/Begin/WriteSample/Finalize/Close/Stats`;
  RGB32 -> H.264, PCM -> AAC, complete MP4.
* `_MF_IsKeyFrame()` through `MFSampleExtension_CleanPoint`.
* Corrected HRESULT constants (`0xC00D36E4` is not `MF_E_ATTRIBUTENOTFOUND`, etc.).

## 0.1.0

* Reader `IMFSourceReader`: open, streams, formats, NV12/YUY2/RGB32 pixels, PCM, WAV, BMP,
  PNG, seek, duration.
