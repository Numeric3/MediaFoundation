# MediaFoundation.au3 — read **and write** media in pure AutoIt, with no dependency

**Version 0.16.0** — AutoIt 3.3.16+, Windows 7 or later, x86 and x64, 2026-12-15.

---

## 1. What it is

An AutoIt library that drives the **COM vtable** of Media Foundation directly through
`DllCallAddress`. It asks nothing from `ObjCreate`, embeds no binary and uses only the
codecs **already present in Windows**:

* **Reader** (`IMFSourceReader`): opens a file and returns **pixels** (NV12, YUY2,
  RGB32), the raw **bitstream** (H.264 Annex-B) when no format is requested, or decoded
  **PCM** and a real `.wav` file;
* **Writer** (`IMFSinkWriter`): the opposite — it encodes **RGB32 into H.264** and
  **PCM into AAC**, then writes a complete **MP4**.

0.16.0 adds the software video renderer, without breaking 0.15.0:

* the UDF decodes the video and draws it itself with GDI (`_MF_RenderOpen/Draw/Frame/SetMode/GetMode/Text/Info/Close`): real fit or stretch, exact frame stepping, text over the picture (subtitles, OSD), snapshot of the displayed frame;
* `Ex_15_SoftwarePlayer.au3`: a player built on it, with the audio track played by MCI as the master clock.

0.15.0 added track selection at open: `_MF_PlayOpen` / `_MF_PlayFile` take optional video and audio indexes.

0.14.0 adds the simple player on the proven session path, without breaking 0.13.0:

* `_MF_PlayFile($hWnd, $file[, $seconds])`: `_MF_PlayOpen` + `_MF_PlayStart` in one call (a failed start closes the handle);
* `_MF_PlayState($h)`: condensed `[state, position, duration, done]` (`$MF_PS_*`) for a GUI loop.

0.13.0 adds an early stop to the cooperative capture, without breaking 0.12.0:

* `_MF_CaptureStop($h)`: the next poll finalizes and publishes what was recorded (`_MF_CaptureCancel` still discards it).

0.12.0 hardens the playback API, from the limits met on a real app, without breaking 0.11.0:

* `_MF_PlaySetRate` pauses, sets and resumes by itself (setting the rate during playback could stall the presentation clock);
* `_MF_PlayRateSupport`: the slowest/fastest rates the pipeline says it accepts (`IMFRateSupport`);
* `_MF_PlaySetAspectRatio` / `_MF_PlaySetFullscreen` refuse with `$MF_ERR_STATE` before the first `_MF_PlayStart` (on a non-running EVR the call could prevent playback from ever starting);
* `_MF_PlayPoll` reports the duration as the position once the presentation ended;
* `_MF_PlaySetVolume` / `_MF_PlaySetMute` accept `S_FALSE` from the renderer (the value was already set).

0.11.0 adds HTTP(S) reading, without breaking 0.10.0:

* **URLs**: `_MF_Open` accepts an `http://` or `https://` URL (progressive download through the Media Foundation network source), so `_MF_Probe`, `_MF_Duration`, `_MF_ReadSample`... work on it;
* `Ex_13_Http.au3`: serves a local file with a mini HTTP server written in AutoIt TCP functions, then reads it back through the UDF.

0.10.0 makes the writer GOP real and adds playback mute, without breaking 0.9.0:

* **GOP**: `_MF_WriterAddVideo(..., $gop)` now really forces a keyframe every `$gop` frames
  (the Windows encoder ignores the plain GOP hints), so a written clip is seekable;
* **mute**: `_MF_PlaySetMute` / `_MF_PlayGetMute`, through the renderer or the WASAPI endpoint.

0.9.0 polishes playback and extends the writer, without breaking 0.8.0:

* **volume**: `_MF_PlaySetVolume` / `_MF_PlayGetVolume` fall back to the WASAPI endpoint volume
  when the renderer has no `IMFSimpleAudioVolume` (the case of this Windows build);
* **rate**: `_MF_PlaySetRate` through `IMFRateControl` on the presentation clock;
* **display**: `_MF_PlaySetAspectRatio` and `_MF_PlaySetFullscreen` through
  `MFGetService(..., MR_VIDEO_RENDER_SERVICE, IMFVideoDisplayControl)` on the EVR;
* **subtitles**: `_MF_SubtitleLoad` (SRT and WebVTT sidecar) and `_MF_SubtitleAt`, synchronised
  in `Ex_10_Playback.au3`;
* **writer**: `_MF_WriterAddAudio` takes a 32-bit float input and can emit raw PCM
  (readable WAV files through the WAV sink);
* **asynchronous reader**: `_MF_OpenAsync`'s COM callback is now native machine code, so
  the AutoIt interpreter never runs on a Media Foundation worker thread.

0.8.0 adds playback in a window, without breaking 0.7.0:

* **session playback**: `_MF_PlayOpen` builds an IMFMediaSession topology from a media source,
  with the **EVR** video renderer inside a window and the default audio renderer;
* **transport**: `_MF_PlayStart`, `_MF_PlaySeek`, `_MF_PlayPause`, `_MF_PlayStop`;
* **cooperative event drain**: `_MF_PlayPoll` reads state, position and duration without any
  COM callback — the same rule as the reader;
* `_MF_PlaySetVolume` (when the audio renderer exposes `IMFSimpleAudioVolume`) and `_MF_PlayClose`.

0.7.0 extends capture, without breaking 0.6.0:

* **device by name**: `_MF_FindDevice` returns a device identifier from a friendly-name substring;
* **still photo**: `_MF_CapturePhoto` grabs one frame from the camera as BMP, PNG or JPEG;
* **microphone to WAV**: `_MF_RecordWAV` records 16-bit PCM for a given duration;
* **container by extension**: `_MF_CaptureToFile` writes .mp4, .m4a, .3gp, .wmv/.asf... whatever
  the Windows sink writer accepts; `_MF_CaptureToMP4` stays as the MP4 alias;
* **video options**: `_MF_CaptureStart` / `_MF_CaptureToFile` take an optional bitrate and frame rate.

0.6.0 adds capture devices, without breaking 0.5.0:

* **device enumeration**: `_MF_EnumDevices` lists cameras and microphones (MFEnumDeviceSources);
* **device reader**: `_MF_OpenDevice`, `_MF_EnumDeviceFormats`, `_MF_SetDeviceFormat`;
* **recording**: `_MF_CaptureToMP4` records the camera (and the microphone) to MP4,
  H.264 + AAC, with an atomic destination.

0.5.0 makes it more robust and wider, without breaking 0.4.0:

* **generation-encoded, thread-affine handles** (64 slots): a closed handle can never
  resolve to a new object, and using one from another thread is `$MF_ERR_THREAD`;
* **diagnostics**: `_MF_GetCapabilities`, `_MF_IsSupported`, `_MF_GetState`,
  `_MF_GetOwnerThreadId`, `_MF_GetErrorInfo`, `_MF_HResultInfo`, `_MF_GetStartupCount`;
* **media type introspection**: `_MF_MediaTypeAttribute`, `_MF_MediaTypeAttributes`,
  `_MF_GetPresentationAttribute`;
* **32-bit float audio** (`_MF_SetFloat32`), native **RGB24** and **MJPG** samples;
* **`_MF_ReleaseSample`** and **`_MF_Drain`**;
* **WAV extraction**: RF64 beyond 4 GB, sparse holes on NTFS, atomic replacement of the
  destination (exercised against a real 4 GB sparse source);
* **high-level helpers**: `_MF_Probe`, `_MF_Snapshot`, `_MF_ExtractAudio`.

0.4.0 adds, without breaking 0.3.3:

* **metadata** read **and written** through the Windows property system — the same tags
  Explorer shows (`_MF_MetadataRead`, `_MF_MetadataWrite`);
* **passthrough**: compressed H.264/AAC samples copied sample by sample, timestamps and
  keyframes included, with no decode and no re-encode (`_MF_WriterAddCopy`,
  `_MF_WriterWriteCopy`, `_MF_Remux`);
* **JPEG export** with a 0..100 quality setting (`_MF_SaveJPEG`).

0.3.1 adds, without breaking 0.3.0:

* harmonized stream defaults: `_MF_StreamInfo($h)` targets the first video stream,
  `_MF_SetStreamSelection($h)` targets the same stream as `_MF_GetStreamSelection($h)`;
* `_MF_WriterClose` reports a failed implicit finalization instead of a silent `1`;
* column constants `$MF_INFO_*`, `$MF_SAMPLE_*`, `$MF_AUDIO_*`, mirroring `$MF_STAT_*`.

0.3.0 added, without breaking 0.2.0:

* a **refcounted lifetime**: `_MF_Startup`/`_MF_Shutdown` can nest, `_MF_Shutdown` is
  idempotent and releases COM/MF once;
* **per-stream formats**: NV12 video and PCM audio can coexist on the same reader,
  each queried by its index;
* `_MF_Flush()` and **stream selection** `_MF_SetStreamSelection()` / `_MF_GetStreamSelection()`;
* the writer accepts **RGB32, NV12 or YUY2** input, a parameterizable **GOP** and
  **H.264 profile**, and an **explicit keyframe** per sample (`$iKeyframe`);
