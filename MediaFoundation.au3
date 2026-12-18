; #INDEX# =======================================================================================================================
; Title .........: MediaFoundation UDF
; AutoIt Version : 3.3.16+
; Language .......: English (ASCII code, English comments)
; Version ........: 0.16.0
; Modified .......: 2026-12-17
; Description ...: Read AND write media with Media Foundation, in pure AutoIt, with no dependency.
;                  The reader (IMFSourceReader) opens a file, picks the decoder and returns frames, bitstream
;                  or PCM. The writer (IMFSinkWriter) does the opposite: it encodes RGB32, NV12, YUY2 and
;                  PCM into an MP4/M4A. Everything goes through DllCall/DllCallAddress on the COM vtables,
;                  so: no ObjCreate, no SDK, no binary to ship, no COM registration.
;
;                  0.16.0: the software video renderer: _MF_RenderOpen / Draw / Frame / SetMode /
;                    GetMode / Text / Info / Close - the UDF decodes the video and draws it
;                    itself with GDI (real fit, stepping, text over the picture).
;
;                  0.15.0: track selection at open: _MF_PlayOpen / _MF_PlayFile take optional
;                    video and audio indexes (a non-existent track is an error, not a fallback).
;
;                  0.14.0: the simple player on the proven session path:
;                    - _MF_PlayFile($hWnd, $file[, $seconds]): open + start in one call;
;                    - _MF_PlayState($h): condensed [state, position, duration, done] for a GUI loop.
;                    (IMFMediaEngine itself was tried and ruled out: it crashes inside Play
;                    in an AutoIt process - see the study notes.)
;
;                  0.13.0: _MF_CaptureStop: stop a cooperative capture at the next poll and KEEP the
;                    recorded file (_MF_CaptureCancel still discards it).
;
;                  0.12.0: hardening of the playback API, from the limits met on a real app:
;                    - _MF_PlaySetRate pauses, sets and resumes by itself (setting the rate while playing
;                      could stall the presentation clock);
;                    - _MF_PlayRateSupport: slowest/fastest rates accepted (IMFRateSupport);
;                    - _MF_PlaySetAspectRatio / _MF_PlaySetFullscreen refuse before the first Start
;                      (on a non-running EVR the call could prevent playback from ever starting);
;                    - _MF_PlayPoll reports the duration as the position once the presentation ended.
;
;                  0.11.0: _MF_Open accepts an http:// or https:// URL (the MF network source),
;                    in the synchronous and the asynchronous reader.
;
;                  0.10.0: a GOP that really works and playback mute:
;                    - _MF_WriterAddVideo($iGop): the writer now FORCES a keyframe every $iGop frames,
;                      since the Windows encoder ignores the GOP hints;
;                    - _MF_PlaySetMute / _MF_PlayGetMute: mute through the renderer or the WASAPI
;                      endpoint.
;
;                  0.9.0: playback polish, subtitles, writer extensions:
;                    - _MF_PlaySetVolume / _MF_PlayGetVolume: WASAPI endpoint fallback when the renderer
;                      has no IMFSimpleAudioVolume;
;                    - _MF_PlaySetRate: speed through IMFRateControl on the presentation clock;
;                    - _MF_PlaySetAspectRatio / _MF_PlaySetFullscreen: EVR display control (MFGetService);
;                    - _MF_SubtitleLoad / _MF_SubtitleAt: SRT and WebVTT sidecar subtitles;
;                    - _MF_WriterAddAudio: 32-bit float input and raw PCM output (WAV sink);
;                    - asynchronous reader: the COM callback is native machine code, so no AutoIt
;                      code ever runs on Media Foundation worker threads.
;
;                  0.8.0: playback in a window:
;                    - _MF_PlayOpen: IMFMediaSession + EVR topology built from a media source;
;                    - _MF_PlayStart / _MF_PlaySeek / _MF_PlayPause / _MF_PlayStop: transport;
;                    - _MF_PlayPoll: cooperative event drain (state, position, duration), no COM callback;
;                    - _MF_PlaySetVolume (when the audio renderer exposes IMFSimpleAudioVolume),
;                      _MF_PlayClose.
;
;                  0.7.0: capture extensions:
;                    - _MF_FindDevice: a device identifier from a friendly-name substring;
;                    - _MF_CapturePhoto: one still frame from the camera, BMP/PNG/JPEG by extension;
;                    - _MF_RecordWAV: the microphone recorded to PCM WAV for a given duration;
;                    - _MF_CaptureToFile: the container follows the output extension (.mp4, .m4a, .3gp,
;                      .wmv/.asf...), _MF_CaptureToMP4 stays as the MP4 alias;
;                    - _MF_CaptureStart / _MF_CaptureToFile take an optional video bitrate and frame rate.
;
;                  0.6.0: capture devices:
;                    - _MF_EnumDevices: cameras and microphones through MFEnumDeviceSources;
;                    - _MF_OpenDevice, _MF_EnumDeviceFormats, _MF_SetDeviceFormat: a capture device opened
;                      as a reader, its native formats listed and selected;
;                    - _MF_CaptureToMP4: camera (and microphone) recorded to MP4, H.264 + AAC, atomic output.
;
;                  0.5.0: robustness and coverage:
;                    - handles are generation-encoded and thread-affine: a closed handle can never resolve
;                      to a new object, and using one from another thread is $MF_ERR_THREAD (64 slots);
;                    - diagnostics: _MF_GetCapabilities, _MF_IsSupported, _MF_GetState, _MF_GetOwnerThreadId,
;                      _MF_GetErrorInfo, _MF_HResultInfo, _MF_GetStartupCount;
;                    - media type introspection: _MF_MediaTypeAttribute(s), _MF_GetPresentationAttribute;
;                    - 32-bit float audio (_MF_SetFloat32), native RGB24 and MJPG samples;
;                    - _MF_ReleaseSample and _MF_Drain;
;                    - WAV extraction: RF64 beyond 4 GB, sparse holes on NTFS, atomic replacement;
;                    - high-level helpers: _MF_Probe, _MF_Snapshot, _MF_ExtractAudio.
;
;                  0.4.0: the media library, not only the codec:
;                    - _MF_MetadataRead / _MF_MetadataWrite: title, artist, album, year, comment... through the
;                      Windows property store (the tags Explorer shows), readable and writable;
;                    - _MF_WriterAddCopy / _MF_WriterWriteCopy / _MF_Remux: compressed H.264/AAC streams copied
;                      sample by sample, timestamps and keyframes included, with no re-encode;
;                    - _MF_SaveJPEG, with a 0..100 quality setting (gdiplus.dll).
;
;                  Earlier, one line each:
;                    0.3.3 asynchronous reader (experimental); 0.3.2 forced keyframes; 0.3.1 API ergonomics;
;                    0.3.0 safe lifetime, per-stream formats, flush, stream selection, writer input formats;
;                    0.2.0 one error model, native types, MP4 writing; 0.1.0 reader and BMP export.
; Author ........: Numeric1
; Link ..........: https://www.autoitscript.com/forum/
; License .......: MIT, Copyright (c) 2026 Numeric1. Keep this header and the LICENSE file in any
;                  copy or redistribution. Media Foundation interface identifiers and vtable layout follow
;                  the Microsoft Windows SDK headers (mfapi.h, mfidl.h, mfreadwrite.h); no Microsoft code is
;                  reproduced here.
; -------------------------------------------------------------------------------------------------------------------------------
; FUNCTION INDEX (alphabetical inside each group; the full header of each one is in the file)
; FUNCTION INDEX (alphabetical inside each group; the full header of each one is in the file)
; FUNCTION INDEX (alphabetical inside each group; the full header of each one is in the file)
; FUNCTION INDEX (alphabetical inside each group; the full header of each one is in the file)
;   Lifetime and diagnostics
;     _MF_ErrorText($hr)                                                                   : readable name of an HRESULT
;     _MF_FormatName($guid)                                                                : "NV12", "H264", "AAC"...
;     _MF_GetCapabilities()                                                                : capability bitmask ($MF_CAP_*)
;     _MF_GetErrorInfo($h)                                                                 : [public error, HRESULT, operation]
;     _MF_GetOwnerThreadId($h)                                                             : Win32 thread that owns the handle
;     _MF_GetStartupCount()                                                                : unbalanced _MF_Startup calls
;     _MF_GetState($h)                                                                     : $MF_STATE_* of a live handle
;     _MF_GetVersion()                                                                     : same text as _MF_Version
;     _MF_IsSupported()                                                                    : 1 when the Media Foundation DLLs are present
;     _MF_HResultInfo($hr)                                                                 : [signed, hex, readable name]
;     _MF_LastError()                                                                      : last signed HRESULT
;     _MF_LastErrorText()                                                                  : last error on one readable line
;     _MF_LastWinError()                                                                   : last Win32 error from the file writes
;     _MF_Shutdown()                                                                       : closes every handle, releases MF and COM (idempotent)
;     _MF_Startup()                                                                        : initializes Media Foundation and COM (nested calls allowed)
;     _MF_Version()                                                                        : the version, "major.minor.build"
;   Reader
;     _MF_AudioInfo($h[, $stream])                                                         : audio parameters announced by the container
;     _MF_Close($h)                                                                        : closes a reader or writer (idempotent)
;     _MF_CopySample($h, $tBuffer)                                                         : bytes copied
;     _MF_CurrentFormat($h[, $stream])                                                     : fourcc currently set
;     _MF_CurrentInfo($h[, $stream])                                                       : CURRENT type of a stream
;     _MF_Drain($h[, $stream])                                                             : empties the queued samples, returns the count
;     _MF_Duration($h)                                                                     : seconds
;     _MF_ExtractWAV($h, $file[, $stream])                                                 : PCM bytes written to a WAV
;     _MF_FileName($h)                                                                     : path behind a handle
;     _MF_Flush($h)                                                                        : drops pending samples
;     _MF_GetPresentationAttribute($h, $guid[, $stream])                                   : duration, MIME type...
;     _MF_GetStreamSelection($h[, $stream])                                                : 1 / 0
;     _MF_IsKeyFrame($h)                                                                   : 1 / 0 for the last sample
;     _MF_MediaTypeAttribute($h, $guid[, $stream, $current])                               : one attribute value
;     _MF_MediaTypeAttributes($h[, $stream, $current])                                     : [GUID, PROPVARIANT type, value] rows
;     _MF_NativeTypeCount($h[, $stream])                                                   : count of native types
;     _MF_NativeTypeInfo($h[, $stream, $index])                                            : one native type
;     _MF_NativeTypes($h[, $stream])                                                       : all of them, [count][8]
;     _MF_Open($file[, $flags])                                                            : opens a file, opaque handle
;     _MF_OpenAsync($file[, $flags])                                                       : asynchronous reader (experimental)
;     _MF_ReadSample($h[, $stream])                                                        : reads one sample and locks it
;     _MF_ReadSampleAsync($h[, $stream])                                                   : requests one sample
;     _MF_ReleaseSample($h)                                                                : unlocks and releases the last sample
;     _MF_SampleInfo($h)                                                                   : [address, size, ts, flags, fourcc, W, H, stride]
;     _MF_SaveBMP($h, $file)                                                               : RGB32 only
;     _MF_SaveJPEG($h, $file[, $quality])                                                  : RGB32 only, quality 0..100
;     _MF_SavePNG($h, $file)                                                               : RGB32 only, GDI+
;     _MF_Seek($h, $seconds)                                                               : lands on the preceding keyframe
;     _MF_SetFloat32($h[, $stream])                                                        : 32-bit IEEE float audio
;     _MF_SetFormat($h, $fourcc[, $stream])                                                : NV12, YUY2, RGB32, H264, PCM
;     _MF_SetPCM($h[, $stream])                                                            : linear 16-bit audio
;     _MF_SetStreamSelection($h[, $stream, $active])                                       : enable / disable a stream
;     _MF_StreamCount($h)                                                                  : number of real streams
;     _MF_StreamInfo($h[, $stream])                                                        : first NATIVE type of a stream
;     _MF_StreamTypes($h)                                                                  : "Video", "Audio"...
;     _MF_WaitSample($h[, $timeoutMs])                                                     : collects it
;   Metadata
;     _MF_MetadataRead($file[, $name])                                                     : one value, or [n+1][2] with every property
;     _MF_MetadataWrite($file, $name, $value)                                              : writes one property, 1
;   Writer
;     _MF_WriterAddAudio($h[, $channels, $Hz, $bits, $bitrate, $input, $output])            : stream index
;     _MF_WriterAddVideo($h, $W, $H[, $num, $den, $bitrate, $input, $gop, $profile])       : stream index
;     _MF_WriterBegin($h)                                                                  : switches to writing mode
;     _MF_WriterClose($h)                                                                  : finalizes if needed, releases
;     _MF_WriterCreate($file[, $flags])                                                    : opaque handle
;     _MF_WriterFinalize($h)                                                               : writes the MP4 index
;     _MF_WriterFrameSize($h, $stream)                                                     : bytes of one frame
;     _MF_WriterOutputSize($h)                                                             : output file size
;     _MF_WriterStats($h)                                                                  : [n][$MF_STAT_COLS]
;     _MF_WriterWriteSample($h, $stream, $pData[, $size, $time, $duration, $keyframe])     : 1
;   Passthrough
;     _MF_Remux($in, $out[, $flags])                                                       : copies every video and audio stream
;     _MF_WriterAddCopy($h, $hReader[, $stream])                                           : compressed stream, no re-encode
;     _MF_WriterWriteCopy($h, $stream, $hReader)                                           : writes the last sample unchanged
;   High-level helpers
;     _MF_ExtractAudio($file, $out)                                                        : whole audio track to WAV
;     _MF_Probe($file)                                                                     : structure of a file, [streams+1][18]
;     _MF_Snapshot($file, $seconds, $out)                                                  : one frame to BMP, PNG or JPEG
;   Capture devices
;     _MF_CaptureCancel($h)                                                                : stops a capture, keeps the destination
;     _MF_CapturePhoto($videoId, $out[, $typeIndex])                                       : one still frame, BMP/PNG/JPEG
;     _MF_CapturePoll($h)                                                                  : one step, status array ($MF_CAPTURE_*)
;     _MF_CaptureStart($videoId, $out[, $seconds, $audioId, $videoTypeIndex, $audioTypeIndex, $videoBitrate, $fps]) : cooperative capture handle
;     _MF_CaptureStop($h)                                                                 : stops and keeps the file
;     _MF_CaptureToFile($videoId, $out[, $seconds, $audioId, $videoTypeIndex, $audioTypeIndex, $videoBitrate, $fps]) : camera (+ microphone) to a container
;     _MF_CaptureToMP4($videoId, $out[, $seconds, $audioId, $videoTypeIndex, $audioTypeIndex]) : camera (+ microphone) to MP4
;     _MF_CaptureWait($h[, $timeoutMs, $infinite])                                         : waits for the end or the timeout
;     _MF_EnumDeviceAudioFormats($deviceId)                                                : native formats of a microphone
;     _MF_EnumDeviceFormats($deviceId)                                                     : native formats of a capture device
;     _MF_EnumDevices([$kind])                                                             : cameras and microphones, [n][3]
;     _MF_FindDevice($name[, $kind])                                                       : identifier from a friendly-name substring
;     _MF_OpenDevice($deviceId[, $kind, $flags])                                           : capture device as a reader handle
;     _MF_RecordWAV($audioId, $out[, $seconds, $typeIndex])                                : microphone to a PCM WAV
;     _MF_SetDeviceFormat($h, $typeIndex[, $stream])                                       : select one exact native format
;   Playback
;     _MF_PlayClose($h)                                                                    : stops, closes and releases
;     _MF_PlayGetMute($h)                                                                  : 1 / 0, -1 on failure
;     _MF_PlayGetVolume($h)                                                                : 0..100, -1 on failure
;     _MF_PlayOpen($hWnd, $file)                                                            : playback handle on a window
;     _MF_PlayPause($h)                                                                    : 1
;     _MF_PlayFile($hWnd, $file[, $seconds])                                                : open + start, playback handle
;     _MF_PlayPoll($h)                                                                     : state, position, duration ($MF_PLAY_*)
;     _MF_PlayRateSupport($h)                                                              : [slowest, fastest] rates
;     _MF_PlaySeek($h, $seconds)                                                            : 1
;     _MF_PlaySetAspectRatio($h[, $mode])                                                   : the mode applied
;     _MF_PlaySetFullscreen($h[, $fullscreen])                                              : 1 / 0, -1 on failure
;     _MF_PlaySetMute($h[, $mute])                                                          : 1
;     _MF_PlaySetRate($h[, $rate])                                                          : the effective rate
;     _MF_PlaySetVolume($h[, $level])                                                        : 1 or $MF_ERR_NOT_SUPPORTED
;     _MF_PlayStart($h[, $seconds])                                                         : 1
;     _MF_PlayState($h)                                                                    : [state, position, duration, done]
;     _MF_PlayStop($h)                                                                     : 1
;   Subtitles
;     _MF_SubtitleAt($subs, $seconds)                                                       : cue text at a time
;     _MF_SubtitleLoad($file)                                                              : [n][3] from an SRT/VTT file
; -------------------------------------------------------------------------------------------------------------------------------
; ===============================================================================================================================
; Requirements: Windows 7 or later. Only system libraries are used (mfplat, mfreadwrite, shell32, propsys,
; ole32, oleaut32, kernel32, gdiplus): nothing to ship, nothing to register, no download.
;
; Design notes:
; PRINCIPLE
;   IMFSourceReader is the simplest entry point of Media Foundation: give it a file, it opens the container,
;   picks the decoder and returns frames. Its methods are SYNCHRONOUS: no COM callback, so no
;   DllCallbackRegister and no event queue. IMFSinkWriter is symmetrical: AddStream declares the output
;   format, SetInputMediaType the input format, WriteSample pushes a sample, Finalize closes the container.
;   None of this needs a message loop.
;
; NOTES
;   ARITY OF COM CALLS
;     Count the parameters in the C++ header (mfreadwrite.h), never in the online summary.
;     ReadSample takes SIX parameters and SetCurrentMediaType THREE (the second is a
;     DWORD* = NULL, not a DWORD): one word too many unbalances the stdcall stack and
;     the process dies with no message and no HRESULT.
;   SIZES AND STRIDE ARE COMPUTED
;     MF_MT_DEFAULT_STRIDE and MF_MT_SAMPLE_SIZE can come back as 0 on a returned RGB32
;     type: always compute width x 4 for RGB32, width x 2 for YUY2, width for NV12.
;   FOURCC COMPARISONS
;     0 = "PCM" is TRUE in AutoIt: the fourcc column starts as "" and every comparison
;     goes through _MF_FourccIs (StringCompare).
;   HRESULTS ARE SIGNED
;     An HRESULT is stored signed, like the constants; Hex($hr, 8) displays the eight digits.
;
; SCOPE OF 0.6.0
;   Reader: local files (MFCreateSourceReaderFromURL). Video NV12, YUY2, RGB24, RGB32, MJPG, bitstream. 32-bit BMP,
;   PNG and
;   JPEG export (gdiplus.dll). Duration, seek, enumeration of streams and ALL their native types, keyframe
;   detection, stream selection, flush, drain, simultaneous per-stream formats. PCM and 32-bit float audio; WAV
;   extraction in RIFF or RF64, with sparse holes and atomic replacement (a full 4.3 GB extraction is
;   verified: 4 294 967 552 PCM bytes in a sparse output).
;   Metadata (title, artist, album, year, comment...) read and written through the Windows property system, the
;   same store Explorer uses; media type and presentation attributes can be read one by one or enumerated. Writer: MP4/M4A H.264 + AAC from RGB32, NV12, YUY2 and PCM, GOP and explicit keyframes, and
;   PASSTHROUGH: compressed H.264/AAC samples copied with their timestamps and keyframes (_MF_WriterAddCopy,
;   _MF_WriterWriteCopy, _MF_Remux). Capture: cameras and microphones (MFEnumDeviceSources), a capture device
;   opened as a reader, and _MF_CaptureToMP4 (camera + microphone to MP4). Asynchronous reader: experimental (see
;   README section 7). No network URL, no DRM.

#include-once

; #CONSTANTS# ===================================================================================================================
; -------------------------------------------------------------------------------------------------------------------------------
; Version
; -------------------------------------------------------------------------------------------------------------------------------
Global Const $MF_VER_MAJOR = 0
Global Const $MF_VER_MINOR = 16
Global Const $MF_VER_BUILD = 0

; -------------------------------------------------------------------------------------------------------------------------------
; Lifetime: _MF_Startup call counter, COM state, guard for registering the exit cleanup.
; -------------------------------------------------------------------------------------------------------------------------------
Global $iMF_StartupRef = 0
Global $bMF_ComInit = False
Global $bMF_AtExitSet = False
Global $bMF_InAtExit = False

; -------------------------------------------------------------------------------------------------------------------------------
; MFStartup: requested API level. SDK 2 (0x0002) << 16 | API 0x70 = what Windows 7 already ships.
; -------------------------------------------------------------------------------------------------------------------------------
Global Const $iMF_API_VERSION = 0x00020070
Global Const $MFSTARTUP_LITE = 0x00000001
Global Const $MFSTARTUP_FULL = 0x00000000

; -------------------------------------------------------------------------------------------------------------------------------
; Special stream indices. ReadSample / SetCurrentMediaType / GetCurrentMediaType want FIRST_VIDEO, FIRST_AUDIO or
; ANY; GetPresentationAttribute, for its part, wants INVALID_STREAM_INDEX for a GLOBAL attribute such as MF_PD_DURATION.
; AutoIt returns these 0x???????? literals as signed values: 0xFFFFFFFC is -4 and 0xFFFFFFFF -1. Comparisons stay
; consistent, and DllCall "dword" does receive the 32-bit pattern.
; -------------------------------------------------------------------------------------------------------------------------------
Global Const $MF_STREAM_FIRST_VIDEO = 0xFFFFFFFC
Global Const $MF_STREAM_FIRST_AUDIO = 0xFFFFFFFD
Global Const $MF_STREAM_ANY = 0xFFFFFFFE
Global Const $MF_STREAM_ALL = 0xFFFFFFFE
Global Const $MF_STREAM_INVALID = 0xFFFFFFFF
; Sentinel << the caller does not specify, take the stream chosen by _MF_SetFormat >>. Deliberately different from
; every constant above: in AutoIt 0xFFFFFFFF is -1 and 0xFFFFFFFE is -2, so -1 and -2 are TAKEN.
Global Const $MF_STREAM_AUTO = -999
Global Const $MF_AUTO = -1 ; "automatic" sentinel for writer times and keyframe (0.3.1)

; -------------------------------------------------------------------------------------------------------------------------------
; Flags returned by ReadSample (pdwStreamFlags) and control flag
; -------------------------------------------------------------------------------------------------------------------------------
Global Const $MF_CONTROLF_DRAIN = 0x00000001
Global Const $MF_READERF_ERROR = 0x00000001
Global Const $MF_READERF_ENDOFSTREAM = 0x00000002
Global Const $MF_READERF_NEWSTREAM = 0x00000004
Global Const $MF_READERF_NATIVEMEDIATYPECHANGED = 0x00000010
Global Const $MF_READERF_CURRENTMEDIATYPECHANGED = 0x00000020
Global Const $MF_READERF_STREAMTICK = 0x00000100
Global Const $MF_READERF_ALLEFFECTSREMOVED = 0x00000200

; -------------------------------------------------------------------------------------------------------------------------------
; Reader open flags
; -------------------------------------------------------------------------------------------------------------------------------
Global Const $MF_OPEN_NONE = 0x00000000
Global Const $MF_OPEN_VIDEO_PROCESSING = 0x00000001 ; required for RGB32, also allows YUY2
Global Const $MF_OPEN_ADVANCED_PROCESSING = 0x00000002 ; full video processor, same role, wider
Global Const $MF_OPEN_DISABLE_DXVA = 0x00000004 ; forces the software decoder: reproducible behavior
Global Const $MF_OPEN_DISABLE_CONVERTERS = 0x00000008 ; returns the raw native type, refuses any conversion

; -------------------------------------------------------------------------------------------------------------------------------
; Writer creation flags
; -------------------------------------------------------------------------------------------------------------------------------
Global Const $MF_WRITER_DEFAULT = 0x00000000 ; software conversions, throttling off
Global Const $MF_WRITER_HW_TRANSFORMS = 0x00000001 ; allows hardware MFTs (GPU encoder when present)
Global Const $MF_WRITER_KEEP_THROTTLING = 0x00000002 ; lets the sink writer pace the bitrate

; -------------------------------------------------------------------------------------------------------------------------------
; Capability bits returned by _MF_GetCapabilities
; -------------------------------------------------------------------------------------------------------------------------------
Global Const $MF_CAP_SOURCE_READER = 0x00000001
Global Const $MF_CAP_VIDEO_DECODE = 0x00000002
Global Const $MF_CAP_AUDIO_DECODE = 0x00000004
Global Const $MF_CAP_BMP = 0x00000008
Global Const $MF_CAP_PNG = 0x00000010
Global Const $MF_CAP_WAV = 0x00000020
Global Const $MF_CAP_X64 = 0x00000040
Global Const $MF_CAP_STREAM_SELECTION = 0x00000080
Global Const $MF_CAP_METADATA = 0x00000100
Global Const $MF_CAP_ATOMIC_OUTPUT = 0x00000200
Global Const $MF_CAP_HIGH_LEVEL = 0x00000400
Global Const $MF_CAP_RGB24 = 0x00000800
Global Const $MF_CAP_MJPG = 0x00001000
Global Const $MF_CAP_FLOAT32 = 0x00002000
Global Const $MF_CAP_RF64 = 0x00004000
Global Const $MF_CAP_THREAD_AFFINITY = 0x00008000
Global Const $MF_CAP_WRITER = 0x00010000
Global Const $MF_CAP_REMUX = 0x00020000
Global Const $MF_CAP_JPEG = 0x00040000
Global Const $MF_CAP_ASYNC_READER = 0x00080000
Global Const $MF_CAP_CAPTURE = 0x00100000

; -------------------------------------------------------------------------------------------------------------------------------
; SINGLE error model returned through @error. @extended carries the raw HRESULT when there is one, 0 otherwise.
; The values are stable: a script may compare against the constant or the number.
; -------------------------------------------------------------------------------------------------------------------------------
Global Const $MF_ERR_NONE = 0
Global Const $MF_ERR_HANDLE = 1 ; unknown, closed or wrong-kind handle (reader/writer)
Global Const $MF_ERR_ARG = 2 ; invalid argument for THIS call (fourcc, size, format...)
Global Const $MF_ERR_DLL = 3 ; the DLL or export is missing on the system (DllCall @error 1)
Global Const $MF_ERR_CALL = 4 ; DllCall/DllCallAddress could not be done (declaration, null address)
Global Const $MF_ERR_HRESULT = 5 ; COM returned a failure HRESULT: see @extended and _MF_LastError()
Global Const $MF_ERR_NOTFOUND = 6 ; requested file, stream, index or attribute is absent
Global Const $MF_ERR_FORMAT = 7 ; format refused or incompatible with the operation
Global Const $MF_ERR_FILE = 8 ; disk read/write impossible: see _MF_LastWinError()
Global Const $MF_ERR_EOF = 9 ; end of stream (normal, but it is an @error)
Global Const $MF_ERR_FULL = 10 ; handle table full (16) or too many writer streams
Global Const $MF_ERR_STATE = 11 ; object not in the state that allows the call (not Begin, already Finalize...)
Global Const $MF_ERR_THREAD = 12 ; the handle or the startup belongs to another thread
Global Const $MF_ERR_NOT_SUPPORTED = 13 ; the system or the container does not provide this service
Global Const $MF_ERR_DRAINED = 14 ; _MF_Drain: the queued samples are exhausted
Global Const $MF_ERR_CAPACITY = 15 ; output size limit (RIFF 4 GB) or metadata count guard
Global Const $MF_ERR_TIMEOUT = 16 ; _MF_CaptureWait: the timeout expired before the end

; -------------------------------------------------------------------------------------------------------------------------------
; HRESULTs named by the library. Values re-read from mferror.h (SDK 10): 0.1.0 had mixed up
; 0xC00D36E4 (MF_E_UNSUPPORTED_CAPTION) with MF_E_ATTRIBUTENOTFOUND, and 0xC00D36BC (MF_E_INVALIDNAME) with
; MF_E_INVALIDSTREAMNUMBER. Fixed here, and the self-test proves it.
; -------------------------------------------------------------------------------------------------------------------------------
Global Const $MF_HR_S_OK = 0x00000000
Global Const $MF_HR_S_FALSE = 0x00000001
Global Const $MF_HR_E_INVALIDARG = 0x80070057
Global Const $MF_HR_E_NOINTERFACE = 0x80004002
Global Const $MF_HR_E_FAIL = 0x80004005 ; sentinel set by the library when a call fails with no HRESULT
Global Const $MF_HR_MF_E_PLATFORM_NOT_INITIALIZED = 0xC00D36B0
Global Const $MF_HR_MF_E_INVALIDSTREAMNUMBER = 0xC00D36B3
Global Const $MF_HR_MF_E_INVALIDMEDIATYPE = 0xC00D36B4
Global Const $MF_HR_MF_E_NO_MORE_TYPES = 0xC00D36B9
Global Const $MF_HR_MF_E_NOT_FOUND = 0xC00D36D5
Global Const $MF_HR_MF_E_INVALID_POSITION = 0xC00D36E5
Global Const $MF_HR_MF_E_ATTRIBUTENOTFOUND = 0xC00D36E6
Global Const $MF_HR_MF_E_END_OF_STREAM = 0xC00D3E84
Global Const $MF_HR_MF_E_SHUTDOWN = 0xC00D3E85
Global Const $MF_HR_MF_E_SINK_NO_SAMPLES_PROCESSED = 0xC00D4A44
Global Const $MF_HR_MF_E_TOPO_CODEC_NOT_FOUND = 0xC00D5212

; Common errors added in 0.3.0 (values re-read from mferror.h, SDK 10).
Global Const $MF_HR_RPC_E_CHANGED_MODE = 0x80010106
Global Const $MF_HR_MF_E_BUFFERTOOSMALL = 0xC00D36B1
Global Const $MF_HR_MF_E_INVALIDREQUEST = 0xC00D36B2
Global Const $MF_HR_MF_E_NOTACCEPTING = 0xC00D36B5
Global Const $MF_HR_MF_E_NOT_INITIALIZED = 0xC00D36B6
Global Const $MF_HR_MF_E_UNSUPPORTED_REPRESENTATION = 0xC00D36B7
Global Const $MF_HR_MF_E_UNSUPPORTED_SERVICE = 0xC00D36BA
Global Const $MF_HR_MF_E_UNEXPECTED = 0xC00D36BB
Global Const $MF_HR_MF_E_INVALIDNAME = 0xC00D36BC
Global Const $MF_HR_MF_E_INVALIDTYPE = 0xC00D36BD
Global Const $MF_HR_MF_E_INVALID_FILE_FORMAT = 0xC00D36BE
Global Const $MF_HR_MF_E_INVALIDINDEX = 0xC00D36BF
Global Const $MF_HR_MF_E_INVALID_TIMESTAMP = 0xC00D36C0
Global Const $MF_HR_MF_E_UNSUPPORTED_SCHEME = 0xC00D36C3
Global Const $MF_HR_MF_E_UNSUPPORTED_BYTESTREAM_TYPE = 0xC00D36C4
Global Const $MF_HR_MF_E_UNSUPPORTED_TIME_FORMAT = 0xC00D36C5
Global Const $MF_HR_MF_E_NO_SAMPLE_TIMESTAMP = 0xC00D36C8
Global Const $MF_HR_MF_E_NO_SAMPLE_DURATION = 0xC00D36C9
Global Const $MF_HR_MF_E_INVALID_STREAM_DATA = 0xC00D36CB
Global Const $MF_HR_MF_E_UNSUPPORTED_RATE = 0xC00D36D0
Global Const $MF_HR_MF_E_REVERSE_UNSUPPORTED = 0xC00D36D2
Global Const $MF_HR_MF_E_RATE_CHANGE_PREEMPTED = 0xC00D36D4
Global Const $MF_HR_MF_E_NOT_AVAILABLE = 0xC00D36D6
Global Const $MF_HR_MF_E_NO_CLOCK = 0xC00D36D7
Global Const $MF_HR_MF_E_UNSUPPORTED_STATE_TRANSITION = 0xC00D36DD
Global Const $MF_HR_MF_E_SAMPLE_HAS_TOO_MANY_BUFFERS = 0xC00D36DF
Global Const $MF_HR_MF_E_SAMPLE_NOT_WRITABLE = 0xC00D36E0
Global Const $MF_HR_MF_E_BAD_STARTUP_VERSION = 0xC00D36E3
Global Const $MF_HR_MF_E_BYTESTREAM_NOT_SEEKABLE = 0xC00D36EE
Global Const $MF_HR_MF_E_CANNOT_PARSE_BYTESTREAM = 0xC00D36F0
Global Const $MF_HR_MF_E_NO_BITPUMP = 0xC00D36F6
Global Const $MF_HR_MF_E_CANNOT_CREATE_SINK = 0xC00D36FA
Global Const $MF_HR_MF_E_FORMAT_CHANGE_NOT_SUPPORTED = 0xC00D36FE
Global Const $MF_HR_MF_E_DRM_UNSUPPORTED = 0xC00D3700
Global Const $MF_HR_MF_E_OUT_OF_RANGE = 0xC00D3702
Global Const $MF_HR_MF_E_HW_MFT_FAILED_START_STREAMING = 0xC00D3704
Global Const $MF_HR_MF_E_NO_EVENTS_AVAILABLE = 0xC00D3E80
Global Const $MF_HR_MF_E_INVALID_STATE_TRANSITION = 0xC00D3E82
Global Const $MF_HR_MF_E_NO_DURATION = 0xC00D3E8A
Global Const $MF_HR_MF_E_INVALID_FORMAT = 0xC00D3E8C
Global Const $MF_HR_MF_E_UNSUPPORTED_FORMAT = 0xC00D3E98
Global Const $MF_HR_MF_E_MEDIA_SOURCE_NO_STREAMS_SELECTED = 0xC00D3E9C
Global Const $MF_HR_MF_E_CANNOT_FIND_KEYFRAME_SAMPLE = 0xC00D3E9D
Global Const $MF_HR_MF_E_NO_AUDIO_RECORDING_DEVICE = 0xC00D3E9F
Global Const $MF_HR_MF_E_VIDEO_DEVICE_LOCKED = 0xC00D4E24
Global Const $MF_HR_MF_E_NO_VIDEO_SAMPLE_AVAILABLE = 0xC00D4E26
Global Const $MF_HR_MF_E_NO_AUDIO_PLAYBACK_DEVICE = 0xC00D4E84
Global Const $MF_HR_MF_E_TRANSFORM_TYPE_NOT_SET = 0xC00D6D60
Global Const $MF_HR_MF_E_TRANSFORM_STREAM_CHANGE = 0xC00D6D61
Global Const $MF_HR_MF_E_TRANSFORM_NEED_MORE_INPUT = 0xC00D6D72
Global Const $MF_HR_MF_E_UNSUPPORTED_D3D_TYPE = 0xC00D6D76

; -------------------------------------------------------------------------------------------------------------------------------
; GUIDs: 32 hex digits in a GUID's memory order (Data1 8, Data2 4, Data3 4, Data4 16).
; All re-read from mfapi.h, mfreadwrite.h, mfidl.h. None is guessed.
; -------------------------------------------------------------------------------------------------------------------------------
Global Const $sMF_MT_MAJOR_TYPE = "48EBA18EF8C94687BF110A74C9F96A8F"
Global Const $sMF_MT_SUBTYPE = "F7E34C9A42E84714B74BCB29D72C35E5"
Global Const $sMF_MT_FRAME_SIZE = "1652C33DD6B24012B83472030849A37D"
Global Const $sMF_MT_FRAME_RATE = "C459A2E83D2C4E44B132FEE5156C7BB0"
Global Const $sMF_MT_PIXEL_ASPECT_RATIO = "C6376A1E8D0A4027BE456D9A0AD39BB6"
Global Const $sMF_MT_DEFAULT_STRIDE = "644B4E481E024516B0EBC01CA9D49AC6"
Global Const $sMF_MT_SAMPLE_SIZE = "DAD3AB781990408BBCE2EBA673DACC10"
Global Const $sMF_MT_FIXED_SIZE_SAMPLES = "B8EBEFAFB7184E04B0A9116775E3321B"
Global Const $sMF_MT_ALL_SAMPLES_INDEPENDENT = "C91737395E56461CB71346FB995CB95F"
Global Const $sMF_MT_INTERLACE_MODE = "E2724BB8E6764806B4B2A8D6EFB44CCD"
Global Const $sMF_MT_AVG_BITRATE = "20332624FB0D4D9EBD0DCBF6786C102E"
Global Const $sMF_MT_AUDIO_NUM_CHANNELS = "37E48BF5645E4C5B89DEADA9E29B696A"
Global Const $sMF_MT_AUDIO_SAMPLES_PER_SECOND = "5FAEEAE702904C319E8AC534F68D9DBA"
Global Const $sMF_MT_AUDIO_BITS_PER_SAMPLE = "F2DEB57F40FA4764AA33ED4F2D1FF669"
Global Const $sMF_MT_AUDIO_BLOCK_ALIGNMENT = "322DE2309EEB43BDAB7AFF412251541D"
Global Const $sMF_MT_AUDIO_AVG_BYTES_PER_SECOND = "1AAB75C8CFEF451CAB95AC034B8E1731"
Global Const $sMF_MT_MPEG2_PROFILE = "AD76A80B2D5C4E0BB37564E520137036"
Global Const $sMF_MT_MPEG2_LEVEL = "7465F696C51115408666BFF516436DA7"
Global Const $sMF_MT_MAX_KEYFRAME_SPACING = "2BB56EC1A1736F478D62839D6A020652"
Global Const $sMF_PD_DURATION = "6C990D33BB8E477A85980D5D96FCD88A"
Global Const $sMF_PD_MIME_TYPE = "6C990D37BB8E477A85980D5D96FCD88A"
Global Const $sMFSampleExtension_CleanPoint = "9CDF01D8A0F043BAB077EAA06CBD728A"

Global Const $sMF_READER_ENABLE_VIDEO_PROCESSING = "FB394F3DCCF142EEBBB3F9B845D5681D"
Global Const $sMF_READER_ENABLE_ADVANCED_VIDEO_PROCESSING = "0F81DA2CB5374672A8B2A681B17307A3"
Global Const $sMF_READER_DISABLE_DXVA = "AA456CFD39434A1EA77D1838C0EA2E35"
Global Const $sMF_READWRITE_DISABLE_CONVERTERS = "98D5B065137448478D5D31520FEE7156"
Global Const $sMF_READWRITE_ENABLE_HARDWARE_TRANSFORMS = "A634A91C822B41B9A4944DE4643612B0"
Global Const $sMF_SINK_WRITER_DISABLE_THROTTLING = "08B845D82B744AFE9D53BE16D2D5AE4F"

; Major types
Global Const $sMFMediaType_Video = "7364697600000010" & "800000AA00389B71"
Global Const $sMFMediaType_Audio = "7364756100000010" & "800000AA00389B71"

; Video subtypes: {XXXXXXXX-0000-0010-8000-00AA00389B71}, XXXXXXXX = extended FOURCC or D3DFORMAT value
Global Const $sMFVideoFormat_RGB32 = "0000001600000010" & "800000AA00389B71" ; D3DFMT_X8R8G8B8 = 22
Global Const $sMFVideoFormat_RGB24 = "0000001400000010" & "800000AA00389B71" ; D3DFMT_R8G8B8 = 20
Global Const $sMFVideoFormat_NV12 = "3231564E00000010" & "800000AA00389B71"
Global Const $sMFVideoFormat_YUY2 = "3259555900000010" & "800000AA00389B71"
Global Const $sMFVideoFormat_H264 = "3436324800000010" & "800000AA00389B71"
Global Const $sMFVideoFormat_MJPG = "47504A4D00000010" & "800000AA00389B71"

; Audio subtypes
Global Const $sMFAudioFormat_PCM = "0000000100000010" & "800000AA00389B71"
Global Const $sMFAudioFormat_Float = "0000000300000010" & "800000AA00389B71"
Global Const $sMFAudioFormat_AAC = "0000161000000010" & "800000AA00389B71" ; WAVE_FORMAT_MPEG_HEAAC = 0x1610

; H.264 profiles of the writer. 100 = High, 77 = Main, 66 = Baseline (MPEG-2 profile_idc values).
Global Const $MF_MPEG2_PROFILE_H264_BASELINE = 66
Global Const $MF_MPEG2_PROFILE_H264_MAIN = 77
Global Const $MF_MPEG2_PROFILE_H264_HIGH = 100

; IIDs and various GUIDs
Global Const $sIID_IMFSourceReader = "70AE66F2C8094E4F8915BDCB406B7993"
Global Const $sIID_IMFMediaSource = "279A808DAEC740C89C6BA6B492C78A66"
Global Const $sIID_IMFMetadataProvider = "56181D2DE2214ADBB1C83CEE6A53F76F"
Global Const $sIID_IMFMetadata = "F88CFB8CEF164991B450CB8C69E51704"
Global Const $sMF_METADATA_PROVIDER_SERVICE = "DB21408458A44D2EB84F6F755B2F7A0D"

Global Const $sIID_IMFSinkWriter = "3137F1CDFE5E4805A5D8FB477448CB3D"
Global Const $sIID_IMFSourceReaderCallback = "DEEC8D99FA1D4D8284C22C8969944867"
Global Const $sMF_SOURCE_READER_ASYNC_CALLBACK = "1E3DBEACBB434C35B507CD644464C965"
Global Const $sIID_IMFSinkWriterEncoderConfig = "17C3779E3CDE4EDE8C603899F5F53AD6"
Global Const $sCODECAPI_AVEncMPVGOPSize = "95F31B2695A441AA9303246A7FC6EEF1" ; {95f31b26-95a4-41aa-9303-246a7fc6eef1}
Global Const $sCODECAPI_AVEncVideoForceKeyFrame = "398C1B988353475A9EF28F265D260345" ; {398c1b98-8353-475a-9ef2-8f265d260345}
Global Const $sGUID_NULL = "00000000000000000000000000000000"
Global Const $sCLSID_PngEncoder = "557CF4061A0411D39A730000F81EF32E"
Global Const $sCLSID_JpegEncoder = "557CF4011A0411D39A730000F81EF32E"
; 0x0026200A: the REAL value of PixelFormat32bppARGB, read from GDIPlusConstants.au3 shipped with AutoIt.
Global Const $iGdipFormat32bppARGB = 0x0026200A
; VT_I8 = 20 and VT_UI8 = 21 (wtypes.h). 29 was a mistake: the reader answers 0x80070057 with vt=29.
Global Const $iVT_I8 = 20
Global Const $iVT_UI8 = 21

; 0.4.0 metadata: the Windows property system (shell32.dll + propsys.dll + ole32.dll, all OS DLLs)
Global Const $sIID_IShellItem2 = "7E9FB0D3919F4307AB2E9B1860310C93" ; {7e9fb0d3-919f-4307-ab2e-9b1860310c93}
Global Const $sIID_IPropertyStore = "886D8EEB8CF244468D02CDBA1DBDCF99" ; {886d8eeb-8cf2-4446-8d02-cdba1dbdcf99}
Global Const $MF_META_READ = 0 ; GPS_DEFAULT: read-only store
Global Const $MF_META_WRITE = 2 ; GPS_READWRITE
Global Const $MF_META_MAX = 512 ; enumeration guard, far above the 83 properties of an MP4

; 0.4.0 JPEG: EncoderQuality = {1d5be4b5-fa4a-452d-9cdd-5db35105e7eb}
Global Const $sGUID_EncoderQuality = "1D5BE4B5FA4A452D9CDD5DB35105E7EB"

; -------------------------------------------------------------------------------------------------------------------------------
; Vtable slots, read method by method from mfobjects.h and mfreadwrite.h (QueryInterface = 0)
; -------------------------------------------------------------------------------------------------------------------------------
Global Const $SLOT_QI = 0
Global Const $SLOT_RELEASE = 2

; IMFAttributes: 3 to 32; IMFMediaType and IMFSample inherit these slots as-is
Global Const $A_GetItem = 3
Global Const $A_GetUINT32 = 7
Global Const $A_GetUINT64 = 8
Global Const $A_GetGUID = 10
Global Const $A_SetUINT32 = 21
Global Const $A_SetUINT64 = 22
Global Const $A_SetGUID = 24
Global Const $A_SetUnknown = 27
Global Const $A_GetCount = 30
Global Const $A_GetItemByIndex = 31


; IMFSourceReader: 3 to 12
Global Const $R_GetStreamSelection = 3
Global Const $R_SetStreamSelection = 4
Global Const $R_GetNativeMediaType = 5
Global Const $R_GetCurrentMediaType = 6
Global Const $R_SetCurrentMediaType = 7
Global Const $R_SetCurrentPosition = 8
Global Const $R_ReadSample = 9
Global Const $R_Flush = 10
Global Const $R_GetServiceForStream = 11
Global Const $R_GetPresentationAttribute = 12
; IMFMediaSource, IMFPresentationDescriptor, IMFStreamDescriptor, IMFMetadataProvider, IMFMetadata
Global Const $MS_CreatePresentationDescriptor = 8
Global Const $PD_GetStreamDescriptorCount = 33
Global Const $PD_GetStreamDescriptorByIndex = 34
Global Const $PD_SelectStream = 35
Global Const $PD_DeselectStream = 36
Global Const $SD_GetStreamIdentifier = 33
Global Const $SD_GetMediaTypeHandler = 34
Global Const $MP_GetMFMetadata = 3
Global Const $MD_GetProperty = 7
Global Const $MD_GetAllPropertyNames = 9


; IMFSinkWriter: 3 to 12
Global Const $K_AddStream = 3
Global Const $K_SetInputMediaType = 4
Global Const $K_BeginWriting = 5
Global Const $K_WriteSample = 6
Global Const $K_Finalize = 11
; IMFSinkWriterEncoderConfig : IUnknown 0..2, then SetTargetMediaType=3 and PlaceEncodingParameters=4
Global Const $K_PlaceEncodingParameters = 4

; IMFMediaEventGenerator : IUnknown 0..2, then GetEvent=3, BeginGetEvent=4, EndGetEvent=5, QueueEvent=6
Global Const $E_GetEvent = 3
; IMFMediaSession : generator 3..6, then its own methods
Global Const $S_SetTopology = 7
Global Const $S_ClearTopologies = 8
Global Const $S_Start = 9
Global Const $S_Pause = 10
Global Const $S_Stop = 11
Global Const $S_Close = 12
Global Const $S_Shutdown = 13
Global Const $S_GetClock = 14
Global Const $S_GetSessionCapabilities = 15
Global Const $S_GetFullTopology = 16
; IMFClock : IUnknown 0..2, then GetClockCharacteristics=3, GetCorrelatedTime=4, ...
Global Const $CLK_GetCorrelatedTime = 4
; IMFTopology : IMFAttributes 3..32, then GetTopologyID=33, AddNode=34, RemoveNode=35, GetNodeCount=36, ...
Global Const $T_AddNode = 34
; IMFTopologyNode : IMFAttributes 3..32, then SetObject=33, GetObject=34, ... ConnectOutput=40
Global Const $TN_SetObject = 33
Global Const $TN_ConnectOutput = 40
; IMFMediaEvent : IMFAttributes 3..32, then GetType=33, GetExtendedType=34, GetStatus=35, GetValue=36
Global Const $EV_GetType = 33
Global Const $EV_GetStatus = 35
; IMFSourceResolver : IUnknown 0..2, then CreateObjectFromURL=3, CreateObjectFromByteStream=4, ...
Global Const $SR_CreateObjectFromURL = 3
; IMFMediaTypeHandler : IUnknown 0..2, then IsMediaTypeSupported=3 ... GetMajorType=8 (last)
Global Const $MTH_GetMajorType = 8
; IMFSimpleAudioVolume : IUnknown 0..2, then SetMasterVolume=3, GetMasterVolume=4, SetMute=5, GetMute=6
Global Const $V_SetMasterVolume = 3
Global Const $V_GetMasterVolume = 4
Global Const $V_SetMute = 5
Global Const $V_GetMute = 6

; WASAPI endpoint volume (mmdeviceapi.h/endpointvolume.h), the fallback when the renderer has no
; IMFSimpleAudioVolume. Orders checked against the SDK metadata like every other vtable here.
Global Const $sCLSID_MMDeviceEnumerator = "BCDE0395E52F467C8E3DC4579291692E" ; {bcde0395-e52f-467c-8e3d-c4579291692e}
Global Const $sIID_IMMDeviceEnumerator = "A95664D296144F35A746DE8DB63617E6" ; {a95664d2-9614-4f35-a746-de8db63617e6}
Global Const $sIID_IMMDevice = "D666063F15874E4381F1B948E807363F" ; {d666063f-1587-4e43-81f1-b948e807363f}
Global Const $sIID_IAudioEndpointVolume = "5CDF2C82841E454697220CF74078229A" ; {5cdf2c82-841e-4546-9722-0cf74078229a}
Global Const $DE_GetDefaultAudioEndpoint = 4 ; IMMDeviceEnumerator
Global Const $DV_Activate = 3 ; IMMDevice
Global Const $AEV_SetMasterVolumeLevelScalar = 7 ; IAudioEndpointVolume
Global Const $AEV_GetMasterVolumeLevelScalar = 9 ; IAudioEndpointVolume
Global Const $AEV_SetMute = 14 ; IAudioEndpointVolume
Global Const $AEV_GetMute = 15 ; IAudioEndpointVolume
Global Const $eRender = 0 ; EDataFlow
Global Const $eConsole = 0 ; ERole
Global Const $CLSCTX_ALL = 23

; Playback rate (IMFRateControl on the presentation clock) and EVR display control (through MFGetService)
Global Const $sIID_IMFRateControl = "88DDCD2103C3427591ED55EE3929328F" ; {88ddcd21-03c3-4275-91ed-55ee3929328f}
Global Const $sIID_IMFRateSupport = "0A9CCDBCD7974563966794EC5D79292D" ; {0a9ccdbc-d797-4563-9667-94ec5d79292d}
Global Const $sIID_IMFVideoDisplayControl = "A490B1E4AB844D31A1B2181E03B1077A" ; {a490b1e4-ab84-4d31-a1b2-181e03b1077a}
Global Const $sMR_VIDEO_RENDER_SERVICE = "1092A86CAB1A459AA336831FBC4D11FF" ; {1092a86c-ab1a-459a-a336-831fbc4d11ff}
Global Const $RC_SetRate = 3
Global Const $RC_GetRate = 4
Global Const $RS_GetSlowestRate = 3
Global Const $RS_GetFastestRate = 4
Global Const $RS_IsRateSupported = 5
Global Const $VDC_SetAspectRatioMode = 7
Global Const $VDC_GetAspectRatioMode = 8
Global Const $VDC_SetFullscreen = 17
Global Const $VDC_GetFullscreen = 18
Global Const $MFVideoARMode_None = 0
Global Const $MFVideoARMode_PreservePicture = 1
Global Const $MFVideoARMode_PreservePixel = 2
Global Const $MFVideoARMode_NonLinearStretch = 3

; IMFSample: IMFAttributes 3..32, then its own
Global Const $S_ConvertToContiguousBuffer = 41
Global Const $S_AddBuffer = 42
Global Const $S_SetSampleTime = 36
Global Const $S_SetSampleDuration = 38

; IMFMediaBuffer
Global Const $B_Lock = 3
Global Const $B_Unlock = 4
Global Const $B_GetCurrentLength = 5
Global Const $B_SetCurrentLength = 6

; IPropertyStore (propsys.h) and IShellItem2::GetPropertyStore (shobjidl_core.h)
Global Const $PS_GetPropertyStore = 8
Global Const $PS_GetCount = 3
Global Const $PS_GetAt = 4
Global Const $PS_GetValue = 5
Global Const $PS_SetValue = 6
Global Const $PS_Commit = 7

; -------------------------------------------------------------------------------------------------------------------------------
; Handle table: 64 simultaneous objects (reader or writer)
; -------------------------------------------------------------------------------------------------------------------------------
Global Const $MF_MAX_HANDLES = 64

; Kind of object living in the slot
Global Const $MF_KIND_NONE = 0
Global Const $MF_KIND_READER = 1
Global Const $MF_KIND_WRITER = 2
Global Const $MF_KIND_CAPTURE = 3
Global Const $MF_KIND_PLAYER = 4

Global Const $MF_H_READER = 0
Global Const $MF_H_WIDTH = 1
Global Const $MF_H_HEIGHT = 2
Global Const $MF_H_FOURCC = 3
Global Const $MF_H_BUFFER = 4 ; IMFMediaBuffer of the last read, left Locked until the next read
Global Const $MF_H_SAMPLE = 5 ; IMFSample owning that buffer
Global Const $MF_H_PTR = 6 ; address returned by Lock
Global Const $MF_H_LEN = 7
Global Const $MF_H_TS = 8
Global Const $MF_H_FLAGS = 9
Global Const $MF_H_STREAM = 10 ; stream chosen by the last operation, -1 = none
Global Const $MF_H_OPENFLAGS = 11
Global Const $MF_H_STRIDE = 12
Global Const $MF_H_FILE = 13
Global Const $MF_H_CHANNELS = 14 ; PCM: announced then retained channels
Global Const $MF_H_RATE = 15 ; PCM: samples per second
Global Const $MF_H_BITS = 16 ; PCM: bits per sample
Global Const $MF_H_KIND = 17 ; $MF_KIND_*
Global Const $MF_H_WRITER = 18 ; IMFSinkWriter*
Global Const $MF_H_WSTREAMS = 19 ; number of streams declared on the writer
Global Const $MF_H_WBEGIN = 20 ; BeginWriting succeeded
Global Const $MF_H_WFINAL = 21 ; Finalize succeeded
Global Const $MF_H_WOUTSIZE = 22 ; output file size after Finalize
Global Const $MF_H_ASYNC = 23 ; 1 = reader created with an asynchronous callback
Global Const $MF_H_GENERATION = 24 ; generation of the handle, stale handles never resolve
Global Const $MF_H_THREAD = 25 ; Win32 thread that created the object (affinity)
Global Const $MF_H_STATE = 26 ; $MF_STATE_*
Global Const $MF_H_ERROR_CODE = 27 ; last public error recorded for this handle
Global Const $MF_H_ERROR_HR = 28 ; its raw HRESULT
Global Const $MF_H_ERROR_OP = 29 ; operation that failed
Global Const $MF_H_SESSION = 30 ; player: IMFMediaSession*
Global Const $MF_H_SOURCE = 31 ; player: IMFMediaSource*
Global Const $MF_H_PDESC = 32 ; player: IMFPresentationDescriptor*
Global Const $MF_H_TOPOLOGY = 33 ; player: IMFTopology*
Global Const $MF_H_CLOCK = 34 ; player: IMFClock*, kept until close
Global Const $MF_H_HWND = 35 ; player: video window
Global Const $MF_H_PSTATE = 36 ; player: $MF_PLAY_*
Global Const $MF_H_PDURATION = 37 ; player: duration in seconds
Global Const $MF_H_PAUDIO = 38 ; player: IMFActivate of the audio renderer
Global Const $MF_H_PVIDEO = 39 ; player: IMFActivate of the EVR
Global Const $MF_H_PSTARTED = 40 ; player: 1 once _MF_PlayStart succeeded
Global Const $MF_H_RMODE = 41 ; renderer: $MF_RENDER_*
Global Const $MF_H_COLS = 42

; Lifecycle state of a slot, returned by _MF_GetState
Global Const $MF_STATE_CREATED = 0 ; allocated, not usable yet
Global Const $MF_STATE_READY = 1 ; open and usable
Global Const $MF_STATE_FAULTED = 2 ; a critical operation failed
Global Const $MF_STATE_CLOSED = 3 ; closed; the handle can never become valid again

; One row per writer stream, indexed by the INDEX RETURNED BY AddStream (0, 1, ...).
Global Const $MF_W_KIND = 0 ; $MF_W_KIND_VIDEO / $MF_W_KIND_AUDIO
Global Const $MF_W_INDEX = 1
Global Const $MF_W_WIDTH = 2
Global Const $MF_W_HEIGHT = 3
Global Const $MF_W_NUM = 4
Global Const $MF_W_DEN = 5
Global Const $MF_W_CHANNELS = 6
Global Const $MF_W_RATE = 7
Global Const $MF_W_BITS = 8
Global Const $MF_W_BLOCK = 9
Global Const $MF_W_FRAMES = 10
Global Const $MF_W_BYTES = 11
Global Const $MF_W_INPUT = 12 ; video input fourcc: "RGB32", "NV12" or "YUY2"
Global Const $MF_W_STRIDE = 13 ; video input stride in bytes
Global Const $MF_W_GOP = 14 ; forced keyframe spacing, 0 = none
Global Const $MF_W_COLS = 15
Global Const $MF_W_MAX_STREAMS = 4
Global Const $MF_W_KIND_NONE = 0
Global Const $MF_W_KIND_VIDEO = 1
Global Const $MF_W_KIND_AUDIO = 2

; Columns returned by _MF_WriterStats, one row per declared stream.
Global Const $MF_STAT_KIND = 0 ; "Video" or "Audio"
Global Const $MF_STAT_INDEX = 1 ; index returned by AddStream
Global Const $MF_STAT_FRAMES = 2 ; number of samples written
Global Const $MF_STAT_BYTES = 3 ; input bytes pushed
Global Const $MF_STAT_SECONDS = 4 ; duration covered by those bytes
Global Const $MF_STAT_DETAIL = 5 ; "320x240@25/1" or "1ch 48000Hz 16b"
Global Const $MF_STAT_COLS = 6

; Columns returned by _MF_StreamInfo / _MF_CurrentInfo / _MF_NativeTypeInfo / _MF_NativeTypes.
Global Const $MF_INFO_KIND = 0 ; "Video" or "Audio"
Global Const $MF_INFO_SUBTYPE = 1 ; "H264", "AAC", "NV12", "PCM"...
Global Const $MF_INFO_WIDTH = 2
Global Const $MF_INFO_HEIGHT = 3
Global Const $MF_INFO_NUM = 4 ; frame rate numerator
Global Const $MF_INFO_DEN = 5 ; frame rate denominator
Global Const $MF_INFO_BITRATE = 6
Global Const $MF_INFO_GUID = 7 ; subtype as text GUID

; Columns returned by _MF_SampleInfo for the last sample read.
Global Const $MF_SAMPLE_ADDR = 0 ; address of the locked bytes
Global Const $MF_SAMPLE_SIZE = 1
Global Const $MF_SAMPLE_TIME = 2 ; timestamp in 100 ns
Global Const $MF_SAMPLE_FLAGS = 3
Global Const $MF_SAMPLE_FOURCC = 4
Global Const $MF_SAMPLE_WIDTH = 5
Global Const $MF_SAMPLE_HEIGHT = 6
Global Const $MF_SAMPLE_STRIDE = 7

; Columns returned by _MF_AudioInfo.
Global Const $MF_AUDIO_CHANNELS = 0
Global Const $MF_AUDIO_RATE = 1
Global Const $MF_AUDIO_BITS = 2
Global Const $MF_AUDIO_BLOCK = 3 ; block align announced by the container (may lie)
Global Const $MF_AUDIO_BYTES_SEC = 4 ; bytes per second
Global Const $MF_AUDIO_SAMPLE_SIZE = 5
Global Const $MF_AUDIO_SUBTYPE = 6

; PER-STREAM format state of the reader. 0.3.0: an NV12 video stream and a PCM audio stream can coexist.
; Indexed by the REAL stream index (0..31), not by the $MF_STREAM_* constants.
Global Const $MF_RS_FOURCC = 0 ; "NV12", "PCM", "H264"...
Global Const $MF_RS_WIDTH = 1
Global Const $MF_RS_HEIGHT = 2
Global Const $MF_RS_STRIDE = 3 ; video: stride; audio: block align
Global Const $MF_RS_BLOCK = 4 ; audio: block align
Global Const $MF_RS_CHANNELS = 5
Global Const $MF_RS_RATE = 6
Global Const $MF_RS_BITS = 7
Global Const $MF_RS_SET = 8 ; 1 = current type known for this stream
Global Const $MF_RS_COLS = 9
Global Const $MF_RS_MAX = 32

; Metadata array returned by _MF_MetadataRead($sFile) with no name
Global Const $MF_META_NAME = 0
Global Const $MF_META_VALUE = 1
Global Const $MF_META_COLS = 2

; Remux array returned by _MF_Remux
Global Const $MF_REMUX_SAMPLES = 0 ; total samples copied
Global Const $MF_REMUX_VIDEO = 1
Global Const $MF_REMUX_AUDIO = 2
Global Const $MF_REMUX_BYTES = 3 ; size of the output file
Global Const $MF_REMUX_SECONDS = 4 ; duration of the source
Global Const $MF_REMUX_COLS = 5

; $MF_W_INPUT value of a passthrough stream: the bytes are an IMFSample, not a raw frame
Global Const $MF_INPUT_COPY = "COPY"

; Probe array returned by _MF_Probe: one GLOBAL row, then one row per stream
Global Const $MF_PROBE_NAME = 0 ; "GLOBAL" in row 0, the stream index afterwards
Global Const $MF_PROBE_DURATION = 1 ; seconds (GLOBAL)
Global Const $MF_PROBE_STREAMS = 2 ; stream count (GLOBAL)
Global Const $MF_PROBE_BYTES = 3 ; file size (GLOBAL)
Global Const $MF_PROBE_MIME = 4 ; container MIME type, "" if absent
Global Const $MF_PROBE_METADATA = 5 ; number of properties exposed
Global Const $MF_PROBE_KIND = 6 ; "Video", "Audio"...
Global Const $MF_PROBE_SUBTYPE = 7 ; "H264", "AAC"...
Global Const $MF_PROBE_WIDTH = 8
Global Const $MF_PROBE_HEIGHT = 9
Global Const $MF_PROBE_FPS = 10 ; frames per second, rounded to three decimals
Global Const $MF_PROBE_BITRATE = 11
Global Const $MF_PROBE_SELECTED = 12 ; 1 / 0
Global Const $MF_PROBE_NATIVE_TYPES = 13
Global Const $MF_PROBE_AUDIO_CHANNELS = 14
Global Const $MF_PROBE_AUDIO_RATE = 15
Global Const $MF_PROBE_AUDIO_BITS = 16
Global Const $MF_PROBE_AUDIO_BLOCK = 17
Global Const $MF_PROBE_COLS = 18

; Rows returned by _MF_MediaTypeAttributes: GUID text, PROPVARIANT type, decoded value
Global Const $MF_ATTRIB_GUID = 0
Global Const $MF_ATTRIB_TYPE = 1
Global Const $MF_ATTRIB_VALUE = 2

; Capture devices, returned by _MF_EnumDevices
Global Const $MF_DEVICE_VIDEO = 0 ; first video capture source
Global Const $MF_DEVICE_AUDIO = 1 ; first audio capture source
Global Const $MF_DEVICE_ALL = 2 ; both
Global Const $MF_DEVICE_NAME = 0 ; friendly name
Global Const $MF_DEVICE_ID = 1 ; stable identifier used by _MF_OpenDevice
Global Const $MF_DEVICE_KIND = 2 ; "Video" or "Audio"
Global Const $MF_DEVICE_COLS = 3

; Device source types and attributes (mfapi.h values, confirmed against the system DLLs)
Global Const $sMF_DEVSOURCE_ATTRIBUTE_SOURCE_TYPE = "C60AC5FE252A478FA0EFBC8FA5F7CAD3"
Global Const $sMF_DEVSOURCE_ATTRIBUTE_SOURCE_TYPE_VIDCAP_GUID = "8AC3587A4AE742D899E00A6013EEF90F"
Global Const $sMF_DEVSOURCE_ATTRIBUTE_SOURCE_TYPE_AUDCAP_GUID = "14DD9A1C7CFF41BEB1B9BA1AC6ECB571"
Global Const $sMF_DEVSOURCE_ATTRIBUTE_SOURCE_TYPE_AUDCAP_SYMBOLIC_LINK = "98D24B5E59304614B5A1F600F9355A78"
Global Const $sMF_DEVSOURCE_ATTRIBUTE_FRIENDLY_NAME = "60D0E55952F84FA2BBCEACDB34A8EC01"
Global Const $sMF_DEVSOURCE_ATTRIBUTE_SOURCE_TYPE_VIDCAP_SYMBOLIC_LINK = "58F0AAD822BF4F8ABB3DD2C4978C6E2F"
Global Const $sIID_IMFActivate = "7FEE9E9AAA904A5897B319AE6C15D17F" ; {7fee9e9a-aa90-4a58-97b3-19ae6c15d17f}
Global Const $IA_ActivateObject = 33 ; IMFActivate inherits IMFAttributes (3..32)
Global Const $AC_ShutdownObject = 34

; Playback: topology attributes and interfaces (mfidl.h/mfapi.h, orders checked against the SDK metadata)
Global Const $sMF_TOPONODE_SOURCE = "835C58ECE0754BC7BCBA4DE000DF9AE6" ; {835c58ec-e075-4bc7-bcba-4de000df9ae6}
Global Const $sMF_TOPONODE_PRESENTATION_DESCRIPTOR = "835C58EDE0754BC7BCBA4DE000DF9AE6" ; {835c58ed-e075-...}
Global Const $sMF_TOPONODE_STREAM_DESCRIPTOR = "835C58EEE0754BC7BCBA4DE000DF9AE6" ; {835c58ee-e075-...}
Global Const $sMF_TOPONODE_CONNECT_METHOD = "494BBCF1B0314E3897C4D5422DD618DC" ; {494bbcf1-b031-4e38-97c4-d5422dd618dc}
Global Const $sMF_TOPONODE_NOSHUTDOWN_ON_REMOVE = "14932F9C90874BB484125167145CBE04" ; {14932f9c-9087-4bb4-8412-5167145cbe04}
Global Const $sMF_TOPONODE_STREAMID = "14932F9B90874BB484125167145CBE04" ; {14932f9b-9087-4bb4-8412-5167145cbe04}
Global Const $sMF_ACTIVATE_VIDEO_WINDOW = "9A2DBBDDF57E416282B96831377682D3" ; {9a2dbbdd-f57e-4162-82b9-6831377682d3}
Global Const $sIID_IMFMediaSink = "6EF2A66047C04666B13DCBB717F2FA2C" ; {6ef2a660-47c0-4666-b13d-cbb717f2fa2c}
Global Const $sIID_IMFSimpleAudioVolume = "089EDF13CF7143388D139E569DBDC319" ; {089edf13-cf71-4338-8d13-9e569dbdc319}

; Cooperative capture: state and status array returned by _MF_CapturePoll
Global Const $MF_CAPTURE_RUNNING = 0
Global Const $MF_CAPTURE_DONE = 1
Global Const $MF_CAPTURE_CANCELLED = 2
Global Const $MF_CAPTURE_FAILED = 3
Global Const $MF_CAPTURE_STATE = 0
Global Const $MF_CAPTURE_SECONDS = 1 ; media seconds written
Global Const $MF_CAPTURE_FRAMES = 2 ; video frames written
Global Const $MF_CAPTURE_ERROR = 3 ; $MF_ERR_* on failure, 0 otherwise
Global Const $MF_CAPTURE_HRESULT = 4 ; raw HRESULT on failure
Global Const $MF_CAPTURE_COLS = 5

; One row per capture object, indexed by its handle slot
Global Const $MF_C_V = 0 ; video reader handle
Global Const $MF_C_A = 1 ; audio reader handle, 0 when video only
Global Const $MF_C_W = 2 ; writer handle
Global Const $MF_C_TEMP = 3 ; temporary output path
Global Const $MF_C_OUT = 4 ; final output path
Global Const $MF_C_SECONDS = 5
Global Const $MF_C_TIMER = 6
Global Const $MF_C_TSV = 7 ; first video timestamp
Global Const $MF_C_TSA = 8 ; first audio timestamp
Global Const $MF_C_FRAMES = 9
Global Const $MF_C_MEDIA = 10 ; video seconds written so far
Global Const $MF_C_RETRIES = 11 ; startup retries of the camera
Global Const $MF_C_VS = 12 ; writer video stream index
Global Const $MF_C_AS = 13 ; writer audio stream index, -1 when video only
Global Const $MF_C_WALL0 = 14 ; wall seconds at the first video sample
Global Const $MF_C_STOP = 15 ; 1 = stop requested, keep the file
Global Const $MF_C_ROWS = 16

; Playback: topology types, session flags, media event types (mfidl.h/mfobjects.h values)
Global Const $MF_TOPOLOGY_OUTPUT_NODE = 0
Global Const $MF_TOPOLOGY_SOURCESTREAM_NODE = 1
Global Const $MF_RESOLUTION_MEDIASOURCE = 0x1
Global Const $MF_EVENT_FLAG_NO_WAIT = 0x1
Global Const $MEError = 1
Global Const $MESessionStarted = 103
Global Const $MESessionPaused = 104
Global Const $MESessionStopped = 105
Global Const $MESessionClosed = 106
Global Const $MESessionEnded = 107
Global Const $VT_EMPTY = 0
Global Const $VT_I8 = 20

; Playback: state and status array returned by _MF_PlayPoll
Global Const $MF_PLAY_ALL = -1 ; keep every stream of the kind (default of _MF_PlayOpen)
Global Const $MF_PLAY_NONE = -2 ; keep no stream of the kind (audio-only or video-only session)
Global Const $MF_PLAY_STOPPED = 0
Global Const $MF_PLAY_PLAYING = 1
Global Const $MF_PLAY_PAUSED = 2
Global Const $MF_PLAY_ENDED = 3
Global Const $MF_PLAY_CLOSED = 4
Global Const $MF_PLAY_FAILED = 5
Global Const $MF_PLAY_STATE = 0
Global Const $MF_PLAY_POSITION = 1 ; media seconds from the presentation clock
Global Const $MF_PLAY_DURATION = 2 ; media seconds announced by the container
Global Const $MF_PLAY_EVENTS = 3 ; events processed by this call
Global Const $MF_PLAY_ERROR = 4 ; $MF_ERR_* on failure, 0 otherwise
Global Const $MF_PLAY_HRESULT = 5 ; raw HRESULT on failure
Global Const $MF_PLAY_COLS = 6

; Condensed state returned by _MF_PlayState
Global Const $MF_PS_STATE = 0 ; one of $MF_PLAY_*
Global Const $MF_PS_POSITION = 1 ; seconds
Global Const $MF_PS_DURATION = 2 ; seconds
Global Const $MF_PS_DONE = 3 ; 1 when ended, closed or failed
Global Const $MF_PS_COLS = 4

; Software video renderer
Global Const $MF_RENDER_STRETCH = 0 ; the frame fills the window
Global Const $MF_RENDER_FIT = 1 ; the frame keeps its aspect ratio, letterboxed

; Subtitles: rows returned by _MF_SubtitleLoad
Global Const $MF_SUB_START = 0 ; seconds
Global Const $MF_SUB_END = 1 ; seconds
Global Const $MF_SUB_TEXT = 2

; #VARIABLES# ===================================================================================================================
Global $aMF_Handle[$MF_MAX_HANDLES + 1][$MF_H_COLS]
Global $aMF_WStream[$MF_MAX_HANDLES + 1][$MF_W_MAX_STREAMS][$MF_W_COLS]
Global $aMF_RStream[$MF_MAX_HANDLES + 1][$MF_RS_MAX][$MF_RS_COLS]
Global $iMF_LastHR = 0
Global $iMF_LastWinErr = 0 ; last Win32 error (GetLastError) from file writes
Global $iMF_OpenCount = 0
Global $iMF_StartupThread = 0 ; thread of the first _MF_Startup (0 = not started)
Global $iMF_LastGeneration = 0 ; last handle generation handed out
Global $iMF_ResolveError = $MF_ERR_HANDLE ; why __MF_Lookup failed
Global $iMF_TempCounter = 0 ; unique suffix of the atomic output files

; Asynchronous readers: state shared with the callbacks. Only NATIVE memory (DllStruct) is touched by a
; callback -- never the AutoIt arrays, which belong to the interpreter thread.
Global $tMF_AsyncState = 0 ; per slot: dword ref; long hr; dword stream; dword flags; int64 ts; ptr sample; dword calls
Global $tMF_AsyncVtable = 0 ; ptr[6] : QI, AddRef, Release, OnReadSample, OnFlush, OnEvent
Global $aMF_AsyncCb[6] ; DllCallbackRegister handles, kept alive for the process
Global $aMF_AsyncObj[$MF_MAX_HANDLES + 1] ; per-slot COM object (DllStruct kept alive)
Global $aMF_AsyncEvent[$MF_MAX_HANDLES + 1] ; per-slot Win32 event handle
Global $aMF_AsyncStub[6] ; native machine-code stubs (0 when the AutoIt fallback is used)
Global $aMF_Capture[$MF_MAX_HANDLES + 1][$MF_C_ROWS] ; cooperative capture state, by handle slot

; --- Binary writing through kernel32, not through FileOpen/FileWrite.
; =================================================================================================================================
; Public API - lifetime and diagnostics
; =================================================================================================================================

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_Startup
; Description ...: Initializes Media Foundation for the process. Nested calls: every successful _MF_Startup must be
;                  followed by one _MF_Shutdown.
; Syntax ........: _MF_Startup([$iFlags = $MFSTARTUP_FULL])
; Parameters ....: $iFlags - $MFSTARTUP_FULL (default) or $MFSTARTUP_LITE.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_DLL / $MF_ERR_CALL / $MF_ERR_HRESULT and @extended set to the
;                  DllCall code or the raw HRESULT.
; Author ........: Numeric1
; Remarks .......: OS floor: Windows 7 (mfplat.dll ships since Vista; MFStartup since 7).
;                  The first call initializes COM as STA (CoInitializeEx), arms OnAutoItExitRegister, then calls
;                  MFStartup. If COM is already initialized as MTA, RPC_E_CHANGED_MODE is tolerated: MF works, and the
;                  library will not do the CoUninitialize it did not earn.
; Related .......: _MF_Shutdown
; ===============================================================================================================================
Func _MF_Startup($iFlags = $MFSTARTUP_FULL)
	If $iMF_StartupRef > 0 Then
		If $iMF_StartupThread <> __MF_CurrentThreadId() Then Return SetError($MF_ERR_THREAD, 0, 0)
		$iMF_StartupRef += 1
		Return SetError($MF_ERR_NONE, 0, 1)
	EndIf

	If Not $bMF_AtExitSet Then
		OnAutoItExitRegister("__MF_AtExit")
		$bMF_AtExitSet = True
	EndIf

	; 1. COM. COINIT_APARTMENTTHREADED = 2. S_OK and S_FALSE are both successes to balance.
	Local $rC = DllCall("ole32.dll", "long:stdcall", "CoInitializeEx", "ptr", 0, "dword", 2)
	Local $eC = @error
	If $eC Then
		__MF_ErrCode($eC, "CoInitializeEx")
		Return SetError($MF_ERR_CALL, $eC, 0)
	EndIf
	Local $iHRC = __MF_HR($rC)
	If $iHRC = $MF_HR_S_OK Or $iHRC = $MF_HR_S_FALSE Then
		$bMF_ComInit = True
	ElseIf $iHRC = $MF_HR_RPC_E_CHANGED_MODE Then
		; already initialized in another mode: COM is usable, we will not uninitialize it
		$bMF_ComInit = False
	Else
		$iMF_LastHR = $iHRC
		Return SetError($MF_ERR_HRESULT, $iHRC, 0)
	EndIf

	; 2. Media Foundation
	Local $r = DllCall("mfplat.dll", "long:stdcall", "MFStartup", "dword", $iMF_API_VERSION, "dword", $iFlags)
	Local $e = @error
	$iMF_LastHR = __MF_HR($r)
	If $e Then
		__MF_ErrCode($e, "MFStartup")
		If $bMF_ComInit Then
			DllCall("ole32.dll", "none", "CoUninitialize")
			$bMF_ComInit = False
		EndIf
		Return SetError($e = 1 ? $MF_ERR_DLL : $MF_ERR_CALL, $e, 0)
	EndIf
	If $iMF_LastHR <> $MF_HR_S_OK Then
		If $bMF_ComInit Then
			DllCall("ole32.dll", "none", "CoUninitialize")
			$bMF_ComInit = False
		EndIf
		Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)
	EndIf

	$iMF_StartupRef = 1
	$iMF_StartupThread = __MF_CurrentThreadId()
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_Startup

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_Shutdown
; Description ...: Closes every handle still open (running writers are finalized), then releases MF and COM.
; Syntax ........: _MF_Shutdown()
; Parameters ....: none
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_HRESULT and @extended set to the HRESULT.
; Author ........: Numeric1
; Remarks .......: Refcounted. As long as one _MF_Startup is not balanced, the call only decrements. On the last call
;                  only are handles closed and MFShutdown then CoUninitialize called.
; Related .......: _MF_Startup, _MF_Close
; ===============================================================================================================================
Func _MF_Shutdown()
	If $iMF_StartupRef > 0 And $iMF_StartupThread <> __MF_CurrentThreadId() Then Return SetError($MF_ERR_THREAD, 0, 0)
	If $iMF_StartupRef > 1 Then
		$iMF_StartupRef -= 1
		Return SetError($MF_ERR_NONE, 0, 1)
	EndIf
	If $iMF_StartupRef = 0 And Not $bMF_ComInit Then Return SetError($MF_ERR_NONE, 0, 1)

	For $i = 1 To $MF_MAX_HANDLES
		If $aMF_Handle[$i][$MF_H_KIND] <> $MF_KIND_NONE Then _MF_Close(__MF_HandleForSlot($i))
	Next
	$iMF_StartupRef = 0
	$iMF_StartupThread = 0

	Local $r = DllCall("mfplat.dll", "long:stdcall", "MFShutdown")
	Local $e = @error
	$iMF_LastHR = __MF_HR($r)
	If $e Then __MF_ErrCode($e, "MFShutdown")
	If $bMF_ComInit Then
		DllCall("ole32.dll", "none", "CoUninitialize")
		$bMF_ComInit = False
	EndIf
	If $e Then Return SetError($MF_ERR_CALL, $e, 0)
	If $iMF_LastHR <> $MF_HR_S_OK Then Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_Shutdown

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_Version
; Description ...: Library version, as "major.minor.build".
; Syntax ........: _MF_Version()
; Parameters ....: none
; Return values .: Success: the version as "major.minor.build".
; Author ........: Numeric1
; Related .......: _MF_Startup, _MF_Shutdown
; ===============================================================================================================================
Func _MF_Version()
	Return $MF_VER_MAJOR & "." & $MF_VER_MINOR & "." & $MF_VER_BUILD
EndFunc   ;==>_MF_Version

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_LastError
; Description ...: Last raw (signed) HRESULT seen by the library.
; Syntax ........: _MF_LastError()
; Parameters ....: none
; Return values .: Success: the last signed HRESULT seen by the library (0 = S_OK).
; Author ........: Numeric1
; Related .......: _MF_LastErrorText, _MF_ErrorText, _MF_LastWinError
; ===============================================================================================================================
Func _MF_LastError()
	Return $iMF_LastHR
EndFunc   ;==>_MF_LastError

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_LastErrorText
; Description ...: Last error on one readable line: "0xC00D36B4 MF_E_INVALIDMEDIATYPE ...".
; Syntax ........: _MF_LastErrorText()
; Parameters ....: none
; Return values .: Success: the last error as one readable line; an empty string if the last HRESULT is S_OK (0).
; Author ........: Numeric1
; Related .......: _MF_LastError, _MF_ErrorText
; ===============================================================================================================================
Func _MF_LastErrorText()
	If $iMF_LastHR = 0 Then Return ""
	Return __MF_Hex($iMF_LastHR) & " " & _MF_ErrorText($iMF_LastHR)
EndFunc   ;==>_MF_LastErrorText

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_LastWinError
; Description ...: Last Win32 error (GetLastError) from the file-writing functions. A Media Foundation HRESULT says
;                  nothing about a refused path: that code is what to read when _MF_SaveBMP, _MF_SavePNG or
;                  _MF_ExtractWAV return $MF_ERR_FILE.
; Syntax ........: _MF_LastWinError()
; Parameters ....: none
; Return values .: Success: the Win32 code (2 = ERROR_FILE_NOT_FOUND, 5 = ACCESS_DENIED, 36 = SHARE VIOLATION...).
; Author ........: Numeric1
; Related .......: _MF_SaveBMP, _MF_SavePNG, _MF_ExtractWAV
; ===============================================================================================================================
Func _MF_LastWinError()
	Return $iMF_LastWinErr
EndFunc   ;==>_MF_LastWinError

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_ErrorText
; Description ...: Names an HRESULT the library knows how to explain.
; Syntax ........: _MF_ErrorText($iHR)
; Parameters ....: $iHR - HRESULT to name, signed or not.
; Return values .: Success: the symbolic name of the HRESULT ("S_OK", "MF_E_INVALIDMEDIATYPE"...); its hexadecimal value
;                  if the library does not know it.
; Author ........: Numeric1
; Related .......: _MF_LastError, _MF_LastErrorText
; ===============================================================================================================================
Func _MF_ErrorText($iHR)
	Switch __MF_HR($iHR)
		Case $MF_HR_S_OK
			Return "S_OK"
		Case $MF_HR_S_FALSE
			Return "S_FALSE"
		Case $MF_HR_E_INVALIDARG
			Return "E_INVALIDARG"
		Case $MF_HR_E_NOINTERFACE
			Return "E_NOINTERFACE"
		Case $MF_HR_E_FAIL
			Return "E_FAIL (library sentinel, or object returned null by the call)"
		Case $MF_HR_MF_E_PLATFORM_NOT_INITIALIZED
			Return "MF_E_PLATFORM_NOT_INITIALIZED : call _MF_Startup first"
		Case $MF_HR_MF_E_INVALIDSTREAMNUMBER
			Return "MF_E_INVALIDSTREAMNUMBER"
		Case $MF_HR_MF_E_INVALIDMEDIATYPE
			Return "MF_E_INVALIDMEDIATYPE : RGB32 requested without $MF_OPEN_VIDEO_PROCESSING at open time?"
		Case $MF_HR_MF_E_NO_MORE_TYPES
			Return "MF_E_NO_MORE_TYPES"
		Case $MF_HR_MF_E_NOT_FOUND
			Return "MF_E_NOT_FOUND"
		Case $MF_HR_MF_E_INVALID_POSITION
			Return "MF_E_INVALID_POSITION : seek position outside the media"
		Case $MF_HR_MF_E_ATTRIBUTENOTFOUND
			Return "MF_E_ATTRIBUTENOTFOUND"
		Case $MF_HR_MF_E_END_OF_STREAM
			Return "MF_E_END_OF_STREAM"
		Case $MF_HR_MF_E_SHUTDOWN
			Return "MF_E_SHUTDOWN"
		Case $MF_HR_MF_E_SINK_NO_SAMPLES_PROCESSED
			Return "MF_E_SINK_NO_SAMPLES_PROCESSED : no sample written before Finalize"
		Case $MF_HR_MF_E_TOPO_CODEC_NOT_FOUND
			Return "MF_E_TOPO_CODEC_NOT_FOUND : codec missing on this system"
		Case $MF_HR_RPC_E_CHANGED_MODE
			Return "RPC_E_CHANGED_MODE : COM already initialized in another apartment"
		Case $MF_HR_MF_E_BUFFERTOOSMALL
			Return "MF_E_BUFFERTOOSMALL"
		Case $MF_HR_MF_E_INVALIDREQUEST
			Return "MF_E_INVALIDREQUEST"
		Case $MF_HR_MF_E_NOTACCEPTING
			Return "MF_E_NOTACCEPTING : the object accepts no more input (Begin already called?)"
		Case $MF_HR_MF_E_NOT_INITIALIZED
			Return "MF_E_NOT_INITIALIZED"
		Case $MF_HR_MF_E_UNSUPPORTED_REPRESENTATION
			Return "MF_E_UNSUPPORTED_REPRESENTATION"
		Case $MF_HR_MF_E_UNSUPPORTED_SERVICE
			Return "MF_E_UNSUPPORTED_SERVICE"
		Case $MF_HR_MF_E_UNEXPECTED
			Return "MF_E_UNEXPECTED"
		Case $MF_HR_MF_E_INVALIDNAME
			Return "MF_E_INVALIDNAME"
		Case $MF_HR_MF_E_INVALIDTYPE
			Return "MF_E_INVALIDTYPE"
		Case $MF_HR_MF_E_INVALID_FILE_FORMAT
			Return "MF_E_INVALID_FILE_FORMAT"
		Case $MF_HR_MF_E_INVALIDINDEX
			Return "MF_E_INVALIDINDEX"
		Case $MF_HR_MF_E_INVALID_TIMESTAMP
			Return "MF_E_INVALID_TIMESTAMP"
		Case $MF_HR_MF_E_UNSUPPORTED_SCHEME
			Return "MF_E_UNSUPPORTED_SCHEME"
		Case $MF_HR_MF_E_UNSUPPORTED_BYTESTREAM_TYPE
			Return "MF_E_UNSUPPORTED_BYTESTREAM_TYPE"
		Case $MF_HR_MF_E_UNSUPPORTED_TIME_FORMAT
			Return "MF_E_UNSUPPORTED_TIME_FORMAT"
		Case $MF_HR_MF_E_NO_SAMPLE_TIMESTAMP
			Return "MF_E_NO_SAMPLE_TIMESTAMP"
		Case $MF_HR_MF_E_NO_SAMPLE_DURATION
			Return "MF_E_NO_SAMPLE_DURATION"
		Case $MF_HR_MF_E_INVALID_STREAM_DATA
			Return "MF_E_INVALID_STREAM_DATA"
		Case $MF_HR_MF_E_UNSUPPORTED_RATE
			Return "MF_E_UNSUPPORTED_RATE"
		Case $MF_HR_MF_E_REVERSE_UNSUPPORTED
			Return "MF_E_REVERSE_UNSUPPORTED"
		Case $MF_HR_MF_E_RATE_CHANGE_PREEMPTED
			Return "MF_E_RATE_CHANGE_PREEMPTED"
		Case $MF_HR_MF_E_NOT_AVAILABLE
			Return "MF_E_NOT_AVAILABLE"
		Case $MF_HR_MF_E_NO_CLOCK
			Return "MF_E_NO_CLOCK"
		Case $MF_HR_MF_E_UNSUPPORTED_STATE_TRANSITION
			Return "MF_E_UNSUPPORTED_STATE_TRANSITION"
		Case $MF_HR_MF_E_SAMPLE_HAS_TOO_MANY_BUFFERS
			Return "MF_E_SAMPLE_HAS_TOO_MANY_BUFFERS"
		Case $MF_HR_MF_E_SAMPLE_NOT_WRITABLE
			Return "MF_E_SAMPLE_NOT_WRITABLE"
		Case $MF_HR_MF_E_BAD_STARTUP_VERSION
			Return "MF_E_BAD_STARTUP_VERSION"
		Case $MF_HR_MF_E_BYTESTREAM_NOT_SEEKABLE
			Return "MF_E_BYTESTREAM_NOT_SEEKABLE"
		Case $MF_HR_MF_E_CANNOT_PARSE_BYTESTREAM
			Return "MF_E_CANNOT_PARSE_BYTESTREAM"
		Case $MF_HR_MF_E_NO_BITPUMP
			Return "MF_E_NO_BITPUMP"
		Case $MF_HR_MF_E_CANNOT_CREATE_SINK
			Return "MF_E_CANNOT_CREATE_SINK : unsupported extension or container?"
		Case $MF_HR_MF_E_FORMAT_CHANGE_NOT_SUPPORTED
			Return "MF_E_FORMAT_CHANGE_NOT_SUPPORTED"
		Case $MF_HR_MF_E_DRM_UNSUPPORTED
			Return "MF_E_DRM_UNSUPPORTED"
		Case $MF_HR_MF_E_OUT_OF_RANGE
			Return "MF_E_OUT_OF_RANGE"
		Case $MF_HR_MF_E_HW_MFT_FAILED_START_STREAMING
			Return "MF_E_HW_MFT_FAILED_START_STREAMING"
		Case $MF_HR_MF_E_NO_EVENTS_AVAILABLE
			Return "MF_E_NO_EVENTS_AVAILABLE"
		Case $MF_HR_MF_E_INVALID_STATE_TRANSITION
			Return "MF_E_INVALID_STATE_TRANSITION"
		Case $MF_HR_MF_E_NO_DURATION
			Return "MF_E_NO_DURATION"
		Case $MF_HR_MF_E_INVALID_FORMAT
			Return "MF_E_INVALID_FORMAT"
		Case $MF_HR_MF_E_UNSUPPORTED_FORMAT
			Return "MF_E_UNSUPPORTED_FORMAT"
		Case $MF_HR_MF_E_MEDIA_SOURCE_NO_STREAMS_SELECTED
			Return "MF_E_MEDIA_SOURCE_NO_STREAMS_SELECTED"
		Case $MF_HR_MF_E_CANNOT_FIND_KEYFRAME_SAMPLE
			Return "MF_E_CANNOT_FIND_KEYFRAME_SAMPLE"
		Case $MF_HR_MF_E_NO_AUDIO_RECORDING_DEVICE
			Return "MF_E_NO_AUDIO_RECORDING_DEVICE"
		Case $MF_HR_MF_E_VIDEO_DEVICE_LOCKED
			Return "MF_E_VIDEO_DEVICE_LOCKED"
		Case $MF_HR_MF_E_NO_VIDEO_SAMPLE_AVAILABLE
			Return "MF_E_NO_VIDEO_SAMPLE_AVAILABLE"
		Case $MF_HR_MF_E_NO_AUDIO_PLAYBACK_DEVICE
			Return "MF_E_NO_AUDIO_PLAYBACK_DEVICE"
		Case $MF_HR_MF_E_TRANSFORM_TYPE_NOT_SET
			Return "MF_E_TRANSFORM_TYPE_NOT_SET"
		Case $MF_HR_MF_E_TRANSFORM_STREAM_CHANGE
			Return "MF_E_TRANSFORM_STREAM_CHANGE"
		Case $MF_HR_MF_E_TRANSFORM_NEED_MORE_INPUT
			Return "MF_E_TRANSFORM_NEED_MORE_INPUT"
		Case $MF_HR_MF_E_UNSUPPORTED_D3D_TYPE
			Return "MF_E_UNSUPPORTED_D3D_TYPE"
		Case Else
			Return __MF_Hex(__MF_HR($iHR))
	EndSwitch
EndFunc   ;==>_MF_ErrorText

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_FormatName
; Description ...: Translates a GUID (major type or subtype) into a short name.
; Syntax ........: _MF_FormatName($sGuid)
; Parameters ....: $sGuid - GUID in {8-4-4-4-12} form, as returned by __MF_AttGetGUID.
; Return values .: Success: "Video", "Audio", "NV12", "YUY2", "RGB32", "RGB24", "H264", "MJPG", "PCM", "Float32", "AAC",
;                  "MP3" or "AC3"; the received string if the library does not know that format.
; Author ........: Numeric1
; Related .......: _MF_StreamInfo, _MF_CurrentFormat
; ===============================================================================================================================
Func _MF_FormatName($sGuid)
	If $sGuid = "" Then Return ""
	Local $sD1 = StringUpper(StringMid($sGuid, 2, 8))
	Switch $sD1
		Case "73646976"
			Return "Video"
		Case "73647561"
			Return "Audio"
		Case "3231564E"
			Return "NV12"
		Case "32595559"
			Return "YUY2"
		Case "00000016"
			Return "RGB32"
		Case "00000014"
			Return "RGB24"
		Case "34363248"
			Return "H264"
		Case "47504A4D"
			Return "MJPG"
		Case "00000001"
			Return "PCM"
		Case "00000003"
			Return "Float32"
		Case "00001610"
			Return "AAC"
		Case "00000055"
			Return "MP3"
		Case "00000031"
			Return "AC3"
		Case Else
			Return $sGuid
	EndSwitch
EndFunc   ;==>_MF_FormatName

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_GetVersion
; Description ...: Library version, same text as _MF_Version.
; Syntax ........: _MF_GetVersion()
; Parameters ....: none
; Return values .: Success: "major.minor.build".
; Author ........: Numeric1
; Related .......: _MF_Version
; ===============================================================================================================================
Func _MF_GetVersion()
	Return SetError($MF_ERR_NONE, 0, _MF_Version())
EndFunc   ;==>_MF_GetVersion

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_GetCapabilities
; Description ...: What this build of the library provides, as a bitmask of $MF_CAP_* constants.
; Syntax ........: _MF_GetCapabilities()
; Parameters ....: none
; Return values .: Success: the bitmask ($MF_CAP_X64 is set on a 64-bit AutoIt).
; Author ........: Numeric1
; Remarks .......: A capability bit means the function exists AND is covered by the shipped
;                  examples; it is not a promise about optional Windows codecs.
; Related .......: _MF_IsSupported, _MF_GetVersion
; ===============================================================================================================================
Func _MF_GetCapabilities()
	Local $iCaps = BitOR($MF_CAP_SOURCE_READER, $MF_CAP_VIDEO_DECODE, $MF_CAP_AUDIO_DECODE, _
			$MF_CAP_BMP, $MF_CAP_PNG, $MF_CAP_JPEG, $MF_CAP_WAV, $MF_CAP_STREAM_SELECTION, _
			$MF_CAP_METADATA, $MF_CAP_ATOMIC_OUTPUT, $MF_CAP_HIGH_LEVEL, $MF_CAP_RGB24, _
			$MF_CAP_MJPG, $MF_CAP_FLOAT32, $MF_CAP_RF64, $MF_CAP_THREAD_AFFINITY, $MF_CAP_WRITER, _
			$MF_CAP_REMUX, $MF_CAP_ASYNC_READER, $MF_CAP_CAPTURE)
	If @AutoItX64 Then $iCaps = BitOR($iCaps, $MF_CAP_X64)
	Return SetError($MF_ERR_NONE, 0, $iCaps)
EndFunc   ;==>_MF_GetCapabilities

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_IsSupported
; Description ...: Tells whether the two Media Foundation DLLs this library needs are present.
; Syntax ........: _MF_IsSupported()
; Parameters ....: none
; Return values .: Success: 1 when mfplat.dll and mfreadwrite.dll can be loaded.
;                  Failure: 0, with @error set to $MF_ERR_DLL.
; Author ........: Numeric1
; Related .......: _MF_GetCapabilities
; ===============================================================================================================================
Func _MF_IsSupported()
	Local $h = DllOpen("mfplat.dll")
	If $h = -1 Then Return SetError($MF_ERR_DLL, 0, 0)
	DllClose($h)
	$h = DllOpen("mfreadwrite.dll")
	If $h = -1 Then Return SetError($MF_ERR_DLL, 0, 0)
	DllClose($h)
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_IsSupported

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_GetStartupCount
; Description ...: Number of _MF_Startup calls not yet balanced by _MF_Shutdown.
; Syntax ........: _MF_GetStartupCount()
; Parameters ....: none
; Return values .: Success: 0 when Media Foundation is not started.
; Author ........: Numeric1
; Related .......: _MF_Startup, _MF_Shutdown
; ===============================================================================================================================
Func _MF_GetStartupCount()
	Return SetError($MF_ERR_NONE, 0, $iMF_StartupRef)
EndFunc   ;==>_MF_GetStartupCount

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_GetState
; Description ...: Lifecycle state of a handle.
; Syntax ........: _MF_GetState($h)
; Parameters ....: $h - Reader or writer handle.
; Return values .: Success: $MF_STATE_READY for a live handle.
;                  Failure: -1, with @error set to $MF_ERR_HANDLE / $MF_ERR_THREAD.
; Author ........: Numeric1
; Remarks .......: A closed handle no longer resolves: after _MF_Close the answer is an error, not
;                  $MF_STATE_CLOSED. $MF_STATE_CREATED and $MF_STATE_FAULTED are reserved.
; Related .......: _MF_GetOwnerThreadId, _MF_GetErrorInfo
; ===============================================================================================================================
Func _MF_GetState($h)
	Local $i = __MF_Lookup($h)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, -1)
	Return SetError($MF_ERR_NONE, 0, $aMF_Handle[$i][$MF_H_STATE])
EndFunc   ;==>_MF_GetState

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_GetOwnerThreadId
; Description ...: Win32 identifier of the thread that created the object behind a handle.
; Syntax ........: _MF_GetOwnerThreadId($h)
; Parameters ....: $h - Reader or writer handle.
; Return values .: Success: the thread identifier.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_THREAD.
; Author ........: Numeric1
; Remarks .......: Handles are thread-affine: using one from another thread returns
;                  $MF_ERR_THREAD without touching the object.
; Related .......: _MF_GetState, _MF_GetErrorInfo
; ===============================================================================================================================
Func _MF_GetOwnerThreadId($h)
	Local $i = __MF_Lookup($h)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, 0)
	Return SetError($MF_ERR_NONE, 0, $aMF_Handle[$i][$MF_H_THREAD])
EndFunc   ;==>_MF_GetOwnerThreadId

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_GetErrorInfo
; Description ...: Last error recorded for one handle.
; Syntax ........: _MF_GetErrorInfo($h)
; Parameters ....: $h - Reader or writer handle.
; Return values .: Success: array [public error, raw HRESULT, operation].
;                  Failure: "", with @error set to $MF_ERR_HANDLE / $MF_ERR_THREAD.
; Author ........: Numeric1
; Remarks .......: The public error is an $MF_ERR_* value; the operation is the name of the
;                  internal call that failed, useful in a bug report.
; Related .......: _MF_GetState, _MF_HResultInfo, _MF_LastError
; ===============================================================================================================================
Func _MF_GetErrorInfo($h)
	Local $i = __MF_Lookup($h)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, "")
	Local $a[3] = [$aMF_Handle[$i][$MF_H_ERROR_CODE], $aMF_Handle[$i][$MF_H_ERROR_HR], $aMF_Handle[$i][$MF_H_ERROR_OP]]
	Return SetError($MF_ERR_NONE, 0, $a)
EndFunc   ;==>_MF_GetErrorInfo

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_HResultInfo
; Description ...: Decodes an HRESULT: signed value, hexadecimal text and readable name.
; Syntax ........: _MF_HResultInfo($iHR)
; Parameters ....: $iHR - HRESULT, signed or unsigned.
; Return values .: Success: array [signed value, "0xXXXXXXXX", _MF_ErrorText of it].
; Author ........: Numeric1
; Related .......: _MF_ErrorText, _MF_LastError
; ===============================================================================================================================
Func _MF_HResultInfo($iHR)
	Local $iSigned = Int(Number($iHR))
	Local $a[3] = [$iSigned, __MF_Hex($iSigned), _MF_ErrorText($iSigned)]
	Return SetError($MF_ERR_NONE, 0, $a)
EndFunc   ;==>_MF_HResultInfo

; =================================================================================================================================
; Public API - reader
; =================================================================================================================================

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_Open
; Description ...: Opens a media file and returns a library handle.
; Syntax ........: _MF_Open($sFile[, $iFlags = $MF_OPEN_NONE[, $bAsync = False]])
; Parameters ....: $sFile - Local path of the media file, or an http:// / https:// URL (MFCreateSourceReaderFromURL
;                  is used as-is; the URL scheme check replaces the local-file existence test).
;                  $iFlags - Combination of $MF_OPEN_*. $MF_OPEN_VIDEO_PROCESSING is REQUIRED to request RGB32;
;                  $MF_OPEN_ADVANCED_PROCESSING is recommended on synthetic clips (the basic video
;                  processor can crash intermittently there, the advanced one is stable).
;                  $bAsync - True to build an asynchronous reader, which is what _MF_OpenAsync does. Default: False.
; Return values .: Success: opaque handle.
;                  Failure: 0, with @error set to $MF_ERR_NOTFOUND / $MF_ERR_FULL / $MF_ERR_CALL / $MF_ERR_HRESULT and
;                  @extended set to the raw HRESULT.
; Author ........: Numeric1
; Remarks .......: 0.11.0: an http:// or https:// URL goes straight to MFCreateSourceReaderFromURL, which uses
;                  the Media Foundation network source (progressive download). Seeking over HTTP depends on the
;                  server honouring range requests. Adaptive streaming (HLS/DASH) is not supported by MF here.
; Related .......: _MF_OpenAsync, _MF_Close, _MF_SetFormat
; ===============================================================================================================================
Func _MF_Open($sFile, $iFlags = $MF_OPEN_NONE, $bAsync = False)
	$iMF_LastHR = 0
	If $iMF_StartupThread <> 0 And $iMF_StartupThread <> __MF_CurrentThreadId() Then Return SetError($MF_ERR_THREAD, 0, 0)
	; an http(s) URL is resolved by Media Foundation itself: only a local path must exist on disk
	If __MF_IsUrl($sFile) Then
		If Not __MF_UrlReachable($sFile) Then Return SetError($MF_ERR_NOTFOUND, 0, 0)
	ElseIf Not FileExists($sFile) Then
		Return SetError($MF_ERR_NOTFOUND, 0, 0)
	EndIf
	Local $iSlot = 0
	For $i = 1 To $MF_MAX_HANDLES
		If $aMF_Handle[$i][$MF_H_KIND] = $MF_KIND_NONE Then
			$iSlot = $i
			ExitLoop
		EndIf
	Next
	If $iSlot = 0 Then Return SetError($MF_ERR_FULL, 0, 0)

	; 0.3.3: asynchronous mode. The COM object and its event are created first: the creation attributes need them.
	If $bAsync Then
		If Not __MF_AsyncInit() Then Return SetError($MF_ERR_CALL, 0, 0)
		Local $hE = DllCall("kernel32.dll", "handle", "CreateEventW", "ptr", 0, "int", 0, "int", 0, "wstr", "")
		If @error Or $hE[0] = 0 Then Return SetError($MF_ERR_CALL, 0, 0)
		$aMF_AsyncEvent[$iSlot] = $hE[0]
		Local $tObj = DllStructCreate("ptr vtable; dword ref; dword slot; handle event")
		If @error Then
			__MF_AsyncDrop($iSlot)
			Return SetError($MF_ERR_CALL, 0, 0)
		EndIf
		DllStructSetData($tObj, "vtable", DllStructGetPtr($tMF_AsyncVtable))
		DllStructSetData($tObj, "ref", 1)
		DllStructSetData($tObj, "slot", $iSlot)
		DllStructSetData($tObj, "event", $hE[0])
		$aMF_AsyncObj[$iSlot] = $tObj
	EndIf

	; 1. CREATION attribute store, allocated only if the configuration asks for one
	Local $pAttrs = 0
	If $iFlags <> $MF_OPEN_NONE Or $bAsync Then
		Local $tA = DllStructCreate("ptr")
		Local $rA = DllCall("mfplat.dll", "long:stdcall", "MFCreateAttributes", "ptr", DllStructGetPtr($tA), "dword", 16)
		Local $eA = @error
		$iMF_LastHR = __MF_HR($rA)
		If $eA Then
			__MF_ErrCode($eA, "MFCreateAttributes")
			If $bAsync Then __MF_AsyncDrop($iSlot)
			Return SetError($MF_ERR_CALL, $eA, 0)
		EndIf
		$pAttrs = DllStructGetData($tA, 1)
		If $iMF_LastHR <> 0 Or $pAttrs = 0 Then
			If $iMF_LastHR = 0 Then $iMF_LastHR = $MF_HR_E_FAIL
			If $bAsync Then __MF_AsyncDrop($iSlot)
			Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)
		EndIf
		__MF_AttSetU32($pAttrs, $sMF_READER_ENABLE_VIDEO_PROCESSING, BitAND($iFlags, $MF_OPEN_VIDEO_PROCESSING) ? 1 : 0)
		__MF_AttSetU32($pAttrs, $sMF_READER_ENABLE_ADVANCED_VIDEO_PROCESSING, BitAND($iFlags, $MF_OPEN_ADVANCED_PROCESSING) ? 1 : 0)
		__MF_AttSetU32($pAttrs, $sMF_READER_DISABLE_DXVA, BitAND($iFlags, $MF_OPEN_DISABLE_DXVA) ? 1 : 0)
		__MF_AttSetU32($pAttrs, $sMF_READWRITE_DISABLE_CONVERTERS, BitAND($iFlags, $MF_OPEN_DISABLE_CONVERTERS) ? 1 : 0)
		If $bAsync Then
			Local $tAKey = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
			__MF_FillGuid($tAKey, $sMF_SOURCE_READER_ASYNC_CALLBACK)
			Local $pSetUnk = __MF_Slot($pAttrs, $A_SetUnknown)
			If $pSetUnk = 0 Then
				__MF_Release($pAttrs)
				If $bAsync Then __MF_AsyncDrop($iSlot)
				Return SetError($MF_ERR_CALL, 0, 0)
			EndIf
			DllCallAddress("long:stdcall", $pSetUnk, "ptr", $pAttrs, "ptr", DllStructGetPtr($tAKey), "ptr", DllStructGetPtr($aMF_AsyncObj[$iSlot]))
		EndIf
	EndIf

	; 2. the reader
	Local $tR = DllStructCreate("ptr")
	Local $rR = DllCall("mfreadwrite.dll", "long:stdcall", "MFCreateSourceReaderFromURL", _
			"wstr", $sFile, "ptr", $pAttrs, "ptr", DllStructGetPtr($tR))
	Local $eCreate = @error
	$iMF_LastHR = __MF_HR($rR)
	If $eCreate Then __MF_ErrCode($eCreate, "MFCreateSourceReaderFromURL")
	If $pAttrs Then __MF_Release($pAttrs) ; the reader duplicated its store: we return ours
	If $eCreate Then
		If $bAsync Then __MF_AsyncDrop($iSlot)
		Return SetError($MF_ERR_CALL, $eCreate, 0)
	EndIf
	If $iMF_LastHR <> 0 Or DllStructGetData($tR, 1) = 0 Then
		If $iMF_LastHR = 0 Then $iMF_LastHR = $MF_HR_E_FAIL
		If $bAsync Then __MF_AsyncDrop($iSlot)
		Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)
	EndIf

	; 3. QueryInterface to IMFSourceReader. It returns the SAME pointer, so the vtable is the right one;
	; the QI is what proves the object speaks that interface on this build. We return the creation reference.
	Local $pCree = DllStructGetData($tR, 1), $pReader = 0
	$iMF_LastHR = __MF_QI($pCree, $sIID_IMFSourceReader, $pReader)
	__MF_Release($pCree)
	If $iMF_LastHR <> 0 Or $pReader = 0 Then
		If $iMF_LastHR = 0 Then $iMF_LastHR = $MF_HR_E_FAIL
		If $bAsync Then __MF_AsyncDrop($iSlot)
		Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)
	EndIf

	If Not __MF_ReaderAttach($iSlot, $pReader, $iFlags, $sFile, $bAsync) Then
		__MF_Release($pReader)
		Return SetError($MF_ERR_CALL, 0, 0)
	EndIf
	Return SetError($MF_ERR_NONE, 0, __MF_HandleForSlot($iSlot))
EndFunc   ;==>_MF_Open

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_ReaderAttach
; Description ...: Initializes a handle slot with an IMFSourceReader. Returns 1 on success, 0 if the slot is invalid.
; Remarks .......: Parameters: $iSlot - free slot; $pReader - IMFSourceReader* (the slot takes the reference);
;                  $iFlags - open flags; $sFile - path or device identifier; $bAsync - asynchronous reader.
;                  Shared by _MF_Open and _MF_OpenDevice so both get the same lifecycle columns.
; ===============================================================================================================================
Func __MF_ReaderAttach($iSlot, $pReader, $iFlags, $sFile, $bAsync)
	If $iSlot < 1 Or $iSlot > $MF_MAX_HANDLES Or $pReader = 0 Then Return 0
	For $c = 0 To $MF_H_COLS - 1
		$aMF_Handle[$iSlot][$c] = 0
	Next
	__MF_RsClear($iSlot)
	$aMF_Handle[$iSlot][$MF_H_READER] = $pReader
	$aMF_Handle[$iSlot][$MF_H_STREAM] = -1
	; the fourcc is initialized to an EMPTY STRING, never left at its numeric 0 of the slot: in
	; AutoIt 3.3.16 the NUMBER 0 EQUALS "PCM" (a non-numeric string falls back to 0 in the numeric comparison).
	$aMF_Handle[$iSlot][$MF_H_FOURCC] = ""
	$aMF_Handle[$iSlot][$MF_H_KIND] = $MF_KIND_READER
	$aMF_Handle[$iSlot][$MF_H_ASYNC] = $bAsync ? 1 : 0
	$aMF_Handle[$iSlot][$MF_H_OPENFLAGS] = $iFlags
	$aMF_Handle[$iSlot][$MF_H_FILE] = $sFile
	$aMF_Handle[$iSlot][$MF_H_GENERATION] = __MF_NewGeneration($iSlot)
	$aMF_Handle[$iSlot][$MF_H_THREAD] = __MF_CurrentThreadId()
	$aMF_Handle[$iSlot][$MF_H_STATE] = $MF_STATE_READY
	$iMF_OpenCount += 1
	Return 1
EndFunc   ;==>__MF_ReaderAttach

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_Close
; Description ...: Closes a reader or writer handle. Idempotent. A started but not finalized writer is finalized.
; Syntax ........: _MF_Close($h)
; Parameters ....: $h - Reader or writer handle.
; Return values .: Success: 1, the handle is closed.
;                  Failure: 0, nothing to close or the implicit finalization failed (@error = $MF_ERR_*, @extended = raw
;                  HRESULT; the object is released despite the failure).
; Author ........: Numeric1
; Related .......: _MF_Open, _MF_WriterClose
; ===============================================================================================================================
Func _MF_Close($h)
	Local $i = __MF_Lookup($h)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, 0)
	Local $iErr = $MF_ERR_NONE, $iExt = 0
	Switch $aMF_Handle[$i][$MF_H_KIND]
		Case $MF_KIND_READER
			__MF_DropFrame($i)
			__MF_Release($aMF_Handle[$i][$MF_H_READER])
			If $aMF_AsyncEvent[$i] <> 0 Then __MF_AsyncDrop($i)
		Case $MF_KIND_WRITER
			; 0.3.1: a failed implicit finalization must not be lost; it is reported after release.
			If $aMF_Handle[$i][$MF_H_WBEGIN] And Not $aMF_Handle[$i][$MF_H_WFINAL] Then
				_MF_WriterFinalize($h)
				$iErr = @error
				$iExt = @extended
			EndIf
			__MF_Release($aMF_Handle[$i][$MF_H_WRITER])
		Case $MF_KIND_CAPTURE
			__MF_CaptureRelease($i)
		Case $MF_KIND_PLAYER
			__MF_PlayRelease($i)
	EndSwitch
	$aMF_Handle[$i][$MF_H_STATE] = $MF_STATE_CLOSED
	Local $iGen = $aMF_Handle[$i][$MF_H_GENERATION]
	For $c = 0 To $MF_H_COLS - 1
		$aMF_Handle[$i][$c] = 0
	Next
	; the generation is kept: a stale handle must never resolve to a future object in this slot
	$aMF_Handle[$i][$MF_H_GENERATION] = $iGen
	For $s = 0 To $MF_W_MAX_STREAMS - 1
		For $c = 0 To $MF_W_COLS - 1
			$aMF_WStream[$i][$s][$c] = 0
		Next
	Next
	__MF_RsClear($i)
	$aMF_Handle[$i][$MF_H_FOURCC] = ""
	$aMF_Handle[$i][$MF_H_FILE] = ""
	$iMF_OpenCount -= 1
	If $iMF_OpenCount < 0 Then $iMF_OpenCount = 0
	If $iErr <> $MF_ERR_NONE Then Return SetError($iErr, $iExt, 0)
	Return 1
EndFunc   ;==>_MF_Close

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_FileName
; Description ...: Path of the file opened for a handle.
; Syntax ........: _MF_FileName($h)
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
; Return values .: Success: the path of the file.
;                  Failure: "", with @error set to $MF_ERR_HANDLE.
; Author ........: Numeric1
; Related .......: _MF_Open
; ===============================================================================================================================
Func _MF_FileName($h)
	Local $i = __MF_Lookup($h)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, "")
	Return $aMF_Handle[$i][$MF_H_FILE]
EndFunc   ;==>_MF_FileName

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_StreamCount
; Description ...: Counts the real streams of the file (enumeration of the native types).
; Syntax ........: _MF_StreamCount($h)
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
; Return values .: Success: 0..n streams.
;                  Failure: -1, with @error set to $MF_ERR_HANDLE / $MF_ERR_CALL.
; Author ........: Numeric1
; Related .......: _MF_StreamTypes, _MF_StreamInfo
; ===============================================================================================================================
Func _MF_StreamCount($h)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, -1)
	Local $aKinds = 0
	Local $n = __MF_EnumStreams($aMF_Handle[$i][$MF_H_READER], $aKinds)
	If $n < 0 Then Return SetError($MF_ERR_CALL, 0, -1)
	Return SetError($MF_ERR_NONE, 0, $n)
EndFunc   ;==>_MF_StreamCount

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_StreamTypes
; Description ...: Kind of each real stream, in order: "Video", "Audio"...
; Syntax ........: _MF_StreamTypes($h)
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
; Return values .: Success: array of kind names, one per real stream.
;                  Failure: "", with @error set to $MF_ERR_HANDLE / $MF_ERR_CALL.
; Author ........: Numeric1
; Related .......: _MF_StreamCount, _MF_StreamInfo
; ===============================================================================================================================
Func _MF_StreamTypes($h)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, "")
	Local $aKinds = 0
	Local $n = __MF_EnumStreams($aMF_Handle[$i][$MF_H_READER], $aKinds)
	If $n < 0 Then Return SetError($MF_ERR_CALL, 0, "")
	Return $aKinds
EndFunc   ;==>_MF_StreamTypes

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_StreamInfo
; Description ...: Fills in the first NATIVE type of a stream (the container's, before any decoder).
; Syntax ........: _MF_StreamInfo($h[, $iStream = $MF_STREAM_FIRST_VIDEO])
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
;                  $iStream - Index 0..n-1, or $MF_STREAM_FIRST_VIDEO / $MF_STREAM_FIRST_AUDIO. Default: the first video
;                  stream.
; Return values .: Success: array [kind, subtype, width, height, numerator, denominator, bitrate, subtype GUID],
;                  indexable by $MF_INFO_*.
;                  Failure: "", with @error set to $MF_ERR_HANDLE / $MF_ERR_NOTFOUND / $MF_ERR_CALL / $MF_ERR_HRESULT.
; Author ........: Numeric1
; Related .......: _MF_CurrentInfo, _MF_NativeTypeInfo, _MF_StreamCount
; ===============================================================================================================================
Func _MF_StreamInfo($h, $iStream = $MF_STREAM_FIRST_VIDEO)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, "")
	Local $pReader = $aMF_Handle[$i][$MF_H_READER]
	Local $iReal = __MF_ResolveStream($pReader, $iStream)
	If $iReal < 0 Then Return SetError($MF_ERR_NOTFOUND, 0, "")
	Local $tM = DllStructCreate("ptr")
	Local $r = DllCallAddress("long:stdcall", __MF_Slot($pReader, $R_GetNativeMediaType), _
			"ptr", $pReader, "dword", Int($iReal), "dword", 0, "ptr", DllStructGetPtr($tM))
	Local $e = @error
	If $e Then
		__MF_ErrCode($e, "IMFSourceReader::GetNativeMediaType")
		Return SetError($MF_ERR_CALL, $e, "")
	EndIf
	$iMF_LastHR = __MF_HR($r)
	If $iMF_LastHR <> 0 Or DllStructGetData($tM, 1) = 0 Then
		If $iMF_LastHR = 0 Then $iMF_LastHR = $MF_HR_E_FAIL
		Return SetError($MF_ERR_HRESULT, $iMF_LastHR, "")
	EndIf
	Local $a = __MF_TypeToArray(DllStructGetData($tM, 1))
	__MF_Release(DllStructGetData($tM, 1))
	Return $a
EndFunc   ;==>_MF_StreamInfo

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_CurrentInfo
; Description ...: Fills in the CURRENT type of the chosen stream (so what the reader will really return).
; Syntax ........: _MF_CurrentInfo($h[, $iStream = $MF_STREAM_FIRST_VIDEO])
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
;                  $iStream - Real stream index, or $MF_STREAM_FIRST_VIDEO / $MF_STREAM_FIRST_AUDIO. Default: the first
;                  video stream.
; Return values .: Success: the same array as _MF_StreamInfo.
;                  Failure: "" if the reader has no current type, with @error set to $MF_ERR_HANDLE / $MF_ERR_CALL /
;                  $MF_ERR_HRESULT.
; Author ........: Numeric1
; Related .......: _MF_StreamInfo, _MF_SetFormat
; ===============================================================================================================================
Func _MF_CurrentInfo($h, $iStream = $MF_STREAM_FIRST_VIDEO)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, "")
	Local $tM = DllStructCreate("ptr")
	Local $r = DllCallAddress("long:stdcall", __MF_Slot($aMF_Handle[$i][$MF_H_READER], $R_GetCurrentMediaType), _
			"ptr", $aMF_Handle[$i][$MF_H_READER], "dword", Int($iStream), "ptr", DllStructGetPtr($tM))
	Local $e = @error
	If $e Then __MF_ErrCode($e, "IMFSourceReader::GetCurrentMediaType")
	$iMF_LastHR = __MF_HR($r)
	If $e Then Return SetError($MF_ERR_CALL, $e, "")
	If $iMF_LastHR <> 0 Or DllStructGetData($tM, 1) = 0 Then
		If $iMF_LastHR = 0 Then $iMF_LastHR = $MF_HR_E_FAIL
		Return SetError($MF_ERR_HRESULT, $iMF_LastHR, "")
	EndIf
	Local $a = __MF_TypeToArray(DllStructGetData($tM, 1))
	__MF_Release(DllStructGetData($tM, 1))
	Return $a
EndFunc   ;==>_MF_CurrentInfo

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_NativeTypeCount
; Description ...: Counts ALL the native types of a stream (not only the first).
; Syntax ........: _MF_NativeTypeCount($h[, $iStream = $MF_STREAM_FIRST_VIDEO])
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
;                  $iStream - Real stream index, or $MF_STREAM_FIRST_VIDEO / $MF_STREAM_FIRST_AUDIO. Default: the first
;                  video stream.
; Return values .: Success: 0..n native types.
;                  Failure: -1, with @error set to $MF_ERR_HANDLE / $MF_ERR_NOTFOUND / $MF_ERR_CALL / $MF_ERR_HRESULT.
; Author ........: Numeric1
; Remarks .......: GetNativeMediaType returns MF_E_NO_MORE_TYPES (0xC00D36B9) after the last type: that is the only
;                  normal end. Any other HRESULT is reported as-is.
; Related .......: _MF_NativeTypeInfo, _MF_NativeTypes
; ===============================================================================================================================
Func _MF_NativeTypeCount($h, $iStream = $MF_STREAM_FIRST_VIDEO)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, -1)
	Local $pReader = $aMF_Handle[$i][$MF_H_READER]
	Local $iReal = __MF_ResolveStream($pReader, $iStream)
	If $iReal < 0 Then Return SetError($MF_ERR_NOTFOUND, 0, -1)
	Local $pFn = __MF_Slot($pReader, $R_GetNativeMediaType)
	If $pFn = 0 Then Return SetError($MF_ERR_CALL, 0, -1)
	Local $n = 0
	For $k = 0 To 255
		Local $tM = DllStructCreate("ptr")
		Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $pReader, "dword", Int($iReal), "dword", $k, "ptr", DllStructGetPtr($tM))
		Local $e = @error
		If $e Then
			__MF_ErrCode($e, "IMFSourceReader::GetNativeMediaType")
			Return SetError($MF_ERR_CALL, $e, -1)
		EndIf
		$iMF_LastHR = __MF_HR($r)
		If $iMF_LastHR = $MF_HR_MF_E_NO_MORE_TYPES Then ExitLoop
		If $iMF_LastHR <> 0 Then Return SetError($MF_ERR_HRESULT, $iMF_LastHR, -1)
		If DllStructGetData($tM, 1) = 0 Then ExitLoop
		__MF_Release(DllStructGetData($tM, 1))
		$n += 1
	Next
	Return SetError($MF_ERR_NONE, 0, $n)
EndFunc   ;==>_MF_NativeTypeCount

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_NativeTypeInfo
; Description ...: Fills in ONE native type of a stream, by its type index (0..count-1).
; Syntax ........: _MF_NativeTypeInfo($h[, $iStream = $MF_STREAM_FIRST_VIDEO[, $iType = 0]])
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
;                  $iStream - Real stream index, or $MF_STREAM_FIRST_VIDEO / $MF_STREAM_FIRST_AUDIO. Default: the first
;                  video stream.
;                  $iType - Type index, 0..count-1. Default: 0.
; Return values .: Success: the same array as _MF_StreamInfo.
;                  Failure: "", with @error set to $MF_ERR_HANDLE / $MF_ERR_ARG / $MF_ERR_NOTFOUND (index out of range)
;                  / $MF_ERR_CALL / $MF_ERR_HRESULT.
; Author ........: Numeric1
; Related .......: _MF_NativeTypeCount, _MF_NativeTypes
; ===============================================================================================================================
Func _MF_NativeTypeInfo($h, $iStream = $MF_STREAM_FIRST_VIDEO, $iType = 0)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, "")
	$iType = Int($iType)
	If $iType < 0 Then Return SetError($MF_ERR_ARG, 0, "")
	Local $pReader = $aMF_Handle[$i][$MF_H_READER]
	Local $iReal = __MF_ResolveStream($pReader, $iStream)
	If $iReal < 0 Then Return SetError($MF_ERR_NOTFOUND, 0, "")
	Local $tM = DllStructCreate("ptr")
	Local $r = DllCallAddress("long:stdcall", __MF_Slot($pReader, $R_GetNativeMediaType), _
			"ptr", $pReader, "dword", Int($iReal), "dword", $iType, "ptr", DllStructGetPtr($tM))
	Local $e = @error
	If $e Then
		__MF_ErrCode($e, "IMFSourceReader::GetNativeMediaType")
		Return SetError($MF_ERR_CALL, $e, "")
	EndIf
	$iMF_LastHR = __MF_HR($r)
	If $iMF_LastHR = $MF_HR_MF_E_NO_MORE_TYPES Then Return SetError($MF_ERR_NOTFOUND, $iMF_LastHR, "")
	If $iMF_LastHR <> 0 Then Return SetError($MF_ERR_HRESULT, $iMF_LastHR, "")
	If DllStructGetData($tM, 1) = 0 Then Return SetError($MF_ERR_NOTFOUND, 0, "")
	Local $a = __MF_TypeToArray(DllStructGetData($tM, 1))
	__MF_Release(DllStructGetData($tM, 1))
	Return $a
EndFunc   ;==>_MF_NativeTypeInfo

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_NativeTypes
; Description ...: All native types of a stream, as a 2D array [count][8].
; Syntax ........: _MF_NativeTypes($h[, $iStream = $MF_STREAM_FIRST_VIDEO])
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
;                  $iStream - Real stream index, or $MF_STREAM_FIRST_VIDEO / $MF_STREAM_FIRST_AUDIO. Default: the first
;                  video stream.
; Return values .: Success: 2D array [count][8], with 0 rows if the stream has none.
;                  Failure: "", with the same @error as _MF_NativeTypeCount.
; Author ........: Numeric1
; Related .......: _MF_NativeTypeCount, _MF_NativeTypeInfo
; ===============================================================================================================================
Func _MF_NativeTypes($h, $iStream = $MF_STREAM_FIRST_VIDEO)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, "")
	Local $n = _MF_NativeTypeCount($h, $iStream)
	If @error Then Return SetError(@error, @extended, "")
	Local $a[$n][8]
	For $k = 0 To $n - 1
		Local $aInfo = _MF_NativeTypeInfo($h, $iStream, $k)
		If Not IsArray($aInfo) Then Return SetError(@error, @extended, "")
		For $c = 0 To 7
			$a[$k][$c] = $aInfo[$c]
		Next
	Next
	Return $a
EndFunc   ;==>_MF_NativeTypes

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_MediaTypeAttribute
; Description ...: Value of ONE attribute of a stream's media type (native by default, current on request).
; Syntax ........: _MF_MediaTypeAttribute($h, $sGuid[, $iStream = $MF_STREAM_FIRST_VIDEO[, $bCurrent = False]])
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
;                  $sGuid - Attribute GUID: canonical "{...}" text or 32 hexadecimal digits.
;                  $iStream - Real stream index or $MF_STREAM_* selector. Default: the first video stream.
;                  $bCurrent - True for the CURRENT type, False (default) for the first NATIVE type.
; Return values .: Success: the attribute value (string, number or boolean, decoded like _MF_MetadataRead).
;                  Failure: "", with @error set to $MF_ERR_HANDLE / $MF_ERR_ARG / $MF_ERR_NOTFOUND /
;                  $MF_ERR_CALL / $MF_ERR_HRESULT, and @extended set to the raw HRESULT if any.
; Author ........: Numeric1
; Remarks .......: A missing attribute is $MF_ERR_NOTFOUND (MF_E_ATTRIBUTENOTFOUND), not an empty value.
;                  The GUIDs of the usual attributes are the $sMF_MT_* constants.
; Related .......: _MF_MediaTypeAttributes, _MF_StreamInfo, _MF_CurrentInfo
; ===============================================================================================================================
Func _MF_MediaTypeAttribute($h, $sGuid, $iStream = $MF_STREAM_FIRST_VIDEO, $bCurrent = False)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, "")
	Local $sKey = __MF_GuidKey($sGuid)
	If $sKey = "" Then Return SetError($MF_ERR_ARG, 0, "")
	Local $iResolved = __MF_ResolveStream($aMF_Handle[$i][$MF_H_READER], $iStream)
	If $iResolved < 0 Then Return SetError($MF_ERR_NOTFOUND, 0, "")
	Local $pType = 0
	Local $iHR = __MF_AcquireMediaType($aMF_Handle[$i][$MF_H_READER], $iResolved, $bCurrent, $pType)
	If $iHR <> 0 Or $pType = 0 Then
		If $pType Then __MF_Release($pType)
		__MF_SetSlotError($i, $MF_ERR_HRESULT, $iHR, "GetMediaTypeAttribute")
		Return SetError($MF_ERR_HRESULT, $iHR, "")
	EndIf
	Local $v = __MF_AttItem($pType, $sKey)
	Local $e = @error, $x = @extended
	__MF_Release($pType)
	If $e Then
		__MF_SetSlotError($i, $e, $x, "GetMediaTypeAttribute")
		Return SetError($e, $x, "")
	EndIf
	Return SetError($MF_ERR_NONE, 0, $v)
EndFunc   ;==>_MF_MediaTypeAttribute

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_MediaTypeAttributes
; Description ...: Every attribute of a stream's media type, as rows [GUID, PROPVARIANT type, value].
; Syntax ........: _MF_MediaTypeAttributes($h[, $iStream = $MF_STREAM_FIRST_VIDEO[, $bCurrent = False]])
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
;                  $iStream - Real stream index or $MF_STREAM_* selector.
;                  $bCurrent - True for the CURRENT type, False (default) for the first NATIVE type.
; Return values .: Success: array [n][3], indexable by $MF_ATTRIB_GUID / $MF_ATTRIB_TYPE / $MF_ATTRIB_VALUE;
;                  [1][3] with empty cells if the type has no attribute.
;                  Failure: "", with @error set to $MF_ERR_HANDLE / $MF_ERR_NOTFOUND / $MF_ERR_CALL / $MF_ERR_HRESULT.
; Author ........: Numeric1
; Remarks .......: This is the full IMFAttributes view of the type, with no fixed schema: use it to
;                  discover what the container or the decoder really announces.
; Related .......: _MF_MediaTypeAttribute, _MF_NativeTypes
; ===============================================================================================================================
Func _MF_MediaTypeAttributes($h, $iStream = $MF_STREAM_FIRST_VIDEO, $bCurrent = False)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, "")
	Local $iResolved = __MF_ResolveStream($aMF_Handle[$i][$MF_H_READER], $iStream)
	If $iResolved < 0 Then Return SetError($MF_ERR_NOTFOUND, 0, "")
	Local $pType = 0
	Local $iHR = __MF_AcquireMediaType($aMF_Handle[$i][$MF_H_READER], $iResolved, $bCurrent, $pType)
	If $iHR <> 0 Or $pType = 0 Then
		If $pType Then __MF_Release($pType)
		Return SetError($MF_ERR_HRESULT, $iHR, "")
	EndIf
	Local $aRows = 0
	Local $b = __MF_AttributesToArray($pType, $aRows)
	__MF_Release($pType)
	If Not $b Then Return SetError($MF_ERR_CALL, $iMF_LastHR, "")
	Return SetError($MF_ERR_NONE, 0, $aRows)
EndFunc   ;==>_MF_MediaTypeAttributes

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_GetPresentationAttribute
; Description ...: One presentation attribute of the file or of a stream (duration, MIME type, bitrate...).
; Syntax ........: _MF_GetPresentationAttribute($h, $sGuid[, $iStream = $MF_STREAM_INVALID])
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
;                  $sGuid - Attribute GUID: canonical "{...}" text or 32 hexadecimal digits.
;                  $iStream - Real stream index, or $MF_STREAM_INVALID (default) / $MF_STREAM_ALL for the
;                  global attributes.
; Return values .: Success: the value (string, number or boolean).
;                  Failure: "", with @error set to $MF_ERR_HANDLE / $MF_ERR_ARG / $MF_ERR_NOTFOUND /
;                  $MF_ERR_CALL / $MF_ERR_HRESULT, and @extended set to the raw HRESULT if any.
; Author ........: Numeric1
; Remarks .......: $sMF_PD_DURATION is the usual global one; _MF_Duration already reads it in seconds.
; Related .......: _MF_Duration, _MF_MediaTypeAttribute
; ===============================================================================================================================
Func _MF_GetPresentationAttribute($h, $sGuid, $iStream = $MF_STREAM_INVALID)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, "")
	Local $sKey = __MF_GuidKey($sGuid)
	If $sKey = "" Then Return SetError($MF_ERR_ARG, 0, "")
	Local $iResolved = Int($iStream)
	If $iResolved <> $MF_STREAM_INVALID And $iResolved <> $MF_STREAM_ALL Then
		$iResolved = __MF_ResolveStream($aMF_Handle[$i][$MF_H_READER], $iStream)
		If $iResolved < 0 Then Return SetError($MF_ERR_NOTFOUND, 0, "")
	EndIf
	Local $tKey = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tKey, $sKey)
	Local $tPV = DllStructCreate("byte[32]")
	Local $r = DllCallAddress("long:stdcall", __MF_Slot($aMF_Handle[$i][$MF_H_READER], $R_GetPresentationAttribute), _
			"ptr", $aMF_Handle[$i][$MF_H_READER], "dword", $iResolved, "ptr", DllStructGetPtr($tKey), _
			"ptr", DllStructGetPtr($tPV))
	Local $e = @error
	Local $iHR = __MF_HR($r)
	If $e Then Return SetError($MF_ERR_CALL, $e, "")
	If $iHR <> 0 Then
		Local $iCode = $iHR = $MF_HR_MF_E_ATTRIBUTENOTFOUND ? $MF_ERR_NOTFOUND : $MF_ERR_HRESULT
		Return SetError($iCode, $iHR, "")
	EndIf
	Local $v = __MF_PropVariant($tPV)
	DllCall("oleaut32.dll", "long:stdcall", "PropVariantClear", "ptr", DllStructGetPtr($tPV))
	Return SetError($MF_ERR_NONE, 0, $v)
EndFunc   ;==>_MF_GetPresentationAttribute


; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_SetFormat
; Description ...: Requests an output format from the reader; Media Foundation inserts the converter. This is the call
;                  that decides whether AutoIt receives pixels, raw audio, or the container bitstream.
; Syntax ........: _MF_SetFormat($h, $sFourcc[, $iStream = $MF_STREAM_FIRST_VIDEO[, $iWidth = 0[, $iHeight = 0]]])
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
;                  $sFourcc - Video: "NV12", "YUY2", "RGB32", "H264"; audio: "PCM".
;                  $iStream - Target stream, real index or $MF_STREAM_* constant. Default: the first video stream.
;                  $iWidth / $iHeight - optional output size: the video processor scales during the
;                  conversion (0 = the native size). Useful to decode straight at the display size.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_ARG (unknown fourcc) / $MF_ERR_NOTFOUND /
;                  $MF_ERR_FORMAT / $MF_ERR_CALL / $MF_ERR_HRESULT.
;                  @extended = 0xC00D36B4 means RGB32 was requested without $MF_OPEN_VIDEO_PROCESSING at open time.
; Author ........: Numeric1
; Remarks .......: Video: the library reads the size from the NATIVE type then copies it into the target type; stride
;                  and sample size are set for the video processor but never read back: the reader answers
;                  0 in RGB32. Audio: see _MF_SetPCM.
; Related .......: _MF_Open, _MF_SetPCM, _MF_CurrentFormat
; ===============================================================================================================================
Func _MF_SetFormat($h, $sFourcc, $iStream = $MF_STREAM_FIRST_VIDEO, $iWidth = 0, $iHeight = 0)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, 0)
	$sFourcc = StringUpper($sFourcc)
	Local $sSub = ""
	Switch $sFourcc
		Case "NV12"
			$sSub = $sMFVideoFormat_NV12
		Case "YUY2"
			$sSub = $sMFVideoFormat_YUY2
		Case "RGB32"
			$sSub = $sMFVideoFormat_RGB32
		Case "RGB24"
			$sSub = $sMFVideoFormat_RGB24
		Case "MJPG"
			$sSub = $sMFVideoFormat_MJPG
		Case "H264", "AVC1"
			$sSub = $sMFVideoFormat_H264
		Case "PCM"
			; AutoIt resets @error/@extended on "Return Func()": capture them explicitly.
			Local $rPCM = _MF_SetPCM($h, $iStream)
			Local $iE = @error, $iX = @extended
			Return SetError($iE, $iX, $rPCM)
		Case "FLOAT32"
			Local $rFl = _MF_SetFloat32($h, $iStream)
			Local $iEF = @error, $iXF = @extended
			Return SetError($iEF, $iXF, $rFl)
		Case Else
			Return SetError($MF_ERR_ARG, 0, 0)
	EndSwitch

	; The size comes from the CURRENT type when there is one (a capture device may have
	; selected a mode), and from the first native type otherwise.
	Local $aInfo = _MF_CurrentInfo($h, $iStream)
	If Not IsArray($aInfo) Or $aInfo[2] <= 0 Or $aInfo[3] <= 0 Then $aInfo = _MF_StreamInfo($h, $iStream)
	If Not IsArray($aInfo) Then Return SetError(@error, @extended, 0)
	Local $iW = $aInfo[2], $iH = $aInfo[3]
	; 0.16.0: a target size makes the video processor scale during the conversion (much cheaper
	; than scaling at draw time), e.g. down to the window size.
	$iWidth = Int($iWidth)
	$iHeight = Int($iHeight)
	If $iWidth < 0 Or $iHeight < 0 Then Return SetError($MF_ERR_ARG, 0, 0)
	If $iWidth > 0 And $iHeight > 0 Then
		$iW = $iWidth
		$iH = $iHeight
	EndIf
	If $iW <= 0 Or $iH <= 0 Then Return SetError($MF_ERR_FORMAT, 0, 0)
	Local $iReal = __MF_ResolveStream($aMF_Handle[$i][$MF_H_READER], $iStream)
	If $iReal < 0 Then Return SetError($MF_ERR_NOTFOUND, 0, 0)

	; Bytes per pixel for the SAMPLE SIZE, and stride in bytes. NV12 returns stride = width
	; (the planar luma), not width x 1.5; RGB32 = width x 4; YUY2 = width x 2.
	Local $iBytesPerPixel = 0, $iStride = 0
	Switch $sFourcc
		Case "RGB32"
			$iBytesPerPixel = 4
			$iStride = $iW * 4
		Case "RGB24"
			$iBytesPerPixel = 3
			$iStride = $iW * 3
		Case "YUY2"
			$iBytesPerPixel = 2
			$iStride = $iW * 2
		Case "NV12"
			$iBytesPerPixel = 3 / 2
			$iStride = $iW
		Case "H264", "MJPG"
			$iBytesPerPixel = 0
			$iStride = 0
	EndSwitch

	Local $pMT = 0
	Local $iHR = __MF_CreateMediaType($pMT)
	If $iHR <> 0 Then Return SetError($MF_ERR_HRESULT, $iHR, 0)
	__MF_AttSetGUID($pMT, $sMF_MT_MAJOR_TYPE, $sMFMediaType_Video)
	__MF_AttSetGUID($pMT, $sMF_MT_SUBTYPE, $sSub)
	__MF_AttSetU64($pMT, $sMF_MT_FRAME_SIZE, $iW, $iH)
	__MF_AttSetU32($pMT, $sMF_MT_INTERLACE_MODE, 2) ; MFVideoInterlace_Progressive
	If $iBytesPerPixel > 0 Then
		__MF_AttSetU32($pMT, $sMF_MT_DEFAULT_STRIDE, $iStride)
		__MF_AttSetU32($pMT, $sMF_MT_SAMPLE_SIZE, Int($iW * $iH * $iBytesPerPixel))
		__MF_AttSetU32($pMT, $sMF_MT_FIXED_SIZE_SAMPLES, 1)
		__MF_AttSetU32($pMT, $sMF_MT_ALL_SAMPLES_INDEPENDENT, 1)
	EndIf

	; THREE parameters: (dwStreamIndex, DWORD *pdwReserved = NULL, IMFMediaType *pTarget)
	Local $r7 = DllCallAddress("long:stdcall", __MF_Slot($aMF_Handle[$i][$MF_H_READER], $R_SetCurrentMediaType), _
			"ptr", $aMF_Handle[$i][$MF_H_READER], "dword", Int($iReal), "ptr", 0, "ptr", $pMT)
	Local $e7 = @error
	$iMF_LastHR = __MF_HR($r7)
	__MF_Release($pMT)
	If $e7 Then
		__MF_ErrCode($e7, "IMFSourceReader::SetCurrentMediaType")
		Return SetError($MF_ERR_CALL, $e7, 0)
	EndIf
	If $iMF_LastHR <> 0 Then Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)

	__MF_DropFrame($i)
	__MF_RsSet($i, $iReal, $sFourcc, $iW, $iH, $iStride, 0, 0, 0, 0)
	$aMF_Handle[$i][$MF_H_FOURCC] = $sFourcc
	$aMF_Handle[$i][$MF_H_STREAM] = $iReal
	$aMF_Handle[$i][$MF_H_WIDTH] = $iW
	$aMF_Handle[$i][$MF_H_HEIGHT] = $iH
	$aMF_Handle[$i][$MF_H_STRIDE] = $iStride
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_SetFormat

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_CurrentFormat
; Description ...: Fourcc of the current type. With no argument: the last format set or read (0.2.0 behavior).
; Syntax ........: _MF_CurrentFormat($h[, $iStream = $MF_STREAM_AUTO])
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
;                  $iStream - Real index or $MF_STREAM_* constant, to query a specific stream, including one that is not
;                  the last read (0.3.0). Default: $MF_STREAM_AUTO, the last format set or read (0.2.0 behavior).
; Return values .: Success: "NV12", "YUY2", "RGB32", "H264", "PCM"...; "" if that stream has no current type yet.
;                  Failure: "", with @error set to $MF_ERR_HANDLE / $MF_ERR_NOTFOUND.
; Author ........: Numeric1
; Related .......: _MF_SetFormat, _MF_CurrentInfo
; ===============================================================================================================================
Func _MF_CurrentFormat($h, $iStream = $MF_STREAM_AUTO)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, "")
	If $iStream = $MF_STREAM_AUTO Then
		; String(): a format never set must return an empty string, not the slot's numeric 0.
		Return String($aMF_Handle[$i][$MF_H_FOURCC])
	EndIf
	Local $iReal = __MF_ResolveStream($aMF_Handle[$i][$MF_H_READER], $iStream)
	If $iReal < 0 Then Return SetError($MF_ERR_NOTFOUND, 0, "")
	If $aMF_RStream[$i][$iReal][$MF_RS_SET] Then Return String($aMF_RStream[$i][$iReal][$MF_RS_FOURCC])
	Return SetError($MF_ERR_NONE, 0, "")
EndFunc   ;==>_MF_CurrentFormat

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_AudioInfo
; Description ...: The parameters ANNOUNCED by the container for an audio stream (native type, before decoder).
; Syntax ........: _MF_AudioInfo($h[, $iStream = $MF_STREAM_FIRST_AUDIO])
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
;                  $iStream - Real stream index, or $MF_STREAM_FIRST_AUDIO. Default: the first audio stream.
; Return values .: Success: array [channels, samples/sec, bits, blockalign, bytes/sec, native SAMPLE_SIZE, subtype],
;                  indexable by $MF_AUDIO_*.
;                  Failure: "", with @error set to $MF_ERR_HANDLE / $MF_ERR_NOTFOUND / $MF_ERR_FORMAT (not audio) /
;                  $MF_ERR_CALL / $MF_ERR_HRESULT.
; Author ........: Numeric1
; Remarks .......: For AAC the container lies politely: blockalign=1 and SAMPLE_SIZE=1 while the decoder returns 16
;                  bits. Only channels/rate/bits are usable, and the library derives the block align (= channels * bits
;                  / 8), a value the decoder accepts.
; Related .......: _MF_SetPCM, _MF_ExtractWAV
; ===============================================================================================================================
Func _MF_AudioInfo($h, $iStream = $MF_STREAM_FIRST_AUDIO)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, "")
	Local $aInfo = _MF_StreamInfo($h, $iStream)
	If Not IsArray($aInfo) Then Return SetError($MF_ERR_NOTFOUND, @extended, "")
	If $aInfo[0] <> "Audio" Then Return SetError($MF_ERR_FORMAT, 0, "")
	Local $pReader = $aMF_Handle[$i][$MF_H_READER]
	Local $iReal = __MF_ResolveStream($pReader, $iStream)
	If $iReal < 0 Then Return SetError($MF_ERR_NOTFOUND, 0, "")
	Local $tM = DllStructCreate("ptr")
	Local $r = DllCallAddress("long:stdcall", __MF_Slot($pReader, $R_GetNativeMediaType), "ptr", $pReader, "dword", Int($iReal), _
			"dword", 0, "ptr", DllStructGetPtr($tM))
	Local $e = @error
	$iMF_LastHR = __MF_HR($r)
	If $e Then Return SetError($MF_ERR_CALL, $e, "")
	If $iMF_LastHR <> 0 Then Return SetError($MF_ERR_HRESULT, $iMF_LastHR, "")
	Local $pT = DllStructGetData($tM, 1)
	Local $aOut[7] = [0, 0, 0, 0, 0, 0, $aInfo[1]]
	__MF_AttGetU32($pT, $sMF_MT_AUDIO_NUM_CHANNELS, $aOut[0])
	__MF_AttGetU32($pT, $sMF_MT_AUDIO_SAMPLES_PER_SECOND, $aOut[1])
	__MF_AttGetU32($pT, $sMF_MT_AUDIO_BITS_PER_SAMPLE, $aOut[2])
	__MF_AttGetU32($pT, $sMF_MT_AUDIO_BLOCK_ALIGNMENT, $aOut[3])
	__MF_AttGetU32($pT, $sMF_MT_AUDIO_AVG_BYTES_PER_SECOND, $aOut[4])
	__MF_AttGetU32($pT, $sMF_MT_SAMPLE_SIZE, $aOut[5])
	__MF_Release($pT)
	Return $aOut
EndFunc   ;==>_MF_AudioInfo

; #INTERNAL_USE_ONLY# ====================================================================================================================
; Name ..........: __MF_SetAudioLinear
; Description ...: Requests linear audio (16-bit PCM) on an audio stream. The audio equivalent of video NV12:
;                  the AAC decoder inserts itself WITHOUT any creation attribute.
; Syntax ........: _MF_SetPCM($h[, $iStream = $MF_STREAM_FIRST_AUDIO])
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
;                  $iStream - Real index or $MF_STREAM_FIRST_AUDIO. If the requested index is not an audio stream, the
;                  library falls back to the first audio stream of the file. Default: the first audio stream.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_NOTFOUND / $MF_ERR_FORMAT / $MF_ERR_CALL /
;                  $MF_ERR_HRESULT.
; Author ........: Numeric1
; Related .......: _MF_SetFormat, _MF_AudioInfo, _MF_ExtractWAV
; ===============================================================================================================================
Func __MF_SetAudioLinear($h, $iStream, $bFloat, $iForceBits = 0)
	Local $sName = $bFloat ? "Float32" : "PCM"
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, 0)
	Local $aInfo = _MF_StreamInfo($h, $iStream)
	If Not IsArray($aInfo) Or $aInfo[0] <> "Audio" Then
		$iStream = $MF_STREAM_FIRST_AUDIO
		$aInfo = _MF_StreamInfo($h, $iStream)
		If Not IsArray($aInfo) Then Return SetError($MF_ERR_FORMAT, @extended, 0)
	EndIf
	Local $aA = _MF_AudioInfo($h, $iStream)
	If Not IsArray($aA) Then Return SetError($MF_ERR_FORMAT, @extended, 0)

	; the container may announce 0 or 1 where the decoder returns 16 bits: fallback values
	Local $iCh = $aA[0]
	If $iCh <= 0 Or $iCh > 8 Then $iCh = 2
	Local $iFreq = $aA[1]
	If $iFreq <= 0 Then $iFreq = 48000
	Local $iBits = $aA[2]
	If $bFloat Then
		$iBits = 32 ; IEEE float samples are always 32-bit
	ElseIf $iForceBits = 8 Or $iForceBits = 16 Or $iForceBits = 24 Or $iForceBits = 32 Then
		$iBits = $iForceBits ; explicit request (the AAC encoder only takes 16-bit PCM)
	ElseIf $iBits <> 16 And $iBits <> 8 And $iBits <> 24 And $iBits <> 32 Then
		$iBits = 16
	EndIf
	Local $iBlock = Int($iCh * $iBits / 8)

	Local $pReader = $aMF_Handle[$i][$MF_H_READER]
	Local $iReal = __MF_ResolveStream($pReader, $iStream)
	If $iReal < 0 Then Return SetError($MF_ERR_NOTFOUND, 0, 0)

	Local $pMT = 0
	Local $iHR = __MF_CreateMediaType($pMT)
	If $iHR <> 0 Then Return SetError($MF_ERR_HRESULT, $iHR, 0)
	__MF_AttSetGUID($pMT, $sMF_MT_MAJOR_TYPE, $sMFMediaType_Audio)
	__MF_AttSetGUID($pMT, $sMF_MT_SUBTYPE, $bFloat ? $sMFAudioFormat_Float : $sMFAudioFormat_PCM)
	__MF_AttSetU32($pMT, $sMF_MT_AUDIO_NUM_CHANNELS, $iCh)
	__MF_AttSetU32($pMT, $sMF_MT_AUDIO_SAMPLES_PER_SECOND, $iFreq)
	__MF_AttSetU32($pMT, $sMF_MT_AUDIO_BITS_PER_SAMPLE, $iBits)
	__MF_AttSetU32($pMT, $sMF_MT_AUDIO_BLOCK_ALIGNMENT, $iBlock)
	__MF_AttSetU32($pMT, $sMF_MT_AUDIO_AVG_BYTES_PER_SECOND, $iFreq * $iBlock)

	Local $r7 = DllCallAddress("long:stdcall", __MF_Slot($pReader, $R_SetCurrentMediaType), "ptr", $pReader, _
			"dword", Int($iReal), "ptr", 0, "ptr", $pMT)
	Local $e7 = @error
	$iMF_LastHR = __MF_HR($r7)
	__MF_Release($pMT)
	If $e7 Then
		__MF_ErrCode($e7, "IMFSourceReader::SetCurrentMediaType")
		Return SetError($MF_ERR_CALL, $e7, 0)
	EndIf
	If $iMF_LastHR <> 0 Then Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)

	__MF_DropFrame($i)
	__MF_RsSet($i, $iReal, $sName, 0, 0, $iBlock, $iBlock, $iCh, $iFreq, $iBits)
	$aMF_Handle[$i][$MF_H_FOURCC] = $sName
	$aMF_Handle[$i][$MF_H_STREAM] = $iReal
	$aMF_Handle[$i][$MF_H_WIDTH] = 0
	$aMF_Handle[$i][$MF_H_HEIGHT] = 0
	$aMF_Handle[$i][$MF_H_STRIDE] = $iBlock
	$aMF_Handle[$i][$MF_H_CHANNELS] = $iCh
	$aMF_Handle[$i][$MF_H_RATE] = $iFreq
	$aMF_Handle[$i][$MF_H_BITS] = $iBits
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>__MF_SetAudioLinear

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_SetPCM
; Description ...: Requests linear audio (16-bit PCM) on an audio stream. The audio equivalent of video NV12:
;                  the AAC decoder inserts itself WITHOUT any creation attribute.
; Syntax ........: _MF_SetPCM($h[, $iStream = $MF_STREAM_FIRST_AUDIO])
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
;                  $iStream - Audio target stream. Default: the first audio stream.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_FORMAT / $MF_ERR_NOTFOUND /
;                  $MF_ERR_CALL / $MF_ERR_HRESULT.
; Author ........: Numeric1
; Remarks .......: The container may announce 0 or 1 where the decoder returns 16 bits: the library falls
;                  back to sane values. After the call, _MF_AudioInfo gives the RETAINED geometry.
; Related .......: _MF_SetFloat32, _MF_AudioInfo, _MF_ExtractWAV
; ===============================================================================================================================
Func _MF_SetPCM($h, $iStream = $MF_STREAM_FIRST_AUDIO, $iBits = 0)
	Local $r = __MF_SetAudioLinear($h, $iStream, False, $iBits)
	Local $e = @error, $x = @extended
	Return SetError($e, $x, $r)
EndFunc   ;==>_MF_SetPCM

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_SetFloat32
; Description ...: Requests 32-bit IEEE float audio on an audio stream (MFAudioFormat_Float).
; Syntax ........: _MF_SetFloat32($h[, $iStream = $MF_STREAM_FIRST_AUDIO])
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
;                  $iStream - Audio target stream. Default: the first audio stream.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_FORMAT / $MF_ERR_NOTFOUND /
;                  $MF_ERR_CALL / $MF_ERR_HRESULT.
; Author ........: Numeric1
; Remarks .......: Used when the decoder exposes float samples (many lossless or high-resolution
;                  sources). _MF_ExtractWAV then writes a WAV with format tag 3, not 1.
; Related .......: _MF_SetPCM, _MF_AudioInfo, _MF_ExtractWAV
; ===============================================================================================================================
Func _MF_SetFloat32($h, $iStream = $MF_STREAM_FIRST_AUDIO)
	Local $r = __MF_SetAudioLinear($h, $iStream, True)
	Local $e = @error, $x = @extended
	Return SetError($e, $x, $r)
EndFunc   ;==>_MF_SetFloat32

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_ExtractWAV
; Description ...: Writes the whole audio track of an open file as PCM WAV, with no dependency: the bytes coming out of
;                  the Media Foundation decoder are placed as-is into the file, zero copy.
; Syntax ........: _MF_ExtractWAV($h, $sFile[, $iStream = $MF_STREAM_FIRST_AUDIO])
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
;                  $sFile - Path of the .wav to create (overwritten if it exists).
;                  $iStream - Audio target stream. Ignored if the handle is already in PCM. Default: the first audio
;                  stream.
; Return values .: Success: the number of PCM bytes written.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_FILE (read _MF_LastWinError) / $MF_ERR_EOF
;                  (no byte) / $MF_ERR_FORMAT (audio refused; @extended = the inner error).
; Author ........: Numeric1
; Remarks .......: The track starts from the CURRENT position: call _MF_Seek($h, 0) before extracting everything.
;                  RF64 (ds64 with 64-bit sizes) is selected when the announced duration does not fit the RIFF
;                  32-bit limit. All-zero PCM blocks are written as sparse holes on a volume that allows it
;                  (NTFS), so a silent track costs no disk space. The destination is written in a temporary
;                  file and replaced atomically at the end: a failure leaves the previous file intact. If the
;                  duration was not announced and the RIFF limit is crossed anyway, the call fails with
;                  $MF_ERR_CAPACITY instead of writing a lying header.
; Related .......: _MF_SetPCM, _MF_Seek, _MF_LastWinError
; ===============================================================================================================================
Func _MF_ExtractWAV($h, $sFile, $iStream = $MF_STREAM_FIRST_AUDIO)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, 0)
	If $sFile = "" Then Return SetError($MF_ERR_ARG, 0, 0)

	If Not __MF_FourccIs($aMF_Handle[$i][$MF_H_FOURCC], "PCM") And Not __MF_FourccIs($aMF_Handle[$i][$MF_H_FOURCC], "Float32") Then
		If Not _MF_SetPCM($h, $iStream) Then
			Local $eS = @error
			Return SetError($MF_ERR_FORMAT, $eS, 0)
		EndIf
		$iStream = $aMF_Handle[$i][$MF_H_STREAM]
	EndIf

	Local $iCh = $aMF_Handle[$i][$MF_H_CHANNELS]
	Local $iFreq = $aMF_Handle[$i][$MF_H_RATE]
	Local $iBits = $aMF_Handle[$i][$MF_H_BITS]
	Local $iBlock = $aMF_Handle[$i][$MF_H_STRIDE]
	If $iCh <= 0 Or $iFreq <= 0 Or $iBits <= 0 Or $iBlock <= 0 Then Return SetError($MF_ERR_FORMAT, 0, 0)
	Local $iTag = __MF_FourccIs($aMF_Handle[$i][$MF_H_FOURCC], "Float32") ? 3 : 1

	; RF64 is chosen from the announced duration: the exact PCM size is only known at the end.
	Local $fDur = _MF_Duration($h)
	Local $iEstimate = 0
	If @error = $MF_ERR_NONE And $fDur > 0 Then $iEstimate = $fDur * $iFreq * $iBlock
	Local $bRf64 = ($iEstimate + 80 > 4294967259) ; 0xFFFFFFFF is -1 in AutoIt: compare the positive number

	Local $tHead = DllStructCreate("byte[80]")
	Local $iHead = __MF_WavHeader($tHead, $iCh, $iFreq, $iBits, $iBlock, 0, $bRf64, $iTag)

	; Atomic output: the destination is only replaced once the whole WAV is written.
	Local $sTemp = ""
	Local $hF = __MF_AtomicBegin($sFile, $sTemp)
	If $hF = -1 Then Return SetError($MF_ERR_FILE, 0, 0)
	__MF_FileMakeSparse($hF)

	Local $tBuffer = DllStructCreate("byte[1048576]")
	Local $pBuffer = DllStructGetPtr($tBuffer)
	Local $tZero = DllStructCreate("byte[1048576]")
	Local $pZero = DllStructGetPtr($tZero)
	Local $iBuffered = 0, $iTotal = 0, $iBad = $MF_ERR_NONE
	If __MF_FileWrite($hF, DllStructGetPtr($tHead), $iHead) Then
		While 1
			If Not _MF_ReadSample($h, $iStream) Then
				If @error <> $MF_ERR_EOF Then $iBad = @error
				ExitLoop
			EndIf
			Local $iCount = $aMF_Handle[$i][$MF_H_LEN]
			If $iCount > 0 Then
				If Not $bRf64 And $iTotal + $iCount > 4294967259 Then
					$iBad = $MF_ERR_CAPACITY ; the announced duration was wrong: RIFF cannot hold it
					ExitLoop
				EndIf
				If $iCount > 1048576 Then
					If $iBuffered > 0 Then
						If Not __MF_FileWriteSparse($hF, $pBuffer, $pZero, $iBuffered, $iHead + $iTotal - $iBuffered) Then
							$iBad = $MF_ERR_FILE
							ExitLoop
						EndIf
						$iBuffered = 0
					EndIf
					If Not __MF_FileWriteSparse($hF, $aMF_Handle[$i][$MF_H_PTR], $pZero, $iCount, $iHead + $iTotal) Then
						$iBad = $MF_ERR_FILE
						ExitLoop
					EndIf
				Else
					If $iBuffered + $iCount > 1048576 Then
						If Not __MF_FileWriteSparse($hF, $pBuffer, $pZero, $iBuffered, $iHead + $iTotal - $iBuffered) Then
							$iBad = $MF_ERR_FILE
							ExitLoop
						EndIf
						$iBuffered = 0
					EndIf
					__MF_MoveBytes($pBuffer + $iBuffered, $aMF_Handle[$i][$MF_H_PTR], $iCount)
					$iBuffered += $iCount
				EndIf
				$iTotal += $iCount
			EndIf
		WEnd
		If $iBad = $MF_ERR_NONE And $iBuffered > 0 Then
			If Not __MF_FileWriteSparse($hF, $pBuffer, $pZero, $iBuffered, $iHead + $iTotal - $iBuffered) Then $iBad = $MF_ERR_FILE
		EndIf
	Else
		$iBad = $MF_ERR_FILE
	EndIf

	If $iBad = $MF_ERR_NONE And $iTotal > 0 Then
		__MF_WavHeader($tHead, $iCh, $iFreq, $iBits, $iBlock, $iTotal, $bRf64, $iTag)
		If Not (__MF_FileSeek($hF, 0) And __MF_FileWrite($hF, DllStructGetPtr($tHead), $iHead)) Then $iBad = $MF_ERR_FILE
	EndIf
	__MF_FileClose($hF)

	If $iBad <> $MF_ERR_NONE Or $iTotal = 0 Then
		__MF_AtomicAbort($sTemp)
		If $iBad = $MF_ERR_NONE Then $iBad = $MF_ERR_EOF
		Return SetError($iBad, 0, 0)
	EndIf
	If Not __MF_AtomicCommit($sTemp, $sFile) Then
		__MF_AtomicAbort($sTemp)
		Return SetError($MF_ERR_FILE, 0, 0)
	EndIf
	Return SetError($MF_ERR_NONE, 0, $iTotal)
EndFunc   ;==>_MF_ExtractWAV

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_ReadSample
; Description ...: Reads one sample, makes it contiguous and locks it. The bytes stay available until the next call: the
;                  library copies nothing, which is what makes 2 MB frames usable.
; Syntax ........: _MF_ReadSample($h[, $iStream = $MF_STREAM_AUTO])
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
;                  $iStream - Index or $MF_STREAM_* constant. Default: $MF_STREAM_AUTO, the stream chosen by
;                  _MF_SetFormat.
; Return values .: Success: 1, a sample was returned.
;                  Failure: 0 at end of stream or on failure, with @error set to $MF_ERR_HANDLE / $MF_ERR_CALL /
;                  $MF_ERR_HRESULT / $MF_ERR_EOF.
;                  Flag 0x20 on the first sample after _MF_SetFormat is normal.
; Author ........: Numeric1
; Related .......: _MF_SampleInfo, _MF_CopySample, _MF_ReadSampleAsync
; ===============================================================================================================================
Func _MF_ReadSample($h, $iStream = $MF_STREAM_AUTO, $iControlFlags = 0)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, 0)
	$iControlFlags = Int($iControlFlags)
	If $iControlFlags <> 0 And $iControlFlags <> $MF_CONTROLF_DRAIN Then Return SetError($MF_ERR_ARG, 0, 0)
	If $iStream = $MF_STREAM_AUTO Then
		$iStream = $aMF_Handle[$i][$MF_H_STREAM]
		; -1 = no format set. The REAL index 0 is a legitimate stream: a "<= 0" test would send the read
		; to the video stream instead of the audio one.
		If $iStream = $MF_STREAM_AUTO Or $iStream < 0 Then $iStream = $MF_STREAM_FIRST_VIDEO
	EndIf
	__MF_DropFrame($i)

	; SIX parameters: pdwActualStreamIndex AND pdwStreamFlags are two distinct outputs
	Local $pRead = $aMF_Handle[$i][$MF_H_READER]
	Local $pFn = __MF_Slot($pRead, $R_ReadSample)
	If $pFn = 0 Then Return SetError($MF_ERR_CALL, 0, 0)
	Local $tReel = DllStructCreate("dword"), $tFl = DllStructCreate("dword")
	Local $tTs = DllStructCreate("int64"), $tSamp = DllStructCreate("ptr")
	Local $r9 = DllCallAddress("long:stdcall", $pFn, "ptr", $pRead, "dword", Int($iStream), "dword", $iControlFlags, _
			"ptr", DllStructGetPtr($tReel), "ptr", DllStructGetPtr($tFl), "ptr", DllStructGetPtr($tTs), "ptr", DllStructGetPtr($tSamp))
	Local $e9 = @error
	$iMF_LastHR = __MF_HR($r9)
	If $e9 Then
		__MF_ErrCode($e9, "IMFSourceReader::ReadSample")
		Return SetError($MF_ERR_CALL, $e9, 0)
	EndIf
	$aMF_Handle[$i][$MF_H_FLAGS] = DllStructGetData($tFl, 1)
	$aMF_Handle[$i][$MF_H_TS] = DllStructGetData($tTs, 1)
	Local $iReal = DllStructGetData($tReel, 1)
	$aMF_Handle[$i][$MF_H_STREAM] = $iReal
	If $iMF_LastHR <> 0 Then Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)

	; Drain: the reader only returns what is already queued. No sample left means drained (or the real end).
	If $iControlFlags = $MF_CONTROLF_DRAIN And DllStructGetData($tSamp, 1) = 0 Then
		If BitAND($aMF_Handle[$i][$MF_H_FLAGS], $MF_READERF_ENDOFSTREAM) Then Return SetError($MF_ERR_EOF, 0, 0)
		Return SetError($MF_ERR_DRAINED, 0, 0)
	EndIf

	Local $iFlags = $aMF_Handle[$i][$MF_H_FLAGS]
	If BitAND($iFlags, $MF_READERF_ERROR) Then
		If $iMF_LastHR = 0 Then $iMF_LastHR = $MF_HR_E_FAIL
		Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)
	EndIf
	; 0.3.0: the current type is tracked PER STREAM. It is (re)read when the reader announces a change, or when that
	; stream has no known format yet (reading a stream never configured by _MF_SetFormat).
	If $iReal >= 0 And $iReal < $MF_RS_MAX Then
		If BitAND($iFlags, $MF_READERF_NATIVEMEDIATYPECHANGED) Or BitAND($iFlags, $MF_READERF_CURRENTMEDIATYPECHANGED) _
				Or Not $aMF_RStream[$i][$iReal][$MF_RS_SET] Then
			__MF_RefreshType($i, $iReal)
		EndIf
	EndIf

	Local $bRet = __MF_LockSample($i, DllStructGetData($tSamp, 1))
	Local $eRet = @error, $xRet = @extended
	Return SetError($eRet, $xRet, $bRet)
EndFunc   ;==>_MF_ReadSample

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_SampleInfo
; Description ...: State of the last read.
; Syntax ........: _MF_SampleInfo($h)
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
; Return values .: Success: array [address, size, timestamp 100 ns, flags, fourcc, width, height, stride], indexable by
;                  $MF_SAMPLE_*.
;                  Failure: "" if the handle is invalid, with @error set to $MF_ERR_HANDLE.
; Author ........: Numeric1
; Related .......: _MF_ReadSample, _MF_CopySample
; ===============================================================================================================================
Func _MF_SampleInfo($h)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, "")
	Local $aOut[8]
	$aOut[0] = $aMF_Handle[$i][$MF_H_PTR]
	$aOut[1] = $aMF_Handle[$i][$MF_H_LEN]
	$aOut[2] = $aMF_Handle[$i][$MF_H_TS]
	$aOut[3] = $aMF_Handle[$i][$MF_H_FLAGS]
	; 0.3.0: the returned format is that of the stream REALLY read, not that of the last _MF_SetFormat.
	Local $iReal = $aMF_Handle[$i][$MF_H_STREAM]
	If $iReal >= 0 And $iReal < $MF_RS_MAX And $aMF_RStream[$i][$iReal][$MF_RS_SET] Then
		$aOut[4] = $aMF_RStream[$i][$iReal][$MF_RS_FOURCC]
		$aOut[5] = $aMF_RStream[$i][$iReal][$MF_RS_WIDTH]
		$aOut[6] = $aMF_RStream[$i][$iReal][$MF_RS_HEIGHT]
		$aOut[7] = $aMF_RStream[$i][$iReal][$MF_RS_STRIDE]
	Else
		$aOut[4] = $aMF_Handle[$i][$MF_H_FOURCC]
		$aOut[5] = $aMF_Handle[$i][$MF_H_WIDTH]
		$aOut[6] = $aMF_Handle[$i][$MF_H_HEIGHT]
		$aOut[7] = $aMF_Handle[$i][$MF_H_STRIDE]
	EndIf
	Return $aOut
EndFunc   ;==>_MF_SampleInfo

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_CopySample
; Description ...: Copies the bytes of the last sample into a structure created by the caller.
; Syntax ........: _MF_CopySample($h, $tBuffer)
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
;                  $tBuffer - DllStructCreate("byte[" & $n & "]") with $n >= the size returned by _MF_SampleInfo.
; Return values .: Success: the number of bytes copied.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_ARG (buffer too small) / $MF_ERR_STATE
;                  (nothing to copy).
; Author ........: Numeric1
; Related .......: _MF_SampleInfo, _MF_ReadSample
; ===============================================================================================================================
Func _MF_CopySample($h, $tBuffer)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, 0)
	If $aMF_Handle[$i][$MF_H_PTR] = 0 Or $aMF_Handle[$i][$MF_H_LEN] = 0 Then Return SetError($MF_ERR_STATE, 0, 0)
	If DllStructGetSize($tBuffer) < $aMF_Handle[$i][$MF_H_LEN] Then Return SetError($MF_ERR_ARG, 0, 0)
	__MF_MoveBytes(DllStructGetPtr($tBuffer), $aMF_Handle[$i][$MF_H_PTR], $aMF_Handle[$i][$MF_H_LEN])
	Return $aMF_Handle[$i][$MF_H_LEN]
EndFunc   ;==>_MF_CopySample

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_IsKeyFrame
; Description ...: Tells whether the LAST sample read is a keyframe (non-zero MFSampleExtension_CleanPoint).
; Syntax ........: _MF_IsKeyFrame($h)
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
; Return values .: Success: 1 if the sample is a keyframe, 0 if not (attribute absent or zero).
;                  Failure: -1, with @error set to $MF_ERR_HANDLE / $MF_ERR_STATE (no sample) / $MF_ERR_CALL /
;                  $MF_ERR_HRESULT.
; Author ........: Numeric1
; Remarks .......: On the synthetic clip: the first sample of the H.264 bitstream carries CleanPoint=1, the
;                  next ones return MF_E_ATTRIBUTENOTFOUND (0xC00D36E6), hence 0. On pixels already decoded by the video
;                  processor the attribute is present and equals 1 on every frame: the question only makes sense on the
;                  bitstream (no format requested, or "H264").
; Related .......: _MF_ReadSample
; ===============================================================================================================================
Func _MF_IsKeyFrame($h)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, -1)
	Local $pS = $aMF_Handle[$i][$MF_H_SAMPLE]
	If $pS = 0 Then Return SetError($MF_ERR_STATE, 0, -1)
	Local $iV = 0
	Local $iHR = __MF_AttGetU32($pS, $sMFSampleExtension_CleanPoint, $iV)
	If $iHR = $MF_HR_MF_E_ATTRIBUTENOTFOUND Then Return 0
	If $iHR = $MF_HR_E_FAIL Then Return SetError($MF_ERR_CALL, 0, -1)
	If $iHR <> 0 Then
		$iMF_LastHR = $iHR
		Return SetError($MF_ERR_HRESULT, $iHR, -1)
	EndIf
	Return ($iV <> 0) ? 1 : 0
EndFunc   ;==>_MF_IsKeyFrame

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_Duration
; Description ...: File duration in seconds (MF_PD_DURATION).
; Syntax ........: _MF_Duration($h)
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
; Return values .: Success: the duration in seconds, a double >= 0.
;                  Failure: -1, with @error set to $MF_ERR_HANDLE / $MF_ERR_CALL / $MF_ERR_HRESULT.
; Author ........: Numeric1
; Remarks .......: The attribute is GLOBAL: index $MF_STREAM_INVALID (0xFFFFFFFF). With ALL the
;                  reader answers 0xC00D36B3, with a real index 0xC00D36E6, and only 0xFFFFFFFF returns S_OK with a
;                  PROPVARIANT vt=21 (VT_UI8). The union LANDS at offset 8.
; Related .......: _MF_Seek
; ===============================================================================================================================
Func _MF_Duration($h)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, -1)
	Local $pFn = __MF_Slot($aMF_Handle[$i][$MF_H_READER], $R_GetPresentationAttribute)
	If $pFn = 0 Then Return SetError($MF_ERR_CALL, 0, -1)
	; output PROPVARIANT: word vt + three reserved words + union at offset 8. 24 bytes to be safe.
	Local $tPV = DllStructCreate("word vt; word r1; word r2; word r3; int64 val; dword extra")
	DllStructSetData($tPV, "vt", 0)
	Local $tKey = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tKey, $sMF_PD_DURATION)
	Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $aMF_Handle[$i][$MF_H_READER], "dword", $MF_STREAM_INVALID, _
			"ptr", DllStructGetPtr($tKey), "ptr", DllStructGetPtr($tPV))
	Local $e = @error
	$iMF_LastHR = __MF_HR($r)
	If $e Then
		__MF_ErrCode($e, "IMFSourceReader::GetPresentationAttribute")
		Return SetError($MF_ERR_CALL, $e, -1)
	EndIf
	Local $iVal = -1
	If $iMF_LastHR = 0 Then
		; read as two dwords: AutoIt does not shift 64 bits
		Local $tPair = DllStructCreate("dword Lo; dword Hi", DllStructGetPtr($tPV) + 8)
		$iVal = DllStructGetData($tPair, "Hi") * 4294967296 + DllStructGetData($tPair, "Lo")
		If DllStructGetData($tPV, "vt") <> $iVT_I8 And DllStructGetData($tPV, "vt") <> $iVT_UI8 Then $iVal = -1
	EndIf
	DllCall("oleaut32.dll", "long:stdcall", "PropVariantClear", "ptr", DllStructGetPtr($tPV))
	If $iMF_LastHR <> 0 Then Return SetError($MF_ERR_HRESULT, $iMF_LastHR, -1)
	If $iVal < 0 Then Return SetError($MF_ERR_HRESULT, $MF_HR_E_FAIL, -1)
	Return $iVal / 10000000
EndFunc   ;==>_MF_Duration

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_Seek
; Description ...: Positions playback on a given second of the file.
; Syntax ........: _MF_Seek($h, $fSeconds)
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
;                  $fSeconds - Target position in seconds.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_CALL / $MF_ERR_HRESULT.
; Author ........: Numeric1
; Remarks .......: The reader lands on the KEYFRAME that precedes. Asked for 12 s on a 10 s GOP clip, the
;                  first sample returns at 10.000 s. On the synthetic clip, which has only one keyframe,
;                  every seek returns the first frame: that is consistent, not a library bug. The PROPVARIANT uses VT_I8
;                  internally (VT_UI8 returns 0x80070057 E_INVALIDARG in bitstream mode).
; Related .......: _MF_Duration, _MF_Flush, _MF_ReadSample
; ===============================================================================================================================
Func _MF_Seek($h, $fSeconds)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, 0)
	__MF_DropFrame($i)
	Local $pFn = __MF_Slot($aMF_Handle[$i][$MF_H_READER], $R_SetCurrentPosition)
	If $pFn = 0 Then Return SetError($MF_ERR_CALL, 0, 0)
	Local $tPV = DllStructCreate("word vt; word r1; word r2; word r3; int64 val")
	DllStructSetData($tPV, "vt", $iVT_I8)
	DllStructSetData($tPV, "val", Int($fSeconds * 10000000))
	Local $tGuid = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tGuid, $sGUID_NULL)
	Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $aMF_Handle[$i][$MF_H_READER], _
			"ptr", DllStructGetPtr($tGuid), "ptr", DllStructGetPtr($tPV))
	Local $e = @error
	$iMF_LastHR = __MF_HR($r)
	If $e Then
		__MF_ErrCode($e, "IMFSourceReader::SetCurrentPosition")
		Return SetError($MF_ERR_CALL, $e, 0)
	EndIf
	If $iMF_LastHR <> 0 Then Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_Seek

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_Flush
; Description ...: Drops the pending samples of the reader (IMFSourceReader::Flush).
; Syntax ........: _MF_Flush($h)
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_CALL / $MF_ERR_HRESULT.
; Author ........: Numeric1
; Remarks .......: Flush changes neither the position nor the current types. The sample locked by the last read is
;                  returned before the call, as for any new read.
; Related .......: _MF_Seek, _MF_ReadSample
; ===============================================================================================================================
Func _MF_Flush($h)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, 0)
	__MF_DropFrame($i)
	Local $pFn = __MF_Slot($aMF_Handle[$i][$MF_H_READER], $R_Flush)
	If $pFn = 0 Then Return SetError($MF_ERR_CALL, 0, 0)
	Local $r = DllCallAddress($pFn, "long:stdcall", "ptr", $aMF_Handle[$i][$MF_H_READER])
	Local $iHR = __MF_HR($r)
	Local $e = @error
	If $e Then
		__MF_ErrCode($e, "IMFSourceReader::Flush")
		Return SetError($MF_ERR_CALL, $e, 0)
	EndIf
	If $iHR <> 0 Then Return SetError($MF_ERR_HRESULT, $iHR, 0)
	$aMF_Handle[$i][$MF_H_FLAGS] = 0
	$aMF_Handle[$i][$MF_H_TS] = 0
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_Flush

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_ReleaseSample
; Description ...: Unlocks and releases the sample kept by the last read, immediately.
; Syntax ........: _MF_ReleaseSample($h)
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_THREAD.
; Author ........: Numeric1
; Remarks .......: The next read does it anyway; the call exists for long-lived scripts that keep a
;                  reader open between bursts and want the buffer back at once.
; Related .......: _MF_ReadSample, _MF_Close
; ===============================================================================================================================
Func _MF_ReleaseSample($h)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, 0)
	__MF_DropFrame($i)
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_ReleaseSample

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_Drain
; Description ...: Empties what the reader has already queued, without decoding anything new
;                  (ReadSample with $MF_CONTROLF_DRAIN).
; Syntax ........: _MF_Drain($h[, $iStream = $MF_STREAM_ANY])
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
;                  $iStream - Real stream index or $MF_STREAM_* selector. Default: any stream.
; Return values .: Success: the number of samples drained.
;                  Failure: -1, with @error set to $MF_ERR_HANDLE / $MF_ERR_NOTFOUND / $MF_ERR_CALL /
;                  $MF_ERR_HRESULT. An end of stream or an empty queue is a success with a count.
; Author ........: Numeric1
; Remarks .......: Each drained sample is released as soon as it is counted. Unlike _MF_Flush, the
;                  samples are read (and their timestamps tracked) before being dropped.
; Related .......: _MF_Flush, _MF_ReadSample
; ===============================================================================================================================
Func _MF_Drain($h, $iStream = $MF_STREAM_ANY)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, -1)
	Local $iCount = 0
	While 1
		Local $bRead = _MF_ReadSample($h, $iStream, $MF_CONTROLF_DRAIN)
		Local $eRead = @error
		If Not $bRead Then
			If $eRead = $MF_ERR_EOF Or $eRead = $MF_ERR_DRAINED Then Return SetError($MF_ERR_NONE, 0, $iCount)
			Return SetError($eRead, @extended, -1)
		EndIf
		$iCount += 1
	WEnd
EndFunc   ;==>_MF_Drain

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_OpenAsync
; Description ...: Opens a media file with an ASYNCHRONOUS reader: ReadSample returns at once and the result arrives
;                  through an IMFSourceReaderCallback object built by the library.
; Syntax ........: _MF_OpenAsync($sFile[, $iFlags = $MF_OPEN_NONE])
; Parameters ....: $sFile - Local path of the media file.
;                  $iFlags - Combination of $MF_OPEN_*. Default: $MF_OPEN_NONE.
; Return values .: Success: opaque handle.
;                  Failure: 0, with @error set to $MF_ERR_NOTFOUND / $MF_ERR_FULL / $MF_ERR_CALL / $MF_ERR_HRESULT.
; Author ........: Numeric1
; Remarks .......: Use _MF_ReadSampleAsync then _MF_WaitSample. The callbacks run on Media Foundation worker threads:
;                  they only write to native memory and signal an event, never touch the handle table.
; Related .......: _MF_Open, _MF_ReadSampleAsync, _MF_WaitSample
; ===============================================================================================================================
Func _MF_OpenAsync($sFile, $iFlags = $MF_OPEN_NONE)
	; AutoIt resets @error/@extended on "Return Func()": capture them explicitly, or the documented contract is lost.
	Local $h = _MF_Open($sFile, $iFlags, True)
	Local $iE = @error, $iX = @extended
	Return SetError($iE, $iX, $h)
EndFunc   ;==>_MF_OpenAsync

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_ReadSampleAsync
; Description ...: Requests one sample on an asynchronous reader (IMFSourceReader::ReadSample, async mode).
; Syntax ........: _MF_ReadSampleAsync($h[, $iStream = $MF_STREAM_AUTO])
; Parameters ....: $h - Handle returned by _MF_OpenAsync.
;                  $iStream - Stream, or $MF_STREAM_AUTO for the chosen stream. Default: $MF_STREAM_AUTO.
; Return values .: Success: 1, the request was accepted.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_STATE (not an asynchronous reader) /
;                  $MF_ERR_CALL / $MF_ERR_HRESULT.
; Author ........: Numeric1
; Remarks .......: The result is collected with _MF_WaitSample.
; Related .......: _MF_OpenAsync, _MF_WaitSample
; ===============================================================================================================================
Func _MF_ReadSampleAsync($h, $iStream = $MF_STREAM_AUTO)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, 0)
	If Not $aMF_Handle[$i][$MF_H_ASYNC] Then Return SetError($MF_ERR_STATE, 0, 0)
	If $iStream = $MF_STREAM_AUTO Then
		$iStream = $aMF_Handle[$i][$MF_H_STREAM]
		If $iStream = $MF_STREAM_AUTO Or $iStream < 0 Then $iStream = $MF_STREAM_FIRST_VIDEO
	EndIf
	__MF_DropFrame($i)
	Local $pFn = __MF_Slot($aMF_Handle[$i][$MF_H_READER], $R_ReadSample)
	If $pFn = 0 Then Return SetError($MF_ERR_CALL, 0, 0)
	; async mode: MF wants NULL for every output parameter
	Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $aMF_Handle[$i][$MF_H_READER], "dword", Int($iStream), _
			"dword", 0, "ptr", 0, "ptr", 0, "ptr", 0, "ptr", 0)
	Local $e = @error
	$iMF_LastHR = __MF_HR($r)
	If $e Then
		__MF_ErrCode($e, "IMFSourceReader::ReadSample")
		Return SetError($MF_ERR_CALL, $e, 0)
	EndIf
	If $iMF_LastHR <> 0 Then Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_ReadSampleAsync

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_WaitSample
; Description ...: Waits for the callback of _MF_ReadSampleAsync and locks the received sample.
; Syntax ........: _MF_WaitSample($h[, $iTimeoutMs = 5000])
; Parameters ....: $h - Asynchronous reader handle.
;                  $iTimeoutMs - Maximum wait in milliseconds. Default: 5000.
; Return values .: Success: 1, with a locked sample (see _MF_SampleInfo).
;                  Failure: 0 at end of stream (@error = $MF_ERR_EOF), on timeout (@error = $MF_ERR_STATE) or on failure
;                  (@error = $MF_ERR_*).
; Author ........: Numeric1
; Remarks .......: The wait blocks this thread; the callback runs on an MF worker thread and only fills native memory.
; Related .......: _MF_ReadSampleAsync, _MF_SampleInfo
; ===============================================================================================================================
Func _MF_WaitSample($h, $iTimeoutMs = 5000)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, 0)
	If Not $aMF_Handle[$i][$MF_H_ASYNC] Then Return SetError($MF_ERR_STATE, 0, 0)
	Local $w = DllCall("kernel32.dll", "dword", "WaitForSingleObject", "handle", $aMF_AsyncEvent[$i], "dword", $iTimeoutMs)
	If @error Then Return SetError($MF_ERR_CALL, @error, 0)
	If $w[0] <> 0 Then Return SetError($MF_ERR_STATE, 0, 0) ; timeout
	Local $iHr = DllStructGetData($tMF_AsyncState, "hr", $i + 1)
	Local $iStream = DllStructGetData($tMF_AsyncState, "stream", $i + 1)
	Local $iFlags = DllStructGetData($tMF_AsyncState, "flags", $i + 1)
	Local $iTs = DllStructGetData($tMF_AsyncState, "ts", $i + 1)
	Local $pSample = DllStructGetData($tMF_AsyncState, "sample", $i + 1)
	DllStructSetData($tMF_AsyncState, "sample", 0, $i + 1)
	$aMF_Handle[$i][$MF_H_FLAGS] = $iFlags
	$aMF_Handle[$i][$MF_H_TS] = $iTs
	$aMF_Handle[$i][$MF_H_STREAM] = $iStream
	If $iHr <> 0 Then Return SetError($MF_ERR_HRESULT, $iHr, 0)
	If $pSample = 0 Then
		If BitAND($iFlags, $MF_READERF_ENDOFSTREAM) Then Return SetError($MF_ERR_EOF, 0, 0)
		Return SetError($MF_ERR_STATE, 0, 0)
	EndIf
	If BitAND($iFlags, $MF_READERF_ERROR) Then
		$iMF_LastHR = $MF_HR_E_FAIL
		Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)
	EndIf
	; same per-stream type refresh as the synchronous read
	If $iStream >= 0 And $iStream < $MF_RS_MAX Then
		If BitAND($iFlags, $MF_READERF_NATIVEMEDIATYPECHANGED) Or BitAND($iFlags, $MF_READERF_CURRENTMEDIATYPECHANGED) _
				Or Not $aMF_RStream[$i][$iStream][$MF_RS_SET] Then
			__MF_RefreshType($i, $iStream)
		EndIf
	EndIf
	Local $bRet = __MF_LockSample($i, $pSample)
	Local $eRet = @error, $xRet = @extended
	Return SetError($eRet, $xRet, $bRet)
EndFunc   ;==>_MF_WaitSample

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_SetStreamSelection
; Description ...: Enables or disables a reader stream. A disabled stream returns no more samples.
; Syntax ........: _MF_SetStreamSelection($h[, $iStream = $MF_STREAM_FIRST_VIDEO[, $bSelected = True]])
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
;                  $iStream - Real index, $MF_STREAM_FIRST_VIDEO, $MF_STREAM_FIRST_AUDIO or $MF_STREAM_ALL. Default:
;                  $MF_STREAM_FIRST_VIDEO, as _MF_GetStreamSelection.
;                  $bSelected - True to enable the stream, False to disable it. Default: True.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_NOTFOUND / $MF_ERR_CALL / $MF_ERR_HRESULT.
; Author ........: Numeric1
; Remarks .......: A disabled audio stream is no longer decoded: useful to pay only for the video. The reader may refuse
;                  to disable the last selected stream (MF_E_INVALIDREQUEST).
; Related .......: _MF_GetStreamSelection
; ===============================================================================================================================
Func _MF_SetStreamSelection($h, $iStream = $MF_STREAM_FIRST_VIDEO, $bSelected = True)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, 0)
	$iStream = Int($iStream)
	If $iStream >= 0 Then
		Local $aKinds = 0
		Local $n = __MF_EnumStreams($aMF_Handle[$i][$MF_H_READER], $aKinds)
		If $n <= 0 Then Return SetError($MF_ERR_CALL, 0, 0)
		If $iStream >= $n Then Return SetError($MF_ERR_NOTFOUND, 0, 0)
	EndIf
	Local $pFn = __MF_Slot($aMF_Handle[$i][$MF_H_READER], $R_SetStreamSelection)
	If $pFn = 0 Then Return SetError($MF_ERR_CALL, 0, 0)
	Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $aMF_Handle[$i][$MF_H_READER], _
			"dword", $iStream, "dword", $bSelected ? 1 : 0)
	Local $e = @error
	$iMF_LastHR = __MF_HR($r)
	If $e Then
		__MF_ErrCode($e, "IMFSourceReader::SetStreamSelection")
		Return SetError($MF_ERR_CALL, $e, 0)
	EndIf
	If $iMF_LastHR <> 0 Then Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_SetStreamSelection

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_GetStreamSelection
; Description ...: Selection state of a stream (IMFSourceReader::GetStreamSelection).
; Syntax ........: _MF_GetStreamSelection($h[, $iStream = $MF_STREAM_FIRST_VIDEO])
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
;                  $iStream - Real index, $MF_STREAM_FIRST_VIDEO or $MF_STREAM_FIRST_AUDIO. Default:
;                  $MF_STREAM_FIRST_VIDEO.
; Return values .: Success: 1 if the stream is selected, 0 if not.
;                  Failure: -1, with @error set to $MF_ERR_HANDLE / $MF_ERR_NOTFOUND / $MF_ERR_CALL / $MF_ERR_HRESULT.
; Author ........: Numeric1
; Related .......: _MF_SetStreamSelection
; ===============================================================================================================================
Func _MF_GetStreamSelection($h, $iStream = $MF_STREAM_FIRST_VIDEO)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, -1)
	$iStream = Int($iStream)
	If $iStream >= 0 Then
		Local $aKinds = 0
		Local $n = __MF_EnumStreams($aMF_Handle[$i][$MF_H_READER], $aKinds)
		If $n <= 0 Then Return SetError($MF_ERR_CALL, 0, -1)
		If $iStream >= $n Then Return SetError($MF_ERR_NOTFOUND, 0, -1)
	EndIf
	Local $pFn = __MF_Slot($aMF_Handle[$i][$MF_H_READER], $R_GetStreamSelection)
	If $pFn = 0 Then Return SetError($MF_ERR_CALL, 0, -1)
	Local $tSel = DllStructCreate("long")
	Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $aMF_Handle[$i][$MF_H_READER], _
			"dword", $iStream, "ptr", DllStructGetPtr($tSel))
	Local $e = @error
	$iMF_LastHR = __MF_HR($r)
	If $e Then
		__MF_ErrCode($e, "IMFSourceReader::GetStreamSelection")
		Return SetError($MF_ERR_CALL, $e, -1)
	EndIf
	If $iMF_LastHR <> 0 Then Return SetError($MF_ERR_HRESULT, $iMF_LastHR, -1)
	Return SetError($MF_ERR_NONE, 0, DllStructGetData($tSel, 1) ? 1 : 0)
EndFunc   ;==>_MF_GetStreamSelection

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_SaveBMP
; Description ...: Writes the last frame as 32-bit BMP (BI_RGB, bytes B G R X). RGB32 only.
; Syntax ........: _MF_SaveBMP($h, $sFile)
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
;                  $sFile - Path of the .bmp to create.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_FORMAT (not RGB32) / $MF_ERR_STATE (no
;                  sample) / $MF_ERR_FILE (read _MF_LastWinError).
; Author ........: Numeric1
; Related .......: _MF_SavePNG, _MF_ReadSample, _MF_LastWinError
; ===============================================================================================================================
Func _MF_SaveBMP($h, $sFile)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, 0)
	If Not __MF_FourccIs($aMF_Handle[$i][$MF_H_FOURCC], "RGB32") Then Return SetError($MF_ERR_FORMAT, 0, 0)
	Local $pPix = $aMF_Handle[$i][$MF_H_PTR]
	Local $iW = $aMF_Handle[$i][$MF_H_WIDTH], $iH = $aMF_Handle[$i][$MF_H_HEIGHT]
	If $pPix = 0 Or $iW = 0 Or $iH = 0 Then Return SetError($MF_ERR_STATE, 0, 0)
	Local $iStride = $iW * 4
	Local $iBits = $iStride * $iH

	; BITMAPFILEHEADER (14) then BITMAPINFOHEADER (40): 54 bytes, written byte by byte (see __MF_PutU16)
	Local $tHead = DllStructCreate("byte[54]")
	__MF_PutU16($tHead, 0, 0x4D42) ; "BM"
	__MF_PutU32($tHead, 2, 54 + $iBits)
	__MF_PutU32($tHead, 6, 0) ; bfReserved1 + bfReserved2
	__MF_PutU32($tHead, 10, 54) ; bfOffBits
	__MF_PutU32($tHead, 14, 40) ; biSize
	__MF_PutU32($tHead, 18, $iW)
	__MF_PutU32($tHead, 22, $iH)
	__MF_PutU16($tHead, 26, 1) ; biPlanes
	__MF_PutU16($tHead, 28, 32) ; biBitCount
	__MF_PutU32($tHead, 30, 0) ; biCompression = BI_RGB
	__MF_PutU32($tHead, 34, $iBits) ; biSizeImage
	__MF_PutU32($tHead, 38, 2835) ; biXPelsPerMeter = 72 dpi
	__MF_PutU32($tHead, 42, 2835) ; biYPelsPerMeter
	__MF_PutU32($tHead, 46, 0) ; biClrUsed
	__MF_PutU32($tHead, 50, 0) ; biClrImportant

	Local $hF = __MF_FileCreate($sFile)
	If $hF = -1 Then Return SetError($MF_ERR_FILE, 0, 0)
	If Not __MF_FileWrite($hF, DllStructGetPtr($tHead), 54) Then
		__MF_FileClose($hF)
		Return SetError($MF_ERR_FILE, 0, 0)
	EndIf
	; Media Foundation returns rows top to bottom, BMP wants them bottom to top. WriteFile takes the raw
	; address: one write per row, with no intermediate copy.
	Local $iErr = 0
	For $y = $iH - 1 To 0 Step -1
		If Not __MF_FileWrite($hF, $pPix + $y * $iStride, $iStride) Then
			$iErr = 1
			ExitLoop
		EndIf
	Next
	__MF_FileClose($hF)
	If $iErr Then Return SetError($MF_ERR_FILE, 0, 0)
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_SaveBMP

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_SavePNG
; Description ...: Writes the last frame as PNG. RGB32 only, through gdiplus.dll (an OS DLL, no dependency).
; Syntax ........: _MF_SavePNG($h, $sFile)
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
;                  $sFile - Path of the .png to create.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_FORMAT / $MF_ERR_STATE / $MF_ERR_DLL (GDI+
;                  unavailable) / $MF_ERR_HRESULT (GDI+ refused), and @extended set to the GDI+ HRESULT.
; Author ........: Numeric1
; Remarks .......: The RGB32 buffer is already BGRA row by row, top to bottom: that is exactly what GDI+ expects for a
;                  scan0 with a positive stride. No conversion, no copy.
; Related .......: _MF_SaveBMP, _MF_ReadSample
; ===============================================================================================================================
Func _MF_SavePNG($h, $sFile)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, 0)
	If Not __MF_FourccIs($aMF_Handle[$i][$MF_H_FOURCC], "RGB32") Then Return SetError($MF_ERR_FORMAT, 0, 0)
	Local $pPix = $aMF_Handle[$i][$MF_H_PTR]
	Local $iW = $aMF_Handle[$i][$MF_H_WIDTH], $iH = $aMF_Handle[$i][$MF_H_HEIGHT]
	If $pPix = 0 Or $iW = 0 Or $iH = 0 Then Return SetError($MF_ERR_STATE, 0, 0)

	; GdiplusStartupInput: version, debug callback (NULL), 2 booleans
	Local $tIn = DllStructCreate("dword version; ptr callback; dword suppressBg; dword suppressExt")
	DllStructSetData($tIn, "version", 1)
	Local $tToken = DllStructCreate("ulong_ptr")
	Local $a = DllCall("gdiplus.dll", "long:stdcall", "GdiplusStartup", "ptr", DllStructGetPtr($tToken), _
			"ptr", DllStructGetPtr($tIn), "ptr", 0)
	If @error Or __MF_HR($a) <> 0 Then Return SetError($MF_ERR_DLL, @error, 0)
	Local $pToken = DllStructGetData($tToken, 1)

	Local $tImg = DllStructCreate("ptr")
	$a = DllCall("gdiplus.dll", "long:stdcall", "GdipCreateBitmapFromScan0", "int", $iW, "int", $iH, _
			"int", $iW * 4, "int", $iGdipFormat32bppARGB, "ptr", $pPix, "ptr", DllStructGetPtr($tImg))
	If @error Or __MF_HR($a) <> 0 Then
		DllCall("gdiplus.dll", "none:stdcall", "GdiplusShutdown", "ulong_ptr", $pToken)
		Return SetError($MF_ERR_HRESULT, __MF_HR($a), 0)
	EndIf
	Local $pImg = DllStructGetData($tImg, 1)

	Local $tClsid = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tClsid, $sCLSID_PngEncoder)
	; GdipSaveImageToFile wants a UNICODE path: the short name avoids accented-directory problems
	Local $tName = DllStructCreate("wchar[260]")
	DllStructSetData($tName, 1, $sFile)
	$a = DllCall("gdiplus.dll", "long:stdcall", "GdipSaveImageToFile", "ptr", $pImg, "ptr", DllStructGetPtr($tName), _
			"ptr", DllStructGetPtr($tClsid), "ptr", 0)
	Local $eSave = @error
	Local $iSave = __MF_HR($a)
	DllCall("gdiplus.dll", "none:stdcall", "GdipDisposeImage", "ptr", $pImg)
	DllCall("gdiplus.dll", "none:stdcall", "GdiplusShutdown", "ulong_ptr", $pToken)
	If $eSave Then
		__MF_ErrCode($eSave, "GdipSaveImageToFile")
		Return SetError($MF_ERR_CALL, $eSave, 0)
	EndIf
	If $iSave <> 0 Then
		$iMF_LastHR = $iSave
		Return SetError($MF_ERR_HRESULT, $iSave, 0)
	EndIf
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_SavePNG

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_SaveJPEG
; Description ...: Writes the last frame as JPEG, with a quality setting, through gdiplus.dll (an OS DLL).
; Syntax ........: _MF_SaveJPEG($h, $sFile[, $iQuality = 90])
; Parameters ....: $h - Reader handle returned by _MF_Open or _MF_OpenAsync.
;                  $sFile - Path of the .jpg to create.
;                  $iQuality - 0..100, 90 by default. 85..95 is the usual sweet spot for a frame.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_FORMAT / $MF_ERR_STATE / $MF_ERR_ARG
;                  (quality out of range) / $MF_ERR_DLL (GDI+ unavailable) / $MF_ERR_CALL / $MF_ERR_HRESULT
;                  (GDI+ refused), and @extended set to the GDI+ status.
; Author ........: Numeric1
; Remarks .......: Same contract as _MF_SavePNG: RGB32 only, no conversion, no copy. EncoderParameters is built by
;                  hand because GDI+ expects the X64 layout (Count padded to 8 bytes) while AutoIt packs structures:
;                  on the synthetic clip: q90 gives 5040 bytes on x86 (4821 on x64), q75 3359, q20 2100.
; Related .......: _MF_SavePNG, _MF_SaveBMP, _MF_ReadSample
; ===============================================================================================================================
Func _MF_SaveJPEG($h, $sFile, $iQuality = 90)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, 0)
	; An MJPG sample IS a JPEG: write the compressed bytes, no decode, no re-encode.
	If __MF_FourccIs($aMF_Handle[$i][$MF_H_FOURCC], "MJPG") Then
		Local $hRaw = __MF_FileCreate($sFile)
		If $hRaw = -1 Then Return SetError($MF_ERR_FILE, 0, 0)
		Local $bRaw = __MF_FileWrite($hRaw, $aMF_Handle[$i][$MF_H_PTR], $aMF_Handle[$i][$MF_H_LEN])
		__MF_FileClose($hRaw)
		If Not $bRaw Then Return SetError($MF_ERR_FILE, 0, 0)
		Return SetError($MF_ERR_NONE, 0, 1)
	EndIf
	If Not __MF_FourccIs($aMF_Handle[$i][$MF_H_FOURCC], "RGB32") Then Return SetError($MF_ERR_FORMAT, 0, 0)
	$iQuality = Int($iQuality)
	If $iQuality < 0 Or $iQuality > 100 Then Return SetError($MF_ERR_ARG, 0, 0)
	Local $pPix = $aMF_Handle[$i][$MF_H_PTR]
	Local $iW = $aMF_Handle[$i][$MF_H_WIDTH], $iH = $aMF_Handle[$i][$MF_H_HEIGHT]
	If $pPix = 0 Or $iW = 0 Or $iH = 0 Then Return SetError($MF_ERR_STATE, 0, 0)

	Local $tIn = DllStructCreate("dword version; ptr callback; dword suppressBg; dword suppressExt")
	DllStructSetData($tIn, "version", 1)
	Local $tToken = DllStructCreate("ulong_ptr")
	Local $a = DllCall("gdiplus.dll", "long:stdcall", "GdiplusStartup", "ptr", DllStructGetPtr($tToken), _
			"ptr", DllStructGetPtr($tIn), "ptr", 0)
	If @error Or __MF_HR($a) <> 0 Then Return SetError($MF_ERR_DLL, @error, 0)
	Local $pToken = DllStructGetData($tToken, 1)

	Local $tImg = DllStructCreate("ptr")
	$a = DllCall("gdiplus.dll", "long:stdcall", "GdipCreateBitmapFromScan0", "int", $iW, "int", $iH, _
			"int", $iW * 4, "int", $iGdipFormat32bppARGB, "ptr", $pPix, "ptr", DllStructGetPtr($tImg))
	If @error Or __MF_HR($a) <> 0 Then
		DllCall("gdiplus.dll", "none:stdcall", "GdiplusShutdown", "ulong_ptr", $pToken)
		Return SetError($MF_ERR_HRESULT, __MF_HR($a), 0)
	EndIf
	Local $pImg = DllStructGetData($tImg, 1)

	; EncoderParameters = UINT Count then EncoderParameter {GUID Guid; ULONG NumberOfValues; ULONG Type;
	; VOID *Value}. AutoIt does NOT pad a structure, so the GUID sits at offset 4 on x86 and 8 on x64 and every
	; field is written at its real offset with a small typed view.
	Local $iOff = @AutoItX64 ? 8 : 4
	Local $tPar = DllStructCreate("byte[" & ($iOff + 28 + (@AutoItX64 ? 4 : 0)) & "]")
	Local $pPar = DllStructGetPtr($tPar)
	Local $tVal = DllStructCreate("int")
	DllStructSetData($tVal, 1, $iQuality)
	DllStructSetData(DllStructCreate("dword", $pPar), 1, 1) ; Count
	Local $tQ = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tQ, $sGUID_EncoderQuality)
	__MF_MoveBytes($pPar + $iOff, DllStructGetPtr($tQ), 16)
	DllStructSetData(DllStructCreate("dword", $pPar + $iOff + 16), 1, 1) ; NumberOfValues
	DllStructSetData(DllStructCreate("dword", $pPar + $iOff + 20), 1, 4) ; EncoderParameterValueTypeLong
	DllStructSetData(DllStructCreate("ptr", $pPar + $iOff + 24), 1, DllStructGetPtr($tVal))

	Local $tClsid = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tClsid, $sCLSID_JpegEncoder)
	Local $tName = DllStructCreate("wchar[260]")
	DllStructSetData($tName, 1, $sFile)
	$a = DllCall("gdiplus.dll", "long:stdcall", "GdipSaveImageToFile", "ptr", $pImg, "ptr", DllStructGetPtr($tName), _
			"ptr", DllStructGetPtr($tClsid), "ptr", $pPar)
	Local $eSave = @error
	Local $iSave = __MF_HR($a)
	DllCall("gdiplus.dll", "none:stdcall", "GdipDisposeImage", "ptr", $pImg)
	DllCall("gdiplus.dll", "none:stdcall", "GdiplusShutdown", "ulong_ptr", $pToken)
	If $eSave Then
		__MF_ErrCode($eSave, "GdipSaveImageToFile")
		Return SetError($MF_ERR_CALL, $eSave, 0)
	EndIf
	If $iSave <> 0 Then
		$iMF_LastHR = $iSave
		Return SetError($MF_ERR_HRESULT, $iSave, 0)
	EndIf
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_SaveJPEG

; ===============================================================================================================================
; Metadata: the Windows property system, the same store Explorer shows. Any format with an installed property
; handler works (MP4/M4A/MOV, MP3, WMA, WAV, JPEG...). No Media Foundation call, no extra dependency.
; ===============================================================================================================================

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_MetadataRead
; Description ...: Reads one property of a media file, or enumerates every property it exposes.
; Syntax ........: _MF_MetadataRead($sFile[, $sName = ""])
; Parameters ....: $sFile - Existing media file.
;                  $sName - Canonical Windows property name, for example "System.Title", "System.Music.Artist",
;                  "System.Music.AlbumTitle", "System.Media.Year", "System.Comment", "System.Media.Duration".
;                  Empty: enumerate all the properties of the file.
; Return values .: Success with $sName: the value, a string or a number. Multiple values are joined with "; ", a
;                  FILETIME becomes "YYYY-MM-DD HH:MM:SS", a binary value becomes "<binary N bytes>".
;                  Success without $sName: 2D array [$n + 1][2] with [0][0] = $n (the count), then
;                  [i][$MF_META_NAME] = name and [i][$MF_META_VALUE] = value.
;                  Failure: 0, with @error set to $MF_ERR_ARG (empty path or unknown property name) /
;                  $MF_ERR_NOTFOUND (file or property absent) / $MF_ERR_CALL / $MF_ERR_HRESULT, and @extended set
;                  to the raw HRESULT when there is one.
; Author ........: Numeric1
; Remarks .......: The MP4 produced by this library exposes 83 properties; a written
;                  title comes back as VT_LPWSTR, an artist as VT_VECTOR|VT_LPWSTR, the duration as VT_UI8.
;                  Read-only: use _MF_MetadataWrite to change a tag.
; Related .......: _MF_MetadataWrite, _MF_Duration
; ===============================================================================================================================
Func _MF_MetadataRead($sFile, $sName = "")
	If Not IsString($sFile) Or $sFile = "" Then Return SetError($MF_ERR_ARG, 0, 0)
	If __MF_IsUrl($sFile) Then Return SetError($MF_ERR_NOT_SUPPORTED, 0, 0) ; the property handler needs a local file
	If Not FileExists($sFile) Then Return SetError($MF_ERR_NOTFOUND, 0, 0)
	Local $pStore = 0, $iHR = 0, $vValue = 0, $tPK = 0
	Local $r = 0, $eC = 0, $xC = 0
	$iHR = __MF_PropStoreOpen($sFile, $MF_META_READ, $pStore)
	If $iHR <> 0 Then Return SetError($MF_ERR_HRESULT, $iHR, 0)

	If $sName <> "" Then
		$iHR = __MF_PropKey($sName, $tPK)
		If $iHR <> 0 Then
			__MF_Release($pStore)
			Return SetError($MF_ERR_ARG, $iHR, 0)
		EndIf
		$vValue = __MF_PropGet($pStore, DllStructGetPtr($tPK), $iHR)
		__MF_Release($pStore)
		If $iHR <> 0 Then Return SetError($MF_ERR_NOTFOUND, $iHR, 0)
		Return SetError($MF_ERR_NONE, 0, $vValue)
	EndIf

	Local $tN = DllStructCreate("dword")
	$r = DllCallAddress("long:stdcall", __MF_Slot($pStore, $PS_GetCount), "ptr", $pStore, "ptr", DllStructGetPtr($tN))
	If @error Or __MF_HR($r) <> 0 Then
		$eC = @error
		$xC = __MF_HR($r)
		__MF_Release($pStore)
		If $eC Then Return SetError($MF_ERR_CALL, $eC, 0)
		Return SetError($MF_ERR_HRESULT, $xC, 0)
	EndIf
	Local $n = DllStructGetData($tN, 1)
	If $n > $MF_META_MAX Then $n = $MF_META_MAX
	Local $a[$n + 1][$MF_META_COLS]
	Local $k = 0
	Local $tKey = 0, $tNm = 0, $pNm = 0, $sNm = ""
	For $i = 0 To $n - 1
		$tKey = DllStructCreate("byte[20]")
		$r = DllCallAddress("long:stdcall", __MF_Slot($pStore, $PS_GetAt), "ptr", $pStore, "dword", $i, _
				"ptr", DllStructGetPtr($tKey))
		If @error Or __MF_HR($r) <> 0 Then ContinueLoop
		$tNm = DllStructCreate("ptr")
		$r = DllCall("propsys.dll", "long:stdcall", "PSGetNameFromPropertyKey", _
				"ptr", DllStructGetPtr($tKey), "ptr", DllStructGetPtr($tNm))
		If @error Or __MF_HR($r) <> 0 Then ContinueLoop
		$pNm = DllStructGetData($tNm, 1)
		If $pNm = 0 Then ContinueLoop
		$sNm = __MF_WideText($pNm)
		DllCall("ole32.dll", "none:stdcall", "CoTaskMemFree", "ptr", $pNm)
		$vValue = __MF_PropGet($pStore, DllStructGetPtr($tKey), $iHR)
		If $iHR <> 0 Then ContinueLoop
		$k += 1
		$a[$k][$MF_META_NAME] = $sNm
		$a[$k][$MF_META_VALUE] = $vValue
	Next
	__MF_Release($pStore)
	$a[0][$MF_META_NAME] = $k
	Return SetError($MF_ERR_NONE, 0, $a)
EndFunc   ;==>_MF_MetadataRead

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_MetadataWrite
; Description ...: Writes one property of a media file: a tag, a comment, a year...
; Syntax ........: _MF_MetadataWrite($sFile, $sName, $vValue)
; Parameters ....: $sFile - Existing media file, closed by Media Foundation (the property handler needs full access).
;                  $sName - Canonical Windows property name, as in _MF_MetadataRead.
;                  $vValue - String, boolean or number. A string is written as VT_LPWSTR, a number as VT_UI4 /
;                  VT_I4 / VT_UI8 and a boolean as VT_BOOL; Windows coerces where its own type differs.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_ARG (empty or unsupported argument) / $MF_ERR_NOTFOUND
;                  (missing file) / $MF_ERR_CALL / $MF_ERR_HRESULT (the handler refused, for example a locked or
;                  read-only file), and @extended set to the raw HRESULT.
; Author ........: Numeric1
; Remarks .......: Title, Music.Artist, Music.AlbumTitle, Media.Year and Comment round-trip
;                  on an MP4 produced by this library, and the file still opens with the same duration. Writing a
;                  vector property such as Music.Artist with one string is accepted and comes back as a vector.
;                  Not every format has a writable handler: a failure is reported as the exact HRESULT.
; Related .......: _MF_MetadataRead
; ===============================================================================================================================
Func _MF_MetadataWrite($sFile, $sName, $vValue)
	If Not IsString($sFile) Or $sFile = "" Or Not IsString($sName) Or $sName = "" Then Return SetError($MF_ERR_ARG, 0, 0)
	If __MF_IsUrl($sFile) Then Return SetError($MF_ERR_NOT_SUPPORTED, 0, 0) ; the property handler needs a local file
	If Not FileExists($sFile) Then Return SetError($MF_ERR_NOTFOUND, 0, 0)
	If Not IsString($vValue) And Not IsNumber($vValue) And Not IsBool($vValue) Then Return SetError($MF_ERR_ARG, 0, 0)
	Local $pStore = 0, $iHR = 0, $tPK = 0
	$iHR = __MF_PropStoreOpen($sFile, $MF_META_WRITE, $pStore)
	If $iHR <> 0 Then Return SetError($MF_ERR_HRESULT, $iHR, 0)
	$iHR = __MF_PropKey($sName, $tPK)
	If $iHR <> 0 Then
		__MF_Release($pStore)
		Return SetError($MF_ERR_ARG, $iHR, 0)
	EndIf

	; PROPVARIANT: 2-byte type, 6 reserved bytes, then the union at offset 8 (same on x86 and x64)
	Local $tPV = DllStructCreate("byte[32]")
	Local $pPV = DllStructGetPtr($tPV)
	Local $tWide = 0, $pW = 0, $iLen = 0
	If IsBool($vValue) Then
		DllStructSetData(DllStructCreate("word", $pPV), 1, 11) ; VT_BOOL
		DllStructSetData(DllStructCreate("word", $pPV + 8), 1, $vValue ? 0xFFFF : 0)
	ElseIf IsString($vValue) Then
		DllStructSetData(DllStructCreate("word", $pPV), 1, 31) ; VT_LPWSTR
		$iLen = StringLen($vValue)
		$tWide = DllStructCreate("wchar[" & ($iLen + 1) & "]")
		DllStructSetData($tWide, 1, $vValue)
		Local $aM = DllCall("ole32.dll", "ptr", "CoTaskMemAlloc", "ulong_ptr", ($iLen + 1) * 2)
		If @error Or $aM[0] = 0 Then
			__MF_Release($pStore)
			Return SetError($MF_ERR_CALL, @error, 0)
		EndIf
		$pW = $aM[0]
		__MF_MoveBytes($pW, DllStructGetPtr($tWide), ($iLen + 1) * 2)
		DllStructSetData(DllStructCreate("ptr", $pPV + 8), 1, $pW)
	ElseIf IsFloat($vValue) Then
		DllStructSetData(DllStructCreate("word", $pPV), 1, 5) ; VT_R8
		DllStructSetData(DllStructCreate("double", $pPV + 8), 1, $vValue)
	Else
		If $vValue < 0 Then
			DllStructSetData(DllStructCreate("word", $pPV), 1, 3) ; VT_I4
			DllStructSetData(DllStructCreate("dword", $pPV + 8), 1, Int($vValue))
		ElseIf $vValue <= 0xFFFFFFFF Then
			DllStructSetData(DllStructCreate("word", $pPV), 1, 19) ; VT_UI4
			DllStructSetData(DllStructCreate("dword", $pPV + 8), 1, Int($vValue))
		Else
			DllStructSetData(DllStructCreate("word", $pPV), 1, 21) ; VT_UI8
			DllStructSetData(DllStructCreate("uint64", $pPV + 8), 1, Int($vValue))
		EndIf
	EndIf

	Local $r = DllCallAddress("long:stdcall", __MF_Slot($pStore, $PS_SetValue), "ptr", $pStore, _
			"ptr", DllStructGetPtr($tPK), "ptr", $pPV)
	Local $eSet = @error
	$iHR = __MF_HR($r)
	If $eSet = 0 And $iHR = 0 Then
		$r = DllCallAddress("long:stdcall", __MF_Slot($pStore, $PS_Commit), "ptr", $pStore)
		$eSet = @error
		$iHR = __MF_HR($r)
	EndIf
	DllCall("oleaut32.dll", "long:stdcall", "PropVariantClear", "ptr", $pPV)
	__MF_Release($pStore)
	If $eSet Then
		__MF_ErrCode($eSet, "IPropertyStore::SetValue")
		Return SetError($MF_ERR_CALL, $eSet, 0)
	EndIf
	If $iHR <> 0 Then
		$iMF_LastHR = $iHR
		Return SetError($MF_ERR_HRESULT, $iHR, 0)
	EndIf
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_MetadataWrite

; =================================================================================================================================
; Writer: IMFSinkWriter. MP4 H.264 + AAC from RGB32 and PCM.
; Exact symmetry of the reader: creation returns a handle of the SAME table, and the $MF_H_KIND kind prevents passing a
; writer to a read function (and the reverse) without a clear error message.
; =================================================================================================================================

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_WriterCreate
; Description ...: Opens an output file and creates the IMFSinkWriter that will feed it.
; Syntax ........: _MF_WriterCreate($sFile[, $iFlags = $MF_WRITER_DEFAULT])
; Parameters ....: $sFile - Path of the MP4 to create (an existing file is replaced).
;                  $iFlags - $MF_WRITER_DEFAULT (software conversions, unthrottled), $MF_WRITER_HW_TRANSFORMS (allows
;                  hardware encoders) or $MF_WRITER_KEEP_THROTTLING. Default: $MF_WRITER_DEFAULT.
; Return values .: Success: opaque handle.
;                  Failure: 0, with @error set to $MF_ERR_ARG / $MF_ERR_NOTFOUND (missing directory) / $MF_ERR_FULL /
;                  $MF_ERR_CALL / $MF_ERR_HRESULT and @extended set to the raw HRESULT.
; Author ........: Numeric1
; Remarks .......: The writer does not create intermediate directories. Without the
;                  MF_SINK_WRITER_DISABLE_THROTTLING attribute, WriteSample sleeps to respect the bitrate; the default
;                  disables it.
; Related .......: _MF_WriterAddVideo, _MF_WriterAddAudio, _MF_WriterClose
; ===============================================================================================================================
Func _MF_WriterCreate($sFile, $iFlags = $MF_WRITER_DEFAULT)
	$iMF_LastHR = 0
	If $iMF_StartupThread <> 0 And $iMF_StartupThread <> __MF_CurrentThreadId() Then Return SetError($MF_ERR_THREAD, 0, 0)
	If Not IsString($sFile) Or $sFile = "" Then Return SetError($MF_ERR_ARG, 0, 0)
	Local $sDir = __MF_WriterDirectory($sFile)
	If $sDir <> "" And Not FileExists($sDir) Then Return SetError($MF_ERR_NOTFOUND, 0, 0)

	Local $iSlot = 0
	For $i = 1 To $MF_MAX_HANDLES
		If $aMF_Handle[$i][$MF_H_KIND] = $MF_KIND_NONE Then
			$iSlot = $i
			ExitLoop
		EndIf
	Next
	If $iSlot = 0 Then Return SetError($MF_ERR_FULL, 0, 0)

	; 1. creation attributes: two booleans are enough, size 8 leaves margin
	Local $tA = DllStructCreate("ptr")
	Local $rA = DllCall("mfplat.dll", "long:stdcall", "MFCreateAttributes", "ptr", DllStructGetPtr($tA), "dword", 8)
	Local $eA = @error
	$iMF_LastHR = __MF_HR($rA)
	If $eA Then
		__MF_ErrCode($eA, "MFCreateAttributes")
		Return SetError($MF_ERR_CALL, $eA, 0)
	EndIf
	If $iMF_LastHR <> 0 Or DllStructGetData($tA, 1) = 0 Then
		If $iMF_LastHR = 0 Then $iMF_LastHR = $MF_HR_E_FAIL
		Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)
	EndIf
	Local $pAttrs = DllStructGetData($tA, 1)
	__MF_AttSetU32($pAttrs, $sMF_READWRITE_ENABLE_HARDWARE_TRANSFORMS, BitAND($iFlags, $MF_WRITER_HW_TRANSFORMS) ? 1 : 0)
	__MF_AttSetU32($pAttrs, $sMF_SINK_WRITER_DISABLE_THROTTLING, BitAND($iFlags, $MF_WRITER_KEEP_THROTTLING) ? 0 : 1)

	; 2. the sink writer. The second parameter is an IMFByteStream: NULL = MF opens the file itself.
	Local $tW = DllStructCreate("ptr")
	Local $rW = DllCall("mfreadwrite.dll", "long:stdcall", "MFCreateSinkWriterFromURL", _
			"wstr", $sFile, "ptr", 0, "ptr", $pAttrs, "ptr", DllStructGetPtr($tW))
	Local $eW = @error
	$iMF_LastHR = __MF_HR($rW)
	If $eW Then __MF_ErrCode($eW, "MFCreateSinkWriterFromURL")
	__MF_Release($pAttrs) ; the writer duplicated its store
	If $eW Then Return SetError($MF_ERR_CALL, $eW, 0)
	If $iMF_LastHR <> 0 Or DllStructGetData($tW, 1) = 0 Then
		If $iMF_LastHR = 0 Then $iMF_LastHR = $MF_HR_E_FAIL
		Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)
	EndIf

	; 3. QueryInterface: proves the object really speaks IMFSinkWriter on this build
	Local $pCree = DllStructGetData($tW, 1), $pWriter = 0
	$iMF_LastHR = __MF_QI($pCree, $sIID_IMFSinkWriter, $pWriter)
	__MF_Release($pCree)
	If $iMF_LastHR <> 0 Or $pWriter = 0 Then
		If $iMF_LastHR = 0 Then $iMF_LastHR = $MF_HR_E_FAIL
		Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)
	EndIf

	For $c = 0 To $MF_H_COLS - 1
		$aMF_Handle[$iSlot][$c] = 0
	Next
	For $s = 0 To $MF_W_MAX_STREAMS - 1
		For $c = 0 To $MF_W_COLS - 1
			$aMF_WStream[$iSlot][$s][$c] = 0
		Next
	Next
	__MF_RsClear($iSlot)
	$aMF_Handle[$iSlot][$MF_H_WRITER] = $pWriter
	$aMF_Handle[$iSlot][$MF_H_KIND] = $MF_KIND_WRITER
	$aMF_Handle[$iSlot][$MF_H_OPENFLAGS] = $iFlags
	$aMF_Handle[$iSlot][$MF_H_FILE] = $sFile
	$aMF_Handle[$iSlot][$MF_H_FOURCC] = ""
	$aMF_Handle[$iSlot][$MF_H_STREAM] = -1
	$aMF_Handle[$iSlot][$MF_H_GENERATION] = __MF_NewGeneration($iSlot)
	$aMF_Handle[$iSlot][$MF_H_THREAD] = __MF_CurrentThreadId()
	$aMF_Handle[$iSlot][$MF_H_STATE] = $MF_STATE_READY
	$iMF_OpenCount += 1
	Return SetError($MF_ERR_NONE, 0, __MF_HandleForSlot($iSlot))
EndFunc   ;==>_MF_WriterCreate

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_WriterAddVideo
; Description ...: Declares an H.264 video stream to the writer and sets its input type.
; Syntax ........: _MF_WriterAddVideo($h, $iWidth, $iHeight[, $iNum = 25[, $iDen = 1[, $iBitrate = 0[,
;                  $sInput = "RGB32"[, $iGop = 0[, $iProfile = $MF_MPEG2_PROFILE_H264_HIGH]]]]]])
; Parameters ....: $h - Writer handle returned by _MF_WriterCreate.
;                  $iWidth - Frame width in pixels, even, 16 minimum.
;                  $iHeight - Frame height in pixels, even, 16 minimum.
;                  $iNum - Frame rate numerator. Default: 25.
;                  $iDen - Frame rate denominator. Default: 1.
;                  $iBitrate - Average bitrate in bits/s; 0 = computed (about 0.25 bit/pixel). Default: 0.
;                  $sInput - "RGB32", "NV12" or "YUY2". Default: "RGB32".
;                  $iGop - Keyframe spacing in frames; 0 = the encoder's choice. From 0.10.0 the writer really
;                  forces a keyframe every $iGop frames (the encoder ignores the plain hints). Default: 0.
;                  $iProfile - 66 (Baseline), 77 (Main) or 100 (High), the $MF_MPEG2_PROFILE_H264_* constants. Default:
;                  High.
; Return values .: Success: the stream index 0..3.
;                  Failure: -1, with @error set to $MF_ERR_HANDLE / $MF_ERR_STATE (Begin already called) / $MF_ERR_ARG /
;                  $MF_ERR_FULL / $MF_ERR_CALL / $MF_ERR_HRESULT and @extended set to the raw HRESULT.
; Author ........: Numeric1
; Remarks .......: AddStream declares H.264 as OUTPUT, SetInputMediaType sets the requested input. The sink writer
;                  inserts the needed color converter. Call BEFORE _MF_WriterBegin. RGB32 and NV12
;                  pass; YUY2 is accepted by the same MFT.
; Related .......: _MF_WriterAddAudio, _MF_WriterBegin, _MF_WriterWriteSample
; ===============================================================================================================================
Func _MF_WriterAddVideo($h, $iWidth, $iHeight, $iNum = 25, $iDen = 1, $iBitrate = 0, $sInput = "RGB32", $iGop = 0, $iProfile = $MF_MPEG2_PROFILE_H264_HIGH)
	Local $i = __MF_Lookup($h, $MF_KIND_WRITER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, -1)
	If $aMF_Handle[$i][$MF_H_WBEGIN] Then Return SetError($MF_ERR_STATE, 0, -1)
	$iWidth = Int($iWidth)
	$iHeight = Int($iHeight)
	$iNum = Int($iNum)
	$iDen = Int($iDen)
	If $iWidth < 16 Or $iHeight < 16 Or BitAND($iWidth, 1) Or BitAND($iHeight, 1) Then Return SetError($MF_ERR_ARG, 0, -1)
	If $iNum <= 0 Or $iDen <= 0 Then Return SetError($MF_ERR_ARG, 0, -1)
	If $aMF_Handle[$i][$MF_H_WSTREAMS] >= $MF_W_MAX_STREAMS Then Return SetError($MF_ERR_FULL, 0, -1)
	$iBitrate = Int($iBitrate)
	If $iBitrate <= 0 Then $iBitrate = Int($iWidth * $iHeight * ($iNum / $iDen) * 0.25)
	If $iBitrate < 64000 Then $iBitrate = 64000

	; 0.3.0: video input format. RGB32 stays the default; NV12 and YUY2 avoid a useless RGB conversion
	; when the pixels already come from the decoder.
	$sInput = StringUpper(StringStripWS($sInput, 1))
	Local $sInSub = "", $iStride = 0
	Switch $sInput
		Case "RGB32"
			$sInSub = $sMFVideoFormat_RGB32
			$iStride = $iWidth * 4
		Case "NV12"
			$sInSub = $sMFVideoFormat_NV12
			$iStride = $iWidth
		Case "YUY2"
			$sInSub = $sMFVideoFormat_YUY2
			$iStride = $iWidth * 2
		Case Else
			Return SetError($MF_ERR_ARG, 0, -1)
	EndSwitch
	$iGop = Int($iGop)
	If $iGop < 0 Then Return SetError($MF_ERR_ARG, 0, -1)
	$iProfile = Int($iProfile)
	If $iProfile <> $MF_MPEG2_PROFILE_H264_BASELINE And $iProfile <> $MF_MPEG2_PROFILE_H264_MAIN _
			And $iProfile <> $MF_MPEG2_PROFILE_H264_HIGH Then Return SetError($MF_ERR_ARG, 0, -1)

	Local $pWriter = $aMF_Handle[$i][$MF_H_WRITER], $pFn = __MF_Slot($pWriter, $K_AddStream)
	If $pFn = 0 Then Return SetError($MF_ERR_CALL, 0, -1)

	; 1. OUTPUT type: what the encoder writes into the MP4
	Local $pT = 0
	Local $iHR = __MF_CreateMediaType($pT)
	If $iHR <> 0 Then Return SetError($MF_ERR_HRESULT, $iHR, -1)
	__MF_AttSetGUID($pT, $sMF_MT_MAJOR_TYPE, $sMFMediaType_Video)
	__MF_AttSetGUID($pT, $sMF_MT_SUBTYPE, $sMFVideoFormat_H264)
	__MF_AttSetU64($pT, $sMF_MT_FRAME_SIZE, $iWidth, $iHeight)
	__MF_AttSetU64($pT, $sMF_MT_FRAME_RATE, $iNum, $iDen)
	__MF_AttSetU32($pT, $sMF_MT_INTERLACE_MODE, 2) ; MFVideoInterlace_Progressive
	__MF_AttSetU32($pT, $sMF_MT_AVG_BITRATE, $iBitrate)
	__MF_AttSetU32($pT, $sMF_MT_MPEG2_PROFILE, $iProfile)
	If $iGop > 0 Then __MF_AttSetU32($pT, $sMF_MT_MAX_KEYFRAME_SPACING, $iGop)
	Local $tIdx = DllStructCreate("dword")
	Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $pWriter, "ptr", $pT, "ptr", DllStructGetPtr($tIdx))
	Local $e = @error
	$iMF_LastHR = __MF_HR($r)
	__MF_Release($pT)
	If $e Then
		__MF_ErrCode($e, "IMFSinkWriter::AddStream")
		Return SetError($MF_ERR_CALL, $e, -1)
	EndIf
	If $iMF_LastHR <> 0 Then Return SetError($MF_ERR_HRESULT, $iMF_LastHR, -1)
	Local $iIdx = DllStructGetData($tIdx, 1)
	If $iIdx < 0 Or $iIdx >= $MF_W_MAX_STREAMS Then Return SetError($MF_ERR_FULL, 0, -1)

	; 2. the stream exists: it is counted right away, even if the input fails, so the index stays consistent
	$aMF_WStream[$i][$iIdx][$MF_W_KIND] = $MF_W_KIND_VIDEO
	$aMF_WStream[$i][$iIdx][$MF_W_INDEX] = $iIdx
	$aMF_WStream[$i][$iIdx][$MF_W_WIDTH] = $iWidth
	$aMF_WStream[$i][$iIdx][$MF_W_HEIGHT] = $iHeight
	$aMF_WStream[$i][$iIdx][$MF_W_NUM] = $iNum
	$aMF_WStream[$i][$iIdx][$MF_W_DEN] = $iDen
	$aMF_WStream[$i][$iIdx][$MF_W_INPUT] = $sInput
	$aMF_WStream[$i][$iIdx][$MF_W_STRIDE] = $iStride
	$aMF_WStream[$i][$iIdx][$MF_W_GOP] = $iGop
	$aMF_Handle[$i][$MF_H_WSTREAMS] += 1

	; 3. INPUT type: the requested format (RGB32, NV12 or YUY2)
	Local $pI = 0
	$iHR = __MF_CreateMediaType($pI)
	If $iHR <> 0 Then
		$aMF_WStream[$i][$iIdx][$MF_W_KIND] = $MF_W_KIND_NONE
		$aMF_Handle[$i][$MF_H_WSTREAMS] -= 1
		Return SetError($MF_ERR_HRESULT, $iHR, -1)
	EndIf
	__MF_AttSetGUID($pI, $sMF_MT_MAJOR_TYPE, $sMFMediaType_Video)
	__MF_AttSetGUID($pI, $sMF_MT_SUBTYPE, $sInSub)
	__MF_AttSetU64($pI, $sMF_MT_FRAME_SIZE, $iWidth, $iHeight)
	__MF_AttSetU64($pI, $sMF_MT_FRAME_RATE, $iNum, $iDen)
	__MF_AttSetU32($pI, $sMF_MT_INTERLACE_MODE, 2)
	__MF_AttSetU32($pI, $sMF_MT_DEFAULT_STRIDE, $iStride)
	__MF_AttSetU64($pI, $sMF_MT_PIXEL_ASPECT_RATIO, 1, 1)
	If $iGop > 0 Then __MF_AttSetU32($pI, $sMF_MT_MAX_KEYFRAME_SPACING, $iGop)
	$pFn = __MF_Slot($pWriter, $K_SetInputMediaType)
	If $pFn = 0 Then
		__MF_Release($pI)
		$aMF_WStream[$i][$iIdx][$MF_W_KIND] = $MF_W_KIND_NONE
		$aMF_Handle[$i][$MF_H_WSTREAMS] -= 1
		Return SetError($MF_ERR_CALL, 0, -1)
	EndIf
	$r = DllCallAddress("long:stdcall", $pFn, "ptr", $pWriter, "dword", $iIdx, "ptr", $pI, "ptr", 0)
	$e = @error
	$iMF_LastHR = __MF_HR($r)
	__MF_Release($pI)
	If $e Then
		__MF_ErrCode($e, "IMFSinkWriter::SetInputMediaType")
		$aMF_WStream[$i][$iIdx][$MF_W_KIND] = $MF_W_KIND_NONE
		$aMF_Handle[$i][$MF_H_WSTREAMS] -= 1
		Return SetError($MF_ERR_CALL, $e, -1)
	EndIf
	If $iMF_LastHR <> 0 Then
		$aMF_WStream[$i][$iIdx][$MF_W_KIND] = $MF_W_KIND_NONE
		$aMF_Handle[$i][$MF_H_WSTREAMS] -= 1
		Return SetError($MF_ERR_HRESULT, $iMF_LastHR, -1)
	EndIf

	; 0.3.2 : GOP through ICodecAPI. IMFSinkWriterEncoderConfig::PlaceEncodingParameters with
	; CODECAPI_AVEncMPVGOPSize is a HINT: if the encoder ignores it, the file stays valid.
	If $iGop > 0 Then
		Local $pCfg = 0
		If __MF_QI($pWriter, $sIID_IMFSinkWriterEncoderConfig, $pCfg) = 0 And $pCfg <> 0 Then
			Local $pEnc = 0
			If __MF_CreateMediaType($pEnc) = 0 Then
				__MF_AttSetU32($pEnc, $sCODECAPI_AVEncMPVGOPSize, $iGop)
				Local $pFnEnc = __MF_Slot($pCfg, $K_PlaceEncodingParameters)
				If $pFnEnc <> 0 Then DllCallAddress("long:stdcall", $pFnEnc, "ptr", $pCfg, "dword", $iIdx, "ptr", $pEnc)
				__MF_Release($pEnc)
			EndIf
			__MF_Release($pCfg)
		EndIf
	EndIf
	Return SetError($MF_ERR_NONE, 0, $iIdx)
EndFunc   ;==>_MF_WriterAddVideo

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_WriterAddAudio
; Description ...: Declares an audio output stream (AAC by default, or PCM for the WAV sink) and its input type.
; Syntax ........: _MF_WriterAddAudio($h[, $iChannels = 1[, $iFrequency = 48000[, $iBits = 16[, $iBitrate = 0[,
;                  $sInput = "PCM"[, $sOutput = "AAC"]]]]]])
; Parameters ....: $h - Writer handle returned by _MF_WriterCreate.
;                  $iChannels - 1 to 8. Default: 1.
;                  $iFrequency - 8000 to 192000. Default: 48000.
;                  $iBits - 8, 16, 24 or 32. Default: 16.
;                  $iBitrate - AAC bitrate in bits/s; 0 = 96000 (accepted in mono and stereo). Ignored for PCM
;                  output. Default: 0.
;                  $sInput - "PCM" (default) or "FLOAT32" (32-bit IEEE float input, $iBits must be 32).
;                  $sOutput - "AAC" (default, the encoder of Windows) or "PCM" (no encoder: use it with a WAV
;                  sink, _MF_WriterCreate("file.wav")).
; Return values .: Success: the stream index 0..3.
;                  Failure: -1, with the same @error as _MF_WriterAddVideo.
; Author ........: Numeric1
; Remarks .......: AddStream receives the OUTPUT type, SetInputMediaType the INPUT type. The AAC encoder is provided
;                  by Windows: no external binary. A PCM output goes to the container unchanged (WAV sink).
; Related .......: _MF_WriterAddVideo, _MF_WriterBegin, _MF_WriterWriteSample
; ===============================================================================================================================
Func _MF_WriterAddAudio($h, $iChannels = 1, $iFrequency = 48000, $iBits = 16, $iBitrate = 0, $sInput = "PCM", $sOutput = "AAC")
	Local $i = __MF_Lookup($h, $MF_KIND_WRITER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, -1)
	If $aMF_Handle[$i][$MF_H_WBEGIN] Then Return SetError($MF_ERR_STATE, 0, -1)
	$iChannels = Int($iChannels)
	$iFrequency = Int($iFrequency)
	$iBits = Int($iBits)
	If $iChannels < 1 Or $iChannels > 8 Then Return SetError($MF_ERR_ARG, 0, -1)
	If $iFrequency < 8000 Or $iFrequency > 192000 Then Return SetError($MF_ERR_ARG, 0, -1)
	If $iBits <> 8 And $iBits <> 16 And $iBits <> 24 And $iBits <> 32 Then Return SetError($MF_ERR_ARG, 0, -1)
	$sInput = StringUpper(StringStripWS($sInput, 1))
	$sOutput = StringUpper(StringStripWS($sOutput, 1))
	Local $bFloatIn = ($sInput = "FLOAT32")
	If Not $bFloatIn And $sInput <> "PCM" Then Return SetError($MF_ERR_ARG, 0, -1)
	Local $bPcmOut = ($sOutput = "PCM")
	If Not $bPcmOut And $sOutput <> "AAC" Then Return SetError($MF_ERR_ARG, 0, -1)
	If $bFloatIn And $iBits <> 32 Then Return SetError($MF_ERR_ARG, 0, -1)
	If $aMF_Handle[$i][$MF_H_WSTREAMS] >= $MF_W_MAX_STREAMS Then Return SetError($MF_ERR_FULL, 0, -1)
	$iBitrate = Int($iBitrate)
	If $iBitrate <= 0 Then $iBitrate = 96000

	Local $pWriter = $aMF_Handle[$i][$MF_H_WRITER], $pFn = __MF_Slot($pWriter, $K_AddStream)
	If $pFn = 0 Then Return SetError($MF_ERR_CALL, 0, -1)

	; 1. OUTPUT type: AAC (encoded) or PCM (raw, for the WAV sink)
	Local $iBlock = Int($iChannels * $iBits / 8)
	Local $pT = 0
	Local $iHR = __MF_CreateMediaType($pT)
	If $iHR <> 0 Then Return SetError($MF_ERR_HRESULT, $iHR, -1)
	__MF_AttSetGUID($pT, $sMF_MT_MAJOR_TYPE, $sMFMediaType_Audio)
	__MF_AttSetGUID($pT, $sMF_MT_SUBTYPE, $bPcmOut ? $sMFAudioFormat_PCM : $sMFAudioFormat_AAC)
	__MF_AttSetU32($pT, $sMF_MT_AUDIO_NUM_CHANNELS, $iChannels)
	__MF_AttSetU32($pT, $sMF_MT_AUDIO_SAMPLES_PER_SECOND, $iFrequency)
	__MF_AttSetU32($pT, $sMF_MT_AUDIO_BITS_PER_SAMPLE, $iBits)
	If $bPcmOut Then
		__MF_AttSetU32($pT, $sMF_MT_AUDIO_BLOCK_ALIGNMENT, $iBlock)
		__MF_AttSetU32($pT, $sMF_MT_AUDIO_AVG_BYTES_PER_SECOND, $iFrequency * $iBlock)
	Else
		__MF_AttSetU32($pT, $sMF_MT_AUDIO_AVG_BYTES_PER_SECOND, Int($iBitrate / 8))
	EndIf
	Local $tIdx = DllStructCreate("dword")
	Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $pWriter, "ptr", $pT, "ptr", DllStructGetPtr($tIdx))
	Local $e = @error
	$iMF_LastHR = __MF_HR($r)
	__MF_Release($pT)
	If $e Then
		__MF_ErrCode($e, "IMFSinkWriter::AddStream")
		Return SetError($MF_ERR_CALL, $e, -1)
	EndIf
	If $iMF_LastHR <> 0 Then Return SetError($MF_ERR_HRESULT, $iMF_LastHR, -1)
	Local $iIdx = DllStructGetData($tIdx, 1)
	If $iIdx < 0 Or $iIdx >= $MF_W_MAX_STREAMS Then Return SetError($MF_ERR_FULL, 0, -1)

	$aMF_WStream[$i][$iIdx][$MF_W_KIND] = $MF_W_KIND_AUDIO
	$aMF_WStream[$i][$iIdx][$MF_W_INDEX] = $iIdx
	$aMF_WStream[$i][$iIdx][$MF_W_CHANNELS] = $iChannels
	$aMF_WStream[$i][$iIdx][$MF_W_RATE] = $iFrequency
	$aMF_WStream[$i][$iIdx][$MF_W_BITS] = $iBits
	$aMF_WStream[$i][$iIdx][$MF_W_BLOCK] = $iBlock
	$aMF_Handle[$i][$MF_H_WSTREAMS] += 1

	; 2. INPUT type: PCM or 32-bit float, block align = channels * bits / 8
	Local $pI = 0
	$iHR = __MF_CreateMediaType($pI)
	If $iHR <> 0 Then
		$aMF_WStream[$i][$iIdx][$MF_W_KIND] = $MF_W_KIND_NONE
		$aMF_Handle[$i][$MF_H_WSTREAMS] -= 1
		Return SetError($MF_ERR_HRESULT, $iHR, -1)
	EndIf
	__MF_AttSetGUID($pI, $sMF_MT_MAJOR_TYPE, $sMFMediaType_Audio)
	__MF_AttSetGUID($pI, $sMF_MT_SUBTYPE, $bFloatIn ? $sMFAudioFormat_Float : $sMFAudioFormat_PCM)
	__MF_AttSetU32($pI, $sMF_MT_AUDIO_NUM_CHANNELS, $iChannels)
	__MF_AttSetU32($pI, $sMF_MT_AUDIO_SAMPLES_PER_SECOND, $iFrequency)
	__MF_AttSetU32($pI, $sMF_MT_AUDIO_BITS_PER_SAMPLE, $iBits)
	__MF_AttSetU32($pI, $sMF_MT_AUDIO_BLOCK_ALIGNMENT, $iBlock)
	__MF_AttSetU32($pI, $sMF_MT_AUDIO_AVG_BYTES_PER_SECOND, $iFrequency * $iBlock)
	$pFn = __MF_Slot($pWriter, $K_SetInputMediaType)
	If $pFn = 0 Then
		__MF_Release($pI)
		$aMF_WStream[$i][$iIdx][$MF_W_KIND] = $MF_W_KIND_NONE
		$aMF_Handle[$i][$MF_H_WSTREAMS] -= 1
		Return SetError($MF_ERR_CALL, 0, -1)
	EndIf
	$r = DllCallAddress("long:stdcall", $pFn, "ptr", $pWriter, "dword", $iIdx, "ptr", $pI, "ptr", 0)
	$e = @error
	$iMF_LastHR = __MF_HR($r)
	__MF_Release($pI)
	If $e Then
		__MF_ErrCode($e, "IMFSinkWriter::SetInputMediaType")
		$aMF_WStream[$i][$iIdx][$MF_W_KIND] = $MF_W_KIND_NONE
		$aMF_Handle[$i][$MF_H_WSTREAMS] -= 1
		Return SetError($MF_ERR_CALL, $e, -1)
	EndIf
	If $iMF_LastHR <> 0 Then
		$aMF_WStream[$i][$iIdx][$MF_W_KIND] = $MF_W_KIND_NONE
		$aMF_Handle[$i][$MF_H_WSTREAMS] -= 1
		Return SetError($MF_ERR_HRESULT, $iMF_LastHR, -1)
	EndIf
	Return SetError($MF_ERR_NONE, 0, $iIdx)
EndFunc   ;==>_MF_WriterAddAudio

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_WriterBegin
; Description ...: Switches the writer to writing mode (BeginWriting). No AddStream is accepted afterwards.
; Syntax ........: _MF_WriterBegin($h)
; Parameters ....: $h - Writer handle returned by _MF_WriterCreate.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_STATE (no stream or already finalized) /
;                  $MF_ERR_CALL / $MF_ERR_HRESULT.
;                  Idempotent: a second call on an already open writer returns 1.
; Author ........: Numeric1
; Related .......: _MF_WriterAddVideo, _MF_WriterAddAudio, _MF_WriterWriteSample
; ===============================================================================================================================
Func _MF_WriterBegin($h)
	Local $i = __MF_Lookup($h, $MF_KIND_WRITER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, 0)
	If $aMF_Handle[$i][$MF_H_WFINAL] Then Return SetError($MF_ERR_STATE, 0, 0)
	If $aMF_Handle[$i][$MF_H_WBEGIN] Then Return SetError($MF_ERR_NONE, 0, 1)
	If $aMF_Handle[$i][$MF_H_WSTREAMS] = 0 Then Return SetError($MF_ERR_STATE, 0, 0)
	Local $pFn = __MF_Slot($aMF_Handle[$i][$MF_H_WRITER], $K_BeginWriting)
	If $pFn = 0 Then Return SetError($MF_ERR_CALL, 0, 0)
	Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $aMF_Handle[$i][$MF_H_WRITER])
	Local $e = @error
	$iMF_LastHR = __MF_HR($r)
	If $e Then
		__MF_ErrCode($e, "IMFSinkWriter::BeginWriting")
		Return SetError($MF_ERR_CALL, $e, 0)
	EndIf
	If $iMF_LastHR <> 0 Then Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)
	$aMF_Handle[$i][$MF_H_WBEGIN] = 1
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_WriterBegin

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_WriterWriteSample
; Description ...: Pushes ONE raw sample on a declared stream: RGB32/NV12/YUY2 for video, PCM for audio.
; Syntax ........: _MF_WriterWriteSample($h, $iStream, $pData[, $iSize = 0[, $fTime = $MF_AUTO[,
;                  $fDuration = $MF_AUTO[, $iKeyframe = $MF_AUTO]]]])
; Parameters ....: $h - Writer handle returned by _MF_WriterCreate.
;                  $iStream - Index returned by _MF_WriterAddVideo / _MF_WriterAddAudio.
;                  $pData - Address of the bytes (DllStructGetPtr).
;                  $iSize - Number of bytes; 0 = automatic size (one video frame, one PCM block). Default: 0.
;                  $fTime - Start in seconds; $MF_AUTO (-1) = automatic, from the bytes already written on THIS stream.
;                  Default: $MF_AUTO.
;                  $fDuration - Duration in seconds; $MF_AUTO (-1) = automatic (one frame period, or size / PCM rate).
;                  Default: $MF_AUTO.
;                  $iKeyframe - Video only: 1 forces a keyframe, 0 forces a non-keyframe, $MF_AUTO (-1) lets the encoder
;                  decide. Ignored for audio. Default: $MF_AUTO.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_STATE (not Begin, already Finalize) /
;                  $MF_ERR_ARG (invalid stream or size) / $MF_ERR_CALL / $MF_ERR_HRESULT and @extended set to the raw
;                  HRESULT.
; Author ........: Numeric1
; Remarks .......: The sample and its buffer are created then released on every call: nothing survives the function, so
;                  no pointer to invalidate. The automatic mode is reliable only if all times are automatic. The
;                  CleanPoint marking is set on the sample BEFORE WriteSample, never on the encoded bytes.
;                  On a video stream declared with $iGop (see _MF_WriterAddVideo), a keyframe is forced every
;                  $iGop frames when $iKeyframe is $MF_AUTO.
; Related .......: _MF_WriterBegin, _MF_WriterFrameSize, _MF_WriterFinalize
; ===============================================================================================================================
Func _MF_WriterWriteSample($h, $iStream, $pData, $iSize = 0, $fTime = $MF_AUTO, $fDuration = $MF_AUTO, $iKeyframe = $MF_AUTO)
	Local $i = __MF_Lookup($h, $MF_KIND_WRITER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, 0)
	If Not $aMF_Handle[$i][$MF_H_WBEGIN] Or $aMF_Handle[$i][$MF_H_WFINAL] Then Return SetError($MF_ERR_STATE, 0, 0)
	Local $iSlotW = 0
	If Not __MF_WriterStreamIndex($i, $iStream, $iSlotW) Then Return SetError($MF_ERR_ARG, 0, 0)
	If Not IsPtr($pData) And Not IsNumber($pData) Then Return SetError($MF_ERR_ARG, 0, 0)
	$iSize = Int($iSize)
	If $pData <= 0 Then Return SetError($MF_ERR_ARG, 0, 0)

	Local $iKind = $aMF_WStream[$i][$iSlotW][$MF_W_KIND]
	; a passthrough stream carries whole IMFSamples: raw bytes make no sense on it (_MF_WriterWriteCopy does that)
	If $aMF_WStream[$i][$iSlotW][$MF_W_INPUT] == $MF_INPUT_COPY Then Return SetError($MF_ERR_ARG, 0, 0)
	Local $iW = $aMF_WStream[$i][$iSlotW][$MF_W_WIDTH]
	Local $iH = $aMF_WStream[$i][$iSlotW][$MF_W_HEIGHT]
	Local $iNum = $aMF_WStream[$i][$iSlotW][$MF_W_NUM]
	Local $iDen = $aMF_WStream[$i][$iSlotW][$MF_W_DEN]
	Local $iRate = $aMF_WStream[$i][$iSlotW][$MF_W_RATE]
	Local $iBlock = $aMF_WStream[$i][$iSlotW][$MF_W_BLOCK]
	If $iKind = $MF_W_KIND_VIDEO Then
		; 0.3.0: the expected size depends on the input format declared in AddVideo.
		Local $sIn = $aMF_WStream[$i][$iSlotW][$MF_W_INPUT]
		Local $iExpect = $iW * $iH * 4
		If $sIn = "NV12" Then
			$iExpect = Int($iW * $iH * 3 / 2)
		ElseIf $sIn = "YUY2" Then
			$iExpect = $iW * $iH * 2
		EndIf
		If $iSize <= 0 Then $iSize = $iExpect
		If $iSize <> $iExpect Then Return SetError($MF_ERR_ARG, 0, 0)
	Else
		If $iBlock <= 0 Then Return SetError($MF_ERR_ARG, 0, 0)
		If $iSize <= 0 Then $iSize = $iBlock
		If $iSize < $iBlock Or Mod($iSize, $iBlock) <> 0 Then Return SetError($MF_ERR_ARG, 0, 0)
	EndIf

	; 1. timestamp. The stream counter is in BYTES for audio and in FRAMES for video: in both cases
	;    it describes exactly the duration already pushed, which avoids any accumulation of rounding errors.
	Local $iTime = 0, $iDur = 0
	If $fTime < 0 Then
		If $iKind = $MF_W_KIND_VIDEO Then
			$iTime = __MF_WriterTime100ns($aMF_WStream[$i][$iSlotW][$MF_W_FRAMES] * $iDen / $iNum)
		Else
			$iTime = __MF_WriterTime100ns($aMF_WStream[$i][$iSlotW][$MF_W_BYTES] / ($iRate * $iBlock))
		EndIf
	Else
		$iTime = __MF_WriterTime100ns($fTime)
	EndIf
	If $fDuration < 0 Then
		If $iKind = $MF_W_KIND_VIDEO Then
			$iDur = __MF_WriterTime100ns($iDen / $iNum)
		Else
			$iDur = __MF_WriterTime100ns($iSize / ($iRate * $iBlock))
		EndIf
	Else
		$iDur = __MF_WriterTime100ns($fDuration)
	EndIf
	If $iDur < 1 Then $iDur = 1

	; 2. IMFSample + IMFMediaBuffer
	Local $tS = DllStructCreate("ptr")
	Local $rS = DllCall("mfplat.dll", "long:stdcall", "MFCreateSample", "ptr", DllStructGetPtr($tS))
	Local $eS = @error
	$iMF_LastHR = __MF_HR($rS)
	If $eS Then
		__MF_ErrCode($eS, "MFCreateSample")
		Return SetError($MF_ERR_CALL, $eS, 0)
	EndIf
	If $iMF_LastHR <> 0 Or DllStructGetData($tS, 1) = 0 Then
		If $iMF_LastHR = 0 Then $iMF_LastHR = $MF_HR_E_FAIL
		Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)
	EndIf
	Local $pSample = DllStructGetData($tS, 1)

	Local $tB = DllStructCreate("ptr")
	Local $rB = DllCall("mfplat.dll", "long:stdcall", "MFCreateMemoryBuffer", "dword", $iSize, "ptr", DllStructGetPtr($tB))
	Local $eB = @error
	$iMF_LastHR = __MF_HR($rB)
	If $eB Then
		__MF_ErrCode($eB, "MFCreateMemoryBuffer")
		__MF_Release($pSample)
		Return SetError($MF_ERR_CALL, $eB, 0)
	EndIf
	If $iMF_LastHR <> 0 Or DllStructGetData($tB, 1) = 0 Then
		If $iMF_LastHR = 0 Then $iMF_LastHR = $MF_HR_E_FAIL
		__MF_Release($pSample)
		Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)
	EndIf
	Local $pBuf = DllStructGetData($tB, 1)

	; 3. Lock, raw copy, Unlock, real length
	Local $pLock = __MF_Slot($pBuf, $B_Lock)
	If $pLock = 0 Then
		__MF_Release($pBuf)
		__MF_Release($pSample)
		Return SetError($MF_ERR_CALL, 0, 0)
	EndIf
	Local $tPtr = DllStructCreate("ptr"), $tMax = DllStructCreate("dword"), $tCur = DllStructCreate("dword")
	Local $rL = DllCallAddress("long:stdcall", $pLock, "ptr", $pBuf, "ptr", DllStructGetPtr($tPtr), _
			"ptr", DllStructGetPtr($tMax), "ptr", DllStructGetPtr($tCur))
	Local $eL = @error
	$iMF_LastHR = __MF_HR($rL)
	If $eL Or $iMF_LastHR <> 0 Then
		If $eL Then __MF_ErrCode($eL, "IMFMediaBuffer::Lock")
		__MF_Release($pBuf)
		__MF_Release($pSample)
		If $eL Then Return SetError($MF_ERR_CALL, $eL, 0)
		Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)
	EndIf
	__MF_MoveBytes(DllStructGetData($tPtr, 1), $pData, $iSize)
	DllCallAddress("long:stdcall", __MF_Slot($pBuf, $B_Unlock), "ptr", $pBuf)
	Local $rSet = DllCallAddress("long:stdcall", __MF_Slot($pBuf, $B_SetCurrentLength), "ptr", $pBuf, "dword", $iSize)
	$iMF_LastHR = __MF_HR($rSet)
	If $iMF_LastHR <> 0 Then
		__MF_Release($pBuf)
		__MF_Release($pSample)
		Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)
	EndIf

	; 4. buffer into the sample, time, duration, write
	Local $rAdd = DllCallAddress("long:stdcall", __MF_Slot($pSample, $S_AddBuffer), "ptr", $pSample, "ptr", $pBuf)
	__MF_Release($pBuf) ; the sample keeps its own reference
	$iMF_LastHR = __MF_HR($rAdd)
	If $iMF_LastHR <> 0 Then
		__MF_Release($pSample)
		Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)
	EndIf
	DllCallAddress("long:stdcall", __MF_Slot($pSample, $S_SetSampleTime), "ptr", $pSample, "int64", $iTime)
	DllCallAddress("long:stdcall", __MF_Slot($pSample, $S_SetSampleDuration), "ptr", $pSample, "int64", $iDur)

	; 0.3.0: EXPLICIT keyframe marking. -1 = set nothing (encoder's choice), 0/1 = force.
	If $iKind = $MF_W_KIND_VIDEO And $iKeyframe >= 0 Then
		Local $iHRAtt = __MF_AttSetU32($pSample, $sMFSampleExtension_CleanPoint, $iKeyframe ? 1 : 0)
		If $iHRAtt <> 0 Then
			$iMF_LastHR = $iHRAtt
			__MF_Release($pSample)
			Return SetError($MF_ERR_HRESULT, $iHRAtt, 0)
		EndIf
	EndIf

	; 0.10.0: a stream declared with a GOP gets a forced keyframe every $iGop frames. The encoder
	; ignores the GOP hints (see below), so this is the only way to really get several keyframes.
	If $iKind = $MF_W_KIND_VIDEO And $iKeyframe = $MF_AUTO Then
		Local $iGopAuto = $aMF_WStream[$i][$iSlotW][$MF_W_GOP]
		If $iGopAuto > 0 And $aMF_WStream[$i][$iSlotW][$MF_W_FRAMES] > 0 _
				And Mod($aMF_WStream[$i][$iSlotW][$MF_W_FRAMES], $iGopAuto) = 0 Then $iKeyframe = 1
	EndIf

	; 0.3.2 : forced keyframe through ICodecAPI. The CleanPoint marking above is IGNORED by this encoder;
	; the lever that WORKS here (5 IDRs over 50 frames with a forced one every 10) is
	; CODECAPI_AVEncVideoForceKeyFrame placed on the encoder configuration before WriteSample.
	If $iKind = $MF_W_KIND_VIDEO And $iKeyframe = 1 Then
		Local $pCfg = 0
		If __MF_QI($aMF_Handle[$i][$MF_H_WRITER], $sIID_IMFSinkWriterEncoderConfig, $pCfg) = 0 And $pCfg <> 0 Then
			Local $pEnc = 0
			If __MF_CreateMediaType($pEnc) = 0 Then
				__MF_AttSetU32($pEnc, $sCODECAPI_AVEncVideoForceKeyFrame, 1)
				Local $pFnEnc = __MF_Slot($pCfg, $K_PlaceEncodingParameters)
				If $pFnEnc <> 0 Then DllCallAddress("long:stdcall", $pFnEnc, "ptr", $pCfg, "dword", $iSlotW, "ptr", $pEnc)
				__MF_Release($pEnc)
			EndIf
			__MF_Release($pCfg)
		EndIf
	EndIf

	Local $pWrite = __MF_Slot($aMF_Handle[$i][$MF_H_WRITER], $K_WriteSample)
	If $pWrite = 0 Then
		__MF_Release($pSample)
		Return SetError($MF_ERR_CALL, 0, 0)
	EndIf
	Local $rW = DllCallAddress("long:stdcall", $pWrite, "ptr", $aMF_Handle[$i][$MF_H_WRITER], "dword", $iSlotW, "ptr", $pSample)
	Local $eW = @error
	$iMF_LastHR = __MF_HR($rW)
	__MF_Release($pSample)
	If $eW Then
		__MF_ErrCode($eW, "IMFSinkWriter::WriteSample")
		Return SetError($MF_ERR_CALL, $eW, 0)
	EndIf
	If $iMF_LastHR <> 0 Then Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)

	$aMF_WStream[$i][$iSlotW][$MF_W_FRAMES] += 1
	$aMF_WStream[$i][$iSlotW][$MF_W_BYTES] += $iSize
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_WriterWriteSample

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_WriterFinalize
; Description ...: Closes the container (Finalize). The MP4 index is written here: without this call the file is
;                  unreadable.
; Syntax ........: _MF_WriterFinalize($h)
; Parameters ....: $h - Writer handle returned by _MF_WriterCreate.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_STATE (not Begin) / $MF_ERR_CALL /
;                  $MF_ERR_HRESULT.
; Author ........: Numeric1
; Remarks .......: Idempotent. MF_E_SINK_NO_SAMPLES_PROCESSED (0xC00D4A44) is reported as-is if no sample was written:
;                  that is Windows' exact answer, not a library error.
; Related .......: _MF_WriterWriteSample, _MF_WriterClose
; ===============================================================================================================================
Func _MF_WriterFinalize($h)
	Local $i = __MF_Lookup($h, $MF_KIND_WRITER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, 0)
	If $aMF_Handle[$i][$MF_H_WFINAL] Then Return SetError($MF_ERR_NONE, 0, 1)
	If Not $aMF_Handle[$i][$MF_H_WBEGIN] Then Return SetError($MF_ERR_STATE, 0, 0)
	Local $pFn = __MF_Slot($aMF_Handle[$i][$MF_H_WRITER], $K_Finalize)
	If $pFn = 0 Then Return SetError($MF_ERR_CALL, 0, 0)
	Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $aMF_Handle[$i][$MF_H_WRITER])
	Local $e = @error
	$iMF_LastHR = __MF_HR($r)
	If $e Then
		__MF_ErrCode($e, "IMFSinkWriter::Finalize")
		Return SetError($MF_ERR_CALL, $e, 0)
	EndIf
	If $iMF_LastHR <> 0 Then Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)
	$aMF_Handle[$i][$MF_H_WFINAL] = 1
	$aMF_Handle[$i][$MF_H_WOUTSIZE] = FileGetSize($aMF_Handle[$i][$MF_H_FILE])
	If Not IsNumber($aMF_Handle[$i][$MF_H_WOUTSIZE]) Then $aMF_Handle[$i][$MF_H_WOUTSIZE] = 0
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_WriterFinalize

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_WriterClose
; Description ...: Closes a writer: finalizes it if needed, releases the object, frees the slot.
; Syntax ........: _MF_WriterClose($h)
; Parameters ....: $h - Writer handle returned by _MF_WriterCreate.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE or the error of the implicit finalization
;                  (@extended = raw HRESULT).
; Author ........: Numeric1
; Related .......: _MF_WriterFinalize, _MF_Close
; ===============================================================================================================================
Func _MF_WriterClose($h)
	Local $i = __MF_Lookup($h, $MF_KIND_WRITER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, 0)
	Local $b = _MF_Close($h) ; finalizes a started but not finalized writer, then releases it
	Local $e = @error, $x = @extended
	Return SetError($e, $x, $b)
EndFunc   ;==>_MF_WriterClose

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_WriterFrameSize
; Description ...: Size (in bytes) of one video sample or one audio block for a declared stream.
; Syntax ........: _MF_WriterFrameSize($h, $iStream)
; Parameters ....: $h - Writer handle returned by _MF_WriterCreate.
;                  $iStream - Index returned by _MF_WriterAddVideo / _MF_WriterAddAudio.
; Return values .: Success: the size in bytes.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_ARG.
; Author ........: Numeric1
; Remarks .......: One video frame is width * height * 4 in RGB32, * 1.5 in NV12, * 2 in YUY2; one audio frame is 1024
;                  samples * channels * bits / 8 bytes. Lets you prepare an exact buffer before _MF_WriterWriteSample.
; Related .......: _MF_WriterWriteSample, _MF_WriterAddVideo, _MF_WriterAddAudio
; ===============================================================================================================================
Func _MF_WriterFrameSize($h, $iStream)
	Local $i = __MF_Lookup($h, $MF_KIND_WRITER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, 0)
	Local $iSlotW = 0
	If Not __MF_WriterStreamIndex($i, $iStream, $iSlotW) Then Return SetError($MF_ERR_ARG, 0, 0)
	Local $iKind = $aMF_WStream[$i][$iSlotW][$MF_W_KIND]
	If $iKind = $MF_W_KIND_VIDEO Then
		Local $iW = $aMF_WStream[$i][$iSlotW][$MF_W_WIDTH]
		Local $iH = $aMF_WStream[$i][$iSlotW][$MF_W_HEIGHT]
		Local $iExpect = $iW * $iH * 4
		Local $sIn = $aMF_WStream[$i][$iSlotW][$MF_W_INPUT]
		If $sIn = "NV12" Then $iExpect = Int($iW * $iH * 3 / 2)
		If $sIn = "YUY2" Then $iExpect = $iW * $iH * 2
		Return SetError($MF_ERR_NONE, 0, $iExpect)
	EndIf
	Local $iSizeBlock = Int($aMF_WStream[$i][$iSlotW][$MF_W_BLOCK] * 1024)
	Return SetError($MF_ERR_NONE, 0, $iSizeBlock)
EndFunc   ;==>_MF_WriterFrameSize

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_WriterOutputSize
; Description ...: Size in bytes of the output file (read after Finalize, through FileGetSize).
; Syntax ........: _MF_WriterOutputSize($h)
; Parameters ....: $h - Writer handle returned by _MF_WriterCreate.
; Return values .: Success: the size of the file in bytes; 0 if Finalize did not succeed.
;                  Failure: -1.
; Author ........: Numeric1
; Related .......: _MF_WriterFinalize, _MF_WriterStats
; ===============================================================================================================================
Func _MF_WriterOutputSize($h)
	Local $i = __MF_Lookup($h, $MF_KIND_WRITER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, 0)
	Return SetError($MF_ERR_NONE, 0, $aMF_Handle[$i][$MF_H_WOUTSIZE])
EndFunc   ;==>_MF_WriterOutputSize

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_WriterStats
; Description ...: State of each declared stream, computed from the bytes really accepted by WriteSample.
; Syntax ........: _MF_WriterStats($h)
; Parameters ....: $h - Writer handle returned by _MF_WriterCreate.
; Return values .: Success: 2D array [streamCount][$MF_STAT_COLS].
;                  Failure: "", with @error set to $MF_ERR_HANDLE.
; Author ........: Numeric1
; Remarks .......: The columns are named by the $MF_STAT_* constants: kind, index, frames, bytes, seconds, detail. An
;                  empty array ($a[0][6]) is a created writer with no stream, not an error. A passthrough stream
;                  (_MF_WriterAddCopy) counts its samples but has no input byte count, so its seconds column stays 0.
; Related .......: _MF_WriterOutputSize, _MF_WriterWriteSample
; ===============================================================================================================================
Func _MF_WriterStats($h)
	Local $i = __MF_Lookup($h, $MF_KIND_WRITER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, "")
	Local $n = 0
	For $s = 0 To $MF_W_MAX_STREAMS - 1
		If $aMF_WStream[$i][$s][$MF_W_KIND] <> $MF_W_KIND_NONE Then $n += 1
	Next
	Local $a[$n][$MF_STAT_COLS]
	Local $k = 0
	For $s = 0 To $MF_W_MAX_STREAMS - 1
		If $aMF_WStream[$i][$s][$MF_W_KIND] = $MF_W_KIND_NONE Then ContinueLoop
		Local $iKind = $aMF_WStream[$i][$s][$MF_W_KIND]
		Local $iFrames = $aMF_WStream[$i][$s][$MF_W_FRAMES]
		Local $iBytes = $aMF_WStream[$i][$s][$MF_W_BYTES]
		$a[$k][$MF_STAT_INDEX] = $s
		$a[$k][$MF_STAT_FRAMES] = $iFrames
		$a[$k][$MF_STAT_BYTES] = $iBytes
		If $iKind = $MF_W_KIND_VIDEO Then
			Local $iW = $aMF_WStream[$i][$s][$MF_W_WIDTH]
			Local $iH = $aMF_WStream[$i][$s][$MF_W_HEIGHT]
			Local $iNum = $aMF_WStream[$i][$s][$MF_W_NUM]
			Local $iDen = $aMF_WStream[$i][$s][$MF_W_DEN]
			$a[$k][$MF_STAT_KIND] = "Video"
			If $iNum > 0 Then $a[$k][$MF_STAT_SECONDS] = $iFrames * $iDen / $iNum
			$a[$k][$MF_STAT_DETAIL] = $iW & "x" & $iH & "@" & $iNum & "/" & $iDen
		Else
			Local $iCh = $aMF_WStream[$i][$s][$MF_W_CHANNELS]
			Local $iRate = $aMF_WStream[$i][$s][$MF_W_RATE]
			Local $iBits = $aMF_WStream[$i][$s][$MF_W_BITS]
			Local $iBlock = $aMF_WStream[$i][$s][$MF_W_BLOCK]
			$a[$k][$MF_STAT_KIND] = "Audio"
			If $iRate > 0 And $iBlock > 0 Then $a[$k][$MF_STAT_SECONDS] = $iBytes / ($iRate * $iBlock)
			$a[$k][$MF_STAT_DETAIL] = $iCh & "ch " & $iRate & "Hz " & $iBits & "b"
		EndIf
		$k += 1
	Next
	Return SetError($MF_ERR_NONE, 0, $a)
EndFunc   ;==>_MF_WriterStats

; =================================================================================================================================
; Passthrough: copy compressed samples from a reader into a writer without decoding nor re-encoding.
; ================================================================================================================================

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_WriterAddCopy
; Description ...: Declares a PASSTHROUGH stream on the writer: the compressed type of a reader stream is used both as
;                  output and input, so the sink writer inserts no transform at all.
; Syntax ........: _MF_WriterAddCopy($h, $hReader[, $iStream = $MF_STREAM_FIRST_VIDEO])
; Parameters ....: $h - Writer handle returned by _MF_WriterCreate.
;                  $hReader - Reader handle returned by _MF_Open, opened on the SAME file type the writer produces
;                  (MP4/M4A today: the Windows sink writer accepts H.264 and AAC passthrough).
;                  $iStream - Reader stream: an index 0..n-1, or $MF_STREAM_FIRST_VIDEO / $MF_STREAM_FIRST_AUDIO.
;                  Default: the first video stream.
; Return values .: Success: the writer stream index 0..3.
;                  Failure: -1, with @error set to $MF_ERR_HANDLE / $MF_ERR_STATE (Begin already called) / $MF_ERR_ARG /
;                  $MF_ERR_NOTFOUND / $MF_ERR_FORMAT (the stream is neither video nor audio) / $MF_ERR_FULL (writer
;                  full) / $MF_ERR_CALL / $MF_ERR_HRESULT, and @extended set to the raw HRESULT.
; Author ........: Numeric1
; Remarks .......: The reader must be showing the NATIVE type: do not call _MF_SetFormat on that stream first, or the
;                  type handed over would be decoded pixels. An H.264 + AAC MP4 is remuxed with
;                  AddStream + SetInputMediaType on the same IMFMediaType, both answer S_OK (no decoder, no encoder).
;                  Like the other Add* functions, call it BEFORE _MF_WriterBegin.
; Related .......: _MF_WriterWriteCopy, _MF_Remux, _MF_WriterAddVideo
; ===============================================================================================================================
Func _MF_WriterAddCopy($h, $hReader, $iStream = $MF_STREAM_FIRST_VIDEO)
	Local $i = __MF_Lookup($h, $MF_KIND_WRITER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, -1)
	Local $j = __MF_Lookup($hReader, $MF_KIND_READER)
	If $j = -1 Then Return SetError($MF_ERR_HANDLE, 0, -1)
	If $aMF_Handle[$i][$MF_H_WBEGIN] Then Return SetError($MF_ERR_STATE, 0, -1)
	If $aMF_Handle[$i][$MF_H_WSTREAMS] >= $MF_W_MAX_STREAMS Then Return SetError($MF_ERR_FULL, 0, -1)

	Local $pReader = $aMF_Handle[$j][$MF_H_READER]
	Local $iReal = __MF_ResolveStream($pReader, $iStream)
	If $iReal < 0 Then Return SetError($MF_ERR_NOTFOUND, 0, -1)

	; 1. the CURRENT type of the reader: with no _MF_SetFormat on that stream it is the container's compressed type
	Local $tM = DllStructCreate("ptr")
	Local $r = DllCallAddress("long:stdcall", __MF_Slot($pReader, $R_GetCurrentMediaType), "ptr", $pReader, _
			"dword", $iReal, "ptr", DllStructGetPtr($tM))
	Local $e = @error
	$iMF_LastHR = __MF_HR($r)
	If $e Then
		__MF_ErrCode($e, "IMFSourceReader::GetCurrentMediaType")
		Return SetError($MF_ERR_CALL, $e, -1)
	EndIf
	If $iMF_LastHR <> 0 Or DllStructGetData($tM, 1) = 0 Then
		If $iMF_LastHR = 0 Then $iMF_LastHR = $MF_HR_E_FAIL
		Return SetError($MF_ERR_HRESULT, $iMF_LastHR, -1)
	EndIf
	Local $pType = DllStructGetData($tM, 1)
	Local $sMajor = ""
	__MF_AttGetGUID($pType, $sMF_MT_MAJOR_TYPE, $sMajor)
	Local $sKind = _MF_FormatName($sMajor)
	If $sKind <> "Video" And $sKind <> "Audio" Then
		__MF_Release($pType)
		Return SetError($MF_ERR_FORMAT, 0, -1)
	EndIf

	; 2. AddStream and SetInputMediaType receive the SAME type: output = input, so no MFT is inserted
	Local $pWriter = $aMF_Handle[$i][$MF_H_WRITER]
	Local $pAdd = __MF_Slot($pWriter, $K_AddStream)
	Local $pSet = __MF_Slot($pWriter, $K_SetInputMediaType)
	If $pAdd = 0 Or $pSet = 0 Then
		__MF_Release($pType)
		Return SetError($MF_ERR_CALL, 0, -1)
	EndIf
	Local $tIdx = DllStructCreate("dword")
	$r = DllCallAddress("long:stdcall", $pAdd, "ptr", $pWriter, "ptr", $pType, "ptr", DllStructGetPtr($tIdx))
	$e = @error
	$iMF_LastHR = __MF_HR($r)
	If $e Then
		__MF_ErrCode($e, "IMFSinkWriter::AddStream")
		__MF_Release($pType)
		Return SetError($MF_ERR_CALL, $e, -1)
	EndIf
	If $iMF_LastHR <> 0 Then
		__MF_Release($pType)
		Return SetError($MF_ERR_HRESULT, $iMF_LastHR, -1)
	EndIf
	Local $iIdx = DllStructGetData($tIdx, 1)
	If $iIdx < 0 Or $iIdx >= $MF_W_MAX_STREAMS Then
		__MF_Release($pType)
		Return SetError($MF_ERR_FULL, 0, -1)
	EndIf
	$r = DllCallAddress("long:stdcall", $pSet, "ptr", $pWriter, "dword", $iIdx, "ptr", $pType, "ptr", 0)
	$e = @error
	$iMF_LastHR = __MF_HR($r)
	If $e Then
		__MF_ErrCode($e, "IMFSinkWriter::SetInputMediaType")
		__MF_Release($pType)
		Return SetError($MF_ERR_CALL, $e, -1)
	EndIf
	If $iMF_LastHR <> 0 Then
		__MF_Release($pType)
		Return SetError($MF_ERR_HRESULT, $iMF_LastHR, -1)
	EndIf

	; 3. bookkeeping, from the type itself (the statistics stay meaningful)
	Local $a = __MF_TypeToArray($pType)
	$aMF_WStream[$i][$iIdx][$MF_W_KIND] = ($sKind = "Video") ? $MF_W_KIND_VIDEO : $MF_W_KIND_AUDIO
	$aMF_WStream[$i][$iIdx][$MF_W_INDEX] = $iIdx
	$aMF_WStream[$i][$iIdx][$MF_W_INPUT] = $MF_INPUT_COPY
	$aMF_WStream[$i][$iIdx][$MF_W_WIDTH] = $a[2]
	$aMF_WStream[$i][$iIdx][$MF_W_HEIGHT] = $a[3]
	$aMF_WStream[$i][$iIdx][$MF_W_NUM] = $a[4]
	$aMF_WStream[$i][$iIdx][$MF_W_DEN] = $a[5]
	If $sKind = "Audio" Then
		Local $iCh = 0, $iRate = 0, $iBits = 0, $iBlock = 0
		__MF_AttGetU32($pType, $sMF_MT_AUDIO_NUM_CHANNELS, $iCh)
		__MF_AttGetU32($pType, $sMF_MT_AUDIO_SAMPLES_PER_SECOND, $iRate)
		__MF_AttGetU32($pType, $sMF_MT_AUDIO_BITS_PER_SAMPLE, $iBits)
		__MF_AttGetU32($pType, $sMF_MT_AUDIO_BLOCK_ALIGNMENT, $iBlock)
		$aMF_WStream[$i][$iIdx][$MF_W_CHANNELS] = $iCh
		$aMF_WStream[$i][$iIdx][$MF_W_RATE] = $iRate
		$aMF_WStream[$i][$iIdx][$MF_W_BITS] = $iBits
		$aMF_WStream[$i][$iIdx][$MF_W_BLOCK] = $iBlock
	EndIf
	__MF_Release($pType)
	$aMF_Handle[$i][$MF_H_WSTREAMS] += 1
	Return SetError($MF_ERR_NONE, 0, $iIdx)
EndFunc   ;==>_MF_WriterAddCopy

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_WriterWriteCopy
; Description ...: Writes the LAST sample read by _MF_ReadSample on a passthrough stream, unchanged.
; Syntax ........: _MF_WriterWriteCopy($h, $iStream, $hReader)
; Parameters ....: $h - Writer handle returned by _MF_WriterCreate.
;                  $iStream - Stream index returned by _MF_WriterAddCopy.
;                  $hReader - Reader handle whose last _MF_ReadSample call returned the sample.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_STATE (not Begin, finalized, no sample
;                  read) / $MF_ERR_ARG (the writer stream is not a passthrough one) / $MF_ERR_CALL / $MF_ERR_HRESULT,
;                  and @extended set to the raw HRESULT.
; Author ........: Numeric1
; Remarks .......: The IMFSample OBJECT is handed to IMFSinkWriter::WriteSample as-is: timestamp, duration, keyframe
;                  flag and buffer are the source ones, so the copy is bit-exact and no byte is touched. The reader's
;                  buffer is unlocked (the sink writer requires it) and released: _MF_CopySample and the bytes of
;                  _MF_SampleInfo are no longer valid for that sample, _MF_IsKeyFrame still is. _MF_ReadSample drops
;                  the sample at the next call anyway.
; Related .......: _MF_WriterAddCopy, _MF_Remux, _MF_WriterWriteSample
; ===============================================================================================================================
Func _MF_WriterWriteCopy($h, $iStream, $hReader)
	Local $i = __MF_Lookup($h, $MF_KIND_WRITER)
	If $i = -1 Then Return SetError($MF_ERR_HANDLE, 0, 0)
	Local $j = __MF_Lookup($hReader, $MF_KIND_READER)
	If $j = -1 Then Return SetError($MF_ERR_HANDLE, 0, 0)
	If Not $aMF_Handle[$i][$MF_H_WBEGIN] Or $aMF_Handle[$i][$MF_H_WFINAL] Then Return SetError($MF_ERR_STATE, 0, 0)
	Local $iSlotW = 0
	If Not __MF_WriterStreamIndex($i, $iStream, $iSlotW) Then Return SetError($MF_ERR_ARG, 0, 0)
	If Not ($aMF_WStream[$i][$iSlotW][$MF_W_INPUT] == $MF_INPUT_COPY) Then Return SetError($MF_ERR_ARG, 0, 0)
	Local $pSample = $aMF_Handle[$j][$MF_H_SAMPLE]
	If $pSample = 0 Then Return SetError($MF_ERR_STATE, 0, 0)

	; WriteSample wants an UNLOCKED buffer: the reader's lock is given back before the hand-over
	__MF_ReleaseSampleBuffer($j)
	Local $r = DllCallAddress("long:stdcall", __MF_Slot($aMF_Handle[$i][$MF_H_WRITER], $K_WriteSample), _
			"ptr", $aMF_Handle[$i][$MF_H_WRITER], "dword", $iSlotW, "ptr", $pSample)
	Local $e = @error
	$iMF_LastHR = __MF_HR($r)
	If $e Then
		__MF_ErrCode($e, "IMFSinkWriter::WriteSample")
		Return SetError($MF_ERR_CALL, $e, 0)
	EndIf
	If $iMF_LastHR <> 0 Then Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)
	$aMF_WStream[$i][$iSlotW][$MF_W_FRAMES] += 1
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_WriterWriteCopy

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_Remux
; Description ...: Copies every video and audio stream of a file into a new MP4/M4A without decoding nor re-encoding.
; Syntax ........: _MF_Remux($sIn, $sOut[, $iFlags = $MF_OPEN_NONE])
; Parameters ....: $sIn - Source file.
;                  $sOut - Destination file; an existing file is replaced.
;                  $iFlags - Reader flags ($MF_OPEN_*). Leave the default: a converter would decode the streams.
; Return values .: Success: array indexable by $MF_REMUX_*: total samples, video samples, audio samples, output size,
;                  source duration.
;                  Failure: 0, with @error set to $MF_ERR_NOTFOUND / $MF_ERR_FORMAT (no usable stream) / $MF_ERR_FILE
;                  or any error of _MF_Open, _MF_WriterAddCopy, _MF_ReadSample, _MF_WriterWriteCopy and
;                  _MF_WriterFinalize, with @extended set to the raw HRESULT.
; Author ........: Numeric1
; Remarks .......: On the synthetic clip: 144 samples (50 video, 94 audio), output 40886 bytes for a
;                  40850-byte source, same duration. Streams that are neither video nor audio are deselected and
;                  skipped. The source is read with ANY_STREAM and each sample goes to the writer stream declared for
;                  it. _MF_Startup is started here if needed (and stopped afterwards).
; Related .......: _MF_WriterAddCopy, _MF_WriterWriteCopy, _MF_Open
; ===============================================================================================================================
Func _MF_Remux($sIn, $sOut, $iFlags = $MF_OPEN_NONE)

	; File-to-file job like _MF_Probe: it may start Media Foundation itself.

	Local $bOwnStart = ($iMF_StartupRef = 0)

	If $bOwnStart Then

		If Not _MF_Startup() Then Return SetError(@error, 0, 0)

	EndIf

	Local $r = __MF_RemuxCore($sIn, $sOut, $iFlags)

	Local $e = @error, $x = @extended

	If $bOwnStart Then _MF_Shutdown()

	Return SetError($e, $x, $r)

EndFunc   ;==>_MF_Remux



; #INTERNAL_USE_ONLY# ===========================================================================================================

; Name ..........: __MF_RemuxCore

; Description ...: Body of _MF_Remux; expects Media Foundation to be started by the caller.

; ===============================================================================================================================

Func __MF_RemuxCore($sIn, $sOut, $iFlags = $MF_OPEN_NONE)
	; 1. source reader, native types (no SetFormat anywhere: the reader must return the compressed streams)
	Local $hR = _MF_Open($sIn, $iFlags)
	If $hR = 0 Then Return SetError(@error, @extended, 0)
	Local $e = 0, $x = 0
	Local $n = _MF_StreamCount($hR)
	If $n <= 0 Then
		$e = @error
		$x = @extended
		_MF_Close($hR)
		Return SetError(($e = 0) ? $MF_ERR_NOTFOUND : $e, $x, 0)
	EndIf
	Local $fDur = _MF_Duration($hR)

	; 2. destination writer
	Local $hW = _MF_WriterCreate($sOut)
	If $hW = 0 Then
		$e = @error
		$x = @extended
		_MF_Close($hR)
		Return SetError($e, $x, 0)
	EndIf
	; slot indices of the two handles: the internals work on slots, the public API on generation handles
	Local $iSlotR = __MF_Lookup($hR, $MF_KIND_READER)
	Local $iSlotW = __MF_Lookup($hW, $MF_KIND_WRITER)

	; 3. one passthrough stream per usable source stream, with the reader index -> writer index mapping
	Local $aMap[$n]
	Local $iKeep = 0
	For $s = 0 To $n - 1
		$aMap[$s] = -1
	Next
	For $s = 0 To $n - 1
		Local $iW = _MF_WriterAddCopy($hW, $hR, $s)
		If $iW = -1 Then
			$e = @error
			$x = @extended
			If $e = $MF_ERR_FORMAT Then
				_MF_SetStreamSelection($hR, $s, False) ; data or subtitle: not written, not read
				ContinueLoop
			EndIf
			_MF_WriterClose($hW)
			_MF_Close($hR)
			Return SetError($e, $x, 0)
		EndIf
		$aMap[$s] = $iW
		_MF_SetStreamSelection($hR, $s, True)
		$iKeep += 1
	Next
	If $iKeep = 0 Then
		_MF_WriterClose($hW)
		_MF_Close($hR)
		Return SetError($MF_ERR_FORMAT, 0, 0)
	EndIf
	If Not _MF_WriterBegin($hW) Then
		$e = @error
		$x = @extended
		_MF_WriterClose($hW)
		_MF_Close($hR)
		Return SetError($e, $x, 0)
	EndIf

	; 4. sample by sample: the IMFSample itself is handed to WriteSample, no byte is copied here
	Local $iTotal = 0, $iVideo = 0, $iAudio = 0
	Local $bRead = 0, $iReal = 0
	While True
		$bRead = _MF_ReadSample($hR, $MF_STREAM_ANY)
		$e = @error
		$x = @extended
		If Not $bRead Then
			; a stream tick is neither a sample nor an end: the reader answers EOF for both, the flag separates them
			If $e = $MF_ERR_EOF And BitAND($aMF_Handle[$iSlotR][$MF_H_FLAGS], $MF_READERF_STREAMTICK) Then ContinueLoop
			If $e <> $MF_ERR_EOF Then
				_MF_WriterClose($hW)
				_MF_Close($hR)
				Return SetError($e, $x, 0)
			EndIf
			ExitLoop
		EndIf
		$iReal = $aMF_Handle[$iSlotR][$MF_H_STREAM]
		If $iReal < 0 Or $iReal >= $n Or $aMap[$iReal] < 0 Then
			__MF_DropFrame($iSlotR)
			ContinueLoop
		EndIf
		If Not _MF_WriterWriteCopy($hW, $aMap[$iReal], $hR) Then
			$e = @error
			$x = @extended
			__MF_DropFrame($iSlotR)
			_MF_WriterClose($hW)
			_MF_Close($hR)
			Return SetError($e, $x, 0)
		EndIf
		__MF_DropFrame($iSlotR)
		$iTotal += 1
		If $aMF_WStream[$iSlotW][$aMap[$iReal]][$MF_W_KIND] = $MF_W_KIND_VIDEO Then
			$iVideo += 1
		Else
			$iAudio += 1
		EndIf
	WEnd

	; 5. Finalize writes the index, Close releases both objects
	Local $bFinal = _MF_WriterFinalize($hW)
	$e = @error
	$x = @extended
	Local $sz = _MF_WriterOutputSize($hW)
	_MF_WriterClose($hW)
	_MF_Close($hR)
	If Not $bFinal Then Return SetError($e, $x, 0)

	Local $aOut[$MF_REMUX_COLS]
	$aOut[$MF_REMUX_SAMPLES] = $iTotal
	$aOut[$MF_REMUX_VIDEO] = $iVideo
	$aOut[$MF_REMUX_AUDIO] = $iAudio
	$aOut[$MF_REMUX_BYTES] = $sz
	$aOut[$MF_REMUX_SECONDS] = $fDur
	Return SetError($MF_ERR_NONE, 0, $aOut)
EndFunc   ;==>__MF_RemuxCore

; =================================================================================================================================
; High-level helpers: one call for the common whole-file jobs. Each one starts and stops Media Foundation itself, so it also
; works from a script that never called _MF_Startup.
; ================================================================================================================================

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_Probe
; Description ...: Reads the structure of a file without decoding it: duration, streams, kinds, sizes, audio geometry,
;                  native type count and metadata count.
; Syntax ........: _MF_Probe($sFile)
; Parameters ....: $sFile - Local media file.
; Return values .: Success: 2D array [$streams + 1][$MF_PROBE_COLS]: row 0 is GLOBAL, rows 1..n are the streams in file
;                  order, all indexable by $MF_PROBE_*.
;                  Failure: "", with @error set to the error of _MF_Startup / _MF_Open, or @extended = raw HRESULT.
; Author ........: Numeric1
; Remarks .......: The metadata count comes from the Windows property store (_MF_MetadataRead), the same source as the
;                  tags Explorer shows. Nothing is decoded: this is fast even on a large file.
; Related .......: _MF_Snapshot, _MF_ExtractAudio, _MF_StreamInfo
; ===============================================================================================================================
Func _MF_Probe($sFile)
	If Not _MF_Startup() Then
		Local $eS = @error
		Return SetError($eS, 0, "")
	EndIf
	Local $h = _MF_Open($sFile)
	If $h = 0 Then
		Local $eO = @error, $xO = @extended
		_MF_Shutdown()
		Return SetError($eO, $xO, "")
	EndIf
	Local $iStreams = _MF_StreamCount($h)
	If $iStreams < 0 Then
		Local $eC = @error, $xC = @extended
		_MF_Close($h)
		_MF_Shutdown()
		Return SetError($eC, $xC, "")
	EndIf

	Local $aOut[$iStreams + 1][$MF_PROBE_COLS]
	Local $aMeta = _MF_MetadataRead($sFile)
	Local $iMeta = IsArray($aMeta) ? $aMeta[0][$MF_META_NAME] : 0
	$aOut[0][$MF_PROBE_NAME] = "GLOBAL"
	$aOut[0][$MF_PROBE_DURATION] = _MF_Duration($h)
	$aOut[0][$MF_PROBE_STREAMS] = $iStreams
	$aOut[0][$MF_PROBE_BYTES] = FileGetSize($sFile)
	$aOut[0][$MF_PROBE_MIME] = _MF_GetPresentationAttribute($h, $sMF_PD_MIME_TYPE)
	$aOut[0][$MF_PROBE_METADATA] = $iMeta

	For $s = 0 To $iStreams - 1
		Local $r = $s + 1
		Local $a = _MF_StreamInfo($h, $s)
		$aOut[$r][$MF_PROBE_NAME] = $s
		$aOut[$r][$MF_PROBE_SELECTED] = _MF_GetStreamSelection($h, $s)
		$aOut[$r][$MF_PROBE_NATIVE_TYPES] = _MF_NativeTypeCount($h, $s)
		If IsArray($a) Then
			$aOut[$r][$MF_PROBE_KIND] = $a[$MF_INFO_KIND]
			$aOut[$r][$MF_PROBE_SUBTYPE] = $a[$MF_INFO_SUBTYPE]
			$aOut[$r][$MF_PROBE_WIDTH] = $a[$MF_INFO_WIDTH]
			$aOut[$r][$MF_PROBE_HEIGHT] = $a[$MF_INFO_HEIGHT]
			If $a[$MF_INFO_DEN] > 0 Then $aOut[$r][$MF_PROBE_FPS] = Round($a[$MF_INFO_NUM] / $a[$MF_INFO_DEN], 3)
			$aOut[$r][$MF_PROBE_BITRATE] = $a[$MF_INFO_BITRATE]
		EndIf
		If $aOut[$r][$MF_PROBE_KIND] = "Audio" Then
			Local $aA = _MF_AudioInfo($h, $s)
			If IsArray($aA) Then
				$aOut[$r][$MF_PROBE_AUDIO_CHANNELS] = $aA[$MF_AUDIO_CHANNELS]
				$aOut[$r][$MF_PROBE_AUDIO_RATE] = $aA[$MF_AUDIO_RATE]
				$aOut[$r][$MF_PROBE_AUDIO_BITS] = $aA[$MF_AUDIO_BITS]
				$aOut[$r][$MF_PROBE_AUDIO_BLOCK] = $aA[$MF_AUDIO_BLOCK]
			EndIf
		EndIf
	Next
	_MF_Close($h)
	_MF_Shutdown()
	Return SetError($MF_ERR_NONE, 0, $aOut)
EndFunc   ;==>_MF_Probe

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_Snapshot
; Description ...: Saves one decoded frame at a given second, as BMP, PNG or JPEG according to the file extension.
; Syntax ........: _MF_Snapshot($sFile, $fSeconds, $sOutput)
; Parameters ....: $sFile - Local media file.
;                  $fSeconds - Position in seconds; the reader lands on the preceding keyframe.
;                  $sOutput - Destination: .bmp, .png, .jpg or .jpeg.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to the error of the open / format / read / save step, or $MF_ERR_ARG
;                  for an unknown extension.
; Author ........: Numeric1
; Remarks .......: Opens with $MF_OPEN_ADVANCED_PROCESSING and requests RGB32 on the first video stream, then
;                  closes everything. The three exporters have the same RGB32 contract.
; Related .......: _MF_Probe, _MF_SaveBMP, _MF_SavePNG, _MF_SaveJPEG
; ===============================================================================================================================
Func _MF_Snapshot($sFile, $fSeconds, $sOutput)
	Local $sExt = StringLower(__MF_FileExtension($sOutput))
	If $sExt <> ".bmp" And $sExt <> ".png" And $sExt <> ".jpg" And $sExt <> ".jpeg" Then Return SetError($MF_ERR_ARG, 0, 0)
	If Not _MF_Startup() Then
		Local $eS = @error
		Return SetError($eS, 0, 0)
	EndIf
	Local $h = _MF_Open($sFile, $MF_OPEN_ADVANCED_PROCESSING)
	If $h = 0 Then
		Local $eO = @error, $xO = @extended
		_MF_Shutdown()
		Return SetError($eO, $xO, 0)
	EndIf
	Local $eStep = $MF_ERR_NONE, $xStep = 0, $bOk = _MF_SetFormat($h, "RGB32", $MF_STREAM_FIRST_VIDEO)
	If $bOk Then $bOk = _MF_Seek($h, $fSeconds)
	If $bOk Then $bOk = _MF_ReadSample($h, $MF_STREAM_FIRST_VIDEO)
	If Not $bOk Then
		$eStep = @error
		$xStep = @extended
	Else
		Switch $sExt
			Case ".bmp"
				$bOk = _MF_SaveBMP($h, $sOutput)
			Case ".png"
				$bOk = _MF_SavePNG($h, $sOutput)
			Case Else
				$bOk = _MF_SaveJPEG($h, $sOutput)
		EndSwitch
		If Not $bOk Then
			$eStep = @error
			$xStep = @extended
		EndIf
	EndIf
	_MF_Close($h)
	_MF_Shutdown()
	If Not $bOk Then Return SetError($eStep, $xStep, 0)
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_Snapshot

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_ExtractAudio
; Description ...: Extracts the whole audio track of a file into a WAV, in one call.
; Syntax ........: _MF_ExtractAudio($sFile, $sOutput)
; Parameters ....: $sFile - Local media file.
;                  $sOutput - Destination .wav.
; Return values .: Success: the PCM bytes written (same as _MF_ExtractWAV).
;                  Failure: 0, with @error set to the error of the open / extraction step.
; Author ........: Numeric1
; Remarks .......: Seeks to 0 first, so the whole track is extracted even if the file was opened elsewhere.
; Related .......: _MF_Probe, _MF_ExtractWAV, _MF_SetPCM
; ===============================================================================================================================
Func _MF_ExtractAudio($sFile, $sOutput)
	If Not _MF_Startup() Then
		Local $eS = @error
		Return SetError($eS, 0, 0)
	EndIf
	Local $h = _MF_Open($sFile)
	If $h = 0 Then
		Local $eO = @error, $xO = @extended
		_MF_Shutdown()
		Return SetError($eO, $xO, 0)
	EndIf
	Local $iBytes = _MF_ExtractWAV($h, $sOutput)
	Local $eW = @error, $xW = @extended
	_MF_Close($h)
	_MF_Shutdown()
	Return SetError($eW, $xW, $iBytes)
EndFunc   ;==>_MF_ExtractAudio

; =================================================================================================================================
; Capture devices: enumerate, open, inspect formats, record to MP4.
; =================================================================================================================================

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_DeviceEnumerate
; Description ...: Enumerates the IMFActivate objects of one capture class (MFEnumDeviceSources). Returns the count (0 if
;                  none), or -1 on failure, and fills $aActivates with the pointers (the caller releases each one).
; Remarks .......: Parameters: $sTypeGuid - source type GUID of the class; $aActivates - [out] array of IMFActivate*.
; ===============================================================================================================================
Func __MF_DeviceEnumerate($sTypeGuid, ByRef $aActivates)
	$aActivates = 0
	Local $tA = DllStructCreate("ptr")
	Local $r = DllCall("mfplat.dll", "long:stdcall", "MFCreateAttributes", "ptr", DllStructGetPtr($tA), "dword", 1)
	If @error Or __MF_HR($r) <> 0 Then Return -1
	Local $pAttrs = DllStructGetData($tA, 1)
	__MF_AttSetGUID($pAttrs, $sMF_DEVSOURCE_ATTRIBUTE_SOURCE_TYPE, $sTypeGuid)
	Local $tDev = DllStructCreate("ptr"), $tCount = DllStructCreate("dword")
	$r = DllCall("mf.dll", "long:stdcall", "MFEnumDeviceSources", "ptr", $pAttrs, _
			"ptr", DllStructGetPtr($tDev), "ptr", DllStructGetPtr($tCount))
	Local $e = @error, $hr = __MF_HR($r)
	__MF_Release($pAttrs)
	If $e Then Return -1
	If $hr <> 0 Then
		$iMF_LastHR = $hr
		Return -1
	EndIf
	Local $n = DllStructGetData($tCount, 1), $pArray = DllStructGetData($tDev, 1)
	If $n = 0 Or $pArray = 0 Then Return 0
	Local $a[$n]
	For $i = 0 To $n - 1
		$a[$i] = DllStructGetData(DllStructCreate("ptr", $pArray + $i * (@AutoItX64 ? 8 : 4)), 1)
	Next
	DllCall("ole32.dll", "none:stdcall", "CoTaskMemFree", "ptr", $pArray)
	$aActivates = $a
	Return $n
EndFunc   ;==>__MF_DeviceEnumerate

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_DevicesFree
; Description ...: Releases an array filled by __MF_DeviceEnumerate. Returns none.
; ===============================================================================================================================
Func __MF_DevicesFree($aActivates)
	If Not IsArray($aActivates) Then Return
	For $i = 0 To UBound($aActivates) - 1
		__MF_Release($aActivates[$i])
	Next
EndFunc   ;==>__MF_DevicesFree

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_DeviceActivate
; Description ...: Finds a capture device by its identifier (symbolic link) or friendly name, and activates its
;                  IMFMediaSource. Returns hRESULT (0 = S_OK); $pSource is 0 on failure.
; Remarks .......: Parameters: $sId - identifier returned by _MF_EnumDevices; $sTypeGuid - capture class;
;                  $pSource - [out] IMFMediaSource* (the caller releases it).
; ===============================================================================================================================
Func __MF_DeviceActivate($sId, $sTypeGuid, ByRef $pSource)
	$pSource = 0
	Local $aAct = 0
	Local $c = __MF_DeviceEnumerate($sTypeGuid, $aAct)
	If $c < 0 Then Return $iMF_LastHR
	If $c = 0 Then Return $MF_HR_E_FAIL
	Local $pFound = 0
	For $i = 0 To $c - 1
		Local $sLink = __MF_AttItem($aAct[$i], $sMF_DEVSOURCE_ATTRIBUTE_SOURCE_TYPE_VIDCAP_SYMBOLIC_LINK)
		If $sLink = "" Then $sLink = __MF_AttItem($aAct[$i], $sMF_DEVSOURCE_ATTRIBUTE_SOURCE_TYPE_AUDCAP_SYMBOLIC_LINK)
		Local $sName = __MF_AttItem($aAct[$i], $sMF_DEVSOURCE_ATTRIBUTE_FRIENDLY_NAME)
		If $sLink = $sId Or $sName = $sId Then
			$pFound = $aAct[$i]
			ExitLoop
		EndIf
	Next
	If $pFound = 0 Then
		__MF_DevicesFree($aAct)
		Return $MF_HR_E_FAIL
	EndIf
	Local $tIID = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tIID, $sIID_IMFMediaSource)
	Local $tSrc = DllStructCreate("ptr")
	Local $r = DllCallAddress("long:stdcall", __MF_Slot($pFound, $IA_ActivateObject), "ptr", $pFound, _
			"ptr", DllStructGetPtr($tIID), "ptr", DllStructGetPtr($tSrc))
	Local $e = @error, $hr = __MF_HR($r)
	__MF_DevicesFree($aAct)
	If $e Then Return $MF_HR_E_FAIL
	If $hr <> 0 Then Return $hr
	$pSource = DllStructGetData($tSrc, 1)
	If $pSource = 0 Then Return $MF_HR_E_FAIL
	Return 0
EndFunc   ;==>__MF_DeviceActivate

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_EnumDevices
; Description ...: Lists the capture devices of the system (cameras, microphones) through MFEnumDeviceSources.
; Syntax ........: _MF_EnumDevices([$iKind = $MF_DEVICE_ALL])
; Parameters ....: $iKind - $MF_DEVICE_VIDEO, $MF_DEVICE_AUDIO or $MF_DEVICE_ALL (default).
; Return values .: Success: 2D array [n][$MF_DEVICE_COLS] with $MF_DEVICE_NAME, $MF_DEVICE_ID and $MF_DEVICE_KIND;
;                  a single row with empty cells when no device is present.
;                  Failure: "", with @error set to the startup error or $MF_ERR_HRESULT, and @extended = raw HRESULT.
; Author ........: Numeric1
; Remarks .......: The identifier is the device symbolic link, or its friendly name if the system gives none: pass
;                  it to _MF_OpenDevice, _MF_EnumDeviceFormats or _MF_CaptureToMP4. Starts and stops Media
;                  Foundation itself (nested calls are safe).
; Related .......: _MF_OpenDevice, _MF_EnumDeviceFormats, _MF_CaptureToMP4
; ===============================================================================================================================
Func _MF_EnumDevices($iKind = $MF_DEVICE_ALL)
	If Not _MF_Startup() Then
		Local $eS = @error
		Return SetError($eS, 0, "")
	EndIf
	Local $aOut[1][$MF_DEVICE_COLS]
	Local $n = 0
	Local $aTypes[2] = [$sMF_DEVSOURCE_ATTRIBUTE_SOURCE_TYPE_VIDCAP_GUID, $sMF_DEVSOURCE_ATTRIBUTE_SOURCE_TYPE_AUDCAP_GUID]
	Local $aLinks[2] = [$sMF_DEVSOURCE_ATTRIBUTE_SOURCE_TYPE_VIDCAP_SYMBOLIC_LINK, $sMF_DEVSOURCE_ATTRIBUTE_SOURCE_TYPE_AUDCAP_SYMBOLIC_LINK]
	Local $aKinds[2] = ["Video", "Audio"]
	For $k = 0 To 1
		If $iKind <> $MF_DEVICE_ALL And $iKind <> $k Then ContinueLoop
		Local $aAct = 0
		Local $c = __MF_DeviceEnumerate($aTypes[$k], $aAct)
		If $c < 0 Then
			Local $hr = $iMF_LastHR
			_MF_Shutdown()
			Return SetError($MF_ERR_HRESULT, $hr, "")
		EndIf
		For $i = 0 To $c - 1
			ReDim $aOut[$n + 1][$MF_DEVICE_COLS]
			$aOut[$n][$MF_DEVICE_NAME] = __MF_AttItem($aAct[$i], $sMF_DEVSOURCE_ATTRIBUTE_FRIENDLY_NAME)
			$aOut[$n][$MF_DEVICE_ID] = __MF_AttItem($aAct[$i], $aLinks[$k])
			If $aOut[$n][$MF_DEVICE_ID] = "" Then $aOut[$n][$MF_DEVICE_ID] = $aOut[$n][$MF_DEVICE_NAME]
			$aOut[$n][$MF_DEVICE_KIND] = $aKinds[$k]
			$n += 1
		Next
		__MF_DevicesFree($aAct)
	Next
	_MF_Shutdown()
	Return SetError($MF_ERR_NONE, 0, $aOut)
EndFunc   ;==>_MF_EnumDevices

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_OpenDevice
; Description ...: Opens a capture device as a reader, exactly like _MF_Open opens a file.
; Syntax ........: _MF_OpenDevice($sId[, $iKind = $MF_DEVICE_VIDEO[, $iFlags = $MF_OPEN_ADVANCED_PROCESSING]])
; Parameters ....: $sId - Identifier returned by _MF_EnumDevices.
;                  $iKind - $MF_DEVICE_VIDEO (default) or $MF_DEVICE_AUDIO.
;                  $iFlags - $MF_OPEN_* flags. Default: $MF_OPEN_ADVANCED_PROCESSING, needed for RGB32.
; Return values .: Success: handle 1..N, used by every reader function (_MF_SetFormat, _MF_ReadSample,
;                  _MF_NativeTypes, _MF_SavePNG...).
;                  Failure: 0, with @error set to $MF_ERR_NOTFOUND (unknown identifier or class), $MF_ERR_CALL /
;                  $MF_ERR_HRESULT, and @extended = raw HRESULT.
; Author ........: Numeric1
; Remarks .......: _MF_Startup must have been called (as for _MF_Open). The device stays active until _MF_Close.
;                  The default device type is used until _MF_SetDeviceFormat or _MF_SetFormat changes it.
; Related .......: _MF_EnumDevices, _MF_SetDeviceFormat, _MF_EnumDeviceFormats, _MF_CaptureToMP4
; ===============================================================================================================================
Func _MF_OpenDevice($sId, $iKind = $MF_DEVICE_VIDEO, $iFlags = $MF_OPEN_ADVANCED_PROCESSING)
	If $iMF_StartupThread <> 0 And $iMF_StartupThread <> __MF_CurrentThreadId() Then Return SetError($MF_ERR_THREAD, 0, 0)
	If $iKind <> $MF_DEVICE_VIDEO And $iKind <> $MF_DEVICE_AUDIO Then Return SetError($MF_ERR_ARG, 0, 0)
	Local $iSlot = 0
	For $i = 1 To $MF_MAX_HANDLES
		If $aMF_Handle[$i][$MF_H_KIND] = $MF_KIND_NONE Then
			$iSlot = $i
			ExitLoop
		EndIf
	Next
	If $iSlot = 0 Then Return SetError($MF_ERR_FULL, 0, 0)

	Local $pSource = 0
	Local $sType = $iKind = $MF_DEVICE_AUDIO ? $sMF_DEVSOURCE_ATTRIBUTE_SOURCE_TYPE_AUDCAP_GUID : $sMF_DEVSOURCE_ATTRIBUTE_SOURCE_TYPE_VIDCAP_GUID
	Local $iHR = __MF_DeviceActivate($sId, $sType, $pSource)
	If $iHR <> 0 Or $pSource = 0 Then Return SetError($iHR = $MF_HR_E_FAIL ? $MF_ERR_NOTFOUND : $MF_ERR_HRESULT, $iHR, 0)

	Local $pAttrs = 0
	If $iFlags <> $MF_OPEN_NONE Then
		Local $tA = DllStructCreate("ptr")
		Local $rA = DllCall("mfplat.dll", "long:stdcall", "MFCreateAttributes", "ptr", DllStructGetPtr($tA), "dword", 4)
		If @error Or __MF_HR($rA) <> 0 Then
			__MF_Release($pSource)
			Return SetError($MF_ERR_CALL, @error, 0)
		EndIf
		$pAttrs = DllStructGetData($tA, 1)
		__MF_AttSetU32($pAttrs, $sMF_READER_ENABLE_VIDEO_PROCESSING, BitAND($iFlags, $MF_OPEN_VIDEO_PROCESSING) ? 1 : 0)
		__MF_AttSetU32($pAttrs, $sMF_READER_ENABLE_ADVANCED_VIDEO_PROCESSING, BitAND($iFlags, $MF_OPEN_ADVANCED_PROCESSING) ? 1 : 0)
	EndIf
	Local $tR = DllStructCreate("ptr")
	Local $r = DllCall("mfreadwrite.dll", "long:stdcall", "MFCreateSourceReaderFromMediaSource", _
			"ptr", $pSource, "ptr", $pAttrs, "ptr", DllStructGetPtr($tR))
	Local $e = @error, $hr = __MF_HR($r)
	If $pAttrs Then __MF_Release($pAttrs)
	__MF_Release($pSource)
	If $e Then Return SetError($MF_ERR_CALL, $e, 0)
	If $hr <> 0 Or DllStructGetData($tR, 1) = 0 Then Return SetError($MF_ERR_HRESULT, $hr, 0)

	Local $pCreated = DllStructGetData($tR, 1), $pReader = 0
	$iHR = __MF_QI($pCreated, $sIID_IMFSourceReader, $pReader)
	__MF_Release($pCreated)
	If $iHR <> 0 Or $pReader = 0 Then Return SetError($MF_ERR_HRESULT, $iHR, 0)
	If Not __MF_ReaderAttach($iSlot, $pReader, $iFlags, $sId, False) Then
		__MF_Release($pReader)
		Return SetError($MF_ERR_CALL, 0, 0)
	EndIf
	Return SetError($MF_ERR_NONE, 0, __MF_HandleForSlot($iSlot))
EndFunc   ;==>_MF_OpenDevice

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_SetDeviceFormat
; Description ...: Selects one exact NATIVE format of a capture device, by its type index.
; Syntax ........: _MF_SetDeviceFormat($h, $iTypeIndex[, $iStream = 0])
; Parameters ....: $h - Device reader handle from _MF_OpenDevice.
;                  $iTypeIndex - Index in the native type list (see _MF_EnumDeviceFormats or _MF_NativeTypes).
;                  $iStream - Real stream index. Default: 0, the first stream of a capture device.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_NOTFOUND / $MF_ERR_CALL / $MF_ERR_HRESULT.
; Author ........: Numeric1
; Remarks .......: The type is applied as-is: no converter is inserted. Use it to pick a camera mode (size, rate),
;                  then _MF_SetFormat for the conversion you want.
; Related .......: _MF_EnumDeviceFormats, _MF_OpenDevice, _MF_SetFormat
; ===============================================================================================================================
Func _MF_SetDeviceFormat($h, $iTypeIndex, $iStream = 0)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, 0)
	Local $pReader = $aMF_Handle[$i][$MF_H_READER]
	Local $iReal = __MF_ResolveStream($pReader, $iStream)
	If $iReal < 0 Then Return SetError($MF_ERR_NOTFOUND, 0, 0)
	Local $tM = DllStructCreate("ptr")
	Local $r = DllCallAddress("long:stdcall", __MF_Slot($pReader, $R_GetNativeMediaType), "ptr", $pReader, _
			"dword", Int($iReal), "dword", Int($iTypeIndex), "ptr", DllStructGetPtr($tM))
	Local $e = @error, $hr = __MF_HR($r)
	Local $pType = DllStructGetData($tM, 1)
	If $e Then Return SetError($MF_ERR_CALL, $e, 0)
	If $hr <> 0 Or $pType = 0 Then Return SetError($MF_ERR_NOTFOUND, $hr, 0)
	$r = DllCallAddress("long:stdcall", __MF_Slot($pReader, $R_SetCurrentMediaType), "ptr", $pReader, _
			"dword", Int($iReal), "ptr", 0, "ptr", $pType)
	$e = @error
	$hr = __MF_HR($r)
	__MF_Release($pType)
	If $e Then Return SetError($MF_ERR_CALL, $e, 0)
	If $hr <> 0 Then Return SetError($MF_ERR_HRESULT, $hr, 0)
	__MF_DropFrame($i)
	Local $a = _MF_CurrentInfo($h, $iReal)
	If IsArray($a) Then __MF_RsSet($i, $iReal, $a[$MF_INFO_SUBTYPE], $a[$MF_INFO_WIDTH], $a[$MF_INFO_HEIGHT], 0, 0, 0, 0, 0)
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_SetDeviceFormat

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_EnumDeviceFormats
; Description ...: Lists every NATIVE format of a capture device.
; Syntax ........: _MF_EnumDeviceFormats($sId[, $iKind = $MF_DEVICE_VIDEO])
; Parameters ....: $sId - Identifier returned by _MF_EnumDevices.
;                  $iKind - $MF_DEVICE_VIDEO (default) or $MF_DEVICE_AUDIO.
; Return values .: Success: 2D array [n][8]: [type index, kind, subtype, width, height, rate numerator, rate denominator,
;                  bitrate] (the same columns as _MF_StreamInfo, with the index in front). One row with empty cells if
;                  the device exposes no type.
;                  Failure: "", with @error set to the open error or $MF_ERR_HRESULT.
; Author ........: Numeric1
; Remarks .......: Opens the device for the enumeration and closes it at once, so the camera light may blink.
;                  _MF_Startup is needed (the function does not start Media Foundation itself).
; Related .......: _MF_OpenDevice, _MF_SetDeviceFormat, _MF_NativeTypes
; ===============================================================================================================================
Func _MF_EnumDeviceFormats($sId, $iKind = $MF_DEVICE_VIDEO)
	Local $h = _MF_OpenDevice($sId, $iKind)
	If $h = 0 Then Return SetError(@error, @extended, "")
	Local $n = _MF_NativeTypeCount($h, 0)
	Local $aOut[1][8]
	If $n > 0 Then
		ReDim $aOut[$n][8]
		For $k = 0 To $n - 1
			Local $a = _MF_NativeTypeInfo($h, 0, $k)
			$aOut[$k][0] = $k
			For $c = 0 To 6
				$aOut[$k][$c + 1] = IsArray($a) ? $a[$c] : ""
			Next
			; audio has no frame size: the same cells carry channels, rate, bits and block align
			If $aOut[$k][1] = "Audio" Then
				Local $pType = 0
				Local $iSlot = __MF_Lookup($h, $MF_KIND_READER)
				If __MF_AcquireMediaType($aMF_Handle[$iSlot][$MF_H_READER], 0, False, $pType, $k) = 0 And $pType <> 0 Then
					__MF_AttGetU32($pType, $sMF_MT_AUDIO_NUM_CHANNELS, $aOut[$k][3])
					__MF_AttGetU32($pType, $sMF_MT_AUDIO_SAMPLES_PER_SECOND, $aOut[$k][4])
					__MF_AttGetU32($pType, $sMF_MT_AUDIO_BITS_PER_SAMPLE, $aOut[$k][5])
					__MF_AttGetU32($pType, $sMF_MT_AUDIO_BLOCK_ALIGNMENT, $aOut[$k][6])
					__MF_Release($pType)
				EndIf
			EndIf
		Next
	EndIf
	_MF_Close($h)
	Return SetError($MF_ERR_NONE, 0, $aOut)
EndFunc   ;==>_MF_EnumDeviceFormats

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_EnumDeviceAudioFormats
; Description ...: Lists every NATIVE format of a microphone.
; Syntax ........: _MF_EnumDeviceAudioFormats($sId)
; Parameters ....: $sId - Audio device identifier returned by _MF_EnumDevices.
; Return values .: Success: 2D array [n][8] like _MF_EnumDeviceFormats: [type index, kind, subtype, channels, rate,
;                  bits, block align, average bytes per second] for audio.
;                  Failure: "", with @error set to the open error.
; Author ........: Numeric1
; Remarks .......: Same columns as _MF_EnumDeviceFormats; for audio the width/height cells carry the channel count
;                  and the sample rate, the rate numerator/denominator cells the bits and the block align.
;                  _MF_Startup is needed.
; Related .......: _MF_EnumDeviceFormats, _MF_OpenDevice, _MF_SetDeviceFormat
; ===============================================================================================================================
Func _MF_EnumDeviceAudioFormats($sId)
	Local $a = _MF_EnumDeviceFormats($sId, $MF_DEVICE_AUDIO)
	Local $e = @error, $x = @extended
	Return SetError($e, $x, $a)
EndFunc   ;==>_MF_EnumDeviceAudioFormats

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_FindDevice
; Description ...: Finds one capture device by a substring of its friendly name.
; Syntax ........: _MF_FindDevice($sName[, $iKind = $MF_DEVICE_ALL])
; Parameters ....: $sName - Substring of the friendly name, case-insensitive ("integrated", "micro").
;                  $iKind - $MF_DEVICE_ALL (default), $MF_DEVICE_VIDEO or $MF_DEVICE_AUDIO.
; Return values .: Success: the identifier to pass to _MF_OpenDevice; @extended = $MF_DEVICE_VIDEO or
;                  $MF_DEVICE_AUDIO (the kind that matched).
;                  Failure: "", with @error set to $MF_ERR_ARG (empty name or bad kind) or $MF_ERR_NOTFOUND.
; Author ........: Numeric1
; Remarks .......: The first device whose name contains $sName wins (video before audio, in enumeration order).
;                  _MF_Startup is needed (through _MF_EnumDevices).
; Related .......: _MF_EnumDevices, _MF_OpenDevice
; ===============================================================================================================================
Func _MF_FindDevice($sName, $iKind = $MF_DEVICE_ALL)
	If Not IsString($sName) Or StringStripWS($sName, 3) = "" Then Return SetError($MF_ERR_ARG, 0, "")
	If $iKind <> $MF_DEVICE_ALL And $iKind <> $MF_DEVICE_VIDEO And $iKind <> $MF_DEVICE_AUDIO Then Return SetError($MF_ERR_ARG, 0, "")
	Local $aDev = _MF_EnumDevices($iKind)
	If Not IsArray($aDev) Then Return SetError(@error, @extended, "")
	Local $sNeedle = StringLower(StringStripWS($sName, 3))
	For $k = 0 To UBound($aDev) - 1
		If StringInStr(StringLower($aDev[$k][$MF_DEVICE_NAME]), $sNeedle) Then
			Local $iFound = $aDev[$k][$MF_DEVICE_KIND] = "Audio" ? $MF_DEVICE_AUDIO : $MF_DEVICE_VIDEO
			Return SetError($MF_ERR_NONE, $iFound, $aDev[$k][$MF_DEVICE_ID])
		EndIf
	Next
	Return SetError($MF_ERR_NOTFOUND, 0, "")
EndFunc   ;==>_MF_FindDevice

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_CapturePhoto
; Description ...: Grabs one still frame from the camera and writes it as BMP, PNG or JPEG.
; Syntax ........: _MF_CapturePhoto($sVideoId, $sOutput[, $iTypeIndex = -1])
; Parameters ....: $sVideoId - Video device identifier from _MF_EnumDevices or _MF_FindDevice.
;                  $sOutput - Path to create; the extension picks the format: .bmp, .png, .jpg or .jpeg.
;                  $iTypeIndex - Native camera mode to use first (-1 = the device default). Default: -1.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_ARG (bad path or empty identifier), the open error,
;                  $MF_ERR_TIMEOUT (no frame within 10 s), the save error, and @extended = raw HRESULT when
;                  there is one.
; Author ........: Numeric1
; Remarks .......: RGB32 is requested, so the frame goes straight to the existing BMP/PNG/JPEG writers.
;                  The function starts and stops Media Foundation itself (like _MF_CaptureToMP4) and closes
;                  the device before returning: the camera light blinks once.
; Related .......: _MF_CaptureToFile, _MF_EnumDeviceFormats, _MF_SaveBMP, _MF_SavePNG, _MF_SaveJPEG
; ===============================================================================================================================
Func _MF_CapturePhoto($sVideoId, $sOutput, $iTypeIndex = -1)
	If $sVideoId = "" Or $sOutput = "" Then Return SetError($MF_ERR_ARG, 0, 0)
	Local $sExt = __MF_FileExtension($sOutput)
	If $sExt <> ".bmp" And $sExt <> ".png" And $sExt <> ".jpg" And $sExt <> ".jpeg" Then Return SetError($MF_ERR_ARG, 0, 0)
	If Not _MF_Startup() Then
		Local $eS = @error
		Return SetError($eS, 0, 0)
	EndIf
	Local $bOk = 0, $eR = $MF_ERR_NONE, $xR = 0
	Local $h = _MF_OpenDevice($sVideoId, $MF_DEVICE_VIDEO)
	If $h = 0 Then
		$eR = @error
		$xR = @extended
	Else
		If $iTypeIndex >= 0 And Not _MF_SetDeviceFormat($h, $iTypeIndex, 0) Then
			$eR = @error
			$xR = @extended
		ElseIf Not _MF_SetFormat($h, "RGB32", 0) Then
			$eR = @error
			$xR = @extended
		Else
			; The camera needs a moment: the first reads return EOF until a frame is ready.
			Local $hTimer = TimerInit()
			While TimerDiff($hTimer) < 10000
				If _MF_ReadSample($h, 0) Then
					Local $aSample = _MF_SampleInfo($h)
					If IsArray($aSample) And $aSample[$MF_SAMPLE_SIZE] > 0 Then
						$bOk = 1
						ExitLoop
					EndIf
				ElseIf @error <> $MF_ERR_EOF Then
					$eR = @error
					$xR = @extended
					ExitLoop
				EndIf
				Sleep(30)
			WEnd
			If $bOk Then
				Switch $sExt
					Case ".bmp"
						$bOk = _MF_SaveBMP($h, $sOutput)
					Case ".png"
						$bOk = _MF_SavePNG($h, $sOutput)
					Case Else
						$bOk = _MF_SaveJPEG($h, $sOutput)
				EndSwitch
				If Not $bOk Then
					$eR = @error
					$xR = @extended
				EndIf
			ElseIf $eR = $MF_ERR_NONE Then
				$eR = $MF_ERR_TIMEOUT
			EndIf
		EndIf
		_MF_Close($h)
	EndIf
	_MF_Shutdown()
	Return SetError($bOk ? $MF_ERR_NONE : $eR, $xR, $bOk)
EndFunc   ;==>_MF_CapturePhoto

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_RecordWAV
; Description ...: Records the microphone to a PCM WAV file for a given duration.
; Syntax ........: _MF_RecordWAV($sAudioId, $sOutput[, $fSeconds = 5[, $iTypeIndex = -1]])
; Parameters ....: $sAudioId - Audio device identifier from _MF_EnumDevices or _MF_FindDevice.
;                  $sOutput - WAV to create (an existing file is only replaced on success).
;                  $fSeconds - Recording duration in seconds. Default: 5.
;                  $iTypeIndex - Native microphone mode to use first (-1 = the device default). Default: -1.
; Return values .: Success: the number of PCM bytes written.
;                  Failure: 0, with @error set to $MF_ERR_ARG, the open error, $MF_ERR_FORMAT, $MF_ERR_FILE,
;                  $MF_ERR_TIMEOUT (the device delivers nothing for 10 s) or another capture error, and
;                  @extended = raw HRESULT when there is one.
; Author ........: Numeric1
; Remarks .......: 16-bit PCM is requested (the native float or 32-bit modes are converted by the reader),
;                  and the WAV is written under a temporary name then moved onto the destination: a failure
;                  keeps an existing file untouched. The function starts and stops Media Foundation itself.
;                  RF64 is used automatically when the announced duration cannot fit in RIFF.
; Related .......: _MF_CaptureToFile, _MF_EnumDeviceAudioFormats, _MF_ExtractWAV, _MF_SetPCM
; ===============================================================================================================================
Func _MF_RecordWAV($sAudioId, $sOutput, $fSeconds = 5, $iTypeIndex = -1)
	$fSeconds = Number($fSeconds)
	If $sAudioId = "" Or $sOutput = "" Or $fSeconds <= 0 Then Return SetError($MF_ERR_ARG, 0, 0)
	If Not _MF_Startup() Then
		Local $eS = @error
		Return SetError($eS, 0, 0)
	EndIf
	Local $h = _MF_OpenDevice($sAudioId, $MF_DEVICE_AUDIO)
	If $h = 0 Then
		Local $eO = @error, $xO = @extended
		_MF_Shutdown()
		Return SetError($eO, $xO, 0)
	EndIf
	Local $bReady = 1, $eR = $MF_ERR_NONE, $xR = 0
	If $iTypeIndex >= 0 And Not _MF_SetDeviceFormat($h, $iTypeIndex, 0) Then
		$bReady = 0
		$eR = @error
		$xR = @extended
	ElseIf Not _MF_SetPCM($h, $MF_STREAM_FIRST_AUDIO, 16) Then
		$bReady = 0
		$eR = @error
		$xR = @extended
	EndIf
	Local $iSlot = __MF_Lookup($h, $MF_KIND_READER)
	Local $iCh = $aMF_Handle[$iSlot][$MF_H_CHANNELS], $iRate = $aMF_Handle[$iSlot][$MF_H_RATE]
	Local $iBits = $aMF_Handle[$iSlot][$MF_H_BITS], $iBlock = $aMF_Handle[$iSlot][$MF_H_STRIDE]
	If $iCh <= 0 Or $iRate <= 0 Or $iBits <= 0 Or $iBlock <= 0 Then
		$bReady = 0
		$eR = $MF_ERR_FORMAT
	EndIf
	Local $iTotal = 0
	If $bReady Then
		Local $bRf64 = ($fSeconds * $iRate * $iBlock + 80 > 4294967259)
		Local $tHead = DllStructCreate("byte[80]")
		Local $iHead = __MF_WavHeader($tHead, $iCh, $iRate, $iBits, $iBlock, 0, $bRf64, 1)
		Local $sTemp = ""
		Local $hF = __MF_AtomicBegin($sOutput, $sTemp)
		If $hF = -1 Then
			$bReady = 0
			$eR = $MF_ERR_FILE
		Else
			If __MF_FileWrite($hF, DllStructGetPtr($tHead), $iHead) Then
				Local $fBase = -1, $hLast = TimerInit()
				While 1
					If Not _MF_ReadSample($h, $MF_STREAM_FIRST_AUDIO) Then
						Local $eRead = @error, $xRead = @extended
						; EOF or a stream tick (no sample yet): retry until the device stops answering
						If $eRead = $MF_ERR_EOF Or $eRead = $MF_ERR_NONE Then
							If TimerDiff($hLast) > 10000 Then
								$eR = $MF_ERR_TIMEOUT
								ExitLoop
							EndIf
							Sleep(5)
							ContinueLoop
						EndIf
						$eR = $eRead
						$xR = $xRead
						ExitLoop
					EndIf
					$hLast = TimerInit()
					Local $aSample = _MF_SampleInfo($h)
					If Not IsArray($aSample) Or $aSample[$MF_SAMPLE_SIZE] <= 0 Then ContinueLoop
					If $fBase < 0 Then $fBase = $aSample[$MF_SAMPLE_TIME]
					Local $f = ($aSample[$MF_SAMPLE_TIME] - $fBase) / 10000000
					If $f < 0 Then $f = 0
					Local $iLeft = Int(($fSeconds - $f) * $iRate) * $iBlock
					If $iLeft <= 0 Then ExitLoop
					Local $iCount = $aSample[$MF_SAMPLE_SIZE]
					If $iCount > $iLeft Then $iCount = $iLeft
					If Not __MF_FileWrite($hF, $aSample[$MF_SAMPLE_ADDR], $iCount) Then
						$eR = $MF_ERR_FILE
						ExitLoop
					EndIf
					$iTotal += $iCount
					If $f + $iCount / $iBlock / $iRate >= $fSeconds Then ExitLoop
				WEnd
				If $iTotal > 0 Then
					__MF_WavHeader($tHead, $iCh, $iRate, $iBits, $iBlock, $iTotal, $bRf64, 1)
					If Not (__MF_FileSeek($hF, 0) And __MF_FileWrite($hF, DllStructGetPtr($tHead), $iHead)) Then $eR = $MF_ERR_FILE
				EndIf
			Else
				$eR = $MF_ERR_FILE
			EndIf
			__MF_FileClose($hF)
			If $eR <> $MF_ERR_NONE Or $iTotal = 0 Then
				__MF_AtomicAbort($sTemp)
				If $eR = $MF_ERR_NONE Then $eR = $MF_ERR_EOF
			ElseIf Not __MF_AtomicCommit($sTemp, $sOutput) Then
				__MF_AtomicAbort($sTemp)
				$eR = $MF_ERR_FILE
			EndIf
			$bReady = ($eR = $MF_ERR_NONE)
		EndIf
	EndIf
	_MF_Close($h)
	_MF_Shutdown()
	Return SetError($bReady ? $MF_ERR_NONE : $eR, $xR, $bReady ? $iTotal : 0)
EndFunc   ;==>_MF_RecordWAV

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_CaptureToFile
; Description ...: Records the camera (and, when available, the microphone) to a media file for a given duration.
;                  The container follows the extension of the destination.
; Syntax ........: _MF_CaptureToFile($sVideoId, $sOutput[, $fSeconds = 5[, $sAudioId = ""[, $iVideoTypeIndex = -1[,
;                  $iAudioTypeIndex = -1[, $iVideoBitrate = 0[, $iFps = 0]]]]]])
; Parameters ....: $sVideoId - Video device identifier from _MF_EnumDevices (empty for audio only).
;                  $sOutput - Media file to create (an existing file is replaced). The extension picks the
;                  container: .mp4, .m4a, .3gp, .wmv/.asf... as supported by the Windows sink writer.
;                  $fSeconds - Recording duration in seconds. Default: 5.
;                  $sAudioId - Optional microphone identifier from _MF_EnumDevices. Empty: video only.
;                  $iVideoTypeIndex - Native video format index to use (-1 = the device default).
;                  $iAudioTypeIndex - Native audio format index to use (-1 = the device default).
;                  $iVideoBitrate - H.264 bitrate in bits/s; 0 = computed from size and rate. Default: 0.
;                  $iFps - Video frame rate to declare; 0 = the camera rate. Default: 0.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_NOTFOUND / $MF_ERR_FORMAT / $MF_ERR_CALL /
;                  $MF_ERR_HRESULT / $MF_ERR_FILE (the destination could not be replaced), and @extended = raw
;                  HRESULT when there is one.
; Author ........: Numeric1
; Remarks .......: The camera is read in RGB32 and the microphone in 16-bit PCM (H.264 and AAC are encoded by the
;                  writer), the timestamps of the captured samples drive the output timeline, and the file is
;                  finalized before returning. The file is written under a temporary name that keeps the
;                  destination extension (so the sink writer picks the right container) and moved onto the
;                  destination only on success. The function starts and stops Media Foundation itself.
;                  Blocking: it returns after about $fSeconds.
; Related .......: _MF_EnumDevices, _MF_CaptureStart, _MF_CaptureToMP4, _MF_WriterCreate
; ===============================================================================================================================
Func _MF_CaptureToFile($sVideoId, $sOutput, $fSeconds = 5, $sAudioId = "", $iVideoTypeIndex = -1, $iAudioTypeIndex = -1, $iVideoBitrate = 0, $iFps = 0)
	; One call for the whole job: start, wait to the end, stop. The cooperative API is below.
	If Not _MF_Startup() Then
		Local $eS = @error
		Return SetError($eS, 0, 0)
	EndIf
	Local $h = _MF_CaptureStart($sVideoId, $sOutput, $fSeconds, $sAudioId, $iVideoTypeIndex, $iAudioTypeIndex, $iVideoBitrate, $iFps)
	If $h = 0 Then
		Local $eC = @error, $xC = @extended
		_MF_Shutdown()
		Return SetError($eC, $xC, 0)
	EndIf
	Local $r = _MF_CaptureWait($h, 0, 1)
	Local $e = @error, $x = @extended
	_MF_Shutdown()
	Return SetError($e, $x, $r)
EndFunc   ;==>_MF_CaptureToFile

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_CaptureToMP4
; Description ...: Records the camera (and, when available, the microphone) to an MP4 file for a given duration.
;                  Kept as the historical name of _MF_CaptureToFile.
; Syntax ........: _MF_CaptureToMP4($sVideoId, $sOutput[, $fSeconds = 5[, $sAudioId = ""[, $iVideoTypeIndex = -1[,
;                  $iAudioTypeIndex = -1]]]])
; Parameters ....: same as _MF_CaptureToFile (use .mp4 for the destination).
; Return values .: same as _MF_CaptureToFile.
; Author ........: Numeric1
; Remarks .......: Alias of _MF_CaptureToFile: the container is still chosen by the extension, so any
;                  supported extension works, not only .mp4.
; Related .......: _MF_CaptureToFile, _MF_CaptureStart
; ===============================================================================================================================
Func _MF_CaptureToMP4($sVideoId, $sOutput, $fSeconds = 5, $sAudioId = "", $iVideoTypeIndex = -1, $iAudioTypeIndex = -1)
	Return _MF_CaptureToFile($sVideoId, $sOutput, $fSeconds, $sAudioId, $iVideoTypeIndex, $iAudioTypeIndex)
EndFunc   ;==>_MF_CaptureToMP4

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_CaptureStart
; Description ...: Opens the camera (and the microphone) and prepares a recording that is advanced with
;                  _MF_CapturePoll or _MF_CaptureWait. The container follows the output extension.
; Syntax ........: _MF_CaptureStart($sVideoId, $sOutput[, $fSeconds = 5[, $sAudioId = ""[, $iVideoTypeIndex = -1[,
;                  $iAudioTypeIndex = -1[, $iVideoBitrate = 0[, $iFps = 0]]]]]])
; Parameters ....: $sVideoId - Video device identifier from _MF_EnumDevices (empty for audio only).
;                  $sOutput - Media file to create; an existing file is only replaced when the capture completes.
;                  The extension picks the container (.mp4, .m4a, .3gp, .wmv/.asf... as the sink writer accepts).
;                  $fSeconds - Duration in seconds. Default: 5.
;                  $sAudioId - Optional microphone identifier. Empty: video only.
;                  $iVideoTypeIndex - Native video format index (-1 = device default).
;                  $iAudioTypeIndex - Native audio format index (-1 = device default).
;                  $iVideoBitrate - H.264 bitrate in bits/s; 0 = computed. Default: 0.
;                  $iFps - Video frame rate to declare; 0 = the camera rate. Default: 0.
; Return values .: Success: a capture handle, used by _MF_CapturePoll / _MF_CaptureWait / _MF_CaptureCancel.
;                  Failure: 0, with @error set to $MF_ERR_STATE (Media Foundation not started), $MF_ERR_THREAD,
;                  $MF_ERR_ARG, $MF_ERR_NOTFOUND, $MF_ERR_FORMAT, $MF_ERR_FULL, $MF_ERR_CALL or $MF_ERR_HRESULT.
; Author ........: Numeric1
; Remarks .......: _MF_Startup must have been called first (the capture does not manage the library lifetime).
;                  The output goes to a temporary file next to $sOutput, with the same extension, and is moved
;                  onto it only when the capture completes: a cancel or a failure leaves an existing
;                  destination untouched. The capture handle becomes invalid when the capture completes or is
;                  cancelled.
; Related .......: _MF_CapturePoll, _MF_CaptureWait, _MF_CaptureCancel, _MF_CaptureToFile
; ===============================================================================================================================
Func _MF_CaptureStart($sVideoId, $sOutput, $fSeconds = 5, $sAudioId = "", $iVideoTypeIndex = -1, $iAudioTypeIndex = -1, $iVideoBitrate = 0, $iFps = 0)
	$fSeconds = Number($fSeconds)
	$iVideoBitrate = Int($iVideoBitrate)
	$iFps = Int($iFps)
	If $fSeconds <= 0 Or $sOutput = "" Then Return SetError($MF_ERR_ARG, 0, 0)
	If $iVideoBitrate < 0 Or $iFps < 0 Then Return SetError($MF_ERR_ARG, 0, 0)
	If $sVideoId = "" And $sAudioId = "" Then Return SetError($MF_ERR_ARG, 0, 0)
	If $iMF_StartupRef = 0 Then Return SetError($MF_ERR_STATE, 0, 0)
	If $iMF_StartupThread <> __MF_CurrentThreadId() Then Return SetError($MF_ERR_THREAD, 0, 0)
	Local $iSlot = 0
	For $i = 1 To $MF_MAX_HANDLES
		If $aMF_Handle[$i][$MF_H_KIND] = $MF_KIND_NONE Then
			$iSlot = $i
			ExitLoop
		EndIf
	Next
	If $iSlot = 0 Then Return SetError($MF_ERR_FULL, 0, 0)
	For $c = 0 To $MF_H_COLS - 1
		$aMF_Handle[$iSlot][$c] = 0
	Next
	For $c = 0 To $MF_C_ROWS - 1
		$aMF_Capture[$iSlot][$c] = 0
	Next
	$aMF_Capture[$iSlot][$MF_C_TSV] = -1
	$aMF_Capture[$iSlot][$MF_C_TSA] = -1
	$aMF_Capture[$iSlot][$MF_C_VS] = -1
	$aMF_Capture[$iSlot][$MF_C_AS] = -1
	$aMF_Handle[$iSlot][$MF_H_KIND] = $MF_KIND_CAPTURE
	$aMF_Handle[$iSlot][$MF_H_GENERATION] = __MF_NewGeneration($iSlot)
	$aMF_Handle[$iSlot][$MF_H_THREAD] = __MF_CurrentThreadId()
	$aMF_Handle[$iSlot][$MF_H_STATE] = $MF_STATE_READY
	$aMF_Handle[$iSlot][$MF_H_FILE] = $sOutput
	$iMF_OpenCount += 1
	Local $hCap = __MF_HandleForSlot($iSlot)

	; 1. video device (optional), RGB32 for the encoder
	Local $hV = 0, $iW = 0, $iH = 0, $iNum = 0, $iDen = 0
	If $sVideoId <> "" Then
		; 1. video device, optional format, RGB32 for the encoder
		$hV = _MF_OpenDevice($sVideoId, $MF_DEVICE_VIDEO)
		If $hV = 0 Then
			Local $eV = @error, $xV = @extended
			_MF_Close($hCap)
			Return SetError($eV, $xV, 0)
		EndIf
		$aMF_Capture[$iSlot][$MF_C_V] = $hV
		If $iVideoTypeIndex >= 0 Then
			If Not _MF_SetDeviceFormat($hV, $iVideoTypeIndex, 0) Then
				Local $eF = @error, $xF = @extended
				_MF_Close($hCap)
				Return SetError($eF, $xF, 0)
			EndIf
		EndIf
		If Not _MF_SetFormat($hV, "RGB32", 0) Then
			Local $eF2 = @error, $xF2 = @extended
			_MF_Close($hCap)
			Return SetError($eF2, $xF2, 0)
		EndIf
		Local $aCur = _MF_CurrentInfo($hV, 0)
		Local $iW = IsArray($aCur) ? $aCur[$MF_INFO_WIDTH] : 0
		Local $iH = IsArray($aCur) ? $aCur[$MF_INFO_HEIGHT] : 0
		Local $iNum = IsArray($aCur) ? $aCur[$MF_INFO_NUM] : 0
		Local $iDen = IsArray($aCur) ? $aCur[$MF_INFO_DEN] : 0
		If $iW <= 0 Or $iH <= 0 Then
			_MF_Close($hCap)
			Return SetError($MF_ERR_FORMAT, 0, 0)
		EndIf
		If $iNum <= 0 Or $iDen <= 0 Then
			$iNum = 30
			$iDen = 1
		EndIf
		If $iFps > 0 Then
			$iNum = $iFps
			$iDen = 1
		EndIf
	EndIf

	; 2. optional microphone, 16-bit PCM (the AAC encoder refuses 32-bit)
	Local $hA = 0, $iACh = 0, $iARate = 0, $iABits = 0
	If $sAudioId <> "" Then
		$hA = _MF_OpenDevice($sAudioId, $MF_DEVICE_AUDIO)
		If $hA = 0 Then
			Local $eA = @error, $xA = @extended
			_MF_Close($hCap)
			Return SetError($eA, $xA, 0)
		EndIf
		$aMF_Capture[$iSlot][$MF_C_A] = $hA
		If $iAudioTypeIndex >= 0 Then
			If Not _MF_SetDeviceFormat($hA, $iAudioTypeIndex, 0) Then
				Local $eAF = @error, $xAF = @extended
				_MF_Close($hCap)
				Return SetError($eAF, $xAF, 0)
			EndIf
		EndIf
		If Not _MF_SetPCM($hA, $MF_STREAM_FIRST_AUDIO, 16) Then
			Local $eP = @error, $xP = @extended
			_MF_Close($hCap)
			Return SetError($eP, $xP, 0)
		EndIf
		Local $iSlotA = __MF_Lookup($hA, $MF_KIND_READER)
		$iACh = $aMF_Handle[$iSlotA][$MF_H_CHANNELS]
		$iARate = $aMF_Handle[$iSlotA][$MF_H_RATE]
		$iABits = $aMF_Handle[$iSlotA][$MF_H_BITS]
		If $iACh <= 0 Then $iACh = 1
		If $iARate <= 0 Then $iARate = 48000
		If $iABits <= 0 Then $iABits = 16
	EndIf

	; 3. writer on a temporary name that KEEPS the destination extension: the sink writer picks the
	; container from it, so .m4a, .3gp or .wmv are honored like .mp4
	Local $sExt = __MF_FileExtension($sOutput)
	If $sExt = "" Then $sExt = ".mp4"
	Local $sTemp = $sOutput & ".mf-" & @AutoItPID & ".tmp" & $sExt
	FileDelete($sTemp)
	Local $hW = _MF_WriterCreate($sTemp)
	If $hW = 0 Then
		Local $eW = @error, $xW = @extended
		_MF_Close($hCap)
		Return SetError($eW, $xW, 0)
	EndIf
	$aMF_Capture[$iSlot][$MF_C_W] = $hW
	$aMF_Capture[$iSlot][$MF_C_TEMP] = $sTemp
	$aMF_Capture[$iSlot][$MF_C_OUT] = $sOutput
	$aMF_Capture[$iSlot][$MF_C_SECONDS] = $fSeconds
	$aMF_Capture[$iSlot][$MF_C_TIMER] = TimerInit()

	If $hV Then
		Local $v = _MF_WriterAddVideo($hW, $iW, $iH, $iNum, $iDen, $iVideoBitrate, "RGB32")
		If $v < 0 Then
			Local $eV2 = @error, $xV2 = @extended
			_MF_Close($hCap)
			Return SetError($eV2, $xV2, 0)
		EndIf
		$aMF_Capture[$iSlot][$MF_C_VS] = $v
	EndIf
	If $hA Then
		Local $a = _MF_WriterAddAudio($hW, $iACh, $iARate, $iABits, 96000)
		If $a < 0 Then
			Local $eA2 = @error, $xA2 = @extended
			_MF_Close($hCap)
			Return SetError($eA2, $xA2, 0)
		EndIf
		$aMF_Capture[$iSlot][$MF_C_AS] = $a
	EndIf
	If Not _MF_WriterBegin($hW) Then
		Local $eB = @error, $xB = @extended
		_MF_Close($hCap)
		Return SetError($eB, $xB, 0)
	EndIf
	Return SetError($MF_ERR_NONE, 0, $hCap)
EndFunc   ;==>_MF_CaptureStart

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_CapturePoll
; Description ...: Advances a cooperative capture by one step: one video frame and a few audio blocks are read and
;                  written. Finalizes and publishes the file when the requested duration is reached.
; Syntax ........: _MF_CapturePoll($h)
; Parameters ....: $h - Capture handle returned by _MF_CaptureStart.
; Return values .: Success: status array indexable by $MF_CAPTURE_*: state ($MF_CAPTURE_RUNNING / _DONE / _FAILED),
;                  media seconds, video frames, public error and raw HRESULT.
;                  Failure: "", with @error set to $MF_ERR_HANDLE / $MF_ERR_THREAD.
; Author ........: Numeric1
; Remarks .......: One call blocks for about one frame period (the camera read is synchronous). Call it in a
;                  loop, or use _MF_CaptureWait. The capture handle is invalid after a _DONE or _FAILED result.
; Related .......: _MF_CaptureStart, _MF_CaptureWait, _MF_CaptureCancel
; ===============================================================================================================================
Func _MF_CapturePoll($h)
	Local $i = __MF_Lookup($h, $MF_KIND_CAPTURE)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, "")
	Local $hV = $aMF_Capture[$i][$MF_C_V], $hA = $aMF_Capture[$i][$MF_C_A], $hW = $aMF_Capture[$i][$MF_C_W]
	Local $fSeconds = $aMF_Capture[$i][$MF_C_SECONDS]
	Local $aStatus[$MF_CAPTURE_COLS]
	$aStatus[$MF_CAPTURE_ERROR] = $MF_ERR_NONE
	$aStatus[$MF_CAPTURE_HRESULT] = 0
	Local $eLoop = $MF_ERR_NONE, $xLoop = 0

	; 1. video: read frames until the camera is level with the wall clock (at most 5 per pass).
	; While the audio read waits, the camera queues frames: catching up here keeps the capture
	; close to real time instead of accumulating latency.
	If $hV Then
		Local $iSlotV = __MF_Lookup($hV, $MF_KIND_READER)
		For $iBudget = 1 To 5
			If Not _MF_ReadSample($hV, 0) Then
				Local $eRead = @error
				If $eRead = $MF_ERR_EOF And $aMF_Capture[$i][$MF_C_FRAMES] = 0 And $aMF_Capture[$i][$MF_C_RETRIES] < 50 Then
					$aMF_Capture[$i][$MF_C_RETRIES] += 1
					Sleep(20)
					ContinueLoop
				EndIf
				If Not ($eRead = $MF_ERR_EOF And BitAND($aMF_Handle[$iSlotV][$MF_H_FLAGS], $MF_READERF_STREAMTICK)) Then
					If $eRead <> $MF_ERR_EOF Then
						$eLoop = $eRead
						$xLoop = @extended
					EndIf
					ExitLoop
				EndIf
			Else
				Local $aV = _MF_SampleInfo($hV)
				If $aV[$MF_SAMPLE_SIZE] > 0 Then
					If $aMF_Capture[$i][$MF_C_TSV] < 0 Then $aMF_Capture[$i][$MF_C_TSV] = $aV[$MF_SAMPLE_TIME]
					Local $fV = ($aV[$MF_SAMPLE_TIME] - $aMF_Capture[$i][$MF_C_TSV]) / 10000000
					If $fV < 0 Then $fV = 0
					; A timestamp jump is not the end of the clip: keep the timeline continuous.
					If $fV > $aMF_Capture[$i][$MF_C_MEDIA] + 1 Then $fV = $aMF_Capture[$i][$MF_C_MEDIA] + 0.033
					If $fV > $fSeconds Then $fV = $fSeconds
					If $aMF_Capture[$i][$MF_C_WALL0] = 0 Then $aMF_Capture[$i][$MF_C_WALL0] = TimerDiff($aMF_Capture[$i][$MF_C_TIMER]) / 1000
					If Not _MF_WriterWriteSample($hW, $aMF_Capture[$i][$MF_C_VS], $aV[$MF_SAMPLE_ADDR], $aV[$MF_SAMPLE_SIZE], $fV, -1) Then
						$eLoop = @error
						$xLoop = @extended
						ExitLoop
					EndIf
					$aMF_Capture[$i][$MF_C_FRAMES] += 1
					$aMF_Capture[$i][$MF_C_MEDIA] = $fV
					If $fV + 0.05 >= TimerDiff($aMF_Capture[$i][$MF_C_TIMER]) / 1000 - $aMF_Capture[$i][$MF_C_WALL0] Then ExitLoop
				EndIf
			EndIf
		Next
	EndIf

	; 2. audio: at most 8 blocks, level with the video
	If $eLoop = $MF_ERR_NONE And $hA Then
		For $k = 1 To ($hV ? 8 : 1)
			If Not _MF_ReadSample($hA, $MF_STREAM_FIRST_AUDIO) Then ExitLoop
			Local $aA = _MF_SampleInfo($hA)
			If $aA[$MF_SAMPLE_SIZE] > 0 Then
				If $aMF_Capture[$i][$MF_C_TSA] < 0 Then $aMF_Capture[$i][$MF_C_TSA] = $aA[$MF_SAMPLE_TIME]
				Local $fA = ($aA[$MF_SAMPLE_TIME] - $aMF_Capture[$i][$MF_C_TSA]) / 10000000
				If $fA < 0 Then $fA = 0
				If $fA > $fSeconds Then
					$aMF_Capture[$i][$MF_C_MEDIA] = $fSeconds
					ExitLoop
				EndIf
				If Not _MF_WriterWriteSample($hW, $aMF_Capture[$i][$MF_C_AS], $aA[$MF_SAMPLE_ADDR], $aA[$MF_SAMPLE_SIZE], $fA, -1) Then
					$eLoop = @error
					$xLoop = @extended
					ExitLoop
				EndIf
				If $hV Then
					If $fA >= $aMF_Capture[$i][$MF_C_MEDIA] Then ExitLoop
				Else
					$aMF_Capture[$i][$MF_C_MEDIA] = $fA ; audio only: the microphone is the clock
				EndIf
			EndIf
		Next
	EndIf

	$aStatus[$MF_CAPTURE_SECONDS] = $aMF_Capture[$i][$MF_C_MEDIA]
	$aStatus[$MF_CAPTURE_FRAMES] = $aMF_Capture[$i][$MF_C_FRAMES]
	If $eLoop <> $MF_ERR_NONE Then
		__MF_CaptureRelease($i)
		__MF_FreeSlot($i)
		$aStatus[$MF_CAPTURE_STATE] = $MF_CAPTURE_FAILED
		$aStatus[$MF_CAPTURE_ERROR] = $eLoop
		$aStatus[$MF_CAPTURE_HRESULT] = $xLoop
	ElseIf $aMF_Capture[$i][$MF_C_MEDIA] >= $fSeconds Or $aMF_Capture[$i][$MF_C_STOP] Then
		; publish: finalize, release the sub-objects, move the temporary file onto the destination
		Local $sTemp = $aMF_Capture[$i][$MF_C_TEMP], $sOut = $aMF_Capture[$i][$MF_C_OUT]
		Local $bFinal = _MF_WriterFinalize($hW)
		Local $eFin = @error, $xFin = @extended
		$aMF_Capture[$i][$MF_C_TEMP] = ""
		__MF_CaptureRelease($i)
		If Not $bFinal Then
			FileDelete($sTemp)
			__MF_FreeSlot($i)
			$aStatus[$MF_CAPTURE_STATE] = $MF_CAPTURE_FAILED
			$aStatus[$MF_CAPTURE_ERROR] = $eFin
			$aStatus[$MF_CAPTURE_HRESULT] = $xFin
		ElseIf Not FileMove($sTemp, $sOut, 1) Then
			Local $eMove = @error
			FileDelete($sTemp)
			__MF_FreeSlot($i)
			$aStatus[$MF_CAPTURE_STATE] = $MF_CAPTURE_FAILED
			$aStatus[$MF_CAPTURE_ERROR] = $MF_ERR_FILE
			$aStatus[$MF_CAPTURE_HRESULT] = $eMove
		Else
			__MF_FreeSlot($i)
			$aStatus[$MF_CAPTURE_STATE] = $MF_CAPTURE_DONE
		EndIf
	Else
		$aStatus[$MF_CAPTURE_STATE] = $MF_CAPTURE_RUNNING
	EndIf
	Return SetError($MF_ERR_NONE, 0, $aStatus)
EndFunc   ;==>_MF_CapturePoll

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_CaptureWait
; Description ...: Calls _MF_CapturePoll until the capture completes, fails or the timeout expires.
; Syntax ........: _MF_CaptureWait($h[, $iTimeoutMs = 0[, $bInfinite = False]])
; Parameters ....: $h - Capture handle returned by _MF_CaptureStart.
;                  $iTimeoutMs - Maximum wait in milliseconds. 0 or $bInfinite: wait forever.
;                  $bInfinite - True to ignore $iTimeoutMs.
; Return values .: Success: 1, the MP4 is finalized and published.
;                  Failure: 0, with @error set to $MF_ERR_TIMEOUT, the capture error
;                  ($MF_ERR_*), or $MF_ERR_HANDLE / $MF_ERR_THREAD, and @extended = raw HRESULT.
; Author ........: Numeric1
; Remarks .......: Blocking. The capture handle is invalid after the call (completed, failed or cancelled).
; Related .......: _MF_CaptureStart, _MF_CapturePoll, _MF_CaptureCancel
; ===============================================================================================================================
Func _MF_CaptureWait($h, $iTimeoutMs = 0, $bInfinite = False)
	Local $hTimer = TimerInit()
	While 1
		Local $a = _MF_CapturePoll($h)
		Local $e = @error, $x = @extended
		If Not IsArray($a) Then Return SetError($e, $x, 0)
		If $a[$MF_CAPTURE_STATE] = $MF_CAPTURE_DONE Then Return SetError($MF_ERR_NONE, 0, 1)
		If $a[$MF_CAPTURE_STATE] = $MF_CAPTURE_FAILED Then Return SetError($a[$MF_CAPTURE_ERROR], $a[$MF_CAPTURE_HRESULT], 0)
		If Not $bInfinite And $iTimeoutMs > 0 And TimerDiff($hTimer) >= $iTimeoutMs Then Return SetError($MF_ERR_TIMEOUT, 0, 0)
		Sleep(1)
	WEnd
EndFunc   ;==>_MF_CaptureWait

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_CaptureCancel
; Description ...: Stops a running capture, discards the partial file and keeps any existing destination untouched.
; Syntax ........: _MF_CaptureCancel($h)
; Parameters ....: $h - Capture handle returned by _MF_CaptureStart.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_THREAD.
; Author ........: Numeric1
; Remarks .......: The writer is released without finalization: no partial MP4 is published.
; Related .......: _MF_CaptureStart, _MF_CaptureWait
; ===============================================================================================================================
Func _MF_CaptureCancel($h)
	Local $i = __MF_Lookup($h, $MF_KIND_CAPTURE)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, 0)
	__MF_CaptureRelease($i)
	__MF_FreeSlot($i)
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_CaptureCancel

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_CaptureStop
; Description ...: Asks a running cooperative capture to stop at the next poll, KEEPING what was recorded so far.
; Syntax ........: _MF_CaptureStop($h)
; Parameters ....: $h - Capture handle returned by _MF_CaptureStart.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_THREAD.
; Author ........: Numeric1
; Remarks .......: The next _MF_CapturePoll finalizes the file, moves it onto the destination and
;                  reports $MF_CAPTURE_DONE (the handle is then invalid). _MF_CaptureCancel, by
;                  contrast, discards the partial file. A capture stopped before its first sample
;                  fails, as Windows refuses to finalize an empty file.
; Related .......: _MF_CaptureStart, _MF_CapturePoll, _MF_CaptureCancel
; ===============================================================================================================================
Func _MF_CaptureStop($h)
	Local $i = __MF_Lookup($h, $MF_KIND_CAPTURE)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, 0)
	$aMF_Capture[$i][$MF_C_STOP] = 1
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_CaptureStop

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_CaptureRelease
; Description ...: Closes the sub-objects of a capture without finalizing the writer, deletes the temporary file and
;                  clears the capture row. Returns none; the main handle is left to the caller.
; ===============================================================================================================================
Func __MF_CaptureRelease($i)
	If $aMF_Capture[$i][$MF_C_W] Then
		Local $iW = __MF_Lookup($aMF_Capture[$i][$MF_C_W], $MF_KIND_WRITER)
		If $iW <> -1 And Not $aMF_Handle[$iW][$MF_H_WFINAL] Then $aMF_Handle[$iW][$MF_H_WBEGIN] = 0 ; discard, do not finalize
		_MF_Close($aMF_Capture[$i][$MF_C_W])
	EndIf
	If $aMF_Capture[$i][$MF_C_V] Then _MF_Close($aMF_Capture[$i][$MF_C_V])
	If $aMF_Capture[$i][$MF_C_A] Then _MF_Close($aMF_Capture[$i][$MF_C_A])
	If $aMF_Capture[$i][$MF_C_TEMP] <> "" Then FileDelete($aMF_Capture[$i][$MF_C_TEMP])
	For $c = 0 To $MF_C_ROWS - 1
		$aMF_Capture[$i][$c] = 0
	Next
	$aMF_Capture[$i][$MF_C_TSV] = -1
	$aMF_Capture[$i][$MF_C_TSA] = -1
	$aMF_Capture[$i][$MF_C_AS] = -1
	$aMF_Capture[$i][$MF_C_TEMP] = ""
	$aMF_Capture[$i][$MF_C_OUT] = ""
EndFunc   ;==>__MF_CaptureRelease

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_FreeSlot
; Description ...: Frees a handle slot like _MF_Close does at the end, keeping the generation so a stale handle stays
;                  invalid. Returns none.
; ===============================================================================================================================
Func __MF_FreeSlot($i)
	Local $iGen = $aMF_Handle[$i][$MF_H_GENERATION]
	For $c = 0 To $MF_H_COLS - 1
		$aMF_Handle[$i][$c] = 0
	Next
	$aMF_Handle[$i][$MF_H_GENERATION] = $iGen
	$iMF_OpenCount -= 1
	If $iMF_OpenCount < 0 Then $iMF_OpenCount = 0
EndFunc   ;==>__MF_FreeSlot

; =================================================================================================================================
; Playback: IMFMediaSession + EVR. The session is driven COOPERATIVELY: _MF_PlayPoll drains its
; event queue with MF_EVENT_FLAG_NO_WAIT, so no COM callback ever runs on a Media Foundation
; worker thread (the same rule as the asynchronous reader).
; =================================================================================================================================

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_PlayOpen
; Description ...: Opens a media file for playback in a window (EVR video renderer and default audio renderer).
; Syntax ........: _MF_PlayOpen($hWnd, $sFile)
; Parameters ....: $hWnd - Window that receives the video (GUI or child window handle).
;                  $sFile - Media file to play, or an http:// / https:// URL (0.14.1).
; Return values .: Success: playback handle, used by _MF_PlayStart, _MF_PlayPoll, _MF_PlayPause, _MF_PlayStop,
;                  _MF_PlaySeek, _MF_PlaySetVolume and _MF_PlayClose.
;                  Failure: 0, with @error set to $MF_ERR_STATE (Media Foundation not started),
;                  $MF_ERR_THREAD, $MF_ERR_ARG, $MF_ERR_NOTFOUND, $MF_ERR_FULL, $MF_ERR_CALL or $MF_ERR_HRESULT,
;                  and @extended = raw HRESULT when there is one.
; Author ........: Numeric1
; Remarks .......: _MF_Startup must have been called first. The topology is built and set on the session,
;                  but playback does not start until _MF_PlayStart. One source node per stream: video
;                  streams go to the EVR inside $hWnd, audio streams to the audio renderer. The handle is
;                  thread-affine: use it from the thread that created it, and poll it from the same loop
;                  that pumps the window messages.
; Related .......: _MF_PlayStart, _MF_PlayPoll, _MF_PlayClose
; ===============================================================================================================================
Func _MF_PlayOpen($hWnd, $sFile, $iVideo = -1, $iAudio = -1)
	If $iMF_StartupThread <> 0 And $iMF_StartupThread <> __MF_CurrentThreadId() Then Return SetError($MF_ERR_THREAD, 0, 0)
	If $iMF_StartupRef = 0 Then Return SetError($MF_ERR_STATE, 0, 0)
	$hWnd = Int($hWnd)
	If $hWnd = 0 Or Not IsString($sFile) Or $sFile = "" Then Return SetError($MF_ERR_ARG, 0, 0)
	; an http(s) URL is resolved by Media Foundation itself: only a local path must exist on disk
	If __MF_IsUrl($sFile) Then
		If Not __MF_UrlReachable($sFile) Then Return SetError($MF_ERR_NOTFOUND, 0, 0)
	ElseIf Not FileExists($sFile) Then
		Return SetError($MF_ERR_NOTFOUND, 0, 0)
	EndIf

	Local $iSlot = 0
	For $i = 1 To $MF_MAX_HANDLES
		If $aMF_Handle[$i][$MF_H_KIND] = $MF_KIND_NONE Then
			$iSlot = $i
			ExitLoop
		EndIf
	Next
	If $iSlot = 0 Then Return SetError($MF_ERR_FULL, 0, 0)

	; 1. source, presentation descriptor, topology, session: each step cleans up after itself
	Local $pSource = 0, $pPD = 0, $pTopo = 0, $pAudio = 0, $pVideo = 0, $pSession = 0
	Local $iHR = __MF_PlayResolve($sFile, $pSource)
	If $iHR = 0 Then $iHR = __MF_PlayMakePD($pSource, $pPD)
	$iVideo = Int($iVideo)
	$iAudio = Int($iAudio)
	If $iVideo < $MF_PLAY_NONE Or $iAudio < $MF_PLAY_NONE Then
		__MF_Release($pSource)
		__MF_Release($pPD)
		Return SetError($MF_ERR_ARG, 0, 0)
	EndIf
	If $iHR = 0 Then $iHR = __MF_PlayMakeTopology($pSource, $pPD, $hWnd, $pTopo, $pAudio, $pVideo, $iVideo, $iAudio)
	If $iHR = 0 Then $iHR = __MF_PlayMakeSession($pTopo, $pSession)
	If $iHR <> 0 Then
		If $pSession Then __MF_Release($pSession)
		If $pVideo Then __MF_Release($pVideo)
		If $pAudio Then __MF_Release($pAudio)
		If $pTopo Then __MF_Release($pTopo)
		If $pPD Then __MF_Release($pPD)
		If $pSource Then __MF_Release($pSource)
		Return SetError($MF_ERR_HRESULT, $iHR, 0)
	EndIf

	; 2. the handle row
	For $c = 0 To $MF_H_COLS - 1
		$aMF_Handle[$iSlot][$c] = 0
	Next
	$aMF_Handle[$iSlot][$MF_H_SESSION] = $pSession
	$aMF_Handle[$iSlot][$MF_H_SOURCE] = $pSource
	$aMF_Handle[$iSlot][$MF_H_PDESC] = $pPD
	$aMF_Handle[$iSlot][$MF_H_TOPOLOGY] = $pTopo
	$aMF_Handle[$iSlot][$MF_H_PAUDIO] = $pAudio
	$aMF_Handle[$iSlot][$MF_H_PVIDEO] = $pVideo
	$aMF_Handle[$iSlot][$MF_H_HWND] = $hWnd
	$aMF_Handle[$iSlot][$MF_H_PSTATE] = $MF_PLAY_STOPPED
	$aMF_Handle[$iSlot][$MF_H_FILE] = $sFile
	$aMF_Handle[$iSlot][$MF_H_FOURCC] = ""
	$aMF_Handle[$iSlot][$MF_H_STREAM] = -1
	$aMF_Handle[$iSlot][$MF_H_KIND] = $MF_KIND_PLAYER
	$aMF_Handle[$iSlot][$MF_H_GENERATION] = __MF_NewGeneration($iSlot)
	$aMF_Handle[$iSlot][$MF_H_THREAD] = __MF_CurrentThreadId()
	$aMF_Handle[$iSlot][$MF_H_STATE] = $MF_STATE_READY
	$iMF_OpenCount += 1
	; duration from the presentation descriptor (100 ns -> seconds)
	Local $iHi = 0, $iLo = 0
	If __MF_AttGetU64($pPD, $sMF_PD_DURATION, $iHi, $iLo) = 0 Then
		$aMF_Handle[$iSlot][$MF_H_PDURATION] = (Int($iHi) * 4294967296 + Int($iLo)) / 10000000
	EndIf
	Return SetError($MF_ERR_NONE, 0, __MF_HandleForSlot($iSlot))
EndFunc   ;==>_MF_PlayOpen

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_PlayStart
; Description ...: Starts (or restarts) playback, from the beginning or from a given position.
; Syntax ........: _MF_PlayStart($h[, $fSeconds = 0])
; Parameters ....: $h - Playback handle returned by _MF_PlayOpen.
;                  $fSeconds - Start position in seconds; 0 = no position: the beginning, or the current
;                  position resumed after _MF_PlayPause. Default: 0.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_THREAD / $MF_ERR_CALL / $MF_ERR_HRESULT.
; Author ........: Numeric1
; Remarks .......: After _MF_PlayPause, call it without a position to resume. After _MF_PlayStop or the end
;                  of the presentation, it replays from the beginning (or from $fSeconds). The state reads
;                  $MF_PLAY_PLAYING immediately; _MF_PlayPoll confirms it with the session events.
; Related .......: _MF_PlayOpen, _MF_PlaySeek, _MF_PlayPause, _MF_PlayPoll
; ===============================================================================================================================
Func _MF_PlayStart($h, $fSeconds = 0)
	Local $i = __MF_Lookup($h, $MF_KIND_PLAYER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, 0)
	Local $pSession = $aMF_Handle[$i][$MF_H_SESSION]
	Local $pFn = __MF_Slot($pSession, $S_Start)
	If $pFn = 0 Then Return SetError($MF_ERR_CALL, 0, 0)
	$fSeconds = Number($fSeconds)
	If $fSeconds < 0 Then $fSeconds = 0
	If $aMF_Handle[$i][$MF_H_PDURATION] > 0 And $fSeconds > $aMF_Handle[$i][$MF_H_PDURATION] Then $fSeconds = $aMF_Handle[$i][$MF_H_PDURATION]
	; PROPVARIANT: vt at offset 0, the 64-bit value at offset 8 (100 ns units)
	Local $tPos = DllStructCreate("word vt; word r1; word r2; word r3; int64 value; int64 pad")
	If $fSeconds > 0 Then
		DllStructSetData($tPos, "vt", $VT_I8)
		DllStructSetData($tPos, "value", Int($fSeconds * 10000000))
	Else
		DllStructSetData($tPos, "vt", $VT_EMPTY)
	EndIf
	Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $pSession, "ptr", 0, "ptr", DllStructGetPtr($tPos))
	If @error Then Return SetError($MF_ERR_CALL, @error, 0)
	Local $hr = __MF_HR($r)
	If $hr <> 0 Then Return SetError($MF_ERR_HRESULT, $hr, 0)
	$aMF_Handle[$i][$MF_H_PSTATE] = $MF_PLAY_PLAYING
	$aMF_Handle[$i][$MF_H_PSTARTED] = 1
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_PlayStart

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_PlaySeek
; Description ...: Jumps to a position in seconds and keeps playing from there.
; Syntax ........: _MF_PlaySeek($h, $fSeconds)
; Parameters ....: $h - Playback handle.
;                  $fSeconds - Target position in seconds (clamped to the duration).
; Return values .: Success: 1.
;                  Failure: 0, with the same @error as _MF_PlayStart.
; Author ........: Numeric1
; Remarks .......: Same as _MF_PlayStart($h, $fSeconds): the session restarts from that position.
; Related .......: _MF_PlayStart
; ===============================================================================================================================
Func _MF_PlaySeek($h, $fSeconds)
	Return _MF_PlayStart($h, $fSeconds)
EndFunc   ;==>_MF_PlaySeek

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_PlayFile
; Description ...: Opens a file for playback and starts it, in one call: the "three-line player".
; Syntax ........: _MF_PlayFile($hWnd, $sFile[, $fSeconds = 0])
; Parameters ....: $hWnd - Window that receives the video (GUI or child window handle).
;                  $sFile - Media file to play, or an http:// / https:// URL (0.14.1).
;                  $fSeconds - Start position in seconds; 0 = the beginning. Default: 0.
; Return values .: Success: playback handle, ready for _MF_PlayState, _MF_PlayPause, _MF_PlaySeek,
;                  _MF_PlaySetVolume... and _MF_PlayClose.
;                  Failure: 0, with the same @error as _MF_PlayOpen or _MF_PlayStart.
; Author ........: Numeric1
; Remarks .......: Exactly _MF_PlayOpen followed by _MF_PlayStart; on a failed start the handle is
;                  closed before returning, so a failure never leaks one. _MF_Startup must have
;                  been called first.
; Related .......: _MF_PlayOpen, _MF_PlayStart, _MF_PlayState, _MF_PlayClose
; ===============================================================================================================================
Func _MF_PlayFile($hWnd, $sFile, $fSeconds = 0, $iVideo = -1, $iAudio = -1)
	Local $h = _MF_PlayOpen($hWnd, $sFile, $iVideo, $iAudio)
	If $h = 0 Then
		Local $eO = @error, $xO = @extended
		Return SetError($eO, $xO, 0)
	EndIf
	If Not _MF_PlayStart($h, $fSeconds) Then
		Local $eS = @error, $xS = @extended
		_MF_PlayClose($h)
		Return SetError($eS, $xS, 0)
	EndIf
	Return SetError($MF_ERR_NONE, 0, $h)
EndFunc   ;==>_MF_PlayFile

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_PlayPause
; Description ...: Pauses playback.
; Syntax ........: _MF_PlayPause($h)
; Parameters ....: $h - Playback handle.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_THREAD / $MF_ERR_CALL / $MF_ERR_HRESULT.
; Author ........: Numeric1
; Related .......: _MF_PlayStart, _MF_PlayStop
; ===============================================================================================================================
Func _MF_PlayPause($h)
	Local $i = __MF_Lookup($h, $MF_KIND_PLAYER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, 0)
	Local $pSession = $aMF_Handle[$i][$MF_H_SESSION]
	Local $pFn = __MF_Slot($pSession, $S_Pause)
	If $pFn = 0 Then Return SetError($MF_ERR_CALL, 0, 0)
	Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $pSession)
	If @error Then Return SetError($MF_ERR_CALL, @error, 0)
	Local $hr = __MF_HR($r)
	If $hr <> 0 Then Return SetError($MF_ERR_HRESULT, $hr, 0)
	$aMF_Handle[$i][$MF_H_PSTATE] = $MF_PLAY_PAUSED
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_PlayPause

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_PlayStop
; Description ...: Stops playback (the session stays open; _MF_PlayStart replays).
; Syntax ........: _MF_PlayStop($h)
; Parameters ....: $h - Playback handle.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_THREAD / $MF_ERR_CALL / $MF_ERR_HRESULT.
; Author ........: Numeric1
; Related .......: _MF_PlayPause, _MF_PlayStart
; ===============================================================================================================================
Func _MF_PlayStop($h)
	Local $i = __MF_Lookup($h, $MF_KIND_PLAYER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, 0)
	Local $pSession = $aMF_Handle[$i][$MF_H_SESSION]
	Local $pFn = __MF_Slot($pSession, $S_Stop)
	If $pFn = 0 Then Return SetError($MF_ERR_CALL, 0, 0)
	Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $pSession)
	If @error Then Return SetError($MF_ERR_CALL, @error, 0)
	Local $hr = __MF_HR($r)
	If $hr <> 0 Then Return SetError($MF_ERR_HRESULT, $hr, 0)
	$aMF_Handle[$i][$MF_H_PSTATE] = $MF_PLAY_STOPPED
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_PlayStop

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_PlayPoll
; Description ...: Drains the session event queue (without waiting) and reports the playback state.
; Syntax ........: _MF_PlayPoll($h)
; Parameters ....: $h - Playback handle.
; Return values .: Success: status array indexable by $MF_PLAY_*: state ($MF_PLAY_*), position in seconds,
;                  duration in seconds, events processed by this call, public error and raw HRESULT.
;                  Failure: "", with @error set to $MF_ERR_HANDLE / $MF_ERR_THREAD.
; Author ........: Numeric1
; Remarks .......: Never blocks: call it in the GUI loop (every 50 ms is plenty). A MEError event
;                  sets $MF_PLAY_FAILED and the HRESULT in the array; MESessionEnded sets
;                  $MF_PLAY_ENDED (call _MF_PlayStart to replay); MESessionClosed sets $MF_PLAY_CLOSED.
;                  The position comes from the presentation clock (IMFClock::GetCorrelatedTime).
; Related .......: _MF_PlayStart, _MF_PlayPause, _MF_PlayStop
; ===============================================================================================================================
Func _MF_PlayPoll($h)
	Local $i = __MF_Lookup($h, $MF_KIND_PLAYER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, "")
	Local $pSession = $aMF_Handle[$i][$MF_H_SESSION]
	Local $aStatus[$MF_PLAY_COLS]
	$aStatus[$MF_PLAY_STATE] = $aMF_Handle[$i][$MF_H_PSTATE]
	$aStatus[$MF_PLAY_DURATION] = $aMF_Handle[$i][$MF_H_PDURATION]
	$aStatus[$MF_PLAY_EVENTS] = 0
	$aStatus[$MF_PLAY_ERROR] = $MF_ERR_NONE
	$aStatus[$MF_PLAY_HRESULT] = 0
	Local $pGet = __MF_Slot($pSession, $E_GetEvent)
	If $pGet = 0 Then Return SetError($MF_ERR_CALL, 0, "")
	For $k = 1 To 32
		Local $tEv = DllStructCreate("ptr")
		Local $r = DllCallAddress("long:stdcall", $pGet, "ptr", $pSession, "dword", $MF_EVENT_FLAG_NO_WAIT, "ptr", DllStructGetPtr($tEv))
		If @error Then ExitLoop
		If __MF_HR($r) <> 0 Then ExitLoop ; MF_E_NO_EVENTS_AVAILABLE: the queue is empty
		Local $pEv = DllStructGetData($tEv, 1)
		If $pEv = 0 Then ExitLoop
		Local $tType = DllStructCreate("dword"), $tStat = DllStructCreate("long")
		Local $pFn = __MF_Slot($pEv, $EV_GetType)
		If $pFn Then DllCallAddress("long:stdcall", $pFn, "ptr", $pEv, "ptr", DllStructGetPtr($tType))
		$pFn = __MF_Slot($pEv, $EV_GetStatus)
		If $pFn Then DllCallAddress("long:stdcall", $pFn, "ptr", $pEv, "ptr", DllStructGetPtr($tStat))
		Local $iType = DllStructGetData($tType, 1), $iStat = DllStructGetData($tStat, 1)
		__MF_Release($pEv)
		$aStatus[$MF_PLAY_EVENTS] += 1
		Switch $iType
			Case $MEError
				$aStatus[$MF_PLAY_STATE] = $MF_PLAY_FAILED
				$aStatus[$MF_PLAY_ERROR] = $MF_ERR_HRESULT
				$aStatus[$MF_PLAY_HRESULT] = $iStat
			Case $MESessionEnded
				$aStatus[$MF_PLAY_STATE] = $MF_PLAY_ENDED
			Case $MESessionClosed
				$aStatus[$MF_PLAY_STATE] = $MF_PLAY_CLOSED
			Case $MESessionStarted
				If $aStatus[$MF_PLAY_STATE] <> $MF_PLAY_ENDED Then $aStatus[$MF_PLAY_STATE] = $MF_PLAY_PLAYING
			Case $MESessionPaused
				$aStatus[$MF_PLAY_STATE] = $MF_PLAY_PAUSED
			Case $MESessionStopped
				If $aStatus[$MF_PLAY_STATE] <> $MF_PLAY_ENDED Then $aStatus[$MF_PLAY_STATE] = $MF_PLAY_STOPPED
		EndSwitch
	Next
	$aStatus[$MF_PLAY_POSITION] = __MF_PlayPosition($i)
	; at the end the presentation clock is back to 0: report the duration instead
	If $aStatus[$MF_PLAY_STATE] = $MF_PLAY_ENDED And $aStatus[$MF_PLAY_DURATION] > 0 Then $aStatus[$MF_PLAY_POSITION] = $aStatus[$MF_PLAY_DURATION]
	$aMF_Handle[$i][$MF_H_PSTATE] = $aStatus[$MF_PLAY_STATE]
	Return SetError($MF_ERR_NONE, 0, $aStatus)
EndFunc   ;==>_MF_PlayPoll

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_PlayState
; Description ...: Condensed playback state for a GUI loop: drains the events and returns one small array.
; Syntax ........: _MF_PlayState($h)
; Parameters ....: $h - Playback handle.
; Return values .: Success: array indexable by $MF_PS_*: state ($MF_PLAY_*), position in seconds, duration in
;                  seconds, done flag (1 when ended, closed or failed). @extended = events processed.
;                  Failure: "", with @error set to $MF_ERR_HANDLE / $MF_ERR_THREAD.
; Author ........: Numeric1
; Remarks .......: A thin view over _MF_PlayPoll: the done flag is what a player loop usually tests.
; Related .......: _MF_PlayPoll, _MF_PlayFile
; ===============================================================================================================================
Func _MF_PlayState($h)
	Local $a = _MF_PlayPoll($h)
	Local $e = @error, $x = @extended ; read at once: a later function call resets @error
	If Not IsArray($a) Then Return SetError($e, $x, "")
	Local $aOut[$MF_PS_COLS]
	$aOut[$MF_PS_STATE] = $a[$MF_PLAY_STATE]
	$aOut[$MF_PS_POSITION] = $a[$MF_PLAY_POSITION]
	$aOut[$MF_PS_DURATION] = $a[$MF_PLAY_DURATION]
	$aOut[$MF_PS_DONE] = ($a[$MF_PLAY_STATE] = $MF_PLAY_ENDED Or $a[$MF_PLAY_STATE] = $MF_PLAY_CLOSED Or $a[$MF_PLAY_STATE] = $MF_PLAY_FAILED) ? 1 : 0
	Return SetError($MF_ERR_NONE, $a[$MF_PLAY_EVENTS], $aOut)
EndFunc   ;==>_MF_PlayState

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_PlaySetVolume
; Description ...: Sets the master volume of the playback audio renderer, 0..100.
; Syntax ........: _MF_PlaySetVolume($h[, $iLevel = 100])
; Parameters ....: $h - Playback handle.
;                  $iLevel - Volume in percent, 0 (silent) to 100 (full). Default: 100.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_ARG / $MF_ERR_NOT_SUPPORTED (no audio stream, or no
;                  volume interface at all) / $MF_ERR_HANDLE / $MF_ERR_THREAD, and @extended = raw HRESULT.
; Author ........: Numeric1
; Remarks .......: First tries IMFSimpleAudioVolume on the audio renderer sink; when the renderer does not
;                  expose it (the case of this Windows build), falls back to the WASAPI endpoint volume of the
;                  default playback device (IAudioEndpointVolume), which changes the system volume.
; Related .......: _MF_PlayGetVolume, _MF_PlayOpen
; ===============================================================================================================================
Func _MF_PlaySetVolume($h, $iLevel = 100)
	Local $i = __MF_Lookup($h, $MF_KIND_PLAYER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, 0)
	$iLevel = Int($iLevel)
	If $iLevel < 0 Or $iLevel > 100 Then Return SetError($MF_ERR_ARG, 0, 0)
	If $aMF_Handle[$i][$MF_H_PAUDIO] = 0 Then Return SetError($MF_ERR_NOT_SUPPORTED, 0, 0) ; no audio stream
	; 1. the renderer's own volume, when it exists
	Local $pVol = 0
	If __MF_PlayAudioVolume($i, $pVol) = 0 And $pVol <> 0 Then
		Local $pFn = __MF_Slot($pVol, $V_SetMasterVolume)
		Local $bOk = 0
		If $pFn <> 0 Then
			Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $pVol, "float", $iLevel / 100)
			If @error = 0 And __MF_HR($r) >= 0 Then $bOk = 1
		EndIf
		__MF_Release($pVol)
		If $bOk Then Return SetError($MF_ERR_NONE, 0, 1)
	EndIf
	; 2. WASAPI endpoint volume of the default playback device
	Local $pEnd = 0
	Local $hr = __MF_EndpointVolume($pEnd)
	If $hr <> 0 Or $pEnd = 0 Then Return SetError($MF_ERR_NOT_SUPPORTED, $hr, 0)
	Local $pSet = __MF_Slot($pEnd, $AEV_SetMasterVolumeLevelScalar)
	Local $bDone = 0
	If $pSet <> 0 Then
		Local $r = DllCallAddress("long:stdcall", $pSet, "ptr", $pEnd, "float", $iLevel / 100, "ptr", 0)
		If @error = 0 And __MF_HR($r) >= 0 Then $bDone = 1
	EndIf
	__MF_Release($pEnd)
	Return SetError($bDone ? $MF_ERR_NONE : $MF_ERR_NOT_SUPPORTED, 0, $bDone)
EndFunc   ;==>_MF_PlaySetVolume

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_PlayGetVolume
; Description: Read the current master volume of the playback audio renderer, 0..100.
; Syntax ........: _MF_PlayGetVolume($h)
; Parameters ....: $h - Playback handle.
; Return values .: Success: the volume in percent (0..100).
;                  Failure: -1, with @error set to $MF_ERR_NOT_SUPPORTED (no audio stream or no volume
;                  interface) / $MF_ERR_HANDLE / $MF_ERR_THREAD.
; Author ........: Numeric1
; Remarks .......: Same sources as _MF_PlaySetVolume, in the same order.
; Related .......: _MF_PlaySetVolume
; ===============================================================================================================================
Func _MF_PlayGetVolume($h)
	Local $i = __MF_Lookup($h, $MF_KIND_PLAYER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, -1)
	If $aMF_Handle[$i][$MF_H_PAUDIO] = 0 Then Return SetError($MF_ERR_NOT_SUPPORTED, 0, -1)
	Local $pVol = 0
	If __MF_PlayAudioVolume($i, $pVol) = 0 And $pVol <> 0 Then
		Local $pFn = __MF_Slot($pVol, $V_GetMasterVolume)
		Local $tLevel = DllStructCreate("float")
		Local $iLevel = -1
		If $pFn <> 0 Then
			Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $pVol, "ptr", DllStructGetPtr($tLevel))
			If @error = 0 And __MF_HR($r) = 0 Then $iLevel = Round(DllStructGetData($tLevel, 1) * 100)
		EndIf
		__MF_Release($pVol)
		If $iLevel >= 0 Then Return SetError($MF_ERR_NONE, 0, $iLevel)
	EndIf
	Local $pEnd = 0
	Local $hr = __MF_EndpointVolume($pEnd)
	If $hr <> 0 Or $pEnd = 0 Then Return SetError($MF_ERR_NOT_SUPPORTED, $hr, -1)
	Local $pGet = __MF_Slot($pEnd, $AEV_GetMasterVolumeLevelScalar)
	Local $iResult = -1
	If $pGet <> 0 Then
		Local $tLevel2 = DllStructCreate("float")
		Local $r = DllCallAddress("long:stdcall", $pGet, "ptr", $pEnd, "ptr", DllStructGetPtr($tLevel2))
		If @error = 0 And __MF_HR($r) = 0 Then $iResult = Round(DllStructGetData($tLevel2, 1) * 100)
	EndIf
	__MF_Release($pEnd)
	If $iResult < 0 Then Return SetError($MF_ERR_NOT_SUPPORTED, 0, -1)
	Return SetError($MF_ERR_NONE, 0, $iResult)
EndFunc   ;==>_MF_PlayGetVolume

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_PlaySetMute
; Description ...: Mutes or unmutes the playback audio, through the renderer or the WASAPI endpoint.
; Syntax ........: _MF_PlaySetMute($h[, $bMute = True])
; Parameters ....: $h - Playback handle.
;                  $bMute - True to mute, False to unmute. Default: True.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_NOT_SUPPORTED (no audio stream, or no mute
;                  interface) / $MF_ERR_HANDLE / $MF_ERR_THREAD, and @extended = raw HRESULT.
; Author ........: Numeric1
; Remarks .......: Same sources as _MF_PlaySetVolume: IMFSimpleAudioVolume on the renderer sink, then
;                  IAudioEndpointVolume (which mutes the whole default playback device).
; Related .......: _MF_PlayGetMute, _MF_PlaySetVolume
; ===============================================================================================================================
Func _MF_PlaySetMute($h, $bMute = True)
	Local $i = __MF_Lookup($h, $MF_KIND_PLAYER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, 0)
	If $aMF_Handle[$i][$MF_H_PAUDIO] = 0 Then Return SetError($MF_ERR_NOT_SUPPORTED, 0, 0)
	Local $iMute = $bMute ? 1 : 0
	Local $pVol = 0
	If __MF_PlayAudioVolume($i, $pVol) = 0 And $pVol <> 0 Then
		Local $pFn = __MF_Slot($pVol, $V_SetMute)
		Local $bOk = 0
		If $pFn <> 0 Then
			Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $pVol, "int", $iMute)
			If @error = 0 And __MF_HR($r) >= 0 Then $bOk = 1
		EndIf
		__MF_Release($pVol)
		If $bOk Then Return SetError($MF_ERR_NONE, 0, 1)
	EndIf
	Local $pEnd = 0
	Local $hr = __MF_EndpointVolume($pEnd)
	If $hr <> 0 Or $pEnd = 0 Then Return SetError($MF_ERR_NOT_SUPPORTED, $hr, 0)
	Local $pSet = __MF_Slot($pEnd, $AEV_SetMute)
	Local $bDone = 0
	If $pSet <> 0 Then
		Local $r = DllCallAddress("long:stdcall", $pSet, "ptr", $pEnd, "int", $iMute, "ptr", 0)
		If @error = 0 And __MF_HR($r) >= 0 Then $bDone = 1
	EndIf
	__MF_Release($pEnd)
	Return SetError($bDone ? $MF_ERR_NONE : $MF_ERR_NOT_SUPPORTED, 0, $bDone)
EndFunc   ;==>_MF_PlaySetMute

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_PlayGetMute
; Description ...: Reads the mute state of the playback audio.
; Syntax ........: _MF_PlayGetMute($h)
; Parameters ....: $h - Playback handle.
; Return values .: Success: 1 (muted) or 0 (not muted).
;                  Failure: -1, with @error set to $MF_ERR_NOT_SUPPORTED / $MF_ERR_HANDLE / $MF_ERR_THREAD.
; Author ........: Numeric1
; Related .......: _MF_PlaySetMute
; ===============================================================================================================================
Func _MF_PlayGetMute($h)
	Local $i = __MF_Lookup($h, $MF_KIND_PLAYER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, -1)
	If $aMF_Handle[$i][$MF_H_PAUDIO] = 0 Then Return SetError($MF_ERR_NOT_SUPPORTED, 0, -1)
	Local $pVol = 0
	If __MF_PlayAudioVolume($i, $pVol) = 0 And $pVol <> 0 Then
		Local $pFn = __MF_Slot($pVol, $V_GetMute)
		Local $tMute = DllStructCreate("int")
		Local $iMute = -1
		If $pFn <> 0 Then
			Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $pVol, "ptr", DllStructGetPtr($tMute))
			If @error = 0 And __MF_HR($r) = 0 Then $iMute = DllStructGetData($tMute, 1)
		EndIf
		__MF_Release($pVol)
		If $iMute >= 0 Then Return SetError($MF_ERR_NONE, 0, $iMute)
	EndIf
	Local $pEnd = 0
	Local $hr = __MF_EndpointVolume($pEnd)
	If $hr <> 0 Or $pEnd = 0 Then Return SetError($MF_ERR_NOT_SUPPORTED, $hr, -1)
	Local $pGet = __MF_Slot($pEnd, $AEV_GetMute)
	Local $iResult = -1
	If $pGet <> 0 Then
		Local $tMute2 = DllStructCreate("int")
		Local $r = DllCallAddress("long:stdcall", $pGet, "ptr", $pEnd, "ptr", DllStructGetPtr($tMute2))
		If @error = 0 And __MF_HR($r) = 0 Then $iResult = DllStructGetData($tMute2, 1)
	EndIf
	__MF_Release($pEnd)
	If $iResult < 0 Then Return SetError($MF_ERR_NOT_SUPPORTED, 0, -1)
	Return SetError($MF_ERR_NONE, 0, $iResult)
EndFunc   ;==>_MF_PlayGetMute

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_PlaySetRate
; Description ...: Sets the playback rate (0.5 = half speed, 2.0 = double speed) and returns the effective rate.
; Syntax ........: _MF_PlaySetRate($h[, $fRate = 1.0])
; Parameters ....: $h - Playback handle.
;                  $fRate - Requested rate, greater than 0. Default: 1.0.
; Return values .: Success: the rate actually reported back by IMFRateControl (may differ from the request).
;                  Failure: 0, with @error set to $MF_ERR_ARG / $MF_ERR_STATE (no clock yet) /
;                  $MF_ERR_NOT_SUPPORTED (clock without IMFRateControl) / $MF_ERR_CALL / $MF_ERR_HRESULT.
; Author ........: Numeric1
; Remarks .......: The rate is set on the presentation clock (IMFMediaSession::GetClock then
;                  QueryInterface IMFRateControl), not on the session: the pitch-preserving "thin" mode is not
;                  requested, so the audio pitch follows the speed when the pipeline honours the rate.
;                  MEASURED LIMITS on the reference Windows 10 build: the clock accepts the rate and GetRate
;                  reports it, but the EVR/SAR pipeline keeps real time. Setting the rate while playing
;                  used to stall the presentation clock: the function now pauses, sets and resumes by itself.
;                  Thin mode is refused (MF_E_UNSUPPORTED_RATE, 0xC00D36D1).
; Related .......: _MF_PlayStart, _MF_PlayPoll
; ===============================================================================================================================
Func _MF_PlaySetRate($h, $fRate = 1.0)
	Local $i = __MF_Lookup($h, $MF_KIND_PLAYER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, 0)
	$fRate = Number($fRate)
	If $fRate <= 0 Then Return SetError($MF_ERR_ARG, 0, 0)
	Local $pClock = __MF_PlayClock($i)
	If $pClock = 0 Then Return SetError($MF_ERR_STATE, 0, 0)
	; measured: setting the rate WHILE PLAYING can stall the presentation clock, while it is safe
	; between a pause and a resume - so the function pauses, sets, and resumes by itself
	Local $bResume = False
	If $aMF_Handle[$i][$MF_H_PSTATE] = $MF_PLAY_PLAYING Then $bResume = _MF_PlayPause($h)
	Local $pRate = 0, $fEffective = 0, $iErr = $MF_ERR_NONE, $xErr = 0
	If __MF_QI($pClock, $sIID_IMFRateControl, $pRate) <> 0 Or $pRate = 0 Then
		$iErr = $MF_ERR_NOT_SUPPORTED
	Else
		Local $pFn = __MF_Slot($pRate, $RC_SetRate)
		If $pFn = 0 Then
			$iErr = $MF_ERR_CALL
		Else
			Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $pRate, "int", 0, "float", $fRate)
			Local $hr = __MF_HR($r)
			If @error Or $hr <> 0 Then
				$iErr = $hr <> 0 ? $MF_ERR_HRESULT : $MF_ERR_CALL
				$xErr = $hr
			Else
				$pFn = __MF_Slot($pRate, $RC_GetRate)
				If $pFn <> 0 Then
					Local $tThin = DllStructCreate("int"), $tRate = DllStructCreate("float")
					$r = DllCallAddress("long:stdcall", $pFn, "ptr", $pRate, "ptr", DllStructGetPtr($tThin), "ptr", DllStructGetPtr($tRate))
					If @error = 0 And __MF_HR($r) = 0 Then $fEffective = DllStructGetData($tRate, 1)
				EndIf
			EndIf
		EndIf
		__MF_Release($pRate)
	EndIf
	If $bResume Then _MF_PlayStart($h)
	Return SetError($iErr, $xErr, $fEffective)
EndFunc   ;==>_MF_PlaySetRate

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_PlayRateSupport
; Description ...: Slowest and fastest playback rates the pipeline says it accepts.
; Syntax ........: _MF_PlayRateSupport($h)
; Parameters ....: $h - Playback handle.
; Return values .: Success: array [slowest, fastest] in rate units (1 = normal speed); @extended = 1 when
;                  the pipeline supports thin mode.
;                  Failure: "", with @error set to $MF_ERR_STATE (no clock yet) / $MF_ERR_NOT_SUPPORTED
;                  (clock without IMFRateSupport) / $MF_ERR_HANDLE / $MF_ERR_THREAD / $MF_ERR_HRESULT.
; Author ........: Numeric1
; Remarks .......: Through IMFRateSupport on the presentation clock. These are the rates the pipeline
;                  ACCEPTS: on the reference Windows 10 build the renderers then keep real time anyway
;                  (see the measured limits in _MF_PlaySetRate).
; Related .......: _MF_PlaySetRate
; ===============================================================================================================================
Func _MF_PlayRateSupport($h)
	Local $i = __MF_Lookup($h, $MF_KIND_PLAYER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, "")
	Local $pClock = __MF_PlayClock($i)
	If $pClock = 0 Then Return SetError($MF_ERR_STATE, 0, "")
	Local $pSup = 0
	If __MF_QI($pClock, $sIID_IMFRateSupport, $pSup) <> 0 Or $pSup = 0 Then
		; the clock may not expose it: try the session itself
		If __MF_QI($aMF_Handle[$i][$MF_H_SESSION], $sIID_IMFRateSupport, $pSup) <> 0 Or $pSup = 0 Then Return SetError($MF_ERR_NOT_SUPPORTED, 0, "")
	EndIf
	Local $aOut[2] = [0, 0], $iThin = 0
	Local $tThin = DllStructCreate("int"), $tRate = DllStructCreate("float")
	Local $pFn = __MF_Slot($pSup, $RS_GetSlowestRate)
	Local $r = 0
	If $pFn = 0 Then
		__MF_Release($pSup)
		Return SetError($MF_ERR_CALL, 0, "")
	EndIf
	$r = DllCallAddress("long:stdcall", $pFn, "ptr", $pSup, "int", 0, "ptr", DllStructGetPtr($tThin), "ptr", DllStructGetPtr($tRate))
	If @error Or __MF_HR($r) <> 0 Then
		__MF_Release($pSup)
		Return SetError($MF_ERR_HRESULT, __MF_HR($r), "")
	EndIf
	$aOut[0] = DllStructGetData($tRate, 1)
	$iThin = DllStructGetData($tThin, 1)
	$pFn = __MF_Slot($pSup, $RS_GetFastestRate)
	$r = DllCallAddress("long:stdcall", $pFn, "ptr", $pSup, "int", 0, "ptr", DllStructGetPtr($tThin), "ptr", DllStructGetPtr($tRate))
	If @error Or __MF_HR($r) <> 0 Then
		__MF_Release($pSup)
		Return SetError($MF_ERR_HRESULT, __MF_HR($r), "")
	EndIf
	$aOut[1] = DllStructGetData($tRate, 1)
	__MF_Release($pSup)
	Return SetError($MF_ERR_NONE, $iThin ? 1 : 0, $aOut)
EndFunc   ;==>_MF_PlayRateSupport

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_PlaySetAspectRatio
; Description ...: Sets the aspect-ratio mode of the EVR and returns the mode applied.
; Syntax ........: _MF_PlaySetAspectRatio($h[, $iMode = $MFVideoARMode_PreservePicture])
; Parameters ....: $h - Playback handle.
;                  $iMode - $MFVideoARMode_None (stretch), _PreservePicture (letterbox, default),
;                  _PreservePixel or _NonLinearStretch.
; Return values .: Success: the mode read back from IMFVideoDisplayControl.
;                  Failure: 0, with @error set to $MF_ERR_ARG / $MF_ERR_NOT_SUPPORTED (no video, or no display
;                  control) / $MF_ERR_HANDLE / $MF_ERR_THREAD / $MF_ERR_HRESULT, @extended = raw HRESULT.
; Author ........: Numeric1
; Remarks .......: The control is obtained through MFGetService(sink, MR_VIDEO_RENDER_SERVICE,
;                  IMFVideoDisplayControl) on the EVR. Call it once playback has started: on a
;                  non-running EVR the call can prevent the session from ever starting (measured).
; Related .......: _MF_PlaySetFullscreen, _MF_PlayOpen
; ===============================================================================================================================
Func _MF_PlaySetAspectRatio($h, $iMode = $MFVideoARMode_PreservePicture)
	Local $i = __MF_Lookup($h, $MF_KIND_PLAYER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, 0)
	$iMode = Int($iMode)
	If $iMode < 0 Or $iMode > 3 Then Return SetError($MF_ERR_ARG, 0, 0)
	; measured: on a non-running EVR the call can prevent the session from ever starting
	If Not $aMF_Handle[$i][$MF_H_PSTARTED] Then Return SetError($MF_ERR_STATE, 0, 0)
	Local $pDC = 0
	Local $hr = __MF_PlayDisplay($i, $pDC)
	If $hr <> 0 Or $pDC = 0 Then Return SetError($MF_ERR_NOT_SUPPORTED, $hr, 0)
	Local $pFn = __MF_Slot($pDC, $VDC_SetAspectRatioMode)
	Local $iDone = -1
	If $pFn <> 0 Then
		Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $pDC, "dword", $iMode)
		If @error = 0 And __MF_HR($r) = 0 Then
			$pFn = __MF_Slot($pDC, $VDC_GetAspectRatioMode)
			If $pFn <> 0 Then
				Local $tMode = DllStructCreate("dword")
				$r = DllCallAddress("long:stdcall", $pFn, "ptr", $pDC, "ptr", DllStructGetPtr($tMode))
				If @error = 0 And __MF_HR($r) = 0 Then $iDone = DllStructGetData($tMode, 1)
			EndIf
		EndIf
	EndIf
	__MF_Release($pDC)
	If $iDone < 0 Then Return SetError($MF_ERR_HRESULT, 0, 0)
	Return SetError($MF_ERR_NONE, 0, $iDone)
EndFunc   ;==>_MF_PlaySetAspectRatio

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_PlaySetFullscreen
; Description ...: Switches the EVR between windowed and fullscreen and returns the state applied.
; Syntax ........: _MF_PlaySetFullscreen($h[, $bFullscreen = True])
; Parameters ....: $h - Playback handle.
;                  $bFullscreen - True for fullscreen, False for windowed. Default: True.
; Return values .: Success: 1 (fullscreen) or 0 (windowed).
;                  Failure: -1, with @error set to $MF_ERR_NOT_SUPPORTED (no video, or no display control) /
;                  $MF_ERR_HANDLE / $MF_ERR_THREAD / $MF_ERR_HRESULT, @extended = raw HRESULT.
; Author ........: Numeric1
; Remarks .......: Same IMFVideoDisplayControl as _MF_PlaySetAspectRatio (call it after _MF_PlayStart).
;                  The EVR creates its own fullscreen window: the AutoIt GUI keeps running underneath.
; Related .......: _MF_PlaySetAspectRatio
; ===============================================================================================================================
Func _MF_PlaySetFullscreen($h, $bFullscreen = True)
	Local $i = __MF_Lookup($h, $MF_KIND_PLAYER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, -1)
	; measured: on a non-running EVR the call can prevent the session from ever starting
	If Not $aMF_Handle[$i][$MF_H_PSTARTED] Then Return SetError($MF_ERR_STATE, 0, -1)
	Local $pDC = 0
	Local $hr = __MF_PlayDisplay($i, $pDC)
	If $hr <> 0 Or $pDC = 0 Then Return SetError($MF_ERR_NOT_SUPPORTED, $hr, -1)
	Local $pFn = __MF_Slot($pDC, $VDC_SetFullscreen)
	Local $iDone = -1, $hrSet = -1, $hrGet = -1
	If $pFn <> 0 Then
		Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $pDC, "int", $bFullscreen ? 1 : 0)
		$hrSet = @error ? -1 : __MF_HR($r)
		If $hrSet = 0 Then
			$pFn = __MF_Slot($pDC, $VDC_GetFullscreen)
			If $pFn <> 0 Then
				Local $tFull = DllStructCreate("int")
				$r = DllCallAddress("long:stdcall", $pFn, "ptr", $pDC, "ptr", DllStructGetPtr($tFull))
				$hrGet = @error ? -1 : __MF_HR($r)
				If $hrGet = 0 Then $iDone = DllStructGetData($tFull, 1)
			EndIf
		EndIf
	EndIf
	__MF_Release($pDC)
	If $iDone < 0 Then Return SetError($MF_ERR_HRESULT, $hrSet <> 0 ? $hrSet : $hrGet, -1)
	Return SetError($MF_ERR_NONE, 0, $iDone)
EndFunc   ;==>_MF_PlaySetFullscreen

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_SubtitleLoad
; Description ...: Loads an SRT (or WebVTT) subtitle file into a [n][3] array.
; Syntax ........: _MF_SubtitleLoad($sFile)
; Parameters ....: $sFile - Path of the .srt or .vtt file (UTF-8, ANSI or UTF-16 with BOM).
; Return values .: Success: 2D array [n][$MF_SUB_...]: start seconds, end seconds, text (the lines of one
;                  cue joined by @LF). An empty [0][3] array when the file holds no cue.
;                  Failure: 0, with @error set to $MF_ERR_NOTFOUND / $MF_ERR_FILE / $MF_ERR_FORMAT (no cue
;                  found in a non-empty file).
; Author ........: Numeric1
; Remarks .......: SRT blocks are "index / 00:00:00,000 --> 00:00:02,000 / text"; WebVTT blocks are
;                  "00:00:00.000 --> 00:00:02.000 / text" after the WEBVTT header. Both are accepted in the
;                  same file, with or without hours. This is a sidecar parser: the UDF does not read
;                  subtitle streams from a container (the MP4 sink of Windows 10 refuses to write them).
; Related .......: _MF_SubtitleAt
; ===============================================================================================================================
Func _MF_SubtitleLoad($sFile)
	If Not FileExists($sFile) Then Return SetError($MF_ERR_NOTFOUND, 0, 0)
	Local $hF = FileOpen($sFile)
	If $hF = -1 Then Return SetError($MF_ERR_FILE, 0, 0)
	Local $sText = FileRead($hF)
	FileClose($hF)
	$sText = StringReplace($sText, ChrW(0xFEFF), "") ; BOM
	$sText = StringReplace($sText, @CRLF, @LF)
	$sText = StringReplace($sText, @CR, @LF)
	Local $aLines = StringSplit($sText, @LF, 1)
	Local $aOut[0][3]
	Local $n = 0, $iStart = -1, $iEnd = -1, $sBody = ""
	For $k = 1 To $aLines[0]
		Local $sLine = $aLines[$k]
		If $iStart < 0 Then
			; a timing line: "hh:mm:ss,mmm --> hh:mm:ss,mmm" (the cue number or the WEBVTT header is ignored)
			If StringInStr($sLine, "-->") Then
				Local $aTimes = StringSplit($sLine, "-->", 1)
				If $aTimes[0] >= 2 Then
					$iStart = __MF_SubtitleTime($aTimes[1])
					; the right side can carry settings after the time ("position:50%")
					Local $sRight = StringStripWS($aTimes[2], 1)
					Local $iSpace = StringInStr($sRight, " ")
					If $iSpace > 0 Then $sRight = StringLeft($sRight, $iSpace - 1)
					$iEnd = __MF_SubtitleTime($sRight)
					$sBody = ""
				EndIf
			EndIf
		ElseIf StringStripWS($sLine, 3) = "" Then
			If $iStart >= 0 And $iEnd > $iStart Then
				ReDim $aOut[$n + 1][3]
				$aOut[$n][$MF_SUB_START] = $iStart / 1000
				$aOut[$n][$MF_SUB_END] = $iEnd / 1000
				$aOut[$n][$MF_SUB_TEXT] = StringStripWS($sBody, 2)
				$n += 1
			EndIf
			$iStart = -1
			$iEnd = -1
			$sBody = ""
		Else
			$sBody &= ($sBody = "" ? "" : @LF) & StringStripWS($sLine, 3)
		EndIf
	Next
	; last cue without a trailing blank line
	If $iStart >= 0 And $iEnd > $iStart And StringStripWS($sBody, 3) <> "" Then
		ReDim $aOut[$n + 1][3]
		$aOut[$n][$MF_SUB_START] = $iStart / 1000
		$aOut[$n][$MF_SUB_END] = $iEnd / 1000
		$aOut[$n][$MF_SUB_TEXT] = StringStripWS($sBody, 2)
		$n += 1
	EndIf
	If $n = 0 And StringStripWS($sText, 3) <> "" Then Return SetError($MF_ERR_FORMAT, 0, 0)
	Return SetError($MF_ERR_NONE, 0, $aOut)
EndFunc   ;==>_MF_SubtitleLoad

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_SubtitleAt
; Description ...: Text of the subtitle cue covering a given playback time.
; Syntax ........: _MF_SubtitleAt($aSubs, $fSeconds)
; Parameters ....: $aSubs - Array returned by _MF_SubtitleLoad.
;                  $fSeconds - Playback position in seconds.
; Return values .: Success: the cue text ("" when no cue covers the time); @extended = index of the cue, or -1.
;                  Failure: "", with @error set to $MF_ERR_ARG when $aSubs is not an array.
; Author ........: Numeric1
; Related .......: _MF_SubtitleLoad, _MF_PlayPoll
; ===============================================================================================================================
Func _MF_SubtitleAt($aSubs, $fSeconds)
	If Not IsArray($aSubs) Then Return SetError($MF_ERR_ARG, -1, "")
	$fSeconds = Number($fSeconds)
	For $k = 0 To UBound($aSubs) - 1
		If $fSeconds >= $aSubs[$k][$MF_SUB_START] And $fSeconds <= $aSubs[$k][$MF_SUB_END] Then
			Return SetError($MF_ERR_NONE, $k, $aSubs[$k][$MF_SUB_TEXT])
		EndIf
	Next
	Return SetError($MF_ERR_NONE, -1, "")
EndFunc   ;==>_MF_SubtitleAt

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_PlayClose
; Description ...: Stops the playback, closes the session and releases every object.
; Syntax ........: _MF_PlayClose($h)
; Parameters ....: $h - Playback handle.
; Return values .: Success: 1.
;                  Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_THREAD.
; Author ........: Numeric1
; Remarks .......: The handle is invalid afterwards. The close waits (bounded) for the session to
;                  acknowledge MESessionClosed before shutting it down.
; Related .......: _MF_PlayOpen
; ===============================================================================================================================
Func _MF_PlayClose($h)
	Local $i = __MF_Lookup($h, $MF_KIND_PLAYER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, 0)
	Local $b = _MF_Close($h)
	Return SetError(@error, @extended, $b)
EndFunc   ;==>_MF_PlayClose

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_PlayResolve
; Description ...: Creates the source resolver and resolves a file into an IMFMediaSource. Returns 0 on success;
;                  a raw HRESULT on failure ($pSource = 0).
; ===============================================================================================================================
Func __MF_PlayResolve($sFile, ByRef $pSource)
	$pSource = 0
	Local $tRes = DllStructCreate("ptr")
	Local $r = DllCall("mfplat.dll", "long:stdcall", "MFCreateSourceResolver", "ptr", DllStructGetPtr($tRes))
	Local $hr = __MF_HR($r)
	If @error Or $hr <> 0 Or DllStructGetData($tRes, 1) = 0 Then Return $hr <> 0 ? $hr : $MF_HR_E_FAIL
	Local $pRes = DllStructGetData($tRes, 1)
	Local $pFn = __MF_Slot($pRes, $SR_CreateObjectFromURL)
	If $pFn = 0 Then
		__MF_Release($pRes)
		Return $MF_HR_E_FAIL
	EndIf
	Local $tObj = DllStructCreate("ptr"), $tKind = DllStructCreate("dword")
	$r = DllCallAddress("long:stdcall", $pFn, "ptr", $pRes, "wstr", $sFile, "dword", $MF_RESOLUTION_MEDIASOURCE, _
			"ptr", 0, "ptr", DllStructGetPtr($tKind), "ptr", DllStructGetPtr($tObj))
	Local $e = @error
	$hr = __MF_HR($r)
	__MF_Release($pRes)
	If $e Then Return $MF_HR_E_FAIL
	If $hr <> 0 Then Return $hr
	Local $pObj = DllStructGetData($tObj, 1)
	If $pObj = 0 Then Return $MF_HR_E_FAIL
	$hr = __MF_QI($pObj, $sIID_IMFMediaSource, $pSource)
	__MF_Release($pObj)
	Return $hr
EndFunc   ;==>__MF_PlayResolve

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_PlayMakePD
; Description ...: Creates the presentation descriptor of a media source. Returns 0 on success; a raw HRESULT on
;                  failure ($pPD = 0).
; ===============================================================================================================================
Func __MF_PlayMakePD($pSource, ByRef $pPD)
	$pPD = 0
	Local $pFn = __MF_Slot($pSource, $MS_CreatePresentationDescriptor)
	If $pFn = 0 Then Return $MF_HR_E_FAIL
	Local $tPD = DllStructCreate("ptr")
	Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $pSource, "ptr", DllStructGetPtr($tPD))
	If @error Then Return $MF_HR_E_FAIL
	Local $hr = __MF_HR($r)
	If $hr <> 0 Then Return $hr
	$pPD = DllStructGetData($tPD, 1)
	Return $pPD = 0 ? $MF_HR_E_FAIL : 0
EndFunc   ;==>__MF_PlayMakePD

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_PlayMakeTopology
; Description ...: Builds the playback topology: one source node per selected stream, connected to an output node
;                  (EVR inside $hWnd for video, audio renderer for audio). Returns 0 on success; a raw HRESULT on
;                  failure ($pTopo, $pAudio and $pVideo = 0). $pAudio/$pVideo keep one reference on the first
;                  audio/video activate, for _MF_PlaySetVolume and the display control.
; ===============================================================================================================================
Func __MF_PlayMakeTopology($pSource, $pPD, $hWnd, ByRef $pTopo, ByRef $pAudio, ByRef $pVideo, $iVideoWanted = -1, $iAudioWanted = -1)
	$pTopo = 0
	$pAudio = 0
	$pVideo = 0
	Local $iVCount = 0, $iACount = 0
	Local $tTopo = DllStructCreate("ptr")
	Local $r = DllCall("mf.dll", "long:stdcall", "MFCreateTopology", "ptr", DllStructGetPtr($tTopo))
	Local $hr = __MF_HR($r)
	If @error Or $hr <> 0 Or DllStructGetData($tTopo, 1) = 0 Then Return $hr <> 0 ? $hr : $MF_HR_E_FAIL
	Local $pTopoLocal = DllStructGetData($tTopo, 1)

	Local $tCount = DllStructCreate("dword")
	Local $pFn = __MF_Slot($pPD, $PD_GetStreamDescriptorCount)
	If $pFn = 0 Then
		__MF_Release($pTopoLocal)
		Return $MF_HR_E_FAIL
	EndIf
	DllCallAddress("long:stdcall", $pFn, "ptr", $pPD, "ptr", DllStructGetPtr($tCount))
	Local $iCount = DllStructGetData($tCount, 1)
	Local $iHR = 0
	For $s = 0 To $iCount - 1
		; 1. stream descriptor and major type
		Local $tSel = DllStructCreate("int"), $tSD = DllStructCreate("ptr")
		$pFn = __MF_Slot($pPD, $PD_GetStreamDescriptorByIndex)
		If $pFn = 0 Then
			$iHR = $MF_HR_E_FAIL
			ExitLoop
		EndIf
		DllCallAddress("long:stdcall", $pFn, "ptr", $pPD, "dword", $s, "ptr", DllStructGetPtr($tSel), "ptr", DllStructGetPtr($tSD))
		Local $pSD = DllStructGetData($tSD, 1)
		If $pSD = 0 Then
			$iHR = $MF_HR_E_FAIL
			ExitLoop
		EndIf
		Local $pMTH = 0, $sMajor = ""
		Local $tMTH = DllStructCreate("ptr")
		$pFn = __MF_Slot($pSD, $SD_GetMediaTypeHandler)
		If $pFn <> 0 Then
			Local $rM = DllCallAddress("long:stdcall", $pFn, "ptr", $pSD, "ptr", DllStructGetPtr($tMTH))
			If __MF_HR($rM) = 0 Then $pMTH = DllStructGetData($tMTH, 1)
		EndIf
		If $pMTH Then
			Local $tMajor = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
			$pFn = __MF_Slot($pMTH, $MTH_GetMajorType)
			If $pFn <> 0 Then
				DllCallAddress("long:stdcall", $pFn, "ptr", $pMTH, "ptr", DllStructGetPtr($tMajor))
				$sMajor = StringReplace(StringReplace(StringReplace(__MF_GuidText(DllStructGetPtr($tMajor)), "{", ""), "}", ""), "-", "")
			EndIf
			__MF_Release($pMTH)
		EndIf

		; 1b. 0.15.0: stream selection - when a video/audio track is requested, only that one is kept
		Local $iKind = 0
		If $sMajor = $sMFMediaType_Video Then
			$iVCount += 1
			$iKind = 1
		ElseIf $sMajor = $sMFMediaType_Audio Then
			$iACount += 1
			$iKind = 2
		EndIf
		Local $bKeep = True
		If $iKind = 1 Then
			If $iVideoWanted = $MF_PLAY_NONE Then
				$bKeep = False
			ElseIf $iVideoWanted >= 0 Then
				$bKeep = (($iVCount - 1) = $iVideoWanted)
			EndIf
		EndIf
		If $iKind = 2 Then
			If $iAudioWanted = $MF_PLAY_NONE Then
				$bKeep = False
			ElseIf $iAudioWanted >= 0 Then
				$bKeep = (($iACount - 1) = $iAudioWanted)
			EndIf
		EndIf
		If $bKeep Then
			If Not DllStructGetData($tSel, 1) Then
				$pFn = __MF_Slot($pPD, $PD_SelectStream)
				If $pFn <> 0 Then DllCallAddress("long:stdcall", $pFn, "ptr", $pPD, "dword", $s)
			EndIf
		Else
			$pFn = __MF_Slot($pPD, $PD_DeselectStream)
			If $pFn <> 0 Then DllCallAddress("long:stdcall", $pFn, "ptr", $pPD, "dword", $s)
			__MF_Release($pSD)
			ContinueLoop
		EndIf

		; 2. source stream node: source + presentation descriptor + stream descriptor
		Local $tNode = DllStructCreate("ptr")
		$r = DllCall("mf.dll", "long:stdcall", "MFCreateTopologyNode", "dword", $MF_TOPOLOGY_SOURCESTREAM_NODE, "ptr", DllStructGetPtr($tNode))
		Local $pSrcNode = DllStructGetData($tNode, 1)
		If __MF_HR($r) <> 0 Or $pSrcNode = 0 Then
			__MF_Release($pSD)
			$iHR = $MF_HR_E_FAIL
			ExitLoop
		EndIf
		__MF_AttSetUnknown($pSrcNode, $sMF_TOPONODE_SOURCE, $pSource)
		__MF_AttSetUnknown($pSrcNode, $sMF_TOPONODE_PRESENTATION_DESCRIPTOR, $pPD)
		__MF_AttSetUnknown($pSrcNode, $sMF_TOPONODE_STREAM_DESCRIPTOR, $pSD)
		__MF_Release($pSD)

		; 3. output node: EVR for video (inside the window), audio renderer for audio
		Local $tAct = DllStructCreate("ptr")
		If $sMajor = $sMFMediaType_Video Then
			$r = DllCall("mf.dll", "long:stdcall", "MFCreateVideoRendererActivate", "hwnd", $hWnd, "ptr", DllStructGetPtr($tAct))
		Else
			$r = DllCall("mf.dll", "long:stdcall", "MFCreateAudioRendererActivate", "ptr", DllStructGetPtr($tAct))
		EndIf
		Local $pAct = DllStructGetData($tAct, 1)
		If __MF_HR($r) <> 0 Or $pAct = 0 Then
			__MF_Release($pSrcNode)
			$iHR = $MF_HR_E_FAIL
			ExitLoop
		EndIf
		If $sMajor = $sMFMediaType_Video Then
			__MF_AttSetU64($pAct, $sMF_ACTIVATE_VIDEO_WINDOW, Int($hWnd / 4294967296), Mod($hWnd, 4294967296))
		EndIf
		Local $tOut = DllStructCreate("ptr")
		$r = DllCall("mf.dll", "long:stdcall", "MFCreateTopologyNode", "dword", $MF_TOPOLOGY_OUTPUT_NODE, "ptr", DllStructGetPtr($tOut))
		Local $pOutNode = DllStructGetData($tOut, 1)
		If __MF_HR($r) <> 0 Or $pOutNode = 0 Then
			__MF_Release($pAct)
			__MF_Release($pSrcNode)
			$iHR = $MF_HR_E_FAIL
			ExitLoop
		EndIf
		Local $pSetObj = __MF_Slot($pOutNode, $TN_SetObject)
		If $pSetObj = 0 Then
			__MF_Release($pAct)
			__MF_Release($pOutNode)
			__MF_Release($pSrcNode)
			$iHR = $MF_HR_E_FAIL
			ExitLoop
		EndIf
		DllCallAddress("long:stdcall", $pSetObj, "ptr", $pOutNode, "ptr", $pAct)
		__MF_AttSetU32($pOutNode, $sMF_TOPONODE_STREAMID, 0)
		__MF_AttSetU32($pOutNode, $sMF_TOPONODE_NOSHUTDOWN_ON_REMOVE, 0)

		; 4. add both nodes, then connect source output 0 to renderer input 0
		Local $pAdd = __MF_Slot($pTopoLocal, $T_AddNode)
		If $pAdd = 0 Then
			__MF_Release($pAct)
			__MF_Release($pOutNode)
			__MF_Release($pSrcNode)
			$iHR = $MF_HR_E_FAIL
			ExitLoop
		EndIf
		DllCallAddress("long:stdcall", $pAdd, "ptr", $pTopoLocal, "ptr", $pSrcNode)
		DllCallAddress("long:stdcall", $pAdd, "ptr", $pTopoLocal, "ptr", $pOutNode)
		Local $pConn = __MF_Slot($pSrcNode, $TN_ConnectOutput)
		If $pConn = 0 Then
			__MF_Release($pAct)
			__MF_Release($pOutNode)
			__MF_Release($pSrcNode)
			$iHR = $MF_HR_E_FAIL
			ExitLoop
		EndIf
		DllCallAddress("long:stdcall", $pConn, "ptr", $pSrcNode, "dword", 0, "ptr", $pOutNode, "dword", 0)

		; 5. one reference on the first audio/video activate (volume, display control); the topology owns the others
		Local $bKeep = False
		If $sMajor = $sMFMediaType_Video Then
			If $pVideo = 0 Then
				$pVideo = $pAct
				$bKeep = True
			EndIf
		ElseIf $pAudio = 0 Then
			$pAudio = $pAct
			$bKeep = True
		EndIf
		If Not $bKeep Then __MF_Release($pAct)
		__MF_Release($pSrcNode)
		__MF_Release($pOutNode)
	Next
	; a requested track that does not exist is an error, not a silent fallback
	If $iHR = 0 And (($iVideoWanted >= 0 And $iVideoWanted >= $iVCount) Or ($iAudioWanted >= 0 And $iAudioWanted >= $iACount)) Then $iHR = $MF_HR_E_INVALIDARG

	If $iHR <> 0 Then
		If $pAudio Then
			__MF_Release($pAudio)
			$pAudio = 0
		EndIf
		If $pVideo Then
			__MF_Release($pVideo)
			$pVideo = 0
		EndIf
		__MF_Release($pTopoLocal)
		Return $iHR
	EndIf
	$pTopo = $pTopoLocal
	Return 0
EndFunc   ;==>__MF_PlayMakeTopology

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_PlayMakeSession
; Description ...: Creates the media session and sets the topology on it. Returns 0 on success; a raw HRESULT on
;                  failure ($pSession = 0).
; ===============================================================================================================================
Func __MF_PlayMakeSession($pTopo, ByRef $pSession)
	$pSession = 0
	Local $tS = DllStructCreate("ptr")
	Local $r = DllCall("mf.dll", "long:stdcall", "MFCreateMediaSession", "ptr", 0, "ptr", DllStructGetPtr($tS))
	Local $hr = __MF_HR($r)
	If @error Or $hr <> 0 Or DllStructGetData($tS, 1) = 0 Then Return $hr <> 0 ? $hr : $MF_HR_E_FAIL
	Local $pS = DllStructGetData($tS, 1)
	Local $pFn = __MF_Slot($pS, $S_SetTopology)
	If $pFn = 0 Then
		__MF_Release($pS)
		Return $MF_HR_E_FAIL
	EndIf
	$r = DllCallAddress("long:stdcall", $pFn, "ptr", $pS, "dword", 0, "ptr", $pTopo)
	$hr = __MF_HR($r)
	If @error Or $hr <> 0 Then
		__MF_Release($pS)
		Return $hr <> 0 ? $hr : $MF_HR_E_FAIL
	EndIf
	$pSession = $pS
	Return 0
EndFunc   ;==>__MF_PlayMakeSession

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_PlayClock
; Description ...: Presentation clock of a playback handle, fetched once (IMFMediaSession::GetClock) and kept until
;                  close. Returns the IMFClock* or 0.
; ===============================================================================================================================
Func __MF_PlayClock($i)
	Local $pClock = $aMF_Handle[$i][$MF_H_CLOCK]
	If $pClock <> 0 Then Return $pClock
	Local $pSession = $aMF_Handle[$i][$MF_H_SESSION]
	Local $pFn = __MF_Slot($pSession, $S_GetClock)
	If $pFn = 0 Then Return 0
	Local $tClock = DllStructCreate("ptr")
	Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $pSession, "ptr", DllStructGetPtr($tClock))
	If __MF_HR($r) <> 0 Then Return 0
	$pClock = DllStructGetData($tClock, 1)
	$aMF_Handle[$i][$MF_H_CLOCK] = $pClock
	Return $pClock
EndFunc   ;==>__MF_PlayClock

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_PlayPosition
; Description ...: Current media position in seconds, read from the presentation clock (IMFClock::GetCorrelatedTime).
;                  Returns 0 when the clock is not available yet.
; ===============================================================================================================================
Func __MF_PlayPosition($i)
	Local $pClock = __MF_PlayClock($i)
	If $pClock = 0 Then Return 0
	Local $pFn = __MF_Slot($pClock, $CLK_GetCorrelatedTime)
	If $pFn = 0 Then Return 0
	Local $tCT = DllStructCreate("int64 ClockTime; int64 SystemTime")
	Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $pClock, "dword", 0, _
			"ptr", DllStructGetPtr($tCT, "ClockTime"), "ptr", DllStructGetPtr($tCT, "SystemTime"))
	If @error Or __MF_HR($r) <> 0 Then Return 0
	Local $iT = DllStructGetData($tCT, "ClockTime")
	If $iT < 0 Then $iT = 0
	Return $iT / 10000000
EndFunc   ;==>__MF_PlayPosition

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_PlayRelease
; Description ...: Stops and closes the session, waits (bounded) for MESessionClosed, shuts it down and releases every
;                  object of the playback. Returns none; the main handle is left to the caller.
; ===============================================================================================================================
Func __MF_PlayRelease($i)
	Local $pSession = $aMF_Handle[$i][$MF_H_SESSION]
	If $pSession Then
		Local $pFn = __MF_Slot($pSession, $S_Stop)
		If $pFn Then DllCallAddress("long:stdcall", $pFn, "ptr", $pSession)
		; Close is asynchronous: drain the events until MESessionClosed, without waiting
		; forever. Skipped when _MF_PlayPoll already saw the closed state.
		If $aMF_Handle[$i][$MF_H_PSTATE] <> $MF_PLAY_CLOSED Then
			$pFn = __MF_Slot($pSession, $S_Close)
			If $pFn Then DllCallAddress("long:stdcall", $pFn, "ptr", $pSession)
			Local $pGet = __MF_Slot($pSession, $E_GetEvent)
			Local $hTimer = TimerInit()
			While $pGet <> 0 And TimerDiff($hTimer) < 3000
				Local $tEv = DllStructCreate("ptr")
				Local $r = DllCallAddress("long:stdcall", $pGet, "ptr", $pSession, "dword", $MF_EVENT_FLAG_NO_WAIT, "ptr", DllStructGetPtr($tEv))
				If @error Or __MF_HR($r) <> 0 Then
					Sleep(10)
					ContinueLoop
				EndIf
				Local $pEv = DllStructGetData($tEv, 1)
				If $pEv = 0 Then ExitLoop
				Local $tType = DllStructCreate("dword")
				Local $pGetType = __MF_Slot($pEv, $EV_GetType)
				If $pGetType Then DllCallAddress("long:stdcall", $pGetType, "ptr", $pEv, "ptr", DllStructGetPtr($tType))
				Local $iType = DllStructGetData($tType, 1)
				__MF_Release($pEv)
				If $iType = $MESessionClosed Then ExitLoop
			WEnd
		EndIf
		$pFn = __MF_Slot($pSession, $S_Shutdown)
		If $pFn Then DllCallAddress("long:stdcall", $pFn, "ptr", $pSession)
		__MF_Release($pSession)
	EndIf
	; the renderers are shut down explicitly: releasing the activate alone leaves
	; the EVR (and its threads, windows and D3D device) alive a little longer each cycle
	Local $aActs[2] = [$aMF_Handle[$i][$MF_H_PVIDEO], $aMF_Handle[$i][$MF_H_PAUDIO]]
	For $k = 0 To 1
		If $aActs[$k] Then
			Local $pShut = __MF_Slot($aActs[$k], $AC_ShutdownObject)
			If $pShut Then DllCallAddress("long:stdcall", $pShut, "ptr", $aActs[$k])
		EndIf
	Next
	If $aMF_Handle[$i][$MF_H_CLOCK] Then __MF_Release($aMF_Handle[$i][$MF_H_CLOCK])
	If $aMF_Handle[$i][$MF_H_SOURCE] Then __MF_Release($aMF_Handle[$i][$MF_H_SOURCE])
	If $aMF_Handle[$i][$MF_H_PDESC] Then __MF_Release($aMF_Handle[$i][$MF_H_PDESC])
	If $aMF_Handle[$i][$MF_H_TOPOLOGY] Then __MF_Release($aMF_Handle[$i][$MF_H_TOPOLOGY])
	If $aMF_Handle[$i][$MF_H_PAUDIO] Then __MF_Release($aMF_Handle[$i][$MF_H_PAUDIO])
	If $aMF_Handle[$i][$MF_H_PVIDEO] Then __MF_Release($aMF_Handle[$i][$MF_H_PVIDEO])
	$aMF_Handle[$i][$MF_H_SESSION] = 0
	$aMF_Handle[$i][$MF_H_CLOCK] = 0
	$aMF_Handle[$i][$MF_H_SOURCE] = 0
	$aMF_Handle[$i][$MF_H_PDESC] = 0
	$aMF_Handle[$i][$MF_H_TOPOLOGY] = 0
	$aMF_Handle[$i][$MF_H_PAUDIO] = 0
	$aMF_Handle[$i][$MF_H_PVIDEO] = 0
EndFunc   ;==>__MF_PlayRelease

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_PlayAudioVolume
; Description ...: IMFSimpleAudioVolume of the audio renderer sink, when the renderer exposes it. Returns an
;                  HRESULT; $pVol is the interface (0 when absent).
; ===============================================================================================================================
Func __MF_PlayAudioVolume($i, ByRef $pVol)
	$pVol = 0
	Local $pAct = $aMF_Handle[$i][$MF_H_PAUDIO]
	If $pAct = 0 Then Return $MF_HR_E_FAIL
	Local $pFn = __MF_Slot($pAct, $IA_ActivateObject)
	If $pFn = 0 Then Return $MF_HR_E_FAIL
	Local $tIID = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tIID, $sIID_IMFMediaSink)
	Local $tSink = DllStructCreate("ptr")
	Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $pAct, "ptr", DllStructGetPtr($tIID), "ptr", DllStructGetPtr($tSink))
	Local $hr = __MF_HR($r)
	If @error Or $hr <> 0 Or DllStructGetData($tSink, 1) = 0 Then Return $hr <> 0 ? $hr : $MF_HR_E_FAIL
	Local $pSink = DllStructGetData($tSink, 1)
	$hr = __MF_QI($pSink, $sIID_IMFSimpleAudioVolume, $pVol)
	__MF_Release($pSink)
	Return $hr
EndFunc   ;==>__MF_PlayAudioVolume

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_PlayDisplay
; Description ...: IMFVideoDisplayControl of the EVR, through MFGetService(sink, MR_VIDEO_RENDER_SERVICE, ...).
;                  Returns an HRESULT; $pDC is the interface (0 when absent).
; ===============================================================================================================================
Func __MF_PlayDisplay($i, ByRef $pDC)
	$pDC = 0
	Local $pAct = $aMF_Handle[$i][$MF_H_PVIDEO]
	If $pAct = 0 Then Return $MF_HR_E_FAIL
	Local $pFn = __MF_Slot($pAct, $IA_ActivateObject)
	If $pFn = 0 Then Return $MF_HR_E_FAIL
	Local $tSinkIID = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tSinkIID, $sIID_IMFMediaSink)
	Local $tSink = DllStructCreate("ptr")
	Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $pAct, "ptr", DllStructGetPtr($tSinkIID), "ptr", DllStructGetPtr($tSink))
	Local $hr = __MF_HR($r)
	If @error Or $hr <> 0 Or DllStructGetData($tSink, 1) = 0 Then Return $hr <> 0 ? $hr : $MF_HR_E_FAIL
	Local $pSink = DllStructGetData($tSink, 1)
	Local $tService = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tService, $sMR_VIDEO_RENDER_SERVICE)
	Local $tDCIID = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tDCIID, $sIID_IMFVideoDisplayControl)
	Local $tDC = DllStructCreate("ptr")
	$r = DllCall("mf.dll", "long:stdcall", "MFGetService", "ptr", $pSink, "ptr", DllStructGetPtr($tService), _
			"ptr", DllStructGetPtr($tDCIID), "ptr", DllStructGetPtr($tDC))
	__MF_Release($pSink)
	If @error Then Return $MF_HR_E_FAIL
	$hr = __MF_HR($r)
	If $hr <> 0 Then Return $hr
	$pDC = DllStructGetData($tDC, 1)
	Return $pDC = 0 ? $MF_HR_E_FAIL : 0
EndFunc   ;==>__MF_PlayDisplay

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_EndpointVolume
; Description ...: IAudioEndpointVolume of the default playback device (WASAPI). Returns an HRESULT; $pVol is the
;                  interface (0 when absent).
; ===============================================================================================================================
Func __MF_EndpointVolume(ByRef $pVol)
	$pVol = 0
	Local $tClsid = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tClsid, $sCLSID_MMDeviceEnumerator)
	Local $tIIDEnum = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tIIDEnum, $sIID_IMMDeviceEnumerator)
	Local $tEnum = DllStructCreate("ptr")
	Local $r = DllCall("ole32.dll", "long:stdcall", "CoCreateInstance", "ptr", DllStructGetPtr($tClsid), _
			"ptr", 0, "dword", $CLSCTX_ALL, "ptr", DllStructGetPtr($tIIDEnum), "ptr", DllStructGetPtr($tEnum))
	Local $hr = __MF_HR($r)
	If @error Or $hr <> 0 Or DllStructGetData($tEnum, 1) = 0 Then Return $hr <> 0 ? $hr : $MF_HR_E_FAIL
	Local $pEnum = DllStructGetData($tEnum, 1)
	Local $pFn = __MF_Slot($pEnum, $DE_GetDefaultAudioEndpoint)
	Local $tDev = DllStructCreate("ptr")
	If $pFn = 0 Then
		__MF_Release($pEnum)
		Return $MF_HR_E_FAIL
	EndIf
	$r = DllCallAddress("long:stdcall", $pFn, "ptr", $pEnum, "int", $eRender, "int", $eConsole, "ptr", DllStructGetPtr($tDev))
	$hr = __MF_HR($r)
	__MF_Release($pEnum)
	If @error Or $hr <> 0 Or DllStructGetData($tDev, 1) = 0 Then Return $hr <> 0 ? $hr : $MF_HR_E_FAIL
	Local $pDev = DllStructGetData($tDev, 1)
	Local $tIIDVol = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tIIDVol, $sIID_IAudioEndpointVolume)
	Local $tVol = DllStructCreate("ptr")
	$pFn = __MF_Slot($pDev, $DV_Activate)
	If $pFn = 0 Then
		__MF_Release($pDev)
		Return $MF_HR_E_FAIL
	EndIf
	$r = DllCallAddress("long:stdcall", $pFn, "ptr", $pDev, "ptr", DllStructGetPtr($tIIDVol), "dword", $CLSCTX_ALL, _
			"ptr", 0, "ptr", DllStructGetPtr($tVol))
	$hr = __MF_HR($r)
	__MF_Release($pDev)
	If @error Or $hr <> 0 Or DllStructGetData($tVol, 1) = 0 Then Return $hr <> 0 ? $hr : $MF_HR_E_FAIL
	$pVol = DllStructGetData($tVol, 1)
	Return 0
EndFunc   ;==>__MF_EndpointVolume

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_SubtitleTime
; Description ...: "hh:mm:ss,mmm", "mm:ss.mmm" or "ss.mmm" (SRT or WebVTT) to milliseconds. Returns -1 when the
;                  text is not a time.
; ===============================================================================================================================
Func __MF_SubtitleTime($sTime)
	$sTime = StringStripWS($sTime, 3)
	$sTime = StringReplace($sTime, ",", ".")
	If $sTime = "" Then Return -1
	Local $aParts = StringSplit($sTime, ":", 1)
	Local $fSeconds = 0
	Switch $aParts[0]
		Case 1
			$fSeconds = Number($aParts[1])
		Case 2
			$fSeconds = Number($aParts[1]) * 60 + Number($aParts[2])
		Case 3
			$fSeconds = Number($aParts[1]) * 3600 + Number($aParts[2]) * 60 + Number($aParts[3])
		Case Else
			Return -1
	EndSwitch
	If $fSeconds < 0 Then Return -1
	Return Round($fSeconds * 1000)
EndFunc   ;==>__MF_SubtitleTime

; =================================================================================================================================
; Software video renderer: the UDF decodes the video itself and draws the frames into a window
; with GDI. No EVR, so every pixel is ours: real fit/stretch, exact frame stepping, text drawn
; over the picture, and a snapshot of the frame that is actually displayed.
; =================================================================================================================================

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_RenderOpen
; Description ...: Opens a media file for the software video renderer: the first video stream decoded to RGB32.
; Syntax ........: _MF_RenderOpen($hWnd, $sFile[, $iFlags = $MF_OPEN_ADVANCED_PROCESSING])
; Parameters ....: $hWnd - Window that receives the picture (GUI or child window handle).
;                  $sFile - Media file, or an http(s) URL.
;                  $iFlags - $MF_OPEN_* flags. Default: $MF_OPEN_ADVANCED_PROCESSING.
;                  $iWidth / $iHeight - decoded size; 0,0 (default) = the largest size fitting the window, never upscaled.
; Return values .: Success: a reader handle usable by every reader function AND by _MF_RenderFrame,
;                  _MF_RenderDraw, _MF_RenderSetMode, _MF_RenderText.
;                  Failure: 0, with the same @error as _MF_Open or _MF_SetFormat.
; Author ........: Numeric1
; Remarks .......: The handle IS a normal reader handle (kind reader) with the video stream set to RGB32 and
;                  the window remembered: _MF_SavePNG/JPEG/BMP, _MF_Seek, _MF_Duration, _MF_SampleInfo
;                  all work on it. _MF_Startup must have been called. Close it with _MF_RenderClose
;                  (or _MF_Close).
; Related .......: _MF_RenderFrame, _MF_RenderDraw, _MF_RenderSetMode, _MF_RenderText, _MF_RenderClose
; ===============================================================================================================================
Func _MF_RenderOpen($hWnd, $sFile, $iFlags = $MF_OPEN_ADVANCED_PROCESSING, $iWidth = 0, $iHeight = 0)
	$hWnd = Int($hWnd)
	If $hWnd = 0 Then Return SetError($MF_ERR_ARG, 0, 0)
	Local $h = _MF_Open($sFile, $iFlags)
	If $h = 0 Then
		Local $eO = @error, $xO = @extended
		Return SetError($eO, $xO, 0)
	EndIf
	; 0.16.0: decode straight at the size the window can show (fit, never upscale) unless a size
	; is given: the video processor does the scaling, the GDI blit stays 1:1 and small.
	If $iWidth <= 0 Or $iHeight <= 0 Then
		Local $tCl = DllStructCreate("long left; long top; long right; long bottom")
		DllCall("user32.dll", "bool", "GetClientRect", "hwnd", $hWnd, "ptr", DllStructGetPtr($tCl))
		Local $iCW = DllStructGetData($tCl, "right"), $iCH = DllStructGetData($tCl, "bottom")
		Local $aNative = _MF_StreamInfo($h, $MF_STREAM_FIRST_VIDEO)
		If $iCW > 0 And $iCH > 0 And IsArray($aNative) And $aNative[$MF_INFO_WIDTH] > 0 And $aNative[$MF_INFO_HEIGHT] > 0 Then
			Local $fScale = $iCW / $aNative[$MF_INFO_WIDTH]
			If $iCH / $aNative[$MF_INFO_HEIGHT] < $fScale Then $fScale = $iCH / $aNative[$MF_INFO_HEIGHT]
			If $fScale < 1 Then
				$iWidth = Int($aNative[$MF_INFO_WIDTH] * $fScale)
				$iHeight = Int($aNative[$MF_INFO_HEIGHT] * $fScale)
				If Mod($iWidth, 2) Then $iWidth -= 1
				If Mod($iHeight, 2) Then $iHeight -= 1
			EndIf
		EndIf
	EndIf
	If Not _MF_SetFormat($h, "RGB32", $MF_STREAM_FIRST_VIDEO, $iWidth, $iHeight) Then
		Local $eF = @error, $xF = @extended
		_MF_Close($h)
		Return SetError($eF, $xF, 0)
	EndIf
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then
		_MF_Close($h)
		Return SetError($MF_ERR_HANDLE, 0, 0)
	EndIf
	$aMF_Handle[$i][$MF_H_HWND] = $hWnd
	$aMF_Handle[$i][$MF_H_RMODE] = $MF_RENDER_FIT
	Return SetError($MF_ERR_NONE, 0, $h)
EndFunc   ;==>_MF_RenderOpen

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_RenderSetMode
; Description ...: Chooses how the frame fills the window: stretched or letterboxed.
; Syntax ........: _MF_RenderSetMode($h[, $iMode = $MF_RENDER_FIT])
; Parameters ....: $h - Handle returned by _MF_RenderOpen.
;                  $iMode - $MF_RENDER_STRETCH (fills the window) or $MF_RENDER_FIT (keeps the aspect ratio,
;                  default). The next _MF_RenderDraw uses it.
; Return values .: Success: 1. Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_STATE / $MF_ERR_ARG.
; Author ........: Numeric1
; Related .......: _MF_RenderDraw, _MF_RenderGetMode
; ===============================================================================================================================
Func _MF_RenderSetMode($h, $iMode = $MF_RENDER_FIT)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, 0)
	If $aMF_Handle[$i][$MF_H_HWND] = 0 Then Return SetError($MF_ERR_STATE, 0, 0)
	$iMode = Int($iMode)
	If $iMode <> $MF_RENDER_STRETCH And $iMode <> $MF_RENDER_FIT Then Return SetError($MF_ERR_ARG, 0, 0)
	$aMF_Handle[$i][$MF_H_RMODE] = $iMode
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_RenderSetMode

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_RenderGetMode
; Description ...: Current fill mode of a renderer handle.
; Syntax ........: _MF_RenderGetMode($h)
; Parameters ....: $h - Handle returned by _MF_RenderOpen.
; Return values .: Success: $MF_RENDER_STRETCH or $MF_RENDER_FIT. Failure: -1, with @error set.
; Author ........: Numeric1
; Related .......: _MF_RenderSetMode
; ===============================================================================================================================
Func _MF_RenderGetMode($h)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, -1)
	If $aMF_Handle[$i][$MF_H_HWND] = 0 Then Return SetError($MF_ERR_STATE, 0, -1)
	Return SetError($MF_ERR_NONE, 0, $aMF_Handle[$i][$MF_H_RMODE])
EndFunc   ;==>_MF_RenderGetMode

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_RenderDraw
; Description ...: Draws the frame currently held by the handle into its window (nothing is decoded).
; Syntax ........: _MF_RenderDraw($h)
; Parameters ....: $h - Handle returned by _MF_RenderOpen, after a read (_MF_RenderFrame or _MF_ReadSample).
; Return values .: Success: 1. Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_STATE /
;                  $MF_ERR_CALL (GetDC, StretchDIBits) / $MF_ERR_FORMAT.
; Author ........: Numeric1
; Remarks .......: The frame buffer stays locked until the next read, so the same frame can be redrawn
;                  (after a resize, a mode change or a text overlay). The window background is cleared
;                  to black first, which is what the letterbox bands are.
; Related .......: _MF_RenderFrame, _MF_RenderSetMode
; ===============================================================================================================================
Func _MF_RenderDraw($h)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, 0)
	Local $hWnd = $aMF_Handle[$i][$MF_H_HWND]
	If $hWnd = 0 Then Return SetError($MF_ERR_STATE, 0, 0)
	If Not __MF_FourccIs($aMF_Handle[$i][$MF_H_FOURCC], "RGB32") Then Return SetError($MF_ERR_FORMAT, 0, 0)
	Local $pPix = $aMF_Handle[$i][$MF_H_PTR], $iW = $aMF_Handle[$i][$MF_H_WIDTH], $iH = $aMF_Handle[$i][$MF_H_HEIGHT]
	If $pPix = 0 Or $iW = 0 Or $iH = 0 Then Return SetError($MF_ERR_STATE, 0, 0)

	; destination rectangle inside the window, letterboxed in fit mode
	Local $tClient = DllStructCreate("long left; long top; long right; long bottom")
	Local $rC = DllCall("user32.dll", "bool", "GetClientRect", "hwnd", $hWnd, "ptr", DllStructGetPtr($tClient))
	If @error Or Not $rC[0] Then Return SetError($MF_ERR_CALL, @error, 0)
	Local $iCW = DllStructGetData($tClient, "right"), $iCH = DllStructGetData($tClient, "bottom")
	If $iCW <= 0 Or $iCH <= 0 Then Return SetError($MF_ERR_STATE, 0, 0)
	Local $iDX = 0, $iDY = 0, $iDW = $iCW, $iDH = $iCH
	If $aMF_Handle[$i][$MF_H_RMODE] = $MF_RENDER_FIT Then
		Local $fAspect = $iW / $iH
		If $iCW / $iCH > $fAspect Then
			$iDH = $iCH
			$iDW = Int($iCH * $fAspect)
			$iDX = Int(($iCW - $iDW) / 2)
		Else
			$iDW = $iCW
			$iDH = Int($iCW / $fAspect)
			$iDY = Int(($iCH - $iDH) / 2)
		EndIf
	EndIf

	; a 32 bpp BI_RGB DIB, top-down (negative height): exactly the Media Foundation RGB32 layout
	Local $tBmi = DllStructCreate("dword biSize; long biWidth; long biHeight; word biPlanes; word biBitCount; dword biCompression; dword biSizeImage; long biXPelsPerMeter; long biYPelsPerMeter; dword biClrUsed; dword biClrImportant")
	DllStructSetData($tBmi, "biSize", 40)
	DllStructSetData($tBmi, "biWidth", $iW)
	DllStructSetData($tBmi, "biHeight", -$iH)
	DllStructSetData($tBmi, "biPlanes", 1)
	DllStructSetData($tBmi, "biBitCount", 32)
	DllStructSetData($tBmi, "biSizeImage", $iW * $iH * 4)

	Local $aDC = DllCall("user32.dll", "handle", "GetDC", "hwnd", $hWnd)
	If @error Or $aDC[0] = 0 Then Return SetError($MF_ERR_CALL, @error, 0)
	Local $hDC = $aDC[0]
	; black bands (and a clean slate) then the picture
	Local $aBrush = DllCall("gdi32.dll", "handle", "GetStockObject", "int", 4) ; BLACK_BRUSH
	If Not @error Then DllCall("user32.dll", "int", "FillRect", "handle", $hDC, "ptr", DllStructGetPtr($tClient), "handle", $aBrush[0])
	; HALFTONE averages the pixels (best quality) but costs a lot on large frames: it is kept
	; for upscales and mild reductions, COLORONCOLOR beyond (measured: 23 ms vs 44 ms a frame
	; at 1080p on the reference machine).
	Local $aBlit = 0
	If $iDW = $iW And $iDH = $iH Then
		; 1:1: no scaling, no stretch mode - the fastest path
		$aBlit = DllCall("gdi32.dll", "int", "SetDIBitsToDevice", "handle", $hDC, _
				"int", $iDX, "int", $iDY, "dword", $iDW, "dword", $iDH, _
				"int", 0, "int", 0, "dword", 0, "dword", $iH, _
				"ptr", $pPix, "ptr", DllStructGetPtr($tBmi), "uint", 0)
	Else
		Local $iStretchMode = ($iDW * $iDH < $iW * $iH / 2) ? 3 : 4 ; COLORONCOLOR : HALFTONE
		DllCall("gdi32.dll", "int", "SetStretchBltMode", "handle", $hDC, "int", $iStretchMode)
		$aBlit = DllCall("gdi32.dll", "int", "StretchDIBits", "handle", $hDC, _
				"int", $iDX, "int", $iDY, "int", $iDW, "int", $iDH, _
				"int", 0, "int", 0, "int", $iW, "int", $iH, _
				"ptr", $pPix, "ptr", DllStructGetPtr($tBmi), "uint", 0, "dword", 0x00CC0020)
	EndIf
	Local $eBlit = @error, $iBlit = IsArray($aBlit) ? $aBlit[0] : 0
	DllCall("user32.dll", "int", "ReleaseDC", "hwnd", $hWnd, "handle", $hDC)
	If $eBlit Then Return SetError($MF_ERR_CALL, $eBlit, 0)
	If $iBlit = 0 Then Return SetError($MF_ERR_CALL, 0, 0)
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_RenderDraw

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_RenderFrame
; Description ...: Reads the next video frame and draws it.
; Syntax ........: _MF_RenderFrame($h)
; Parameters ....: $h - Handle returned by _MF_RenderOpen.
; Return values .: Success: 1 (a frame was drawn).
;                  Failure: 0 at end of stream (@error = $MF_ERR_EOF) or on a read/draw error
;                  ($MF_ERR_* from _MF_ReadSample or _MF_RenderDraw).
; Author ........: Numeric1
; Remarks .......: The position of the drawn frame is in _MF_SampleInfo($h) ($MF_SAMPLE_TIME, in 100 ns).
;                  A stream tick is retried on the next call.
; Related .......: _MF_RenderDraw, _MF_RenderOpen
; ===============================================================================================================================
Func _MF_RenderFrame($h)
	If Not _MF_ReadSample($h) Then
		Local $eR = @error, $xR = @extended
		Return SetError($eR, $xR, 0)
	EndIf
	Local $aS = _MF_SampleInfo($h)
	If Not IsArray($aS) Or $aS[$MF_SAMPLE_SIZE] = 0 Then Return SetError($MF_ERR_EOF, 0, 0)
	Return _MF_RenderDraw($h)
EndFunc   ;==>_MF_RenderFrame

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_RenderText
; Description ...: Draws a text over the displayed picture (subtitles, OSD), centred near the bottom.
; Syntax ........: _MF_RenderText($h, $sText[, $iSize = 18])
; Parameters ....: $h - Handle returned by _MF_RenderOpen (after a draw).
;                  $sText - Text to draw; @LF and @CRLF make several lines.
;                  $iSize - Font height in pixels. Default: 18.
; Return values .: Success: 1. Failure: 0, with @error set to $MF_ERR_HANDLE / $MF_ERR_STATE / $MF_ERR_CALL.
; Author ........: Numeric1
; Remarks .......: Drawn on the window DC, over the picture: it is NOT part of the frame, so a snapshot
;                  (_MF_SavePNG on the handle) stays clean. Call it after every _MF_RenderDraw, since the
;                  next draw repaints the window. White text with a shadow, transparent background.
; Related .......: _MF_RenderDraw, _MF_SubtitleLoad
; ===============================================================================================================================
Func _MF_RenderText($h, $sText, $iSize = 18)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, 0)
	Local $hWnd = $aMF_Handle[$i][$MF_H_HWND]
	If $hWnd = 0 Then Return SetError($MF_ERR_STATE, 0, 0)
	If Not IsString($sText) Or $sText = "" Then Return SetError($MF_ERR_ARG, 0, 0)
	$iSize = Int($iSize)
	If $iSize < 8 Then $iSize = 8
	Local $aDC = DllCall("user32.dll", "handle", "GetDC", "hwnd", $hWnd)
	If @error Or $aDC[0] = 0 Then Return SetError($MF_ERR_CALL, @error, 0)
	Local $hDC = $aDC[0]
	Local $aFont = DllCall("gdi32.dll", "handle", "CreateFontW", "int", -$iSize, "int", 0, "int", 0, "int", 0, "int", 600, "dword", 0, "dword", 0, "dword", 0, _
			"dword", 1, "dword", 0, "dword", 0, "dword", 0, "dword", 5, "wstr", "Segoe UI")
	If @error Or $aFont[0] = 0 Then
		DllCall("user32.dll", "int", "ReleaseDC", "hwnd", $hWnd, "handle", $hDC)
		Return SetError($MF_ERR_CALL, @error, 0)
	EndIf
	Local $hFont = $aFont[0]
	Local $hOld = DllCall("gdi32.dll", "handle", "SelectObject", "handle", $hDC, "handle", $hFont)[0]
	DllCall("gdi32.dll", "int", "SetBkMode", "handle", $hDC, "int", 1) ; TRANSPARENT
	Local $tClient = DllStructCreate("long left; long top; long right; long bottom")
	DllCall("user32.dll", "bool", "GetClientRect", "hwnd", $hWnd, "ptr", DllStructGetPtr($tClient))
	Local $iCH = DllStructGetData($tClient, "bottom")
	DllStructSetData($tClient, "top", Int($iCH * 0.66))
	; a dark shadow one pixel off, then the white text
	DllCall("gdi32.dll", "dword", "SetTextColor", "handle", $hDC, "dword", 0x000000)
	DllStructSetData($tClient, "left", 2)
	DllStructSetData($tClient, "right", DllStructGetData($tClient, "right") + 2)
	DllCall("user32.dll", "int", "DrawTextW", "handle", $hDC, "wstr", $sText, "int", -1, "ptr", DllStructGetPtr($tClient), "uint", BitOR(0x1, 0x10, 0x8))
	DllStructSetData($tClient, "left", 0)
	DllStructSetData($tClient, "right", DllStructGetData($tClient, "right") - 2)
	DllCall("gdi32.dll", "dword", "SetTextColor", "handle", $hDC, "dword", 0xFFFFFF)
	Local $aDraw = DllCall("user32.dll", "int", "DrawTextW", "handle", $hDC, "wstr", $sText, "int", -1, "ptr", DllStructGetPtr($tClient), "uint", BitOR(0x1, 0x10, 0x8))
	Local $eDraw = @error
	DllCall("gdi32.dll", "handle", "SelectObject", "handle", $hDC, "handle", $hOld)
	DllCall("gdi32.dll", "bool", "DeleteObject", "handle", $hFont)
	DllCall("user32.dll", "int", "ReleaseDC", "hwnd", $hWnd, "handle", $hDC)
	If $eDraw Then Return SetError($MF_ERR_CALL, $eDraw, 0)
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>_MF_RenderText

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_RenderInfo
; Description ...: Size of the decoded frames and position of the last one.
; Syntax ........: _MF_RenderInfo($h)
; Parameters ....: $h - Handle returned by _MF_RenderOpen.
; Return values .: Success: array [width, height, position in seconds]. Failure: "", with @error set.
; Author ........: Numeric1
; Related .......: _MF_RenderOpen, _MF_SampleInfo
; ===============================================================================================================================
Func _MF_RenderInfo($h)
	Local $i = __MF_Lookup($h, $MF_KIND_READER)
	If $i = -1 Then Return SetError($iMF_ResolveError, 0, "")
	If $aMF_Handle[$i][$MF_H_HWND] = 0 Then Return SetError($MF_ERR_STATE, 0, "")
	Local $a[3] = [$aMF_Handle[$i][$MF_H_WIDTH], $aMF_Handle[$i][$MF_H_HEIGHT], $aMF_Handle[$i][$MF_H_TS] / 10000000]
	Return SetError($MF_ERR_NONE, 0, $a)
EndFunc   ;==>_MF_RenderInfo

; #FUNCTION# ====================================================================================================================
; Name ..........: _MF_RenderClose
; Description ...: Closes a renderer handle (same as _MF_Close, kept for symmetry).
; Syntax ........: _MF_RenderClose($h)
; Parameters ....: $h - Handle returned by _MF_RenderOpen.
; Return values .: Success: 1. Failure: 0, with @error set to $MF_ERR_HANDLE.
; Author ........: Numeric1
; Related .......: _MF_RenderOpen, _MF_Close
; ===============================================================================================================================
Func _MF_RenderClose($h)
	Return _MF_Close($h)
EndFunc   ;==>_MF_RenderClose

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AttSetUnknown
; Description ...: Writes an IUnknown* attribute through IMFAttributes::SetUnknown. Returns hRESULT (0 = S_OK);
;                  $MF_HR_E_FAIL if the call is impossible.
; ===============================================================================================================================
Func __MF_AttSetUnknown($pAttrs, $sHexGuid, $pUnknown)
	Local $pFn = __MF_Slot($pAttrs, $A_SetUnknown)
	If $pFn = 0 Then Return $MF_HR_E_FAIL
	Local $tKey = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tKey, $sHexGuid)
	Return __MF_HR(DllCallAddress("long:stdcall", $pFn, "ptr", $pAttrs, "ptr", DllStructGetPtr($tKey), "ptr", $pUnknown))
EndFunc   ;==>__MF_AttSetUnknown

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_IsUrl
; Description ...: True when the path is an http:// or https:// URL, the two schemes the Media Foundation network
;                  source handles here. Returns 1 / 0.
; ===============================================================================================================================
Func __MF_IsUrl($sPath)
	If Not IsString($sPath) Then Return 0
	Local $sLower = StringLower(StringLeft($sPath, 8))
	Return (StringLeft($sLower, 7) = "http://" Or $sLower = "https://") ? 1 : 0
EndFunc   ;==>__MF_IsUrl

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_UrlReachable
; Description ...: A quick TCP check of the host and port of an http(s) URL. Returns 1 when the
;                  connection succeeds, 0 when it is refused or times out.
; Remarks .......: Media Foundation retries an unreachable URL for about two minutes before
;                  failing (measured: 128 s). Refusing at once when the TCP connection cannot be
;                  made turns that wait into a clean immediate error. A server that ACCEPTS the
;                  connection but never answers HTTP can still block: only a cancellable
;                  asynchronous resolution would bound that, and it is not implemented.
; ===============================================================================================================================
Func __MF_UrlReachable($sUrl)
	Local $sRest = StringRegExpReplace($sUrl, "(?i)^https?://", "")
	Local $sHost = StringRegExpReplace($sRest, "^([^/:]+).*$", "$1")
	If $sHost = "" Then Return 1 ; nothing to check: let Media Foundation decide
	; LOOPBACK ONLY: a proxy or a firewall can refuse a direct TCP connection to a host
	; that WinHTTP (what Media Foundation uses) still reaches - refusing such a URL would
	; be a regression. The 128 s case that motivated this check was a dead loopback port.
	Local $sLower = StringLower($sHost)
	If $sLower <> "localhost" And $sHost <> "::1" And StringLeft($sHost, 4) <> "127." Then Return 1
	If $sLower = "localhost" Then $sHost = "127.0.0.1"
	Local $iPort = StringInStr(StringLower($sUrl), "https://") = 1 ? 443 : 80
	Local $aPort = StringRegExp($sRest, "^[^/:]+:(\d+)", 3)
	If UBound($aPort) > 0 Then $iPort = Int($aPort[0])
	TCPStartup()
	Local $hSock = TCPConnect($sHost, $iPort)
	If $hSock <> -1 Then TCPCloseSocket($hSock)
	TCPShutdown()
	Return $hSock <> -1 ? 1 : 0
EndFunc   ;==>__MF_UrlReachable

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_FileExtension
; Description ...: Extension of a path, with its dot, in lower case (".mp4").
; ===============================================================================================================================
Func __MF_FileExtension($sPath)
	; only the file name counts: a dot in a parent directory is not an extension
	Local $iSlash = StringInStr($sPath, "\", 0, -1)
	Local $iForward = StringInStr($sPath, "/", 0, -1)
	If $iForward > $iSlash Then $iSlash = $iForward
	Local $iDot = StringInStr($sPath, ".", 0, -1)
	If $iDot <= 0 Or $iDot < $iSlash Then Return ""
	Return StringLower(StringMid($sPath, $iDot))
EndFunc   ;==>__MF_FileExtension

; ===============================================================================================================================
; Internal functions
; ===============================================================================================================================

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_HR
; Description ...: Extracts the HRESULT of a DllCall/DllCallAddress "long" result and keeps it SIGNED. Returns signed
;                  number (0 = S_OK).
; Remarks .......: HRESULTs are kept signed everywhere, like the $MF_HR_* constants: normalizing them would break every
;                  comparison.
;                  Parameters: $r - return value of a DllCall (array, element [0] is used) or a plain number.
; ===============================================================================================================================
Func __MF_HR($r)
	If IsArray($r) Then $r = $r[0]
	Return Number($r)
EndFunc   ;==>__MF_HR

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_Hex
; Description ...: Formats an HRESULT as hexadecimal text. Returns string "0xXXXXXXXX" (8 hexadecimal digits).
; Remarks .......: Parameters: $iHR - HRESULT (signed or not).
; ===============================================================================================================================
Func __MF_Hex($iHR)
	Return "0x" & Hex(Number($iHR), 8)
EndFunc   ;==>__MF_Hex

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_ErrCode
; Description ...: Reports the AutoIt error code of a failed DllCall/DllCallAddress on the console. Returns none.
; Remarks .......: An AutoIt-level failure (missing entry point, wrong declared type, null address) returns NO HRESULT,
;                  so without this guard __MF_HR(0) would be read as S_OK. When $iCode = 1 (DLL not found) $iMF_LastHR is
;                  set to $MF_HR_E_FAIL.
;                  Parameters: $iCode - @error returned by the failed call; $sFunction - name of the function that was
;                  called, for the message.
; ===============================================================================================================================
Func __MF_ErrCode($iCode, $sFunction)
	ConsoleWrite("! MediaFoundation : DllCall '" & $sFunction & "' failed (code " & $iCode & ")." & @CRLF)
	If $iCode = 1 Then $iMF_LastHR = $MF_HR_E_FAIL
EndFunc   ;==>__MF_ErrCode

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_Slot
; Description ...: Gets the address of a method from the vtable of a COM object. Returns method address; 0 if impossible
;                  (null object, unreadable vtable).
; Remarks .......: Never call a null address: every caller tests the result before DllCallAddress. Pointer size is
;                  handled for x86 and x64.
;                  Parameters: $pObject - COM interface pointer; $iSlot - zero-based index of the method in the vtable.
; ===============================================================================================================================
Func __MF_Slot($pObject, $iSlot)
	If $pObject = 0 Then Return 0
	Local $iSize = 4
	If @AutoItX64 Then $iSize = 8
	Local $tVtable = DllStructCreate("ptr", $pObject)
	If @error Then Return 0
	Local $pV = DllStructGetData($tVtable, 1)
	If $pV = 0 Then Return 0
	Local $tMeth = DllStructCreate("ptr", $pV + $iSlot * $iSize)
	If @error Then Return 0
	Return DllStructGetData($tMeth, 1)
EndFunc   ;==>__MF_Slot

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_Release
; Description ...: Calls IUnknown::Release on a COM object. Returns reference count returned by Release; 0 if the object
;                  is null or the call is impossible.
; Remarks .......: Parameters: $pObject - COM interface pointer (0 is tolerated).
; ===============================================================================================================================
Func __MF_Release($pObject)
	If $pObject = 0 Then Return 0
	Local $pFn = __MF_Slot($pObject, $SLOT_RELEASE)
	If $pFn = 0 Then Return 0
	Local $r = DllCallAddress("uint:stdcall", $pFn, "ptr", $pObject)
	If @error Then Return 0
	Return Number($r)
EndFunc   ;==>__MF_Release

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_QI
; Description ...: Calls IUnknown::QueryInterface on a COM object. Returns hRESULT (0 = S_OK); $MF_HR_E_INVALIDARG for a
;                  null object, $MF_HR_E_FAIL if the call is impossible.
; Remarks .......: On success the caller owns one reference to $pOut and must __MF_Release it.
;                  Parameters: $pObject - COM interface pointer; $sHexIID - interface identifier as 32 hexadecimal
;                  digits (no braces, no dashes); $pOut - [out] requested interface pointer (set to 0 on failure).
; ===============================================================================================================================
Func __MF_QI($pObject, $sHexIID, ByRef $pOut)
	$pOut = 0
	If $pObject = 0 Then Return $MF_HR_E_INVALIDARG
	Local $pFn = __MF_Slot($pObject, $SLOT_QI)
	If $pFn = 0 Then Return $MF_HR_E_FAIL
	Local $tIID = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tIID, $sHexIID)
	Local $tP = DllStructCreate("ptr")
	Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $pObject, "ptr", DllStructGetPtr($tIID), "ptr", DllStructGetPtr($tP))
	If @error Then Return $MF_HR_E_FAIL
	Local $iHR = __MF_HR($r)
	If $iHR = 0 Then $pOut = DllStructGetData($tP, 1)
	Return $iHR
EndFunc   ;==>__MF_QI

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_FillGuid
; Description ...: Fills a GUID structure from its hexadecimal text. Returns none (the structure is filled in place).
; Remarks .......: An AutoIt Func that RETURNS a DllStruct actually returns a string: the structure is therefore filled
;                  by reference.
;                  Parameters: $tGuid - DllStruct "dword Data1; word Data2; word Data3; byte Data4[8]"; $sHex - GUID as
;                  32 hexadecimal digits (no braces, no dashes).
; ===============================================================================================================================
Func __MF_FillGuid($tGuid, $sHex)
	DllStructSetData($tGuid, "Data1", Number("0x" & StringLeft($sHex, 8)))
	DllStructSetData($tGuid, "Data2", Number("0x" & StringMid($sHex, 9, 4)))
	DllStructSetData($tGuid, "Data3", Number("0x" & StringMid($sHex, 13, 4)))
	For $i = 1 To 8
		DllStructSetData($tGuid, "Data4", Number("0x" & StringMid($sHex, 17 + ($i - 1) * 2, 2)), $i)
	Next
EndFunc   ;==>__MF_FillGuid

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_GuidText
; Description ...: Converts a GUID in memory into its usual text form. Returns string
;                  "{XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX}"; "{NULL}" for a null pointer, "{invalid}" if the memory
;                  cannot be mapped.
; Remarks .......: Parameters: $pGuid - pointer to a 16-byte GUID.
; ===============================================================================================================================
Func __MF_GuidText($pGuid)
	If $pGuid = 0 Then Return "{NULL}"
	Local $t = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]", $pGuid)
	If @error Then Return "{invalid}"
	Local $s = "{" & Hex(DllStructGetData($t, "Data1"), 8) & "-" & Hex(DllStructGetData($t, "Data2"), 4) & _
			"-" & Hex(DllStructGetData($t, "Data3"), 4) & "-"
	; Data4 is a block of 8 bytes, but a GUID is written 8-4-4-4-12: 2 bytes, then 6 bytes
	For $i = 1 To 2
		$s &= Hex(DllStructGetData($t, "Data4", $i), 2)
	Next
	$s &= "-"
	For $i = 3 To 8
		$s &= Hex(DllStructGetData($t, "Data4", $i), 2)
	Next
	Return $s & "}"
EndFunc   ;==>__MF_GuidText

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_WideText
; Description ...: Reads a NUL-terminated UTF-16 string from native memory. Returns the text ("" for a null pointer or an
;                  empty string).
; Remarks .......: Parameters: $p - address of the first wchar.
; ===============================================================================================================================
Func __MF_WideText($p)
	If $p = 0 Then Return ""
	Local $n = DllCall("kernel32.dll", "int", "lstrlenW", "ptr", $p)
	If @error Or $n[0] <= 0 Then Return ""
	Return DllStructGetData(DllStructCreate("wchar[" & ($n[0] + 1) & "]", $p), 1)
EndFunc   ;==>__MF_WideText

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_PropStoreOpen
; Description ...: Opens the Windows property store of a file. Returns hRESULT (0 = S_OK); $MF_HR_E_FAIL if the call is
;                  impossible.
; Remarks .......: Parameters: $sFile - existing file; $iMode - $MF_META_READ or $MF_META_WRITE; $pStore - [out]
;                  IPropertyStore pointer (0 on failure). The caller must __MF_Release it.
; ===============================================================================================================================
Func __MF_PropStoreOpen($sFile, $iMode, ByRef $pStore)
	$pStore = 0
	; The shell item parser is picky about the path: "C:/dir/f.mp4" and "dir\..\f.mp4" both make
	; SHCreateItemFromParsingName answer E_INVALIDARG (0x80070057), while AutoIt's FileExists
	; accepts them. GetFullPathNameW gives the canonical form the shell expects.
	Local $sPath = $sFile
	Local $aFull = DllCall("kernel32.dll", "dword", "GetFullPathNameW", "wstr", $sPath, "dword", 0, "ptr", 0, "ptr", 0)
	If Not @error And $aFull[0] > 0 Then
		Local $tFull = DllStructCreate("wchar[" & ($aFull[0] + 1) & "]")
		$aFull = DllCall("kernel32.dll", "dword", "GetFullPathNameW", "wstr", $sPath, "dword", $aFull[0] + 1, _
				"ptr", DllStructGetPtr($tFull), "ptr", 0)
		If Not @error And $aFull[0] > 0 Then $sPath = DllStructGetData($tFull, 1)
	EndIf
	Local $tIID = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tIID, $sIID_IShellItem2)
	Local $tItem = DllStructCreate("ptr")
	Local $r = DllCall("shell32.dll", "long:stdcall", "SHCreateItemFromParsingName", "wstr", $sPath, "ptr", 0, _
			"ptr", DllStructGetPtr($tIID), "ptr", DllStructGetPtr($tItem))
	If @error Then
		__MF_ErrCode(@error, "SHCreateItemFromParsingName")
		Return $MF_HR_E_FAIL
	EndIf
	Local $iHR = __MF_HR($r)
	If $iHR <> 0 Then Return $iHR
	Local $pItem = DllStructGetData($tItem, 1)
	If $pItem = 0 Then Return $MF_HR_E_FAIL
	Local $tS = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tS, $sIID_IPropertyStore)
	Local $tStore = DllStructCreate("ptr")
	$r = DllCallAddress("long:stdcall", __MF_Slot($pItem, $PS_GetPropertyStore), "ptr", $pItem, "dword", $iMode, _
			"ptr", DllStructGetPtr($tS), "ptr", DllStructGetPtr($tStore))
	Local $e = @error
	$iHR = __MF_HR($r)
	__MF_Release($pItem)
	If $e Then
		__MF_ErrCode($e, "IShellItem2::GetPropertyStore")
		Return $MF_HR_E_FAIL
	EndIf
	If $iHR <> 0 Then Return $iHR
	$pStore = DllStructGetData($tStore, 1)
	If $pStore = 0 Then Return $MF_HR_E_FAIL
	Return 0
EndFunc   ;==>__MF_PropStoreOpen

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_PropKey
; Description ...: Resolves a canonical property name ("System.Title") into a PROPERTYKEY. Returns hRESULT (0 = S_OK).
; Remarks .......: Parameters: $sName - canonical name; $tPK - [out] 20-byte PROPERTYKEY structure (0 on failure).
; ===============================================================================================================================
Func __MF_PropKey($sName, ByRef $tPK)
	$tPK = 0
	Local $t = DllStructCreate("byte[20]")
	Local $r = DllCall("propsys.dll", "long:stdcall", "PSGetPropertyKeyFromName", "wstr", $sName, _
			"ptr", DllStructGetPtr($t))
	If @error Then
		__MF_ErrCode(@error, "PSGetPropertyKeyFromName")
		Return $MF_HR_E_FAIL
	EndIf
	Local $iHR = __MF_HR($r)
	If $iHR <> 0 Then Return $iHR
	$tPK = $t
	Return 0
EndFunc   ;==>__MF_PropKey

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_PropGet
; Description ...: Reads one PROPVARIANT from an IPropertyStore and converts it to an AutoIt value. Returns the value ("" on
;                  failure).
; Remarks .......: Parameters: $pStore - IPropertyStore pointer; $pPK - PROPERTYKEY pointer; $iHR - [out] raw HRESULT
;                  (0 on success, so the caller can tell "absent" from "empty"). The PROPVARIANT is always cleared.
; ===============================================================================================================================
Func __MF_PropGet($pStore, $pPK, ByRef $iHR)
	$iHR = 0
	Local $tPV = DllStructCreate("byte[32]")
	Local $r = DllCallAddress("long:stdcall", __MF_Slot($pStore, $PS_GetValue), "ptr", $pStore, "ptr", $pPK, _
			"ptr", DllStructGetPtr($tPV))
	If @error Then
		__MF_ErrCode(@error, "IPropertyStore::GetValue")
		$iHR = $MF_HR_E_FAIL
		Return ""
	EndIf
	$iHR = __MF_HR($r)
	If $iHR <> 0 Then Return ""
	Local $v = __MF_PropVariant($tPV)
	DllCall("oleaut32.dll", "long:stdcall", "PropVariantClear", "ptr", DllStructGetPtr($tPV))
	Return $v
EndFunc   ;==>__MF_PropGet

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_PropVariant
; Description ...: Converts a PROPVARIANT to an AutoIt value. Returns a string, a number or a boolean; "" for an empty
;                  variant; "<vt N>" for a type this library does not decode.
; Remarks .......: Parameters: $tPV - 32-byte structure whose first word is the VARTYPE. The union starts at offset 8 on
;                  both architectures; a vector of strings stores its count at 8 then its pointer array at 12 (x86) or 16
;                  (x64), which is why the offset is computed. The types decoded here: VT_LPWSTR (31),
;                  VT_BSTR (8), VT_LPSTR (30), integers, VT_BOOL, VT_FILETIME (64), VT_BLOB (65), VT_VECTOR|VT_LPWSTR
;                  (4127), VT_VECTOR|VT_BSTR (4104) and VT_VECTOR|VT_LPSTR (4126).
; ===============================================================================================================================
Func __MF_PropVariant($tPV)
	Local $pPV = DllStructGetPtr($tPV)
	Local $vt = DllStructGetData(DllStructCreate("word", $pPV), 1)
	Local $pStr = 0, $nA = 0, $c = 0, $pp = 0, $p = 0, $sAll = "", $v = "", $i = 0
	Switch $vt
		Case 0, 1
			Return ""
		Case 31, 8
			$pStr = DllStructGetData(DllStructCreate("ptr", $pPV + 8), 1)
			Return __MF_WideText($pStr)
		Case 30
			$pStr = DllStructGetData(DllStructCreate("ptr", $pPV + 8), 1)
			If $pStr = 0 Then Return ""
			$nA = DllCall("kernel32.dll", "int", "lstrlenA", "ptr", $pStr)
			If @error Or $nA[0] <= 0 Then Return ""
			Return DllStructGetData(DllStructCreate("char[" & ($nA[0] + 1) & "]", $pStr), 1)
		Case 19, 3, 22, 23
			Return DllStructGetData(DllStructCreate("dword", $pPV + 8), 1)
		Case 2, 18
			Return DllStructGetData(DllStructCreate("word", $pPV + 8), 1)
		Case 11
			Return (DllStructGetData(DllStructCreate("word", $pPV + 8), 1) <> 0)
		Case 16
			Return DllStructGetData(DllStructCreate("byte", $pPV + 8), 1)
		Case 17
			Return DllStructGetData(DllStructCreate("ubyte", $pPV + 8), 1)
		Case 20, 21
			Return DllStructGetData(DllStructCreate("int64", $pPV + 8), 1)
		Case 5, 7
			Return DllStructGetData(DllStructCreate("double", $pPV + 8), 1)
		Case 4
			Return DllStructGetData(DllStructCreate("float", $pPV + 8), 1)
		Case 64
			; FILETIME: 100 ns ticks since 1601, converted to local time through kernel32
			Local $tF = DllStructCreate("dword lo; dword hi")
			DllStructSetData($tF, "lo", DllStructGetData(DllStructCreate("dword", $pPV + 8), 1))
			DllStructSetData($tF, "hi", DllStructGetData(DllStructCreate("dword", $pPV + 12), 1))
			Local $tS = DllStructCreate("word y; word mo; word dow; word d; word h; word mi; word s; word ms")
			If DllCall("kernel32.dll", "int", "FileTimeToSystemTime", "ptr", DllStructGetPtr($tF), _
					"ptr", DllStructGetPtr($tS)) And Not @error Then
				Return StringFormat("%04d-%02d-%02d %02d:%02d:%02d", DllStructGetData($tS, "y"), _
						DllStructGetData($tS, "mo"), DllStructGetData($tS, "d"), DllStructGetData($tS, "h"), _
						DllStructGetData($tS, "mi"), DllStructGetData($tS, "s"))
			EndIf
			Return ""
		Case 65
			$c = DllStructGetData(DllStructCreate("dword", $pPV + 8), 1)
			Return "<binary " & $c & " bytes>"
		Case 72
			; VT_CLSID: the union holds a CLSID* (a pointer to the 16-byte GUID)
			Return __MF_GuidText(DllStructGetData(DllStructCreate("ptr", $pPV + 8), 1))
		Case 4127, 4104, 4126
			$c = DllStructGetData(DllStructCreate("dword", $pPV + 8), 1)
			$pp = DllStructGetData(DllStructCreate("ptr", $pPV + 8 + (@AutoItX64 ? 8 : 4)), 1)
			If $pp = 0 Or $c = 0 Then Return ""
			For $i = 0 To $c - 1
				$p = DllStructGetData(DllStructCreate("ptr", $pp + $i * (@AutoItX64 ? 8 : 4)), 1)
				If $p = 0 Then ContinueLoop
				If $vt = 4126 Then
					$nA = DllCall("kernel32.dll", "int", "lstrlenA", "ptr", $p)
					If @error Or $nA[0] <= 0 Then ContinueLoop
					$v = DllStructGetData(DllStructCreate("char[" & ($nA[0] + 1) & "]", $p), 1)
				Else
					$v = __MF_WideText($p)
				EndIf
				If $i > 0 Then $sAll &= "; "
				$sAll &= $v
			Next
			Return $sAll
	EndSwitch
	Return "<vt " & $vt & ">"
EndFunc   ;==>__MF_PropVariant

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_ReleaseSampleBuffer
; Description ...: Unlocks and releases the buffer of the last sample read, WITHOUT releasing the sample itself. Returns
;                  none.
; Remarks .......: IMFSinkWriter::WriteSample requires an unlocked buffer, so a passthrough copy gives the lock back
;                  before handing the IMFSample over. The caller keeps $MF_H_SAMPLE, so __MF_DropFrame still releases it
;                  and _MF_IsKeyFrame keeps working.
;                  Parameters: $i - reader slot.
; ===============================================================================================================================
Func __MF_ReleaseSampleBuffer($i)
	If $aMF_Handle[$i][$MF_H_BUFFER] Then
		DllCallAddress("long:stdcall", __MF_Slot($aMF_Handle[$i][$MF_H_BUFFER], $B_Unlock), _
				"ptr", $aMF_Handle[$i][$MF_H_BUFFER])
		__MF_Release($aMF_Handle[$i][$MF_H_BUFFER])
		$aMF_Handle[$i][$MF_H_BUFFER] = 0
	EndIf
	$aMF_Handle[$i][$MF_H_PTR] = 0
	$aMF_Handle[$i][$MF_H_LEN] = 0
EndFunc   ;==>__MF_ReleaseSampleBuffer


; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AttGetU32
; Description ...: Reads a UINT32 attribute through IMFAttributes::GetUINT32. Returns hRESULT (0 = S_OK); $MF_HR_E_FAIL
;                  if the call is impossible.
; Remarks .......: Parameters: $pAttrs - IMFAttributes (or derived interface) pointer; $sHexGuid - attribute key as 32
;                  hexadecimal digits; $iOut - [out] attribute value (0 on failure).
; ===============================================================================================================================
Func __MF_AttGetU32($pAttrs, $sHexGuid, ByRef $iOut)
	$iOut = 0
	Local $pFn = __MF_Slot($pAttrs, $A_GetUINT32)
	If $pFn = 0 Then Return $MF_HR_E_FAIL
	Local $tKey = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tKey, $sHexGuid)
	Local $tVal = DllStructCreate("dword")
	Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $pAttrs, "ptr", DllStructGetPtr($tKey), "ptr", DllStructGetPtr($tVal))
	If @error Then Return $MF_HR_E_FAIL
	Local $iHR = __MF_HR($r)
	If $iHR = 0 Then $iOut = DllStructGetData($tVal, 1)
	Return $iHR
EndFunc   ;==>__MF_AttGetU32

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AttSetU32
; Description ...: Writes a UINT32 attribute through IMFAttributes::SetUINT32. Returns hRESULT (0 = S_OK); $MF_HR_E_FAIL
;                  if the call is impossible.
; Remarks .......: Parameters: $pAttrs - IMFAttributes (or derived interface) pointer; $sHexGuid - attribute key as 32
;                  hexadecimal digits; $iV - value to store.
; ===============================================================================================================================
Func __MF_AttSetU32($pAttrs, $sHexGuid, $iV)
	Local $pFn = __MF_Slot($pAttrs, $A_SetUINT32)
	If $pFn = 0 Then Return $MF_HR_E_FAIL
	Local $tKey = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tKey, $sHexGuid)
	Return __MF_HR(DllCallAddress("long:stdcall", $pFn, "ptr", $pAttrs, "ptr", DllStructGetPtr($tKey), "dword", Int($iV)))
EndFunc   ;==>__MF_AttSetU32

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AttGetU64
; Description ...: Reads a UINT64 attribute through IMFAttributes::GetUINT64, returned as two 32-bit halves. Returns
;                  hRESULT (0 = S_OK); $MF_HR_E_FAIL if the call is impossible. $iHi and $iLo are 0 on failure.
; Remarks .......: The value is read as two dwords, low word first: AutoIt has no 64-bit shift.
;                  Parameters: $pAttrs - IMFAttributes (or derived interface) pointer; $sHexGuid - attribute key as 32
;                  hexadecimal digits; $iHi - [out] high 32 bits (Width for FRAME_SIZE, Numerator for FRAME_RATE); $iLo
;                  - [out] low 32 bits (Height for FRAME_SIZE, Denominator for FRAME_RATE).
; ===============================================================================================================================
Func __MF_AttGetU64($pAttrs, $sHexGuid, ByRef $iHi, ByRef $iLo)
	$iHi = 0
	$iLo = 0
	Local $pFn = __MF_Slot($pAttrs, $A_GetUINT64)
	If $pFn = 0 Then Return $MF_HR_E_FAIL
	Local $tKey = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tKey, $sHexGuid)
	Local $tVal = DllStructCreate("dword Lo; dword Hi")
	Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $pAttrs, "ptr", DllStructGetPtr($tKey), "ptr", DllStructGetPtr($tVal))
	If @error Then Return $MF_HR_E_FAIL
	Local $iHR = __MF_HR($r)
	If $iHR = 0 Then
		$iLo = DllStructGetData($tVal, "Lo")
		$iHi = DllStructGetData($tVal, "Hi")
	EndIf
	Return $iHR
EndFunc   ;==>__MF_AttGetU64

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AttSetU64
; Description ...: Writes a UINT64 attribute through IMFAttributes::SetUINT64, from two 32-bit halves. Returns hRESULT
;                  (0 = S_OK); $MF_HR_E_FAIL if the call is impossible.
; Remarks .......: Parameters: $pAttrs - IMFAttributes (or derived interface) pointer; $sHexGuid - attribute key as 32
;                  hexadecimal digits; $iHi - high 32 bits; $iLo - low 32 bits.
; ===============================================================================================================================
Func __MF_AttSetU64($pAttrs, $sHexGuid, $iHi, $iLo)
	Local $pFn = __MF_Slot($pAttrs, $A_SetUINT64)
	If $pFn = 0 Then Return $MF_HR_E_FAIL
	Local $tKey = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tKey, $sHexGuid)
	Return __MF_HR(DllCallAddress("long:stdcall", $pFn, "ptr", $pAttrs, "ptr", DllStructGetPtr($tKey), _
			"int64", Int($iHi) * 4294967296 + Int($iLo)))
EndFunc   ;==>__MF_AttSetU64

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AttGetGUID
; Description ...: Reads a GUID attribute through IMFAttributes::GetGUID. Returns hRESULT (0 = S_OK); $MF_HR_E_FAIL if
;                  the call is impossible.
; Remarks .......: Parameters: $pAttrs - IMFAttributes (or derived interface) pointer; $sHexGuid - attribute key as 32
;                  hexadecimal digits; $sOutput - [out] value as "{XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX}" ("" on
;                  failure).
; ===============================================================================================================================
Func __MF_AttGetGUID($pAttrs, $sHexGuid, ByRef $sOutput)
	$sOutput = ""
	Local $pFn = __MF_Slot($pAttrs, $A_GetGUID)
	If $pFn = 0 Then Return $MF_HR_E_FAIL
	Local $tKey = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tKey, $sHexGuid)
	Local $tVal = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $pAttrs, "ptr", DllStructGetPtr($tKey), "ptr", DllStructGetPtr($tVal))
	If @error Then Return $MF_HR_E_FAIL
	Local $iHR = __MF_HR($r)
	If $iHR = 0 Then $sOutput = __MF_GuidText(DllStructGetPtr($tVal))
	Return $iHR
EndFunc   ;==>__MF_AttGetGUID

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AttSetGUID
; Description ...: Writes a GUID attribute through IMFAttributes::SetGUID. Returns hRESULT (0 = S_OK); $MF_HR_E_FAIL if
;                  the call is impossible.
; Remarks .......: Parameters: $pAttrs - IMFAttributes (or derived interface) pointer; $sHexGuid - attribute key as 32
;                  hexadecimal digits; $sHexValue - value as 32 hexadecimal digits.
; ===============================================================================================================================
Func __MF_AttSetGUID($pAttrs, $sHexGuid, $sHexValue)
	Local $pFn = __MF_Slot($pAttrs, $A_SetGUID)
	If $pFn = 0 Then Return $MF_HR_E_FAIL
	Local $tKey = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tKey, $sHexGuid)
	Local $tVal = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tVal, $sHexValue)
	Return __MF_HR(DllCallAddress("long:stdcall", $pFn, "ptr", $pAttrs, "ptr", DllStructGetPtr($tKey), "ptr", DllStructGetPtr($tVal)))
EndFunc   ;==>__MF_AttSetGUID

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_CurrentThreadId
; Description ...: Win32 identifier of the calling thread. Returns the identifier, or 0 if the call fails.
; ===============================================================================================================================
Func __MF_CurrentThreadId()
	Local $a = DllCall("kernel32.dll", "dword", "GetCurrentThreadId")
	If @error Then Return 0
	Return Number($a[0])
EndFunc   ;==>__MF_CurrentThreadId

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_NewGeneration
; Description ...: Hands out a fresh generation number for a slot being reused. Returns the generation (1..0x7FFFFF).
; Remarks .......: A handle is generation * 256 + slot, so an old handle can never resolve to a new object in the same
;                  slot. The generation wraps around and skips values still visible to a caller.
; ===============================================================================================================================
Func __MF_NewGeneration($iSlot)
	Local $iGen = 0
	Do
		$iMF_LastGeneration += 1
		If $iMF_LastGeneration > 0x7FFFFF Then $iMF_LastGeneration = 1
		$iGen = $iMF_LastGeneration
	Until $aMF_Handle[$iSlot][$MF_H_KIND] = $MF_KIND_NONE Or $aMF_Handle[$iSlot][$MF_H_GENERATION] <> $iGen
	Return $iGen
EndFunc   ;==>__MF_NewGeneration

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_HandleForSlot
; Description ...: Public handle of a slot: generation * 256 + slot. Returns the handle.
; ===============================================================================================================================
Func __MF_HandleForSlot($iSlot)
	Return BitOR(BitShift($aMF_Handle[$iSlot][$MF_H_GENERATION], -8), $iSlot)
EndFunc   ;==>__MF_HandleForSlot

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_SetSlotError
; Description ...: Records the last public error of a handle (code, raw HRESULT, operation). Returns none.
; Remarks .......: Parameters: $iSlot - slot index; $iCode - $MF_ERR_* value; $iHR - raw HRESULT or 0; $sOp - name of
;                  the operation that failed.
; ===============================================================================================================================
Func __MF_SetSlotError($iSlot, $iCode, $iHR, $sOp)
	If $iSlot < 1 Or $iSlot > $MF_MAX_HANDLES Then Return
	$aMF_Handle[$iSlot][$MF_H_ERROR_CODE] = $iCode
	$aMF_Handle[$iSlot][$MF_H_ERROR_HR] = $iHR
	$aMF_Handle[$iSlot][$MF_H_ERROR_OP] = $sOp
	$iMF_LastHR = $iHR
EndFunc   ;==>__MF_SetSlotError

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_Lookup
; Description ...: Validates a library handle and, optionally, its kind. Returns slot index 1..$MF_MAX_HANDLES; -1 if the
;                  handle is malformed, closed, from another generation, of the wrong kind or owned by another thread.
; Remarks .......: Parameters: $h - handle returned by _MF_Open / _MF_OpenAsync / _MF_WriterCreate; $iKind -
;                  $MF_KIND_NONE (default, any kind) or the expected kind. On failure $iMF_ResolveError says why:
;                  $MF_ERR_HANDLE or $MF_ERR_THREAD.
; ===============================================================================================================================
Func __MF_Lookup($h, $iKind = $MF_KIND_NONE)
	$iMF_ResolveError = $MF_ERR_HANDLE
	If Not IsInt($h) Or $h < 1 Then Return -1
	Local $iGen = BitShift(Int($h), 8)
	Local $iSlot = BitAND(Int($h), 0xFF)
	If $iSlot < 1 Or $iSlot > $MF_MAX_HANDLES Then Return -1
	If $aMF_Handle[$iSlot][$MF_H_KIND] = $MF_KIND_NONE Then Return -1
	If $aMF_Handle[$iSlot][$MF_H_GENERATION] <> $iGen Then Return -1
	If $aMF_Handle[$iSlot][$MF_H_THREAD] <> __MF_CurrentThreadId() Then
		$iMF_ResolveError = $MF_ERR_THREAD
		Return -1
	EndIf
	If $iKind <> $MF_KIND_NONE And $aMF_Handle[$iSlot][$MF_H_KIND] <> $iKind Then Return -1
	$iMF_ResolveError = $MF_ERR_NONE
	Return $iSlot
EndFunc   ;==>__MF_Lookup

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_GuidKey
; Description ...: Normalizes a GUID given as canonical text ("{XXXXXXXX-...}") or 32 hexadecimal digits. Returns the
;                  32 uppercase hexadecimal digits, or "" if the text is not a GUID.
; ===============================================================================================================================
Func __MF_GuidKey($sGuid)
	Local $s = StringUpper(StringStripWS(String($sGuid), 8))
	$s = StringReplace($s, "{", "")
	$s = StringReplace($s, "}", "")
	$s = StringReplace($s, "-", "")
	If StringLen($s) <> 32 Then Return ""
	If StringRegExp($s, "[^0-9A-F]") Then Return ""
	Return $s
EndFunc   ;==>__MF_GuidKey

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AcquireMediaType
; Description ...: Gets one media type of a RESOLVED stream: the current one if $bCurrent, else the first native one.
;                  Returns hRESULT (0 = S_OK) and the IMFMediaType pointer in $pType (the caller releases it).
; Remarks .......: Parameters: $pReader - IMFSourceReader; $iResolved - real stream index; $bCurrent - current or
;                  native; $pType - [out] IMFMediaType*, 0 on failure.
; ===============================================================================================================================
Func __MF_AcquireMediaType($pReader, $iResolved, $bCurrent, ByRef $pType, $iTypeIndex = 0)
	$pType = 0
	Local $tM = DllStructCreate("ptr")
	Local $r
	If $bCurrent Then
		$r = DllCallAddress("long:stdcall", __MF_Slot($pReader, $R_GetCurrentMediaType), "ptr", $pReader, _
				"dword", Int($iResolved), "ptr", DllStructGetPtr($tM))
	Else
		$r = DllCallAddress("long:stdcall", __MF_Slot($pReader, $R_GetNativeMediaType), "ptr", $pReader, _
				"dword", Int($iResolved), "dword", Int($iTypeIndex), "ptr", DllStructGetPtr($tM))
	EndIf
	If @error Then Return $MF_HR_E_FAIL
	$pType = DllStructGetData($tM, 1)
	Return __MF_HR($r)
EndFunc   ;==>__MF_AcquireMediaType

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AttItem
; Description ...: Reads ONE attribute of an IMFAttributes object. Returns the value ("" if absent) and sets @error to
;                  $MF_ERR_NONE / $MF_ERR_NOTFOUND / $MF_ERR_CALL / $MF_ERR_HRESULT, @extended = raw HRESULT.
; Remarks .......: Parameters: $pAttrs - IMFAttributes*; $sHexGuid - 32 hexadecimal digits of the attribute key.
; ===============================================================================================================================
Func __MF_AttItem($pAttrs, $sHexGuid)
	Local $tKey = DllStructCreate("dword Data1; word Data2; word Data3; byte Data4[8]")
	__MF_FillGuid($tKey, $sHexGuid)
	Local $tPV = DllStructCreate("byte[32]")
	Local $r = DllCallAddress("long:stdcall", __MF_Slot($pAttrs, $A_GetItem), "ptr", $pAttrs, _
			"ptr", DllStructGetPtr($tKey), "ptr", DllStructGetPtr($tPV))
	Local $e = @error
	Local $iHR = __MF_HR($r)
	If $e Then Return SetError($MF_ERR_CALL, $e, "")
	If $iHR <> 0 Then
		Return SetError($iHR = $MF_HR_MF_E_ATTRIBUTENOTFOUND ? $MF_ERR_NOTFOUND : $MF_ERR_HRESULT, $iHR, "")
	EndIf
	Local $v = __MF_PropVariant($tPV)
	DllCall("oleaut32.dll", "long:stdcall", "PropVariantClear", "ptr", DllStructGetPtr($tPV))
	Return SetError($MF_ERR_NONE, 0, $v)
EndFunc   ;==>__MF_AttItem

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AttributesToArray
; Description ...: Enumerates every attribute of an IMFAttributes object into [n][3] rows: GUID text, PROPVARIANT
;                  type, value. Returns 1 on success; 0 on failure ($iMF_LastHR then holds the HRESULT).
; Remarks .......: Parameters: $pAttrs - IMFAttributes*; $aRows - [out] the 2D array (0 on failure).
; ===============================================================================================================================
Func __MF_AttributesToArray($pAttrs, ByRef $aRows)
	$aRows = 0
	Local $tN = DllStructCreate("dword")
	Local $r = DllCallAddress("long:stdcall", __MF_Slot($pAttrs, $A_GetCount), "ptr", $pAttrs, "ptr", DllStructGetPtr($tN))
	If @error Or __MF_HR($r) <> 0 Then
		$iMF_LastHR = __MF_HR($r)
		Return 0
	EndIf
	Local $n = DllStructGetData($tN, 1)
	If $n <= 0 Then
		Local $aEmpty[1][3]
		$aRows = $aEmpty
		Return 1
	EndIf
	Local $a[$n][3]
	For $k = 0 To $n - 1
		Local $tKey = DllStructCreate("byte[20]")
		Local $tPV = DllStructCreate("byte[32]")
		$r = DllCallAddress("long:stdcall", __MF_Slot($pAttrs, $A_GetItemByIndex), "ptr", $pAttrs, _
				"dword", $k, "ptr", DllStructGetPtr($tKey), "ptr", DllStructGetPtr($tPV))
		If @error Or __MF_HR($r) <> 0 Then
			$iMF_LastHR = __MF_HR($r)
			Return 0
		EndIf
		$a[$k][0] = __MF_GuidText(DllStructGetPtr($tKey))
		$a[$k][1] = DllStructGetData(DllStructCreate("word", DllStructGetPtr($tPV)), 1)
		$a[$k][2] = __MF_PropVariant($tPV)
		DllCall("oleaut32.dll", "long:stdcall", "PropVariantClear", "ptr", DllStructGetPtr($tPV))
	Next
	$aRows = $a
	Return 1
EndFunc   ;==>__MF_AttributesToArray


; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_FourccIs
; Description ...: Compares a fourcc column value with an expected string, without the AutoIt 0 = "text" trap. Returns
;                  true if the value equals $sExpected; False otherwise.
; Remarks .......: In AutoIt 0 = "PCM" is True and "" = "PCM" is False. The value is forced to a string first, then
;                  compared with StringCompare. Every comparison of the $MF_H_FOURCC column goes through here.
;                  Parameters: $vFourcc - value read from a fourcc column (string, or the integer 0 of a handle with no
;                  format); $sExpected - expected fourcc, e.g. "PCM".
; ===============================================================================================================================
Func __MF_FourccIs($vFourcc, $sExpected)
	Return StringCompare(String($vFourcc), $sExpected) = 0
EndFunc   ;==>__MF_FourccIs

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_DropFrame
; Description ...: Releases the buffer and the sample of the last read of a reader handle. Returns none.
; Remarks .......: The buffer is unlocked first. If Unlock fails it is left alive (one leaked block) rather than
;                  released while locked. Called before every new read and on close.
;                  Parameters: $i - handle slot.
; ===============================================================================================================================
Func __MF_DropFrame($i)
	If $aMF_Handle[$i][$MF_H_BUFFER] Then
		Local $pUnl = __MF_Slot($aMF_Handle[$i][$MF_H_BUFFER], $B_Unlock)
		Local $bUnlocked = False
		If $pUnl Then
			Local $r = DllCallAddress("long:stdcall", $pUnl, "ptr", $aMF_Handle[$i][$MF_H_BUFFER])
			If Not @error And __MF_HR($r) = 0 Then $bUnlocked = True
		EndIf
		If $bUnlocked Then
			__MF_Release($aMF_Handle[$i][$MF_H_BUFFER])
		Else
			ConsoleWrite("! MediaFoundation : Unlock did not answer, buffer returned without being freed." & @CRLF)
		EndIf
		$aMF_Handle[$i][$MF_H_BUFFER] = 0
	EndIf
	$aMF_Handle[$i][$MF_H_PTR] = 0
	$aMF_Handle[$i][$MF_H_LEN] = 0
	If $aMF_Handle[$i][$MF_H_SAMPLE] Then
		__MF_Release($aMF_Handle[$i][$MF_H_SAMPLE])
		$aMF_Handle[$i][$MF_H_SAMPLE] = 0
	EndIf
EndFunc   ;==>__MF_DropFrame

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_TypeToArray
; Description ...: Renders an IMFMediaType as a simple 8-element array. Returns array [0] major type name, [1] subtype
;                  name, [2] frame size HI32 (width), [3] frame size LO32 (height), [4] frame rate numerator, [5] frame
;                  rate denominator, [6] average bitrate, [7] subtype as text GUID.
; Remarks .......: Parameters: $pType - IMFMediaType pointer (0 gives an empty array).
; ===============================================================================================================================
Func __MF_TypeToArray($pType)
	Local $aOut[8] = ["", "", 0, 0, 0, 0, 0, ""]
	If $pType = 0 Then Return $aOut
	Local $sMajor = "", $sSub = ""
	__MF_AttGetGUID($pType, $sMF_MT_MAJOR_TYPE, $sMajor)
	__MF_AttGetGUID($pType, $sMF_MT_SUBTYPE, $sSub)
	$aOut[0] = _MF_FormatName($sMajor)
	$aOut[1] = _MF_FormatName($sSub)
	Local $iHi = 0, $iLo = 0
	__MF_AttGetU64($pType, $sMF_MT_FRAME_SIZE, $iHi, $iLo)
	$aOut[2] = $iHi
	$aOut[3] = $iLo
	__MF_AttGetU64($pType, $sMF_MT_FRAME_RATE, $iHi, $iLo)
	$aOut[4] = $iHi
	$aOut[5] = $iLo
	__MF_AttGetU32($pType, $sMF_MT_AVG_BITRATE, $iLo)
	$aOut[6] = $iLo
	$aOut[7] = $sSub
	Return $aOut
EndFunc   ;==>__MF_TypeToArray

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_RsClear
; Description ...: Zeroes the format state of the 32 possible streams of a reader handle. Returns none.
; Remarks .......: Parameters: $i - handle slot.
; ===============================================================================================================================
Func __MF_RsClear($i)
	For $s = 0 To $MF_RS_MAX - 1
		For $c = 0 To $MF_RS_COLS - 1
			$aMF_RStream[$i][$s][$c] = 0
		Next
		$aMF_RStream[$i][$s][$MF_RS_FOURCC] = ""
	Next
EndFunc   ;==>__MF_RsClear

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_RsSet
; Description ...: Remembers the current media type of ONE real stream of a reader handle. Returns 1 on success; 0 if
;                  $iReal is out of range.
; Remarks .......: Parameters: $i - handle slot; $iReal - real stream index (0..$MF_RS_MAX - 1); $sFourcc - format name
;                  ("NV12", "PCM"...); $iW, $iH - frame width and height (video); $iStride - video stride, or audio
;                  block align; $iBlock - audio block align; $iCh - audio channel count; $iRate - audio samples per
;                  second; $iBits - audio bits per sample.
; ===============================================================================================================================
Func __MF_RsSet($i, $iReal, $sFourcc, $iW, $iH, $iStride, $iBlock, $iCh, $iRate, $iBits)
	If $iReal < 0 Or $iReal >= $MF_RS_MAX Then Return 0
	$aMF_RStream[$i][$iReal][$MF_RS_FOURCC] = $sFourcc
	$aMF_RStream[$i][$iReal][$MF_RS_WIDTH] = $iW
	$aMF_RStream[$i][$iReal][$MF_RS_HEIGHT] = $iH
	$aMF_RStream[$i][$iReal][$MF_RS_STRIDE] = $iStride
	$aMF_RStream[$i][$iReal][$MF_RS_BLOCK] = $iBlock
	$aMF_RStream[$i][$iReal][$MF_RS_CHANNELS] = $iCh
	$aMF_RStream[$i][$iReal][$MF_RS_RATE] = $iRate
	$aMF_RStream[$i][$iReal][$MF_RS_BITS] = $iBits
	$aMF_RStream[$i][$iReal][$MF_RS_SET] = 1
	Return 1
EndFunc   ;==>__MF_RsSet

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_RefreshType
; Description ...: Re-reads IMFSourceReader::GetCurrentMediaType for ONE stream and updates the stored stream state.
;                  Returns 0 on success; otherwise the HRESULT, or $MF_HR_E_FAIL for a failure with no HRESULT.
; Remarks .......: Called after a type change announced by ReadSample, or on the first read of a stream whose format was
;                  not set by _MF_SetFormat. The legacy handle columns follow the last type read.
;                  Parameters: $i - handle slot; $iReal - real stream index (0..$MF_RS_MAX - 1).
; ===============================================================================================================================
Func __MF_RefreshType($i, $iReal)
	If $iReal < 0 Or $iReal >= $MF_RS_MAX Then Return $MF_HR_E_INVALIDARG
	Local $pReader = $aMF_Handle[$i][$MF_H_READER]
	Local $pFn = __MF_Slot($pReader, $R_GetCurrentMediaType)
	If $pFn = 0 Then Return $MF_HR_E_FAIL
	Local $tM = DllStructCreate("ptr")
	Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $pReader, "dword", Int($iReal), "ptr", DllStructGetPtr($tM))
	Local $e = @error
	Local $iHR = __MF_HR($r)
	If $e Then
		__MF_ErrCode($e, "IMFSourceReader::GetCurrentMediaType")
		Return $MF_HR_E_FAIL
	EndIf
	If $iHR <> 0 Then Return $iHR
	Local $pM = DllStructGetData($tM, 1)
	If $pM = 0 Then Return $MF_HR_E_FAIL

	Local $a = __MF_TypeToArray($pM)
	Local $sFourcc = $a[1], $iW = $a[2], $iH = $a[3]
	Local $iStride = 0, $iBlock = 0, $iCh = 0, $iRate = 0, $iBits = 0
	Switch $sFourcc
		Case "RGB32"
			$iStride = $iW * 4
		Case "YUY2"
			$iStride = $iW * 2
		Case "NV12"
			$iStride = $iW
		Case "RGB24"
			$iStride = $iW * 3
		Case "MJPG"
			$iStride = 0 ; a JPEG sample: the buffer size is the truth, not a row stride
		Case "PCM", "Float32"
			__MF_AttGetU32($pM, $sMF_MT_AUDIO_NUM_CHANNELS, $iCh)
			__MF_AttGetU32($pM, $sMF_MT_AUDIO_SAMPLES_PER_SECOND, $iRate)
			__MF_AttGetU32($pM, $sMF_MT_AUDIO_BITS_PER_SAMPLE, $iBits)
			__MF_AttGetU32($pM, $sMF_MT_AUDIO_BLOCK_ALIGNMENT, $iBlock)
			If $iBlock <= 0 And $iCh > 0 Then $iBlock = $iCh * Int($iBits / 8)
			$iStride = $iBlock
	EndSwitch
	__MF_Release($pM)
	__MF_RsSet($i, $iReal, $sFourcc, $iW, $iH, $iStride, $iBlock, $iCh, $iRate, $iBits)

	; the legacy columns follow the last type read, for _MF_CurrentFormat() with no argument
	$aMF_Handle[$i][$MF_H_FOURCC] = $sFourcc
	$aMF_Handle[$i][$MF_H_WIDTH] = $iW
	$aMF_Handle[$i][$MF_H_HEIGHT] = $iH
	$aMF_Handle[$i][$MF_H_STRIDE] = $iStride
	If $sFourcc = "PCM" Or $sFourcc = "Float32" Then
		$aMF_Handle[$i][$MF_H_CHANNELS] = $iCh
		$aMF_Handle[$i][$MF_H_RATE] = $iRate
		$aMF_Handle[$i][$MF_H_BITS] = $iBits
	EndIf
	Return 0
EndFunc   ;==>__MF_RefreshType

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_CreateMediaType
; Description ...: Creates an empty IMFMediaType (MFCreateMediaType). Returns hRESULT (0 = S_OK); $MF_HR_E_FAIL if the
;                  call is impossible.
; Remarks .......: The pointer comes out by reference: a Func cannot return a DllStruct. On success the caller must
;                  __MF_Release it. A failure is stored in $iMF_LastHR.
;                  Parameters: $pMT - [out] IMFMediaType pointer (0 on failure).
; ===============================================================================================================================
Func __MF_CreateMediaType(ByRef $pMT)
	$pMT = 0
	Local $t = DllStructCreate("ptr")
	Local $r = DllCall("mfplat.dll", "long:stdcall", "MFCreateMediaType", "ptr", DllStructGetPtr($t))
	If @error Then
		__MF_ErrCode(@error, "MFCreateMediaType")
		Return $MF_HR_E_FAIL
	EndIf
	Local $iHR = __MF_HR($r)
	If $iHR = 0 Then $pMT = DllStructGetData($t, 1)
	If $iHR = 0 And $pMT = 0 Then $iHR = $MF_HR_E_FAIL
	If $iHR <> 0 Then $iMF_LastHR = $iHR
	Return $iHR
EndFunc   ;==>__MF_CreateMediaType

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_PutU16
; Description ...: Writes a 16-bit little-endian value into a byte structure. Returns none.
; Remarks .......: AutoIt aligns the fields of a DllStruct on their size, so file headers are written byte by byte.
;                  Parameters: $tBytes - DllStruct "byte[n]"; $iByte - zero-based byte offset; $iV - value to write.
; ===============================================================================================================================
Func __MF_PutU16($tBytes, $iByte, $iV)
	; AutoIt ALIGNS the fields of a DllStruct on their size: "word; dword" is 8 bytes, not 6. A file header must
	; therefore be written byte by byte, otherwise the BMP is shifted.
	DllStructSetData($tBytes, 1, BitAND($iV, 0xFF), $iByte + 1)
	DllStructSetData($tBytes, 1, BitAND(BitShift($iV, 8), 0xFF), $iByte + 2)
EndFunc   ;==>__MF_PutU16

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_PutU32
; Description ...: Writes a 32-bit little-endian value into a byte structure. Returns none.
; Remarks .......: Parameters: $tBytes - DllStruct "byte[n]"; $iByte - zero-based byte offset; $iV - value to write.
; ===============================================================================================================================
Func __MF_PutU32($tBytes, $iByte, $iV)
	DllStructSetData($tBytes, 1, BitAND($iV, 0xFF), $iByte + 1)
	DllStructSetData($tBytes, 1, BitAND(BitShift($iV, 8), 0xFF), $iByte + 2)
	DllStructSetData($tBytes, 1, BitAND(BitShift($iV, 16), 0xFF), $iByte + 3)
	DllStructSetData($tBytes, 1, BitAND(BitShift($iV, 24), 0xFF), $iByte + 4)
EndFunc   ;==>__MF_PutU32

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_PutU64
; Description ...: Writes a 64-bit little-endian value into a byte structure, as two 32-bit halves. Returns none.
; Remarks .......: BitShift works on 32 bits only: the split goes through Mod/Int.
;                  Parameters: $tBytes - DllStruct "byte[n]"; $iByte - zero-based byte offset; $v - value to write (up
;                  to 2^63).
; ===============================================================================================================================
Func __MF_PutU64($tBytes, $iByte, $v)
	__MF_PutU32($tBytes, $iByte, Mod($v, 4294967296))
	__MF_PutU32($tBytes, $iByte + 4, Int($v / 4294967296))
EndFunc   ;==>__MF_PutU64

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_PutTag
; Description ...: Writes an ASCII tag ("RIFF", "WAVE", "fmt ", "data"...) into a byte structure. Returns none.
; Remarks .......: Parameters: $tBytes - DllStruct "byte[n]"; $iByte - zero-based byte offset; $sTxt - text to write,
;                  one byte per character.
; ===============================================================================================================================
Func __MF_PutTag($tBytes, $iByte, $sTxt)
	; "RIFF", "WAVE", "fmt ", "data": 4 ASCII characters, written byte by byte
	For $k = 1 To StringLen($sTxt)
		DllStructSetData($tBytes, 1, Asc(StringMid($sTxt, $k, 1)), $iByte + $k)
	Next
EndFunc   ;==>__MF_PutTag

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_WavHeader
; Description ...: Fills a WAV (RIFF, 44 bytes) or RF64 (80 bytes) header. Returns header size in bytes to write: 44, or
;                  80 when $bRf64.
; Remarks .......: RF64 layout: "RF64" + 0xFFFFFFFF + "WAVE" + "ds64" (28) {riffSize64, dataSize64, sampleCount64,
;                  tableLength = 0} + "fmt " (16) + "data" + 0xFFFFFFFF. The real sizes live in ds64, never in the
;                  32-bit fields.
;                  Parameters: $tHead - DllStruct "byte[80]" receiving the header; $iCh - channel count; $iFreq -
;                  samples per second; $iBits - bits per sample; $iBlock - block align (bytes per sample frame); $iData
;                  - PCM byte count (0 while unknown: sizes are left at zero and rewritten later); $bRf64 - True to
;                  write an RF64 header with a ds64 chunk.
; ===============================================================================================================================
Func __MF_WavHeader($tHead, $iCh, $iFreq, $iBits, $iBlock, $iData, $bRf64, $iTag = 1)
	__MF_PutTag($tHead, 0, $bRf64 ? "RF64" : "RIFF")
	__MF_PutU32($tHead, 4, $bRf64 ? 0xFFFFFFFF : ($iData > 0 ? 36 + $iData : 0))
	__MF_PutTag($tHead, 8, "WAVE")
	Local $iOff = 12
	If $bRf64 Then
		__MF_PutTag($tHead, 12, "ds64")
		__MF_PutU32($tHead, 16, 28)
		__MF_PutU64($tHead, 20, $iData > 0 ? 72 + $iData : 0) ; riffSize64 = file size - 8
		__MF_PutU64($tHead, 28, $iData)
		__MF_PutU64($tHead, 36, $iBlock > 0 ? Int($iData / $iBlock) : 0) ; sample count
		__MF_PutU32($tHead, 44, 0) ; tableLength
		$iOff = 48
	EndIf
	__MF_PutTag($tHead, $iOff, "fmt ")
	__MF_PutU32($tHead, $iOff + 4, 16) ; WAVEFORMATEX without extension
	__MF_PutU16($tHead, $iOff + 8, $iTag) ; 1 = linear PCM, 3 = IEEE float
	__MF_PutU16($tHead, $iOff + 10, $iCh)
	__MF_PutU32($tHead, $iOff + 12, $iFreq)
	__MF_PutU32($tHead, $iOff + 16, $iFreq * $iBlock)
	__MF_PutU16($tHead, $iOff + 20, $iBlock)
	__MF_PutU16($tHead, $iOff + 22, $iBits)
	__MF_PutTag($tHead, $iOff + 24, "data")
	__MF_PutU32($tHead, $iOff + 28, $bRf64 ? 0xFFFFFFFF : $iData)
	Return $bRf64 ? 80 : 44
EndFunc   ;==>__MF_WavHeader

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_FileCreate
; Description ...: Creates (or truncates) a file for binary writing through kernel32 CreateFileW. Returns win32 file
;                  handle; -1 on failure ($iMF_LastWinErr holds GetLastError).
; Remarks .......: Opened with GENERIC_WRITE, CREATE_ALWAYS and FILE_ATTRIBUTE_NORMAL. Close it with __MF_FileClose.
;                  Parameters: $sPath - path of the file.
; ===============================================================================================================================
Func __MF_FileCreate($sPath)
	Local $r = DllCall("kernel32.dll", "handle", "CreateFileW", "wstr", $sPath, "dword", 0x40000000, _
			"dword", 0, "ptr", 0, "dword", 2, "dword", 0x80, "ptr", 0) ; GENERIC_WRITE, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL
	If @error Or $r[0] = 0 Or $r[0] = -1 Then
		Local $g = DllCall("kernel32.dll", "dword", "GetLastError")
		$iMF_LastWinErr = IsArray($g) ? $g[0] : 0
		Return -1
	EndIf
	Return $r[0]
EndFunc   ;==>__MF_FileCreate

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_FileWrite
; Description ...: Writes a memory block to a file opened by __MF_FileCreate (kernel32 WriteFile). Returns 1 on success;
;                  0 on failure or short write ($iMF_LastWinErr holds GetLastError).
; Remarks .......: Parameters: $hF - file handle; $pSrc - pointer to the bytes to write; $iCount - number of bytes to
;                  write.
; ===============================================================================================================================
Func __MF_FileWrite($hF, $pSrc, $iCount)
	Local $tE = DllStructCreate("dword")
	Local $r = DllCall("kernel32.dll", "bool", "WriteFile", "handle", $hF, "ptr", $pSrc, "dword", $iCount, _
			"ptr", DllStructGetPtr($tE), "ptr", 0)
	If @error Or Not $r[0] Or DllStructGetData($tE, 1) <> $iCount Then
		Local $g = DllCall("kernel32.dll", "dword", "GetLastError")
		$iMF_LastWinErr = IsArray($g) ? $g[0] : 0
		Return 0
	EndIf
	Return 1
EndFunc   ;==>__MF_FileWrite

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_FileSeek
; Description ...: Moves the file pointer to an absolute position (kernel32 SetFilePointerEx, FILE_BEGIN). Returns 1 on
;                  success; 0 on failure ($iMF_LastWinErr holds GetLastError).
; Remarks .......: Used to rewrite a RIFF/WAV header whose sizes are only known at the end.
;                  Parameters: $hF - file handle; $iPos - position in bytes from the start of the file.
; ===============================================================================================================================
Func __MF_FileSeek($hF, $iPos)
	Local $r = DllCall("kernel32.dll", "bool", "SetFilePointerEx", "handle", $hF, "int64", $iPos, "ptr", 0, "dword", 0) ; FILE_BEGIN
	If @error Or Not $r[0] Then
		Local $g = DllCall("kernel32.dll", "dword", "GetLastError")
		$iMF_LastWinErr = IsArray($g) ? $g[0] : 0
		Return 0
	EndIf
	Return 1
EndFunc   ;==>__MF_FileSeek

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_FileClose
; Description ...: Closes a file handle opened by __MF_FileCreate. Returns none.
; Remarks .......: Parameters: $hF - file handle.
; ===============================================================================================================================
Func __MF_FileClose($hF)
	DllCall("kernel32.dll", "bool", "CloseHandle", "handle", $hF)
EndFunc   ;==>__MF_FileClose

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_MoveBytes
; Description ...: Copies a memory block (kernel32 RtlMoveMemory). Returns none.
; Remarks .......: One block copy, never a byte loop. The caller guarantees that both blocks are at least $n bytes long.
;                  Parameters: $pDest - destination pointer; $pSrc - source pointer; $n - number of bytes to copy.
; ===============================================================================================================================
; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_FileMakeSparse
; Description ...: Marks an open file as sparse (FSCTL_SET_SPARSE), so that zero ranges can keep no disk space.
;                  Returns none; a volume that refuses it simply allocates normally.
; Remarks .......: Parameters: $hFile - handle opened for writing by __MF_AtomicBegin or __MF_FileCreate.
; ===============================================================================================================================
Func __MF_FileMakeSparse($hFile)
	DllCall("kernel32.dll", "bool", "DeviceIoControl", "handle", $hFile, "dword", 0x000900C4, "ptr", 0, _
			"dword", 0, "ptr", 0, "dword", 0, "ptr", 0, "ptr", 0)
EndFunc   ;==>__MF_FileMakeSparse

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_FileWriteSparse
; Description ...: Writes $iCount bytes at $iOffset, but when the whole block is zero it punches a hole instead
;                  (FSCTL_SET_ZERO_DATA then SetEndOfFile) so that the data keeps no disk space. Returns 1 on
;                  success, 0 on failure ($iMF_LastWinErr is set).
; Remarks .......: Parameters: $hFile - sparse file handle; $pSrc - source bytes; $pZero - a buffer of zeroes at
;                  least $iCount bytes long; $iCount - byte count; $iOffset - absolute file offset.
; ===============================================================================================================================
Func __MF_FileWriteSparse($hFile, $pSrc, $pZero, $iCount, $iOffset)
	Local $aCompare = DllCall("ntdll.dll", "ulong_ptr", "RtlCompareMemory", "ptr", $pSrc, "ptr", $pZero, "ulong_ptr", $iCount)
	If Not @error And $aCompare[0] = $iCount Then
		Local $tRange = DllStructCreate("byte[16]")
		__MF_PutU64($tRange, 0, $iOffset)
		__MF_PutU64($tRange, 8, $iOffset + $iCount)
		Local $aZero = DllCall("kernel32.dll", "bool", "DeviceIoControl", "handle", $hFile, "dword", 0x000980C8, _
				"ptr", DllStructGetPtr($tRange), "dword", 16, "ptr", 0, "dword", 0, "ptr", 0, "ptr", 0)
		If Not @error And $aZero[0] Then
			If Not __MF_FileSeek($hFile, $iOffset + $iCount) Then Return 0
			Local $aEnd = DllCall("kernel32.dll", "bool", "SetEndOfFile", "handle", $hFile)
			If Not @error And $aEnd[0] Then Return 1
			Local $aG = DllCall("kernel32.dll", "dword", "GetLastError")
			$iMF_LastWinErr = IsArray($aG) ? $aG[0] : 0
			Return 0
		EndIf
	EndIf
	If Not __MF_FileSeek($hFile, $iOffset) Then Return 0
	Return __MF_FileWrite($hFile, $pSrc, $iCount)
EndFunc   ;==>__MF_FileWriteSparse

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AtomicBegin
; Description ...: Creates a unique temporary file next to the destination, opened for writing (CREATE_NEW).
;                  Returns its handle, or -1 ($iMF_LastWinErr is set, $sTemp = "").
; Remarks .......: Parameters: $sPath - final destination; $sTemp - [out] path of the temporary file.
;                  The caller writes the complete content, closes it, then commits or aborts.
; ===============================================================================================================================
Func __MF_AtomicBegin($sPath, ByRef $sTemp)
	$sTemp = ""
	If $sPath = "" Then Return -1
	Local $iSlash = StringInStr($sPath, "\", 0, -1)
	Local $iForward = StringInStr($sPath, "/", 0, -1)
	If $iForward > $iSlash Then $iSlash = $iForward
	Local $sParent = $iSlash ? StringLeft($sPath, $iSlash) : ".\"
	For $iAttempt = 1 To 32
		$iMF_TempCounter += 1
		If $iMF_TempCounter > 0x7FFFFFFF Then $iMF_TempCounter = 1
		$sTemp = $sParent & ".mf-" & @AutoItPID & "-" & $iMF_TempCounter & ".tmp"
		Local $aFile = DllCall("kernel32.dll", "handle", "CreateFileW", "wstr", $sTemp, "dword", 0x40000000, _
				"dword", 0, "ptr", 0, "dword", 1, "dword", 0x80, "ptr", 0)
		If Not @error And $aFile[0] <> 0 And $aFile[0] <> -1 Then Return $aFile[0]
		Local $aG = DllCall("kernel32.dll", "dword", "GetLastError")
		Local $iWinError = IsArray($aG) ? $aG[0] : 0
		If $iWinError <> 80 Then ; 80 = ERROR_FILE_EXISTS, retry with another name
			$iMF_LastWinErr = $iWinError
			$sTemp = ""
			Return -1
		EndIf
	Next
	$sTemp = ""
	$iMF_LastWinErr = 80
	Return -1
EndFunc   ;==>__MF_AtomicBegin

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AtomicCommit
; Description ...: Atomically replaces the destination by the temporary file (MoveFileExW, REPLACE_EXISTING +
;                  WRITE_THROUGH). Returns 1 on success, 0 on failure ($iMF_LastWinErr is set).
; Remarks .......: Parameters: $sTemp - temporary path; $sPath - destination path.
; ===============================================================================================================================
Func __MF_AtomicCommit($sTemp, $sPath)
	Local $r = DllCall("kernel32.dll", "bool", "MoveFileExW", "wstr", $sTemp, "wstr", $sPath, "dword", 0x9)
	If Not @error And $r[0] Then Return 1
	Local $aG = DllCall("kernel32.dll", "dword", "GetLastError")
	$iMF_LastWinErr = IsArray($aG) ? $aG[0] : 0
	Return 0
EndFunc   ;==>__MF_AtomicCommit

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AtomicAbort
; Description ...: Deletes the temporary file of a failed atomic write. Returns none.
; Remarks .......: Parameters: $sTemp - temporary path ("" does nothing).
; ===============================================================================================================================
Func __MF_AtomicAbort($sTemp)
	If $sTemp <> "" Then FileDelete($sTemp)
EndFunc   ;==>__MF_AtomicAbort

Func __MF_MoveBytes($pDest, $pSrc, $n)
	; RtlMoveMemory is exported by kernel32: one block copy, never a byte loop
	DllCall("kernel32.dll", "none", "RtlMoveMemory", "ptr", $pDest, "ptr", $pSrc, "dword", $n)
EndFunc   ;==>__MF_MoveBytes

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_EnumStreams
; Description ...: Enumerates the streams of a source reader by probing GetNativeMediaType with real indices. Returns
;                  stream count (up to 32); -1 if the call itself failed.
; Remarks .......: GetNativeMediaType only accepts real indices (0, 1, 2...); the MF_SOURCE_READER_* constants are
;                  accepted only by ReadSample, SetCurrentMediaType and GetCurrentMediaType.
;                  Parameters: $pReader - IMFSourceReader pointer; $aKinds - [out] array of stream kind names ("Video",
;                  "Audio"...), 0 on failure.
; ===============================================================================================================================
Func __MF_EnumStreams($pReader, ByRef $aKinds)
	$aKinds = 0
	Local $pFn = __MF_Slot($pReader, $R_GetNativeMediaType)
	If $pFn = 0 Then Return -1
	Local $aTmp[32]
	Local $n = 0
	For $s = 0 To 31
		Local $tM = DllStructCreate("ptr")
		Local $r = DllCallAddress("long:stdcall", $pFn, "ptr", $pReader, "dword", $s, "dword", 0, "ptr", DllStructGetPtr($tM))
		Local $e = @error
		If $e Then
			__MF_ErrCode($e, "IMFSourceReader::GetNativeMediaType")
			$aKinds = 0
			Return -1
		EndIf
		If __MF_HR($r) <> 0 Then ExitLoop
		Local $pT = DllStructGetData($tM, 1)
		Local $sMajor = ""
		__MF_AttGetGUID($pT, $sMF_MT_MAJOR_TYPE, $sMajor)
		__MF_Release($pT)
		$aTmp[$n] = _MF_FormatName($sMajor)
		$n += 1
	Next
	ReDim $aTmp[$n]
	$aKinds = $aTmp
	Return $n
EndFunc   ;==>__MF_EnumStreams

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_ResolveStream
; Description ...: Converts a requested stream (constant or index) into a real stream index. Returns real stream index;
;                  -1 if the stream is absent from the file or the enumeration failed.
; Remarks .......: The enumeration is done in every case: it also bounds a numeric index, because an out-of-range index
;                  passed to GetNativeMediaType returns MF_E_END_OF_STREAM instead of refusing the stream.
;                  Parameters: $pReader - IMFSourceReader pointer; $iStream - $MF_STREAM_FIRST_VIDEO,
;                  $MF_STREAM_FIRST_AUDIO, $MF_STREAM_ANY / $MF_STREAM_ALL or a real index.
; ===============================================================================================================================
Func __MF_ResolveStream($pReader, $iStream)
	$iStream = Int($iStream)
	Local $aKinds = 0
	Local $n = __MF_EnumStreams($pReader, $aKinds)
	If $n <= 0 Then Return -1
	Local $sTarget = ""
	If $iStream = $MF_STREAM_FIRST_VIDEO Then
		$sTarget = "Video"
	ElseIf $iStream = $MF_STREAM_FIRST_AUDIO Then
		$sTarget = "Audio"
	ElseIf $iStream = $MF_STREAM_ANY Or $iStream = $MF_STREAM_ALL Then
		Return 0
	ElseIf $iStream < 0 Or $iStream >= $n Then
		Return -1
	Else
		Return $iStream
	EndIf
	For $s = 0 To $n - 1
		If $aKinds[$s] = $sTarget Then Return $s
	Next
	Return -1
EndFunc   ;==>__MF_ResolveStream

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_WriterStreamIndex
; Description ...: Checks that a stream index returned by AddStream really exists in the writer table. Returns 1 if the
;                  stream exists; 0 otherwise.
; Remarks .......: Parameters: $iHandle - writer handle slot; $iStream - stream index to check; $iSlot - [out] the index
;                  as an integer.
; ===============================================================================================================================
Func __MF_WriterStreamIndex($iHandle, $iStream, ByRef $iSlot)
	$iSlot = Int($iStream)
	If $iSlot < 0 Or $iSlot >= $MF_W_MAX_STREAMS Then Return 0
	If $aMF_WStream[$iHandle][$iSlot][$MF_W_KIND] = $MF_W_KIND_NONE Then Return 0
	Return 1
EndFunc   ;==>__MF_WriterStreamIndex

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AtExit
; Description ...: Safety net registered with OnAutoItExitRegister by _MF_Startup. Returns none.
; Remarks .......: If the script forgets _MF_Shutdown, the writers are closed (so the MP4 files are finalized) and
;                  MF/COM are released before the process exits. Never called twice, never reentrant.
; ===============================================================================================================================
Func __MF_AtExit()
	If $bMF_InAtExit Then Return
	$bMF_InAtExit = True
	If $iMF_StartupRef > 0 Then
		$iMF_StartupRef = 1
		_MF_Shutdown()
	EndIf
	$bMF_InAtExit = False
EndFunc   ;==>__MF_AtExit

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_LockSample
; Description ...: Common tail of the synchronous and asynchronous reads: contiguous buffer, lock, pointer and length.
;                  Returns 1 on success; 0 otherwise, @error = $MF_ERR_EOF (null sample) / $MF_ERR_CALL /
;                  $MF_ERR_HRESULT, @extended = DllCall code or raw HRESULT.
; Remarks .......: On any failure the sample and the buffer are released through __MF_DropFrame.
;                  Parameters: $i - handle slot; $pS - IMFSample pointer (ownership is taken and stored in the handle).
; ===============================================================================================================================
Func __MF_LockSample($i, $pS)
	If $pS = 0 Then Return SetError($MF_ERR_EOF, 0, 0)
	$aMF_Handle[$i][$MF_H_SAMPLE] = $pS

	Local $tB = DllStructCreate("ptr")
	Local $pFn41 = __MF_Slot($pS, $S_ConvertToContiguousBuffer)
	If $pFn41 = 0 Then
		__MF_DropFrame($i)
		Return SetError($MF_ERR_CALL, 0, 0)
	EndIf
	Local $r41 = DllCallAddress("long:stdcall", $pFn41, "ptr", $pS, "ptr", DllStructGetPtr($tB))
	Local $e41 = @error
	$iMF_LastHR = __MF_HR($r41)
	If $e41 Then
		__MF_ErrCode($e41, "IMFSample::ConvertToContiguousBuffer")
		__MF_DropFrame($i)
		Return SetError($MF_ERR_CALL, $e41, 0)
	EndIf
	If $iMF_LastHR <> 0 Then
		__MF_DropFrame($i)
		Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)
	EndIf
	Local $pB = DllStructGetData($tB, 1)
	If $pB = 0 Then
		__MF_DropFrame($i)
		Return SetError($MF_ERR_HRESULT, $MF_HR_E_FAIL, 0)
	EndIf
	$aMF_Handle[$i][$MF_H_BUFFER] = $pB

	; Lock : (BYTE **ppbBuffer, UINT32 *pcbMaxLength, UINT32 *pcbCurrentLength)
	Local $tPtr = DllStructCreate("ptr"), $tMax = DllStructCreate("dword"), $tLen = DllStructCreate("dword")
	Local $pFn3 = __MF_Slot($pB, $B_Lock)
	If $pFn3 = 0 Then
		__MF_DropFrame($i)
		Return SetError($MF_ERR_CALL, 0, 0)
	EndIf
	Local $r3 = DllCallAddress("long:stdcall", $pFn3, "ptr", $pB, _
			"ptr", DllStructGetPtr($tPtr), "ptr", DllStructGetPtr($tMax), "ptr", DllStructGetPtr($tLen))
	Local $e3 = @error
	$iMF_LastHR = __MF_HR($r3)
	If $e3 Then
		__MF_ErrCode($e3, "IMFMediaBuffer::Lock")
		__MF_DropFrame($i)
		Return SetError($MF_ERR_CALL, $e3, 0)
	EndIf
	If $iMF_LastHR <> 0 Then
		__MF_DropFrame($i)
		Return SetError($MF_ERR_HRESULT, $iMF_LastHR, 0)
	EndIf
	$aMF_Handle[$i][$MF_H_PTR] = DllStructGetData($tPtr, 1)
	$aMF_Handle[$i][$MF_H_LEN] = DllStructGetData($tLen, 1)
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>__MF_LockSample

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_WriterTime100ns
; Description ...: Converts seconds into 100 ns units, the reference unit of Media Foundation. Returns time in 100 ns
;                  units, rounded; 0 for a negative or null time.
; Remarks .......: A negative time is clamped to 0: SetSampleTime refuses it and would return E_INVALIDARG.
;                  Parameters: $fSeconds - time in seconds.
; ===============================================================================================================================
Func __MF_WriterTime100ns($fSeconds)
	Local $v = $fSeconds * 10000000
	If $v <= 0 Then Return 0
	Return Int($v + 0.5)
EndFunc   ;==>__MF_WriterTime100ns

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_WriterDirectory
; Description ...: Extracts the directory part of a path. Returns directory without trailing separator; "" if the path
;                  has none; "C:/" for a bare drive.
; Remarks .......: Only used to return a readable $MF_ERR_NOTFOUND before COM fails on a missing directory.
;                  Parameters: $sFile - file path (separators "\" or "/").
; ===============================================================================================================================
Func __MF_WriterDirectory($sFile)
	Local $iP = StringInStr($sFile, Chr(92), 0, -1)
	Local $iQ = StringInStr($sFile, "/", 0, -1)
	If $iQ > $iP Then $iP = $iQ
	If $iP = 0 Then Return ""
	Local $sDir = StringLeft($sFile, $iP - 1)
	; "C:" alone is not a valid directory: it needs "C:/"
	If StringLen($sDir) = 2 And StringRight($sDir, 1) = ":" Then $sDir &= "/"
	If $sDir = "" Then $sDir = "/"
	Return $sDir
EndFunc   ;==>__MF_WriterDirectory

; =================================================================================================================================
; Asynchronous reader support: a hand-made COM object implementing IMFSourceReaderCallback.
; The callbacks run on Media Foundation worker threads. They therefore write ONLY to native memory
; (the DllStruct state below) and signal a Win32 event; the AutoIt thread does everything else.
; Object layout: ptr vtable ; dword ref ; dword slot ; handle event -- $pThis points at the vtable field.
; =================================================================================================================================

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AsyncInit
; Description ...: Prepares the shared state, the vtable and the callbacks of the asynchronous reader COM object.
;                  Returns 1 on success (also if already initialized); 0 otherwise, @error = $MF_ERR_CALL.
; Remarks .......: Done once per process. The preferred vtable is made of NATIVE machine-code stubs
;                  (__MF_AsyncStubs): no AutoIt code ever runs on a Media Foundation worker thread. The
;                  AutoIt callbacks stay as a fallback (experimental) when the stubs cannot be allocated.
; ===============================================================================================================================
Func __MF_AsyncInit()
	If $tMF_AsyncState <> 0 Then Return SetError($MF_ERR_NONE, 0, 1)
	$tMF_AsyncState = DllStructCreate("dword ref[" & $MF_MAX_HANDLES & "]; long hr[" & $MF_MAX_HANDLES & "]; dword stream[" & $MF_MAX_HANDLES & "]; dword flags[" & $MF_MAX_HANDLES & "]; int64 ts[" & $MF_MAX_HANDLES & "]; ptr sample[" & $MF_MAX_HANDLES & "]; dword calls[" & $MF_MAX_HANDLES & "]")
	If @error Then Return SetError($MF_ERR_CALL, 0, 0)
	$tMF_AsyncVtable = DllStructCreate("ptr[6]")
	If @error Then Return SetError($MF_ERR_CALL, 0, 0)

	; 1. native stubs, when executable memory is available
	If __MF_AsyncStubs() Then
		For $k = 0 To 5
			DllStructSetData($tMF_AsyncVtable, 1, $aMF_AsyncStub[$k], $k + 1)
		Next
		Return SetError($MF_ERR_NONE, 0, 1)
	EndIf

	; 2. fallback: AutoIt callbacks (the interpreter runs on MF worker threads: experimental)
	$aMF_AsyncCb[0] = DllCallbackRegister("__MF_AsyncQI", "long", "ptr;ptr;ptr")
	$aMF_AsyncCb[1] = DllCallbackRegister("__MF_AsyncAddRef", "dword", "ptr")
	$aMF_AsyncCb[2] = DllCallbackRegister("__MF_AsyncRelease", "dword", "ptr")
	$aMF_AsyncCb[3] = DllCallbackRegister("__MF_AsyncOnRead", "long", "ptr;long;dword;dword;int64;ptr")
	$aMF_AsyncCb[4] = DllCallbackRegister("__MF_AsyncOnFlush", "long", "ptr;dword")
	$aMF_AsyncCb[5] = DllCallbackRegister("__MF_AsyncOnEvent", "long", "ptr;dword;ptr")
	For $k = 0 To 5
		If $aMF_AsyncCb[$k] = 0 Then Return SetError($MF_ERR_CALL, 0, 0)
		DllStructSetData($tMF_AsyncVtable, 1, DllCallbackGetPtr($aMF_AsyncCb[$k]), $k + 1)
	Next
	Return SetError($MF_ERR_NONE, 0, 1)
EndFunc   ;==>__MF_AsyncInit

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AsyncStubs
; Description ...: Builds the six methods of IMFSourceReaderCallback as NATIVE machine code, so no AutoIt code runs
;                  on a Media Foundation worker thread. Returns 1 when all six are ready; 0 to use the fallback.
; Remarks .......: The object is "ptr vtable; dword ref; dword slot; handle event" (see __MF_AsyncView). The stubs:
;                    QueryInterface: *ppv = this, ++ref, return S_OK;
;                    AddRef / Release: ++/--ref, return the new count;
;                    OnFlush / OnEvent: return S_OK;
;                    OnReadSample: stores hr, stream, flags, timestamp and sample in the shared state arrays
;                    (indexed by slot, 0-based like the memory), AddRefs the sample, bumps the call counter and
;                    signals the event. The state array bases and SetEvent are embedded as immediates.
;                  The bytes were written from the SDK method order and validated on x86 and x64 by the
;                  self-test (the stubs are exercised by real asynchronous reads).
; ===============================================================================================================================
Func __MF_AsyncStubs()
	Local $pBase = DllStructGetPtr($tMF_AsyncState, "hr")
	For $k = 0 To 5
		$aMF_AsyncStub[$k] = 0
	Next
	Local $hKernel = DllCall("kernel32.dll", "handle", "GetModuleHandleW", "wstr", "kernel32.dll")
	If @error Then Return 0
	Local $aSetEvent = DllCall("kernel32.dll", "ptr", "GetProcAddress", "handle", $hKernel[0], "str", "SetEvent")
	If @error Or $aSetEvent[0] = 0 Then Return 0
	Local $pSetEvent = $aSetEvent[0]
	Local $oHr = DllStructGetPtr($tMF_AsyncState, "hr") - $pBase
	Local $oStream = DllStructGetPtr($tMF_AsyncState, "stream") - $pBase
	Local $oFlags = DllStructGetPtr($tMF_AsyncState, "flags") - $pBase
	Local $oTs = DllStructGetPtr($tMF_AsyncState, "ts") - $pBase
	Local $oSample = DllStructGetPtr($tMF_AsyncState, "sample") - $pBase
	Local $oCalls = DllStructGetPtr($tMF_AsyncState, "calls") - $pBase
	If @AutoItX64 Then
		$aMF_AsyncStub[0] = __MF_AsmAlloc("4989088B4108FFC089410831C0C3") ; QI(0) = S_OK
		$aMF_AsyncStub[1] = __MF_AsmAlloc("8B4108FFC0894108C3") ; AddRef
		$aMF_AsyncStub[2] = __MF_AsmAlloc("8B4108FFC8894108C3") ; Release
		$aMF_AsyncStub[4] = __MF_AsmAlloc("31C0C3") ; OnFlush
		$aMF_AsyncStub[5] = __MF_AsmAlloc("31C0C3") ; OnEvent
		; RCX=this RDX=hr R8=stream R9=flags [rsp+28]=ts [rsp+30]=sample ; r10 = state base, r11 = this
		$aMF_AsyncStub[3] = __MF_AsmAlloc("4989CB" & "49BA" & __MF_LE64($pBase) & _
				"418B430C" & "41891482" & _
				"45898482" & __MF_LE32($oStream) & _
				"45898C82" & __MF_LE32($oFlags) & _
				"488B4C2428" & "49898CC2" & __MF_LE32($oTs) & _
				"488B4C2430" & "49898CC2" & __MF_LE32($oSample) & _
				"4885C9" & "7411" & "4889CA" & "488B01" & "4883EC28" & "FF5008" & "4883C428" & _
				"418B430C" & "41FF8482" & __MF_LE32($oCalls) & _
				"498B4B10" & "48B8" & __MF_LE64($pSetEvent) & "4883EC28" & "FFD0" & "4883C428" & _
				"31C0" & "C3")
	Else
		$aMF_AsyncStub[0] = __MF_AsmAlloc("8B4424048B4C240C8901FF400433C0C20C00") ; QI(0) = S_OK
		$aMF_AsyncStub[1] = __MF_AsmAlloc("8B442404FF40048B4004C20400") ; AddRef
		$aMF_AsyncStub[2] = __MF_AsmAlloc("8B442404FF48048B4004C20400") ; Release
		$aMF_AsyncStub[4] = __MF_AsmAlloc("33C0C20800") ; OnFlush
		$aMF_AsyncStub[5] = __MF_AsmAlloc("33C0C20C00") ; OnEvent
		; [esp+4]=this [esp+8]=hr [esp+12]=stream [esp+16]=flags [esp+20]=ts [esp+28]=sample ; ret 28
		$aMF_AsyncStub[3] = __MF_AsmAlloc("8B442404" & "8B5008" & _
				"8B4C2408" & "890C95" & __MF_LE32($pBase + $oHr) & _
				"8B4C240C" & "890C95" & __MF_LE32($pBase + $oStream) & _
				"8B4C2410" & "890C95" & __MF_LE32($pBase + $oFlags) & _
				"8B4C2414" & "890CD5" & __MF_LE32($pBase + $oTs) & _
				"8B4C2418" & "890CD5" & __MF_LE32($pBase + $oTs + 4) & _
				"8B4C241C" & "890C95" & __MF_LE32($pBase + $oSample) & _
				"85C9" & "7408" & "52" & "51" & "8B01" & "FF5004" & "5A" & _
				"FF0495" & __MF_LE32($pBase + $oCalls) & _
				"8B442404" & "FF700C" & "B8" & __MF_LE32($pSetEvent) & "FFD0" & _
				"33C0" & "C21C00")
	EndIf
	For $k = 0 To 5
		If $aMF_AsyncStub[$k] = 0 Then Return 0
	Next
	Return 1
EndFunc   ;==>__MF_AsyncStubs

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AsmAlloc
; Description ...: Allocates executable memory (VirtualAlloc, PAGE_EXECUTE_READWRITE) and writes a byte string into it.
;                  Returns its address, or 0 on failure.
; Remarks .......: Parameters: $sHex - the machine code as hexadecimal digits. The memory is never freed: the
;                  stubs live for the whole process, like the COM objects that point to them.
; ===============================================================================================================================
Func __MF_AsmAlloc($sHex)
	Local $n = StringLen($sHex) / 2
	If $n <= 0 Then Return 0
	Local $a = DllCall("kernel32.dll", "ptr", "VirtualAlloc", "ptr", 0, "ulong_ptr", $n, "dword", 0x3000, "dword", 0x40) ; MEM_COMMIT|MEM_RESERVE, PAGE_EXECUTE_READWRITE
	If @error Or $a[0] = 0 Then Return 0
	Local $t = DllStructCreate("byte[" & $n & "]", $a[0])
	If @error Then Return 0
	For $i = 1 To $n
		DllStructSetData($t, 1, Number("0x" & StringMid($sHex, ($i - 1) * 2 + 1, 2)), $i)
	Next
	Return $a[0]
EndFunc   ;==>__MF_AsmAlloc

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_LE32 / __MF_LE64
; Description ...: A 32-bit / 64-bit value as little-endian hexadecimal digits, ready to be embedded in machine code.
; ===============================================================================================================================
Func __MF_LE32($v)
	Local $s = Hex($v, 8)
	Return StringMid($s, 7, 2) & StringMid($s, 5, 2) & StringMid($s, 3, 2) & StringMid($s, 1, 2)
EndFunc   ;==>__MF_LE32

Func __MF_LE64($v)
	Local $s = Hex($v, 16), $o = ""
	For $i = 7 To 0 Step -1
		$o &= StringMid($s, $i * 2 + 1, 2)
	Next
	Return $o
EndFunc   ;==>__MF_LE64

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AsyncView
; Description ...: Maps the layout of the hand-made IMFSourceReaderCallback object onto its address. Returns dllStruct
;                  "ptr vtable; dword ref; dword slot; handle event".
; Remarks .......: Parameters: $pThis - pointer to the object (its vtable field).
; ===============================================================================================================================
Func __MF_AsyncView($pThis)
	Return DllStructCreate("ptr vtable; dword ref; dword slot; handle event", $pThis)
EndFunc   ;==>__MF_AsyncView

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AsyncDrop
; Description ...: Frees the COM object and the event of one asynchronous reader slot. Returns none.
; Remarks .......: Idempotent.
;                  Parameters: $iSlot - handle slot.
; ===============================================================================================================================
Func __MF_AsyncDrop($iSlot)
	If $aMF_AsyncEvent[$iSlot] Then DllCall("kernel32.dll", "bool", "CloseHandle", "handle", $aMF_AsyncEvent[$iSlot])
	$aMF_AsyncEvent[$iSlot] = 0
	$aMF_AsyncObj[$iSlot] = 0
EndFunc   ;==>__MF_AsyncDrop

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AsyncQI
; Description ...: IUnknown::QueryInterface of the asynchronous callback object (DllCallback, MF worker thread). Returns
;                  0 (S_OK).
; Remarks .......: The object answers itself for every interface and follows the COM rule that a
;                  successful QueryInterface returns an AddRef'ed pointer.
;                  Parameters: $pThis - the object; $pRiid - requested interface identifier (not inspected); $ppv -
;                  [out] receives the object.
; ===============================================================================================================================
Func __MF_AsyncQI($pThis, $pRiid, $ppv)
	#forceref $pRiid
	__MF_AsyncAddRef($pThis)
	DllStructSetData(DllStructCreate("ptr", $ppv), 1, $pThis)
	Return 0
EndFunc   ;==>__MF_AsyncQI

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AsyncAddRef
; Description ...: IUnknown::AddRef of the asynchronous callback object (DllCallback, MF worker thread). Returns new
;                  reference count.
; Remarks .......: Parameters: $pThis - the object.
; ===============================================================================================================================
Func __MF_AsyncAddRef($pThis)
	Local $t = __MF_AsyncView($pThis)
	Local $r = DllStructGetData($t, "ref") + 1
	DllStructSetData($t, "ref", $r)
	Return $r
EndFunc   ;==>__MF_AsyncAddRef

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AsyncRelease
; Description ...: IUnknown::Release of the asynchronous callback object (DllCallback, MF worker thread). Returns new
;                  reference count.
; Remarks .......: The count is only decremented: the object memory belongs to AutoIt and is freed by __MF_AsyncDrop.
;                  Parameters: $pThis - the object.
; ===============================================================================================================================
Func __MF_AsyncRelease($pThis)
	Local $t = __MF_AsyncView($pThis)
	Local $r = DllStructGetData($t, "ref") - 1
	DllStructSetData($t, "ref", $r)
	Return $r
EndFunc   ;==>__MF_AsyncRelease

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AsyncOnRead
; Description ...: IMFSourceReaderCallback::OnReadSample of the asynchronous callback object (DllCallback, MF worker
;                  thread). Returns 0 (S_OK).
; Remarks .......: Takes a reference on the sample, stores the result in the native state of the slot and signals the
;                  Win32 event. It never touches AutoIt variables.
;                  Parameters: $pThis - the object; $iHR - status of the read; $iStream - actual stream index; $iFlags -
;                  stream flags; $iTs - timestamp in 100 ns units; $pSample - IMFSample pointer, or 0.
; ===============================================================================================================================
Func __MF_AsyncOnRead($pThis, $iHR, $iStream, $iFlags, $iTs, $pSample)
	Local $t = __MF_AsyncView($pThis)
	Local $iSlot = DllStructGetData($t, "slot") + 1
	If $pSample <> 0 Then DllCallAddress("uint:stdcall", __MF_Slot($pSample, 1), "ptr", $pSample) ; AddRef: the reader releases its own
	DllStructSetData($tMF_AsyncState, "hr", $iHR, $iSlot)
	DllStructSetData($tMF_AsyncState, "stream", $iStream, $iSlot)
	DllStructSetData($tMF_AsyncState, "flags", $iFlags, $iSlot)
	DllStructSetData($tMF_AsyncState, "ts", $iTs, $iSlot)
	DllStructSetData($tMF_AsyncState, "sample", $pSample, $iSlot)
	DllStructSetData($tMF_AsyncState, "calls", DllStructGetData($tMF_AsyncState, "calls", $iSlot) + 1, $iSlot)
	DllCall("kernel32.dll", "int", "SetEvent", "handle", DllStructGetData($t, "event"))
	Return 0
EndFunc   ;==>__MF_AsyncOnRead

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AsyncOnFlush
; Description ...: IMFSourceReaderCallback::OnFlush of the asynchronous callback object (DllCallback, MF worker thread).
;                  Returns 0 (S_OK).
; Remarks .......: Nothing to do.
;                  Parameters: $pThis - the object; $iStream - flushed stream index.
; ===============================================================================================================================
Func __MF_AsyncOnFlush($pThis, $iStream)
	#forceref $pThis, $iStream
	Return 0
EndFunc   ;==>__MF_AsyncOnFlush

; #INTERNAL_USE_ONLY# ===========================================================================================================
; Name ..........: __MF_AsyncOnEvent
; Description ...: IMFSourceReaderCallback::OnEvent of the asynchronous callback object (DllCallback, MF worker thread).
;                  Returns 0 (S_OK).
; Remarks .......: Nothing to do.
;                  Parameters: $pThis - the object; $iStream - stream index; $pEvent - IMFMediaEvent pointer.
; ===============================================================================================================================
Func __MF_AsyncOnEvent($pThis, $iStream, $pEvent)
	#forceref $pThis, $iStream, $pEvent
	Return 0
EndFunc   ;==>__MF_AsyncOnEvent
