#Region ; Ex_6_HighLevel : one call per job - probe, snapshot, extract audio, read attributes.
;
; Usage:
;   AutoIt3.exe Ex_6_HighLevel.au3
;   AutoIt3.exe Ex_6_HighLevel.au3 C:\folder\clip.mp4
;   AutoIt3.exe Ex_6_HighLevel.au3 C:\folder\clip.mp4 -noBox
;
; -noBox : no dialog box, console output only (used by automated tests).
;
; What this example shows:
;   1. _MF_Probe     - the structure of a file, without decoding anything;
;   2. _MF_Snapshot  - one frame at a second, as PNG;
;   3. _MF_ExtractAudio - the whole audio track, as WAV;
;   4. _MF_MediaTypeAttributes / _MF_GetPresentationAttribute - the attributes
;      Media Foundation announces, read one by one or enumerated.
;
; Exit code: 0 = everything written and read, 1 = failure (the message says where).
; Forward-slash paths: "\t..." and "\e..." inside an AutoIt string are escape characters.
#EndRegion

#include "../MediaFoundation.au3"

Global Const $fNoBox = StringInStr($CmdLineRaw, "-noBox") > 0
Global Const $sSource = ($CmdLine[0] >= 1 And $CmdLine[1] <> "-noBox") ? $CmdLine[1] : (@ScriptDir & "/../media/synth.mp4")

Func Show($sText, $iIcon = 64)
	ConsoleWrite($sText & @CRLF)
	If Not $fNoBox Then MsgBox($iIcon, "Ex_6_HighLevel - MediaFoundation.au3 " & _MF_Version(), $sText)
EndFunc   ;==>Show

; --- 1. Probe: structure only, nothing is decoded ----------------------------------------------
Local $aProbe = _MF_Probe($sSource)
If Not IsArray($aProbe) Then
	Show("Probe failed: " & _MF_LastErrorText(), 16)
	Exit 1
EndIf
Local $sReport = "Probe: " & $aProbe[0][$MF_PROBE_STREAMS] & " streams, " & _
		Round($aProbe[0][$MF_PROBE_DURATION], 3) & " s, " & $aProbe[0][$MF_PROBE_MIME] & _
		", " & $aProbe[0][$MF_PROBE_METADATA] & " metadata" & @CRLF
For $i = 1 To UBound($aProbe) - 1
	$sReport &= "  stream " & $aProbe[$i][$MF_PROBE_NAME] & ": " & $aProbe[$i][$MF_PROBE_KIND] & " " & $aProbe[$i][$MF_PROBE_SUBTYPE]
	If $aProbe[$i][$MF_PROBE_WIDTH] > 0 Then
		$sReport &= " " & $aProbe[$i][$MF_PROBE_WIDTH] & "x" & $aProbe[$i][$MF_PROBE_HEIGHT] & " @" & $aProbe[$i][$MF_PROBE_FPS] & " fps"
	EndIf
	If $aProbe[$i][$MF_PROBE_AUDIO_RATE] > 0 Then
		$sReport &= " " & $aProbe[$i][$MF_PROBE_AUDIO_CHANNELS] & " ch " & $aProbe[$i][$MF_PROBE_AUDIO_RATE] & " Hz " & _
				$aProbe[$i][$MF_PROBE_AUDIO_BITS] & " bits"
	EndIf
	$sReport &= @CRLF
Next

; --- 2. Snapshot at 1.0 s, PNG ----------------------------------------------------------------
Local $bSnap = _MF_Snapshot($sSource, 1.0, @ScriptDir & "/ex6_snapshot.png")
$sReport &= "Snapshot: " & $bSnap & " (" & FileGetSize(@ScriptDir & "/ex6_snapshot.png") & " bytes)" & @CRLF

; --- 3. Whole audio track ----------------------------------------------------------------------
Local $iPcm = _MF_ExtractAudio($sSource, @ScriptDir & "/ex6_audio.wav")
$sReport &= "Audio: " & $iPcm & " PCM bytes, WAV " & FileGetSize(@ScriptDir & "/ex6_audio.wav") & " bytes" & @CRLF

; --- 4. Attributes of the video type -----------------------------------------------------------
; The helpers above start and stop Media Foundation themselves, so open our own session here.
If Not _MF_Startup() Then
	Show($sReport & @CRLF & "Startup failed: " & _MF_LastErrorText(), 16)
	Exit 1
EndIf
Local $h = _MF_Open($sSource)
If $h = 0 Then
	Show($sReport & @CRLF & "Open failed: " & _MF_LastErrorText(), 16)
	_MF_Shutdown()
	Exit 1
EndIf
Local $aAttrs = _MF_MediaTypeAttributes($h, $MF_STREAM_FIRST_VIDEO)
$sReport &= "Video type attributes: " & (IsArray($aAttrs) ? UBound($aAttrs) : "failed") & @CRLF
; UINT64 attributes pack two 32-bit values: HI32 is the first, LO32 the second.
$sReport &= "  frame rate (HI32/LO32): " & _MF_MediaTypeAttribute($h, $sMF_MT_FRAME_RATE, $MF_STREAM_FIRST_VIDEO) & @CRLF
$sReport &= "  duration (100 ns): " & _MF_GetPresentationAttribute($h, $sMF_PD_DURATION) & @CRLF
_MF_Close($h)
_MF_Shutdown()

Local $bOk = ($bSnap = 1) And ($iPcm > 0) And IsArray($aAttrs) And (UBound($aProbe) = 3)
Show($sReport, $bOk ? 64 : 48)
Exit $bOk ? 0 : 1