* `_MF_WriterFrameSize()`: the exact buffer size to prepare before writing;
* `_MF_WriterOutputSize()`: the produced file size, read after `Finalize`;
* an **extended HRESULT table**: about fifty more MF codes are named.

0.2.0 added, without breaking 0.1.0:

* one error model, `$MF_ERR_*`; `@extended` carries the raw HRESULT;
* `_MF_LastErrorText()`: the last error on one readable line;
* the **complete** enumeration of a stream's native types;
* `_MF_IsKeyFrame()` through `MFSampleExtension_CleanPoint`;
* **MP4 writing**: `_MF_WriterCreate/AddVideo/AddAudio/Begin/WriteSample/Finalize/Close/Stats`;
* **corrected HRESULT constants**: 0.1.0 mixed up `0xC00D36E4`
  (`MF_E_UNSUPPORTED_CAPTION`) with `MF_E_ATTRIBUTENOTFOUND` (`0xC00D36E6`), and
  `0xC00D36BC` (`MF_E_INVALIDNAME`) with `MF_E_INVALIDSTREAMNUMBER` (`0xC00D36B3`).

What it deliberately does **not** do: DRM, adaptive streaming (HLS/DASH), writing several video
tracks at the same time. Since 0.9.0 the asynchronous reader is safe: its COM callback is native
machine code, so the AutoIt interpreter never runs on an MF worker thread (§7).

## 2. Zero dependency — the exact list of what is called

No shipped DLL, no installer, no `ObjCreate`, no external executable. Only OS DLLs:

| DLL | Entry points used | Role |
|---|---|---|
| `mfplat.dll` | `MFStartup`, `MFShutdown`, `MFCreateAttributes`, `MFCreateMediaType`, `MFCreateSample`, `MFCreateMemoryBuffer`, `MFCreateSourceResolver`, `MFCreatePresentationDescriptor` | platform and objects |
| `mfreadwrite.dll` | `MFCreateSourceReaderFromURL`, `MFCreateSinkWriterFromURL` | reader **and** writer |
| `mf.dll` | `MFCreateMediaSession`, `MFCreateTopology`, `MFCreateTopologyNode`, `MFCreateVideoRendererActivate`, `MFCreateAudioRendererActivate` | playback |
| `kernel32.dll` | `CreateFileW`, `WriteFile`, `SetFilePointerEx`, `CloseHandle`, `GetLastError`, `GetFullPathNameW`, `DeviceIoControl`, `SetEndOfFile`, `MoveFileExW`, `RtlMoveMemory` | file writing, sparse WAV, atomic replacement, canonical paths |
| `ntdll.dll` | `RtlCompareMemory` | detecting all-zero PCM blocks |
| `shell32.dll` | `SHCreateItemFromParsingName` | shell item for the property store (metadata) |
| `propsys.dll` | `PSGetPropertyKeyFromName`, `PSGetNameFromPropertyKey` | property names to keys and back (metadata) |
| `ole32.dll` | `CoTaskMemAlloc`, `CoTaskMemFree` | PROPVARIANT string payload (metadata) |
| `oleaut32.dll` | `PropVariantClear` | freeing the seek and metadata PROPVARIANTs |
| `gdiplus.dll` | `GdiplusStartup`/`Shutdown`, `GdipCreateBitmapFromScan0`, `GdipSaveImageToFile`, `GdipDisposeImage` | **only** `_MF_SavePNG` and `_MF_SaveJPEG` |

PNG and JPEG go through GDI+ because GDI+ is a Windows DLL, not an external dependency.
Metadata goes through the Windows property system because it is the store Explorer itself
uses, so the tags written by the library are the ones Explorer shows.
COM interfaces go through **no** object API: `QueryInterface`, `AddRef`, `Release` and
every method are called by hand on the vtable read from the object's memory.

## 3. Prerequisites and floors

* **Windows 7 minimum** for `MFStartup`; **Windows 8** for `MFCreateSourceReaderFromURL`
  (Microsoft's documented floors; they are not proven by execution here).
* AutoIt 3.3.16+, **x86** and **x64** (`AutoIt3.exe` and `AutoIt3_x64.exe`).
* Codecs: H.264 and AAC are present on a standard Windows 10/11. An HEVC file
  without the paid codec fails at open time — that is the OS behavior, not the library's.
* The H.264 **High** writer requires a Media Foundation encoder. When it is missing,
  `_MF_WriterAddVideo` reports the exact HRESULT of `AddStream`.

## 4. Getting started

### 4.1 Read one frame

```autoit
#include "MediaFoundation.au3"

_MF_Startup()
; $MF_OPEN_ADVANCED_PROCESSING: required for RGB32 (without it: 0xC00D36B4)
Local $h = _MF_Open("C:\path\video.mp4", $MF_OPEN_ADVANCED_PROCESSING)
If $h = 0 Then Exit MsgBox(0, "MF", _MF_LastErrorText())

_MF_Seek($h, 3.0)                  ; 3 s => really the keyframe that precedes it
_MF_SetFormat($h, "RGB32")         ; the reader inserts the converter
If _MF_ReadSample($h, $MF_STREAM_FIRST_VIDEO) Then _MF_SavePNG($h, "C:\path\frame.png")
_MF_Close($h)
_MF_Shutdown()
```

### 4.2 Extract the audio

```autoit
_MF_Startup()
Local $h = _MF_Open("C:\path\video.mp4")          ; no attribute needed for audio
Local $n = _MF_ExtractWAV($h, "C:\path\sound.wav") ; $n = PCM bytes written
_MF_Close($h)
_MF_Shutdown()
```

### 4.3 Build an MP4 (0.2.0, extended in 0.3.0)

```autoit
#include "MediaFoundation.au3"

_MF_Startup()
Local $w = _MF_WriterCreate("C:\path\output.mp4")
If $w = 0 Then Exit MsgBox(0, "MF", _MF_LastErrorText())

; 0.3.0: $sInput = "RGB32" (default), "NV12" or "YUY2"; $iGop = 0 (default); $iProfile = 100 (High)
Local $v = _MF_WriterAddVideo($w, 320, 240, 25, 1, 800000, "RGB32", 25, $MF_MPEG2_PROFILE_H264_HIGH)
Local $a = _MF_WriterAddAudio($w, 1, 48000, 16, 96000)     ; AAC <== PCM mono 48 kHz
_MF_WriterBegin($w)

; Exact size to prepare, with no manual computation:
Local $iFrame = _MF_WriterFrameSize($w, $v)               ; 320*240*4 = 307200 in RGB32
Local $iBlock = _MF_WriterFrameSize($w, $a)               ; 2048 for this PCM

; $pFrame = DllStructGetPtr(a byte[$iFrame] struct, in B,G,R,X)
; $pPcm   = DllStructGetPtr(a byte[$iBlock] struct, 16-bit PCM)
_MF_WriterWriteSample($w, $v, $pFrame, $iFrame, -1, -1, 1) ; $iKeyframe = 1: forced keyframe
_MF_WriterWriteSample($w, $a, $pPcm, $iBlock)

Local $stats = _MF_WriterStats($w)                          ; [kind, index, frames, bytes, s, detail]
_MF_WriterFinalize($w)                                      ; MANDATORY: writes the MP4 index
Local $iOut = _MF_WriterOutputSize($w)                      ; size of the produced file
_MF_WriterClose($w)
_MF_Shutdown()
```

### 4.4 Tag, remux, export (0.4.0)

```autoit
#include "MediaFoundation.au3"

_MF_Startup()
; 1. metadata: the same property store Explorer uses
Local $a = _MF_MetadataRead("C:\path\video.mp4")            ; [count+1][2], $MF_META_*
Local $sTitle = _MF_MetadataRead("C:\path\video.mp4", "System.Title")
_MF_MetadataWrite("C:\path\video.mp4", "System.Title", "My film") ; file must be closed by MF

; 2. remux: compressed H.264 + AAC copied, no decode, no encode
Local $r = _MF_Remux("C:\path\video.mp4", "C:\path\out.mp4")
; $r[$MF_REMUX_SAMPLES], $r[$MF_REMUX_VIDEO], $r[$MF_REMUX_AUDIO], $r[$MF_REMUX_BYTES]

; 3. JPEG at a chosen quality
Local $h = _MF_Open("C:\path\video.mp4", $MF_OPEN_ADVANCED_PROCESSING)
_MF_SetFormat($h, "RGB32")
If _MF_ReadSample($h, $MF_STREAM_FIRST_VIDEO) Then _MF_SaveJPEG($h, "C:\path\frame.jpg", 85)
_MF_Close($h)
_MF_Shutdown()
```

## 5. Public API (80 functions) and error contract

Every function returns `@error = 0` on success. The `$MF_ERR_*` values are
**stable**; `@extended` carries the raw HRESULT when there is one, 0 otherwise.

| `@error` | Constant | Meaning |
|---|---|---|
| 1 | `$MF_ERR_HANDLE` | unknown, closed or wrong-kind handle (reader/writer) |
| 2 | `$MF_ERR_ARG` | invalid argument for this call (fourcc, size, format…) |
| 3 | `$MF_ERR_DLL` | DLL or export missing on this machine |
| 4 | `$MF_ERR_CALL` | `DllCall`/`DllCallAddress` impossible (declaration, null address) |
| 5 | `$MF_ERR_HRESULT` | COM returned a failure HRESULT: see `@extended` and `_MF_LastError()` |
| 6 | `$MF_ERR_NOTFOUND` | requested file, stream, index or attribute absent |
| 7 | `$MF_ERR_FORMAT` | format refused or incompatible with the operation |
| 8 | `$MF_ERR_FILE` | disk read/write impossible: see `_MF_LastWinError()` |
| 9 | `$MF_ERR_EOF` | end of stream (normal, but it is an `@error`) |
| 10 | `$MF_ERR_FULL` | handle table full (16) or more than 4 writer streams |
| 11 | `$MF_ERR_STATE` | object not in the state that allows the call |
| 12 | `$MF_ERR_THREAD` | the handle or the startup belongs to another thread |
| 13 | `$MF_ERR_NOT_SUPPORTED` | the system or the container does not provide this service |
| 14 | `$MF_ERR_DRAINED` | `_MF_Drain`: the queued samples are exhausted |
| 15 | `$MF_ERR_CAPACITY` | output size limit (RIFF 4 GB) or metadata count guard |

**Stream defaults**: when `$stream` is omitted, each function targets the stream of its
domain — video for information and formats (`_MF_StreamInfo`, `_MF_CurrentInfo`,
`_MF_NativeType*`, `_MF_SetFormat`, `_MF_SetStreamSelection`, `_MF_GetStreamSelection`),
audio for `_MF_AudioInfo` / `_MF_SetPCM` / `_MF_ExtractWAV`, and the stream chosen by the
reader for `_MF_ReadSample` / `_MF_CurrentFormat` (`$MF_STREAM_AUTO` sentinel).

### 5.1 Lifetime and diagnostics

| Function | Returns |
|---|---|
| `_MF_Startup([$flags])` | 1 (nested calls: each returns 1, the last `_MF_Shutdown` releases COM/MF) |
| `_MF_Shutdown()` | 1 (closes open handles first; idempotent) |
| `_MF_Version()` | `"0.5.0"` |
| `_MF_LastError()` | last **signed** HRESULT |
| `_MF_LastErrorText()` | `"0xC00D36B4 MF_E_INVALIDMEDIATYPE : …"` or `""` |
| `_MF_LastWinError()` | last Win32 code from file writes |
| `_MF_ErrorText($hr)` | readable name of an HRESULT |
| `_MF_FormatName($guid)` | `"NV12"`, `"H264"`, `"AAC"`… |
| `_MF_GetVersion()` | `"0.5.0"` (same text as `_MF_Version`) |
| `_MF_GetCapabilities()` | bitmask of `$MF_CAP_*` |
| `_MF_IsSupported()` | 1 when the Media Foundation DLLs are present |
| `_MF_GetStartupCount()` | unbalanced `_MF_Startup` calls |
| `_MF_GetState($h)` | `$MF_STATE_*` of a live handle |
| `_MF_GetOwnerThreadId($h)` | Win32 thread that owns the handle |
| `_MF_GetErrorInfo($h)` | `[public error, HRESULT, operation]` |
| `_MF_HResultInfo($hr)` | `[signed, hex, readable name]` |

### 5.2 Reader

| Function | Returns |
|---|---|
| `_MF_Open($file[, $flags])` | opaque handle |
| `_MF_Close($h)` | 1 closed / 0 nothing to close (idempotent) |
| `_MF_FileName($h)` | path of the handle |
| `_MF_StreamCount($h)` | 0..n |
| `_MF_StreamTypes($h)` | array `"Video"`, `"Audio"`… |
| `_MF_StreamInfo($h[, $stream])` | `[kind, subtype, W, H, num, den, bitrate, GUID]` (columns `$MF_INFO_*`) |
| `_MF_CurrentInfo($h[, $stream])` | the same array, **current** type |
| `_MF_NativeTypeCount($h[, $stream])` | number of native types (0..n) |
| `_MF_NativeTypeInfo($h[, $stream, $index])` | one native type, same array |
| `_MF_NativeTypes($h[, $stream])` | 2D array `[count][8]` |
| `_MF_SetFormat($h, $fourcc[, $stream])` | 1 (`NV12`, `YUY2`, `RGB32`, `H264`, `PCM`) |
| `_MF_CurrentFormat($h[, $stream])` | `"NV12"`, `"PCM"`, `""` if nothing set (0.3.0: per stream) |
| `_MF_AudioInfo($h[, $stream])` | `[channels, Hz, bits, blockalign, bytes/s, sample_size, subtype]` (columns `$MF_AUDIO_*`) |
| `_MF_SetPCM($h[, $stream])` | 1 |
| `_MF_ExtractWAV($h, $file[, $stream])` | **PCM bytes written** |
| `_MF_ReadSample($h[, $stream])` | 1 (0 at end of stream, `@error 9`) |
| `_MF_SampleInfo($h)` | `[address, size, ts 100 ns, flags, fourcc, W, H, stride]` (columns `$MF_SAMPLE_*`) |
| `_MF_CopySample($h, $tBuffer)` | bytes copied |
| `_MF_IsKeyFrame($h)` | 1 / 0 (no `@error` if the attribute is absent) |
| `_MF_Duration($h)` | seconds |
| `_MF_Seek($h, $seconds)` | 1 |
| `_MF_Flush($h)` | 1 (drains the reader pipeline) |
| `_MF_SetStreamSelection($h[, $stream, $active])` | 1 (enables/disables a stream) |
| `_MF_GetStreamSelection($h[, $stream])` | 1 / 0 (stream state, `$MF_ERR_NOTFOUND` if unknown) |
| `_MF_SaveBMP($h, $file)` | 1 (RGB32 only) |
| `_MF_SavePNG($h, $file)` | 1 (RGB32 only, GDI+) |
| `_MF_SaveJPEG($h, $file[, $quality = 90])` | 1 (RGB32, or MJPG written as-is; quality 0..100, GDI+) |
| `_MF_MediaTypeAttribute($h, $guid[, $stream, $current])` | the value of one media type attribute |
| `_MF_MediaTypeAttributes($h[, $stream, $current])` | array `[n][3]`: GUID, type, value |
| `_MF_GetPresentationAttribute($h, $guid[, $stream])` | one presentation attribute (duration, MIME…) |
| `_MF_SetFloat32($h[, $stream])` | 1 (32-bit IEEE float audio) |
| `_MF_ReleaseSample($h)` | 1 (unlocks and releases the last sample now) |
| `_MF_Drain($h[, $stream])` | number of queued samples drained |
| `_MF_OpenAsync($file[, $flags])` | opaque handle, asynchronous reader (native callback stubs, see §7) |
| `_MF_ReadSampleAsync($h[, $stream])` | 1 (request accepted; collect it with `_MF_WaitSample`) |
| `_MF_WaitSample($h[, $timeoutMs])` | 1 with a locked sample / 0 (EOF, timeout or failure) |

### 5.3 Writer

| Function | Returns |
|---|---|
| `_MF_WriterCreate($file[, $flags])` | opaque handle |
| `_MF_WriterAddVideo($h, $W, $H[, $num, $den, $bitrate, $input, $gop, $profile])` | stream index 0..3 |
| `_MF_WriterAddAudio($h[, $channels, $Hz, $bits, $bitrate, $input, $output])` | stream index 0..3 |
| `_MF_WriterBegin($h)` | 1 (idempotent) |
| `_MF_WriterWriteSample($h, $stream, $pData[, $size, $time, $duration, $keyframe])` | 1 |
| `_MF_WriterFinalize($h)` | 1 (idempotent) |
| `_MF_WriterFrameSize($h, $stream)` | bytes of one frame (0.3.0) |
| `_MF_WriterOutputSize($h)` | bytes of the produced file after `Finalize` (0.3.0) |
| `_MF_WriterClose($h)` | 1 / 0 |
| `_MF_WriterStats($h)` | array `[n][$MF_STAT_COLS]` |
| `_MF_WriterAddCopy($h, $hReader[, $stream])` | writer stream index 0..3 (compressed passthrough) |
| `_MF_WriterWriteCopy($h, $stream, $hReader)` | 1 (writes the reader's last sample unchanged) |
| `_MF_Remux($in, $out[, $flags])` | array `[samples, video, audio, bytes, seconds]` (`$MF_REMUX_*`) |

### 5.4 Metadata

| Function | Returns |
|---|---|
| `_MF_MetadataRead($file[, $name])` | one value, or a 2D array `[n+1][2]` (`$MF_META_*`) |
| `_MF_MetadataWrite($file, $name, $value)` | 1 (string, number or boolean) |

Property names are the canonical Windows ones: `System.Title`, `System.Music.Artist`,
`System.Music.AlbumTitle`, `System.Media.Year`, `System.Comment`, `System.Media.Duration`…
The store is the one Explorer uses, so any format with an installed property handler works.
For container metadata that has no property handler, `_MF_MediaTypeAttribute` and
`_MF_GetPresentationAttribute` read the Media Foundation attributes directly.

### 5.5 High-level helpers

| Function | Returns |
|---|---|
| `_MF_Probe($file)` | array `[streams+1][$MF_PROBE_COLS]`: GLOBAL row then one row per stream |
| `_MF_Snapshot($file, $seconds, $out)` | 1 (writes .bmp, .png, .jpg or .jpeg) |
| `_MF_ExtractAudio($file, $out)` | PCM bytes written (whole track to WAV) |

They start and stop Media Foundation themselves, so they also work in a script that never
called `_MF_Startup`.

### 5.6 Capture devices

| Function | Returns |
|---|---|
| `_MF_EnumDevices([$kind])` | array `[n][3]`: name, id, kind (`$MF_DEVICE_*`); one empty row if none |
| `_MF_FindDevice($name[, $kind])` | device id; `@extended` = `$MF_DEVICE_VIDEO` / `$MF_DEVICE_AUDIO` |
| `_MF_OpenDevice($id[, $kind, $flags])` | handle 1..N: a normal reader on the device |
| `_MF_EnumDeviceFormats($id)` | array `[n][8]`: type index, kind, subtype, W x H, rate, bitrate |
| `_MF_SetDeviceFormat($h, $index[, $stream])` | 1 (selects one exact native mode) |
| `_MF_CapturePhoto($videoId, $out[, $typeIndex])` | 1 (writes .bmp, .png, .jpg or .jpeg) |
| `_MF_RecordWAV($audioId, $out[, $seconds, $typeIndex])` | PCM bytes written |
| `_MF_CaptureToFile($videoId, $out[, $seconds, $audioId, $videoTypeIndex, $audioTypeIndex, $videoBitrate, $fps])` | 1 (records, then moves the file onto the destination) |
| `_MF_CaptureToMP4($videoId, $out[, $seconds, $audioId, $videoTypeIndex, $audioTypeIndex])` | 1 (alias of `_MF_CaptureToFile`) |
| `_MF_CaptureStart($videoId, $out[, $seconds, $audioId, $videoTypeIndex, $audioTypeIndex, $videoBitrate, $fps])` | capture handle (cooperative) |
| `_MF_CapturePoll($h)` | status array `$MF_CAPTURE_*`: state, seconds, frames, error, HRESULT |
| `_MF_CaptureWait($h[, $timeoutMs, $infinite])` | 1, or 0 with `$MF_ERR_TIMEOUT` |
| `_MF_CaptureCancel($h)` | 1 (partial file discarded, destination preserved) |
| `_MF_CaptureStop($h)` | 1 (the next poll finalizes and keeps the file) |
| `_MF_EnumDeviceAudioFormats($id)` | native microphone modes |

A device handle behaves like any reader: `_MF_SetFormat`, `_MF_ReadSample`, `_MF_SavePNG`...
The microphone is optional and its PCM is encoded to AAC by the writer. A microphone alone
(empty camera identifier) records audio only.

Capture comes in two forms:

* **blocking** - `_MF_CaptureToFile` returns after the requested duration;
* **cooperative** - `_MF_CaptureStart`, then `_MF_CapturePoll` in your loop (or `_MF_CaptureWait`),
  with `_MF_CaptureCancel` for a Cancel button. The file is written under a temporary name
  (same extension) and moved onto the destination only when the capture completes, so a
  cancel or a failure keeps the previous file intact.

The container follows the output extension: `.mp4` and `.m4a` (H.264/AAC), `.3gp`, `.wmv`/`.asf`
all accepted by the Windows sink writer on the reference machine. `_MF_CapturePhoto` and
`_MF_RecordWAV` start and stop Media Foundation themselves, like `_MF_CaptureToFile`.



**Writer video input (0.3.0)**: `$input` is `"RGB32"` (default), `"NV12"` or `"YUY2"`.
`$gop` > 0 sets `MF_MT_MAX_KEYFRAME_SPACING` (0 = let Windows decide), `$profile` is 66,
77 or 100 (`$MF_MPEG2_PROFILE_H264_BASELINE/MAIN/HIGH`). `_MF_WriterWriteSample` accepts
`$keyframe` = 1/0 to force or forbid `MFSampleExtension_CleanPoint` (`$MF_AUTO` = -1 = automatic).

**Writer flags**: `$MF_WRITER_DEFAULT` (software conversions, throttling off),
`$MF_WRITER_HW_TRANSFORMS` (hardware encoders), `$MF_WRITER_KEEP_THROTTLING`.

**Passthrough (0.4.0)**: `_MF_WriterAddCopy($hWriter, $hReader[, $stream])` takes the
reader's **native** compressed type and uses it as both output and input, so the sink
writer inserts no decoder and no encoder. `_MF_WriterWriteCopy($hWriter, $stream, $hReader)`
then hands the `IMFSample` returned by `_MF_ReadSample` to `WriteSample` unchanged, after
unlocking its buffer. Do **not** call `_MF_SetFormat` on the reader stream first: it would
expose decoded pixels, not the container's compressed stream. `_MF_Remux($in, $out)` does
the whole loop (one passthrough stream per video/audio track) and returns its counters.

**Sample times**: `_MF_WriterWriteSample` takes **seconds** (double). `$MF_AUTO` (-1)
for `$time`/`$duration` enables the automatic mode: one frame period for video, and
`size / (Hz × blockalign)` for audio. The automatic mode is reliable only if all times of
a stream are automatic; a mixed explicit/auto stream is accepted but drifts.

**Handle kind**: reader and writer share the **same table** of 16 slots, with a
`$MF_H_KIND` column. Passing a writer to `_MF_ReadSample` (or a reader to
`_MF_WriterWriteSample`) returns `$MF_ERR_HANDLE`, never a memory access.

**Reader lifetime**: `ReadSample` leaves the buffer **locked**; the bytes stay valid
until the next call. `_MF_DropFrame` (Unlock + Release) runs automatically before every
read and on close.

**Writer lifetime**: `AddStream`/`SetInputMediaType` **before** `BeginWriting`,
`WriteSample` **after**, `Finalize` **mandatory** — it writes the MP4 index.
`_MF_Close` finalizes a started but non-finalized writer.

### 5.7 Playback

| Function | Returns |
|---|---|
| `_MF_PlayOpen($hWnd, $file[, $videoTrack, $audioTrack])` | playback handle (topology set, not started); a local file or an http(s) URL |
| `_MF_PlayFile($hWnd, $file[, $seconds])` | playback handle, already playing |
| `_MF_PlayState($h)` | `[state, position, duration, done]` (`$MF_PS_*`) |
| `_MF_PlayStart($h[, $seconds])` | 1 (starts or restarts, at a position if given) |
| `_MF_PlaySeek($h, $seconds)` | 1 (same as `_MF_PlayStart` with a position) |
| `_MF_PlayPause($h)` | 1 |
| `_MF_PlayStop($h)` | 1 |
| `_MF_PlayPoll($h)` | status array `$MF_PLAY_*`: state, position, duration, events, error, HRESULT |
| `_MF_PlaySetVolume($h[, $level])` | 1, or 0 with `$MF_ERR_NOT_SUPPORTED` |
| `_MF_PlayGetVolume($h)` | 0..100, or -1 with `$MF_ERR_NOT_SUPPORTED` |
| `_MF_PlaySetRate($h[, $rate])` | the effective rate (2 = double speed); pauses/resumes around the change |
| `_MF_PlayRateSupport($h)` | `[slowest, fastest]` rates accepted (`IMFRateSupport`) |
| `_MF_PlaySetAspectRatio($h[, $mode])` | the mode applied (`$MFVideoARMode_*`) |
| `_MF_PlaySetFullscreen($h[, $fullscreen])` | 1 / 0, or -1 when the EVR refuses |
| `_MF_PlaySetMute($h[, $mute])` / `_MF_PlayGetMute($h)` | 1 / 0, or -1 with `$MF_ERR_NOT_SUPPORTED` |
| `_MF_PlayClose($h)` | 1 (stops, closes, releases) |

Playback is cooperative, like the capture: the session's event queue is drained by
`_MF_PlayPoll` with `MF_EVENT_FLAG_NO_WAIT` in your GUI loop (every 50 ms is enough), so
no COM callback ever runs on a Media Foundation worker thread. Position and duration are
in seconds; `$MF_PLAY_STATE` is one of `$MF_PLAY_STOPPED/PLAYING/PAUSED/ENDED/CLOSED/FAILED`.

`_MF_PlaySetVolume` first tries `IMFSimpleAudioVolume` on the audio renderer sink, then the
WASAPI endpoint volume of the default playback device (`IAudioEndpointVolume`): the second
path works on this Windows build and changes the system volume. `_MF_PlaySetRate` goes
through `IMFRateControl` on the presentation clock. The aspect-ratio and fullscreen controls
come from `MFGetService(sink, MR_VIDEO_RENDER_SERVICE, IMFVideoDisplayControl)`; the EVR of
this build honours the aspect ratio, but may refuse fullscreen with `MF_E_INVALIDREQUEST`.

The EVR draws itself inside the window passed to `_MF_PlayOpen`: pass a child window to keep
a control strip usable, as `Ex_10_Playback.au3` does.

### 5.8 Subtitles

| Function | Returns |
|---|---|
| `_MF_SubtitleLoad($file)` | array `[n][3]` (`$MF_SUB_*`): start, end, text; SRT or WebVTT |
| `_MF_SubtitleAt($subs, $seconds)` | cue text at that time ("" between cues), `@extended` = cue index |

A sidecar parser, kept simple on purpose: the UDF does not read subtitle streams from a
container, because the MP4 sink of Windows 10 refuses to write the standard subtitle types
(so no test media can be produced here). `Ex_10_Playback.au3` loads the `.srt`/`.vtt` file
next to the media and displays it in sync with the playback position.

## 6. What the library does on the reference clip

`media\synth.mp4` is the reference clip: 320×240, 25 fps, 50 RGB32 frames, plus an AAC
mono 48 kHz track from 94 PCM blocks of 2048 bytes (2.005 s). It is **synthetic** and
shipped so the examples run immediately.

| Question | Answer |
|---|---|
| Writer → MP4 | `MFCreateSinkWriterFromURL` + `AddStream` + `SetInputMediaType` + `WriteSample` + `Finalize`: H.264 High, AAC, file of **40 850 bytes** |
| Stream order | `AddVideo` then `AddAudio` return writer indices **0** (video) and **1** (audio), but the MP4 muxer stores the file as **0 = Audio, 1 = Video** — read with `$MF_STREAM_FIRST_VIDEO`, not with `0` |
| Duration | `MF_PD_DURATION` = **2.0053125 s**, only with the global index `0xFFFFFFFF` |
| Video times | the first frame read back is at **ts 400000 = 0.04 s** (one frame period), the last at **2.000 s**; audio starts at **0** — both tracks end together |
| Bitstream | **50 samples**, **ONE single keyframe** (the first), the other 49 return `MF_E_ATTRIBUTENOTFOUND` (`0xC00D36E6`) for `CleanPoint`: that is **not** an error |
| Seek | 0.5 s / 1.0 s / 1.5 s all return **ts 400000** and **50 remaining samples**: the clip has only one keyframe, which is consistent |
| RGB32 | with `$MF_OPEN_ADVANCED_PROCESSING`: **307 200 B = 320·240·4**, stride **1280**, bytes **B,G,R,X = 0A,42,FC,FF**; the decoded frame carries `CleanPoint` |
| RGB32 without the attribute | refused `0xC00D36B4` (`MF_E_INVALIDMEDIATYPE`) |
| NV12 | with no attribute at all: **115 200 B = 320·240·1.5**, stride **320** |
| YUY2 | with advanced processing: **153 600 B**, stride **640** |
| Native types | **1** type per stream: `H264 320x240 25/1` and `AAC`; the next type returns `$MF_ERR_NOTFOUND` + `MF_E_NO_MORE_TYPES` (`0xC00D36B9`) |
| Audio | the container **lies**: blockalign = 1 and `SAMPLE_SIZE` = 1 for AAC that decodes to **16 bits**; channels/Hz/bits = 1 / 48 000 / 16 |
| PCM | no creation attribute: **2 048 bytes** per frame, **94 frames**, **192 512 bytes**, first ts **0** |
| WAV | **192 512 PCM bytes**, file **192 556 B**, `RIFF`/`WAVE`/`fmt `/`data`, tag 1, byterate 96 000, blockalign 2, both sizes rewritten |
| BMP | `4D42`, 54-byte header, `biSize=40`, 320×240, 32 bpp, compression 0, **2835 px/m**; file **307 254 B** |
| PNG | `89504E470D0A1A0A`, **3 516 B** |
| JPEG (0.4.0) | `FFD8FF…FFD9`, quality **90 = 5 040 B**, **75 = 3 359 B**, **20 = 2 100 B** on x86 (x64: 4 821 / 3 359 / 2 100): smaller quality means smaller file |
| Metadata (0.4.0) | property store of `synth.mp4`: **83 properties** enumerated; `System.Media.Duration` = **20 053 125** (100 ns); Title, Music.Artist, Music.AlbumTitle and Media.Year written then read back on a copy, which still opens with **2.0053125 s** |
| Remux (0.4.0) | `_MF_Remux` on `synth.mp4`: **144 samples** (50 video, 94 audio), output **40 886 B** for a 40 850 B source, read back with 2 streams, H.264 320×240 + AAC, same duration |
| Passthrough (0.4.0) | `_MF_WriterAddCopy` returns the writer index for video and audio; one `_MF_WriterWriteCopy` hands the reader's `IMFSample` over and `_MF_WriterStats` counts it |
| Attributes (0.5.0) | 17 attributes on the H.264 native type, GUIDs in canonical text, values decoded by PROPVARIANT type |
| RGB24 (0.5.0) | native: 9 216 B, stride 192 (64×48×3); converted to RGB32: 12 288 B, stride 256 |
| MJPG (0.5.0) | native: one 2 246-byte JPEG sample, saved byte-identical by `_MF_SaveJPEG`; converted to RGB32: 12 288 B |
| Float32 (0.5.0) | 2 channels, 48 kHz, 32 bits, 38 400-byte sample; WAV written with format tag 3 |
| RF64 (0.5.0) | 4 294 967 632-byte sparse input, duration 268 435.472 s; full extraction: 4 294 967 552 PCM bytes, output 4 294 967 632 bytes, `ds64` with 2 147 483 776 samples, read back by the UDF, no measurable disk allocation |
| Helpers (0.5.0) | `_MF_Probe`: 3 rows on the reference clip (GLOBAL + 2 streams), MIME `video/mp4`, 83 metadata; `_MF_Snapshot`: PNG 3 516 B; `_MF_ExtractAudio`: 192 512 B |
| Camera (0.6.0) | 1 video capture device and 1 microphone enumerated; 66 native video modes on the reference camera |
| Capture (0.6.0) | 2 s video-only: H.264 640x480 @30 fps, 2.03 s; 2 s video + microphone: H.264 + AAC 2 ch 48 kHz, 2.03 s (x86) / 2.05 s (x64) |
| Capture extensions (0.7.0) | `_MF_FindDevice` resolves both devices by name; `_MF_CapturePhoto`: PNG 505 292 B and BMP 1 228 854 B; `_MF_RecordWAV` 1 s: 192 000 PCM bytes (2 ch, 48 kHz, 16 bits), file 192 044 B, read back as 1 s |
| Containers (0.7.0) | 1 s captures on the camera: `.mp4` H.264 640x480 at the declared 15 fps, `.3gp` H.264 640x480 @30, `.wmv` H.264 640x480 @30, audio-only `.m4a` AAC 2 ch 48 kHz; all probed back with the expected streams |
| Playback (0.8.0) | `_MF_PlayOpen` on the reference clip: duration 2.0053125 s from the presentation descriptor; playing advances the clock past 2 s; seek to 1 s, pause, stop (position back to 0), close (a second close is `$MF_ERR_HANDLE`) |
| Playback volume (0.8.0) | the audio renderer of this Windows build answers `E_NOINTERFACE` for `IMFSimpleAudioVolume`: `$MF_ERR_NOT_SUPPORTED` |
| Playback control (0.9.0) | `_MF_PlaySetRate(2.0)` reads back 2x; `_MF_PlaySetAspectRatio(PreservePicture)` reads back 1; volume set to 42 then read back 42 through the WASAPI endpoint, restored afterwards |
| Seek (0.9.0) | multi-keyframe clip (forced keyframe every 10 frames): seeking to 0.5 s repositions both streams - audio returns ts 0.4906 s, video the preceding keyframe; seek past the duration = `MF_E_INVALID_POSITION` (on the single-keyframe reference clip every seek returns the first frame, which is correct) |
| Async reader (0.9.0) | 20 asynchronous reads inside the full self-test with the native callback stubs (x86 and x64) - the same large script terminated 5 runs out of 5 with the AutoIt callbacks |
| Software renderer (0.16.0) | 10-minute 640x360 24 fps movie: 3856 frames decoded and drawn in 60 s (64 fps, 2.68x real time, 15.6 ms a frame); 1080p: 50 fps (19.9 ms a frame) decoding straight at the window size (800x450) with the 1:1 blit, 43 fps with the GDI downscale, 23 fps with HALFTONE |
| Both architectures (0.9.0) | the full self-test suite passes on `AutoIt3.exe` and `AutoIt3_x64.exe`: 211 checks each, 0 failure |
| GOP (0.10.0) | 50 frames written with `$gop = 10` and no explicit keyframe: 5 keyframes read back (one every 10 frames) |
| Mute (0.10.0) | `_MF_PlaySetMute(True)` then `_MF_PlayGetMute` = 1, unmuted then read 0; the previous state is restored |
| Rate hardening (0.12.0) | `_MF_PlayRateSupport` = 0.125 .. 2 (thin not supported); a 2x request while playing pauses, sets and resumes: the session is PLAYING again within the next polls |
| Aspect guard (0.12.0) | `_MF_PlaySetAspectRatio` before the first start = 0 with `$MF_ERR_STATE` (11) |
| Mute (0.12.0) | `IAudioEndpointVolume::SetMute` on an already-muted endpoint answers S_FALSE (1): the setter now accepts it |
| Position at end (0.12.0) | after MESessionEnded, `_MF_PlayPoll` reports the duration as the position |
| HTTP (0.11.0) | synth.mp4 served on 127.0.0.1: `_MF_Open` on the URL, duration 2.0053125 s, first video frame read, PNG snapshot written, `_MF_Probe` OK; x86 and x64 |
| Subtitles (0.9.0) | a 3-cue SRT (one WebVTT-style time, one cue without a trailing blank line) loads as 3 rows; cue at 1.0 s = "Bonjour/le monde", none at 4.5 s |
| WAV sink (0.9.0) | `_MF_WriterCreate("file.wav")` + `_MF_WriterAddAudio(..., "PCM", "PCM")`: 1 s written, read back 2 ch 48 kHz 16 bits, duration 1 s |
| Float writer (0.9.0) | 32-bit float input with a PCM output: readable WAV, 32 bits; the AAC encoder of this build refuses the float input (`MF_E_INVALIDMEDIATYPE`) |
| YUY2 writer (0.9.0) | 5 YUY2 frames (153 600 B each) written and finalized: MP4 read back as H.264 |
| MP4 H.264/AAC 1080p | read, PNG snapshot, WAV extraction, remux (418 samples), tag write |
| MOV H.264 | read, PNG snapshot, remux (400 samples), tag write |
| AVI MPEG-4 | read, PNG snapshot; the MP4 sink refuses the remux (0xC00D4A45), the property handler refuses the tag write (0x80030005) |
| WMV (WMV3) | read, PNG snapshot, tag write; the remux is refused (MF_E_NO_SAMPLE_DURATION) |
| WebM (VP8/Opus) | read, PNG snapshot, WAV extraction; the remux is refused (0xC00D4A45), the tag write too (0x80030005) |
| WAV PCM | read, WAV extraction; the tag write is refused (0x80030005) |
| MP3, WMA, M4A AAC, FLAC | read, WAV extraction, tag write |
| Handles (0.5.0) | 64 slots, generation-encoded: a closed handle stays invalid; each handle stores its owner thread and last structured error |
| Guards | 64 shared slots, idempotent close, wrong kind = `$MF_ERR_HANDLE`, raw HRESULTs in `@extended` |
| Flush (0.3.0) | `_MF_Flush` returns 1, HRESULT 0 |
| Stream selection (0.3.0) | audio disabled: `Get` = 0; re-enabled: `Get` = 1 |
| Simultaneous formats (0.3.0) | on the same reader: NV12 video **and** PCM audio, each read back by `_MF_CurrentFormat($h, $stream)` |
| Writer frame size (0.3.0) | RGB32 **307 200 B**, NV12 **115 200 B**, YUY2 **153 600 B**; audio **2 048 B** |
| Output size (0.3.0) | `_MF_WriterOutputSize` = file size after `Finalize` (**40 850 B**) |
| NV12 writer (0.3.0) | `AddVideo(..., "NV12")` + 5 NV12 frames + `Finalize`: MP4 read back, **1 H264 video stream** |
| Audio-only writer (0.3.0) | 10 PCM blocks + `Finalize`: MP4 read back, **1 AAC audio stream** |
| Video-only writer (0.3.0) | 5 RGB32 frames, then `_MF_WriterClose` **without explicit Finalize**: it finalizes, reports success, and the MP4 is read back, **1 H264 video stream** |
| Unicode path (0.3.0) | `media/synth_é.mp4` (built with `ChrW(233)`): `_MF_Open` succeeds |
| Multiple tracks (0.3.1) | writer with 1 video + 2 audio streams (all fed): MP4 read back with **3 streams, 2 of them Audio** |
| Hardware encoder flag (0.3.1) | `$MF_WRITER_HW_TRANSFORMS`: writer created, 5 frames written, finalized, MP4 read back with 1 stream |
| RF64 (0.3.1) | header unit-tested beyond 4 GB: `RF64` + `ds64` with 64-bit sizes (data = 5 000 000 000: lo/hi = 705032704/1, sample count 0x9502F900), `data` size 0xFFFFFFFF; the RIFF path stays 44 bytes for small files. A full 4.3 GB extraction is verified (see the RF64 0.5.0 row) |
| GOP / forced keyframe (0.3.2) | `$iGop` (`MF_MT_MAX_KEYFRAME_SPACING` + `CODECAPI_AVEncMPVGOPSize`) is accepted (S_OK) but the Windows encoder ignores it. Forcing `$iKeyframe` = 1 **works**: the library places `CODECAPI_AVEncVideoForceKeyFrame` through `IMFSinkWriterEncoderConfig::PlaceEncodingParameters`, and the clip comes out with **5 IDRs over 50 frames** (one forced every 10) |

## 7. Notes for maintainers (read before modifying the library)

1. **COM call arity**: `ReadSample` takes **SIX** parameters (the two pointers
   `pdwActualStreamIndex` **and** `pdwStreamFlags` are distinct) and `SetCurrentMediaType`
   takes **THREE** (the 2nd is a `DWORD*` = NULL, not a DWORD). In x86 stdcall, one
   parameter too many or too few shifts the stack: **segfault, exit 139, no message**.
2. **An HRESULT is signed** in AutoIt: `0x80070057` is read as `-2147024809`, and neither
   `Number()` nor `BitAND(…, 0xFFFFFFFF)` make it positive. HRESULTs are therefore stored
   signed, like the constants; `Hex($hr, 8)` displays the right 8 digits.
3. **`0 = "PCM"` is TRUE** in AutoIt. Hence: the fourcc column is initialized to an empty
   string **and** every comparison goes through `_MF_FourccIs` (`StringCompare`).
4. **`FileOpen` modes**: `0` = read, `1` = append, `2` = overwrite, `16` = binary.
   `1+16` = binary write: reading back with it returns nothing. Read with `FileOpen($f, 16)` alone.
5. **A file header is read byte by byte**: `DllStructCreate("word; dword")` is aligned by
   AutoIt and shifts the fields. The 44 RIFF bytes and the 54 BMP bytes are laid out
   field by field (`_MF_PutU16`/`_MF_PutU32`/`_MF_PutTag`).
6. **`FileSetPos` can be ambiguous** in AutoIt. Writing goes through kernel32:
   `CreateFileW(…, CREATE_ALWAYS, …)`, `WriteFile`, `SetFilePointerEx`, `CloseHandle` —
   which is also what allows **zero-copy** writing.
7. **AutoIt paths contain escape sequences**: `"\t2.bin"` becomes TAB+`2.bin`. In scripts,
   use `/` rather than `\`.
8. **`MF_MT_DEFAULT_STRIDE` and `MF_MT_SAMPLE_SIZE` come out as 0** on the returned RGB32
   type: **always compute** (width × 4 for RGB32, width × 2 for YUY2, width for NV12).
9. **A stream index of 0 is legitimate**: any `<= 0` test sends audio to video.
10. **`flags = 0x20`** on the first sample after `SetCurrentMediaType` is **not** an end of stream.
11. **`_MF_Seek` lands on the preceding keyframe.** On `synth.mp4`, which has only one,
    every seek returns the first frame. A contact sheet is built by **reading
    sequentially** and comparing timestamps, not by jumping.
12. **Writer: `Finalize` is not optional.** Without it, the MP4 has no index and cannot be
    read back. `MF_E_SINK_NO_SAMPLES_PROCESSED` (`0xC00D4A44`) is Windows' exact answer if
    no sample was written.
13. **Writer: the muxer reorders tracks.** The index returned by `AddStream` is the
    **writer's**, not the **file's**; the MP4 produced here stores audio as 0 and video
    as 1. Read back by constant (`$MF_STREAM_FIRST_VIDEO`), never by assumed index.
14. **Writer: video starts at one frame period** (400000 = 0.04 s at 25 fps) while audio
    is written from 0. It is stable and has no effect on the duration.
15. **Writer: the Windows H.264 encoder accepts High profile (100)** with RGB32
    input and stride = width × 4. Other profiles or an "aligned" stride are **not**
    promised: `_MF_WriterAddVideo` reports the exact HRESULT of `SetInputMediaType`.
16. **Writer: throttling is off by default.** `MF_SINK_WRITER_DISABLE_THROTTLING` avoids
    `WriteSample` sleeping to respect the bitrate. `$MF_WRITER_KEEP_THROTTLING` restores
    Windows' behavior.
17. **The "basic" video processor crashes intermittently in RGB32** on the synthetic clip
    (`$MF_OPEN_VIDEO_PROCESSING`). `$MF_OPEN_ADVANCED_PROCESSING` is stable: the examples
    use it.
18. **`DllCallAddress`: the order of the first two parameters can kill the process.**
    For `IMFSourceReader::Flush` (no parameter besides `this`),
    `DllCallAddress("long:stdcall", $pFn, "ptr", $this)` causes a silent access
    violation (`0xC0000005`, no message), while
    `DllCallAddress($pFn, "long:stdcall", "ptr", $this)` returns S_OK. The same disorder
    was not observed on `IMFSinkWriter::Finalize`. If a new call crashes with nothing
    said: try the reverse order before suspecting the vtable.
19. **GOP: the H.264 encoder needs `AVEncVideoForceKeyFrame`, not the usual hints.**
    `MF_MT_MAX_KEYFRAME_SPACING` and `CODECAPI_AVEncMPVGOPSize` are accepted (S_OK) but do not
    change the GOP of the Windows 10 encoder, and `MFSampleExtension_CleanPoint` on input
    samples is ignored too (1 IDR over 50 frames). What works:
    `CODECAPI_AVEncVideoForceKeyFrame` = 1 placed through
    `IMFSinkWriterEncoderConfig::PlaceEncodingParameters` before writing the sample
    (5 IDRs with one forced every 10). `_MF_WriterWriteSample(..., $iKeyframe = 1)`
    does exactly that.
20. **Seek lands on the preceding keyframe, by design.** On the reference clip, which has a
    single keyframe, every seek returns the first frame - for video **and** audio - and
    that is the clip, not a bug. On a multi-keyframe clip (written with forced keyframes,
    `_MF_WriterWriteSample(..., $iKeyframe = 1)`), both streams reposition: seeking to
    0.5 s returns a sample at ts 0.4906 s. Seeking past the duration is refused by
    Windows with `MF_E_INVALID_POSITION` (`0xC00D36E5`), not silently clamped.
21. **Asynchronous reader: the callback is NATIVE machine code (0.9.0).** Media Foundation
    invokes `IMFSourceReaderCallback` on its own worker threads, where the AutoIt
    interpreter is not safe (the earlier `DllCallbackRegister` version terminated a large
    script with no message, 5 runs out of 5). `__MF_AsyncStubs` therefore writes six small
    x86/x64 stubs into `VirtualAlloc`ed executable memory and puts them in the hand-made
    vtable: QueryInterface/AddRef/Release, OnFlush/OnEvent (return S_OK) and OnReadSample
    (stores the result in the shared native state, AddRefs the sample, signals the event).
    No AutoIt code runs on an MF thread anymore, and real asynchronous reads now pass in
    the full self-test. The memory is never freed (process lifetime). If the allocation
    fails, the library falls back to the old AutoIt callbacks, which stay experimental.
22. **A failed open can leave a few handles inside Media Foundation, not in the UDF.**
    The UDF releases its own event, attribute store and callback object on the error
    path; the process handle count can still grow slightly when the same unreadable
    file is retried many times. A process that loops on unreadable files should be
    restarted from time to time.
23. **`EncoderParameters` is packed by the C compiler, not by AutoIt.** For JPEG quality,
    `DllStructCreate` does **not** insert the padding the X64 ABI requires, so the GUID
    sits at offset **4** on x86 and **8** on x64, `NumberOfValues` at +20/+24, the type at
    +24/+28 and the value pointer at +28/+32 (structure size 32/40 bytes). The type must
    be **4** (`EncoderParameterValueTypeLong`):
    the value **1** is accepted by the compiler but GDI+ then answers status **2**
    (`InvalidParameter`) and writes nothing.
24. **`SHCreateItemFromParsingName` refuses non-canonical paths** with `E_INVALIDARG`
    (`0x80070057`): with `C:/dir/f.mp4` and with `dir\..\f.mp4`, although
    `FileExists` and the rest of the library accept them. `_MF_MetadataRead` and
    `_MF_MetadataWrite` call `GetFullPathNameW` first, so AutoIt's `/` habit and relative
    paths keep working.
25. **`IMFSinkWriter::WriteSample` requires an UNLOCKED buffer.** A passthrough copy must
    call `Unlock` on the reader's `IMFMediaBuffer` before handing the `IMFSample` over.
    After `_MF_WriterWriteCopy`, the reader's `$MF_H_PTR` is 0: `_MF_CopySample` and the
    bytes reported by `_MF_SampleInfo` no longer apply to that sample, but
    `_MF_IsKeyFrame` still does (the attribute lives on the sample).
26. **A stream tick is not a sample and not an end.** `_MF_ReadSample` returns 0 with
    `$MF_ERR_EOF` for a tick, and the real discriminator is
    `$MF_READERF_STREAMTICK` in the reader flags. A remux loop that treats every error 9
    as the end of the file loses the remainder of the stream; `_MF_Remux` checks the flag.
27. **Metadata write needs the file closed by Media Foundation.** The property handler
    opens the file for writing; writing a tag while a reader still holds it can fail with
    a sharing HRESULT. Close the reader first, then tag, then reopen.
28. **Playback vtable orders, verified against the SDK metadata (windows-rs), not from
    memory.** `IMFTopology::AddNode` is slot **34** (`GetTopologyID` comes first),
    `IMFSourceResolver::CreateObjectFromURL` is slot **3** (the `Begin...` forms come
    after), and `IMFMediaTypeHandler::GetMajorType` is its **last** method (slot 8).
    `IMFMediaSession` starts at 7 after the 4 `IMFMediaEventGenerator` methods
    (`SetTopology` = 7, `Start` = 9, `Close` = 12, `GetClock` = 14). `IMFClock`:
    `GetCorrelatedTime` = 4. Two independent IDL sources (Wine and mingw-w64) agree with
    the metadata, but Wine's IDL is the one mingw is generated from: cross-check with
    windows-rs before trusting either alone.
29. **Playback services: where each object really comes from.** `MFGetService` is exported
    by **mf.dll only** (not mfplat), and the EVR exposes `IMFVideoDisplayControl` only
    through `MFGetService(sink, MR_VIDEO_RENDER_SERVICE, ...)`: a direct
    `QueryInterface` on the EVR sink returns `E_NOINTERFACE`. The audio renderer sink of
    this build does **not** expose `IMFSimpleAudioVolume`, so the volume falls back to
    the WASAPI endpoint (`IMMDeviceEnumerator` -> `IMMDevice::Activate` ->
    `IAudioEndpointVolume::SetMasterVolumeLevelScalar`), which changes the system volume.
    `IMFRateControl` and `IMFRateSupport` are exposed by both the session and the presentation
    clock; the clock is tried first. The EVR position methods (`Get/SetVideoPosition`)
    crash on this build (access violation) and the aspect-ratio mode is accepted without a
    visible effect: neither is used.
30. **A sidecar `.srt` is not a media file.** The source reader refuses a bare SRT
    (`MF_E_BYTESTREAM_UNKNOWN_TYPE`, `0xC00D36C4`): subtitles are parsed by the UDF
    (`_MF_SubtitleLoad`), not read as a Media Foundation stream.
31. **Playback teardown: our COM refcounts reach 0, the remaining handles are Windows'.**
    A stress run of 30 open/close cycles of a player showed ~5 kernel handles retained per
    cycle, growing linearly even after long waits. Instrumenting `__MF_PlayRelease` proved
    that every object the UDF holds (session, clock, source, presentation descriptor,
    topology and both renderer activates) returns to refcount 0. The residual belongs to
    Media Foundation's renderers/session, is only partly freed by `MFShutdown`, and goes
    away at process exit. `MF_StressTest.au3` checks it stays at that known level.
32. **`IMFMediaEngine` is not usable from AutoIt on this Windows build.** Prototyped with a
    correct native notify object (QueryInterface accepting only IUnknown and
    IMFMediaEngineNotify, AddRef/Release, EventNotify validated in isolation): `Play()`
    crashes inside mfmediaengine.dll on x86 and deadlocks afterwards on x64, with an inert
    callback and message pumping. The same wall the forum's Media Engine project hit. The
    simple player (`_MF_PlayFile` / `_MF_PlayState`) covers the need on the session path.
33. **The reader sniffs the content, the session resolver goes by the extension.** A valid
    MP4 named `.wav` opens with `_MF_Open` (and decodes fine), but `_MF_PlayOpen` refuses it
    with `0xC00D36C4`: the source resolver of the session path picks the byte-stream handler
    from the extension. Give a file its real extension for playback. (Found by the fuzz test,
    `MF_FuzzTest.au3`.)

## 8. Package contents

The shipped kit (`MediaFoundation_v0.14.0`) contains exactly, and nothing else:

```
MediaFoundation_v0.5.0/
    MediaFoundation.au3              the library (111 public functions)
    MediaFoundation_Quick_Start.pdf  the developer booklet
    MediaFoundation_Help.html        the API help, one topic per function
    README.md                        this document
    CHANGELOG.md                     the 0.1.0 -> 0.4.0 history
    LICENSE                          MIT
    media/synth.mp4                  SYNTHETIC 2 s clip, used by the examples
    examples/Ex_1_Image.au3
    examples/Ex_2_ContactSheet.au3
    examples/Ex_3_Audio.au3
    examples/Ex_4_Encode.au3
    examples/Ex_5_MetadataRemux.au3
    examples/Ex_6_HighLevel.au3
    examples/Ex_7_Capture.au3
    examples/Ex_8_CaptureGui.au3
    examples/Ex_9_CaptureExt.au3
    examples/Ex_10_Playback.au3
    examples/Ex_11_Async.au3
    examples/Ex_12_CameraPreview.au3
    examples/Ex_13_Http.au3
    examples/Ex_14_SimplePlayer.au3
    examples/Ex_15_SoftwarePlayer.au3
    examples/Ex_16_AudioVisualizer.au3
```

## 9. Provided examples (`examples\`)

| File | What it does | What it proves |
|---|---|---|
| `Ex_1_Image.au3` | one frame at a given second, as BMP **and** PNG | the full path: open, duration, seek, RGB32, read, write |
| `Ex_2_ContactSheet.au3` | a 12-thumbnail contact sheet in one BMP, **without GDI+**, in sequential reading | hand-made pixel composition, stride and row flipping |
| `Ex_3_Audio.au3` | extracts the whole track to `.wav` and returns its report | audio: the lying container, the decoder that inserts without an attribute, the rewritten RIFF header |
| `Ex_4_Encode.au3` | builds an H.264 + AAC MP4, prints `_MF_WriterStats`, then reads it back | the complete writer: AddStream, Begin, WriteSample, Finalize, read-back by the reader |
| `Ex_5_MetadataRemux.au3` | tags a copy of the clip, remuxes it without re-encoding, exports a JPEG | the 0.4.0 trio: property store, passthrough, GDI+ quality |
| `Ex_6_HighLevel.au3` | probes the clip, snapshots a frame, extracts the audio, reads media type attributes | the 0.5.0 helpers and attribute introspection |
| `Ex_7_Capture.au3` | lists the cameras and microphones, records a short clip, probes it | the 0.6.0 capture path |
| `Ex_8_CaptureGui.au3` | a capture window: progress, Cancel, cooperative polling | the cooperative API in a GUI loop |
| `Ex_9_CaptureExt.au3` | finds the devices by name, takes a photo, records the microphone to WAV, records a 15 fps clip and probes it | the 0.7.0 capture extensions |
| `Ex_10_Playback.au3` | plays a file in a window: play, pause, stop, seek, volume, progress | the 0.8.0 IMFMediaSession + EVR playback |
| `Ex_11_Async.au3` | reads a file with `_MF_OpenAsync`, `_MF_ReadSampleAsync`, `_MF_WaitSample` | the 0.9.0 native callback stubs |
| `Ex_12_CameraPreview.au3` | live camera preview in a GUI, drawn zero-copy with `StretchDIBits`, fps counter, PNG snapshot button | the device reader as a real-time source, with full error handling |
| `Ex_13_Http.au3` | serves a local clip over HTTP (mini server in a child process), reads it by URL, probes it, writes a PNG | the URL path of `_MF_Open` |
| `Ex_14_SimplePlayer.au3` | the whole transport of a player window in two UDF calls | `_MF_PlayFile` + `_MF_PlayState` |
| `Ex_15_SoftwarePlayer.au3` | plays a file with the software renderer and MCI audio: fit/stretch, frame step, snapshot, subtitles drawn over the picture | `_MF_Render*` with full control |
| `Ex_16_AudioVisualizer.au3` | audio-reactive visualizer: PCM from the reader, a 256-point AutoIt FFT, 8 bands driving physics particles and an animated L-System fractal in a double-buffered DIB | the audio path plus pure-AutoIt DSP and GDI drawing |

They all run **with no argument** on `media/synth.mp4` (or produce
`examples/ex4_encode.mp4` / `examples/ex5_*`), and accept `-noBox` for console-only output.

Output on the reference clip:

* `Ex_1`: BMP 307 254 B, PNG 3 516 B.
* `Ex_2`: 12/12 thumbnails, 960×720 sheet, BMP 2 073 654 B = `54 + 960·3·720`.
* `Ex_3`: WAV 192 556 B, header read back field by field.
* `Ex_4`: MP4 40 850 B, read back with 2 streams and a duration of 2.005 s.
* `Ex_5`: tagged copy, remux of 144 samples, JPEG at the requested quality.
* `Ex_6`: probe of 2 streams, PNG snapshot, whole audio track, 17 video type attributes.
* `Ex_7`: 2 s recorded with the camera and the microphone, MP4 read back as H.264 + AAC.
* `Ex_8`: GUI capture (`-auto` mode for tests), 2 s recorded, MP4 read back as H.264 + AAC.
* `Ex_9`: photo PNG, 2 s WAV, 2 s clip at 15 fps, read back by `_MF_Probe`.
* `Ex_10`: the reference clip played to the end in a window (`-auto` mode), exit 0.
* `Ex_11`: 20 asynchronous reads on the reference clip, exit 0 (x86 and x64).
* `Ex_12`: 3 s of live camera preview (`-auto`), at least 20 frames displayed, exit 0 (x86 and x64).
* `Ex_13`: local HTTP server, URL read, PNG snapshot, exit 0 (x86 and x64).

## 10. What remains to do

* a multi-keyframe clip produced by the writer without forcing each keyframe (the Windows
  encoder ignores the GOP hints, see §7);
* OS floors verified on Windows 7, 8 and 11 as well as 10;
* asynchronous `IMFSourceReader`: the native stub path is the default and is validated; the
  AutoIt-callback fallback (used only when the stub allocation fails) stays experimental;
* subtitles from a container: the MP4 sink of Windows 10 refuses the three subtitle types
  with MF_E_UNSUPPORTED_FORMAT (0xC00D3E98): TTML {73e73992-...}, WebVTT {c886d215-...} and
  SRT {5e467f2e-...}, using the exact GUIDs from mfapi.h. Measured on the Matroska test
  suite (test2, 5, 6, 7, 8 - all of them carry subtitle tracks): the Matroska source of this
  Windows build exposes only video and audio streams to the reader, so embedded subtitles
  cannot even be reached here; the sidecar SRT/VTT path of
  `_MF_SubtitleLoad` / `_MF_SubtitleAt` is implemented and tested;
* writer: WAV, 32-bit float audio, YUY2 input validated by writing;
* passthrough covered for H.264 + AAC only; H.265/AV1/MP3 remux not covered yet;
* metadata: MP4, MOV, MP3, WMA, M4A, FLAC and WMV handlers accept writes; AVI, WAV and WebM handlers are read-only;
* capture is hardware-dependent: tested with one camera and one microphone. Other devices,
  resolutions or drivers are not covered, and microphone access depends on the Windows
  privacy settings. The container list (.mp4, .m4a, .3gp, .wmv) is what the reference machine
  accepted: the sink writer decides, so an unsupported extension fails with its HRESULT.
  A microphone open/read blocked twice after repeated open/close cycles (a rerun always
  succeeded): the synchronous COM calls cannot be interrupted by the UDF.

## 11. Compatibility policy

The library follows semantic versioning for its public contract.

* **Version** - `MAJOR.MINOR.BUILD` (`_MF_Version`). MAJOR changes only for a breaking
  public change, MINOR for new functions or features (backward compatible), BUILD for
  fixes without API change. The 0.x line is pre-1.0: a MINOR release may still carry a
  small breaking adjustment, always listed in CHANGELOG.md with a migration note.
* **Public contract** - the `_MF_*` functions, the `$MF_*` constants, the documented
  return shapes (arrays indexed by `$MF_*` constants) and the `$MF_ERR_*` values. All of
  them are documented in the function headers.
* **Not public** - `__MF_*` internals, global variable names, vtable slot constants, and
  the numeric value of a handle. A handle is opaque: never compare it with 1..N, never
  keep it beyond the life of the object.
* **Errors** - existing `@error` values never change meaning; new ones are appended
  (12 `$MF_ERR_THREAD`, 13 `$MF_ERR_NOT_SUPPORTED`, 14 `$MF_ERR_DRAINED`,
  15 `$MF_ERR_CAPACITY` and 16 `$MF_ERR_TIMEOUT` were added in 0.5.0 and 0.6.0).
* **Arrays** - columns are only appended; the `$MF_*_*` constants of existing columns
  keep their value.
* **Handles** - valid only on the thread that created them, and only until `_MF_Close`;
  a closed handle never becomes valid again.
* **Deprecation** - a function is marked deprecated in its header, kept for at least one
  MINOR release, then removed in a MAJOR one.
* **OS support** - Windows 7 or later for `MFStartup`, Windows 8 for the source reader
  (Microsoft's documented floors). Only the systems listed in section 6 were actually
  exercised; a function may work on an older system, but that is not promised.
* **Media formats** - codec availability is decided by Windows, not by the UDF: it ships
  no codec. A format that reads on one edition may fail on another (HEVC, for example).
* **CHANGELOG.md** is the source of truth for what changed in each release.

## 12. License and style

MIT (see `LICENSE`). 100% ASCII code, English comments and identifiers, AutoIt conventions:
`_MF_` prefix, one function per responsibility, `SetError` everywhere, no unfreed
allocation except the case described in §5 (buffer not unlocked if `Unlock` fails).
