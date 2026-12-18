#Region ; Ex_9_CaptureExt : the 0.7.0 capture extensions on the first camera and microphone.
;
; Usage:
;   AutoIt3.exe Ex_9_CaptureExt.au3
;   AutoIt3.exe Ex_9_CaptureExt.au3 C:\Temp -noBox
;
; -noBox : no dialog box, console output only (used by automated tests).
;
; What this example shows:
;   1. _MF_FindDevice picks a device by a friendly-name substring;
;   2. _MF_CapturePhoto grabs one still frame (PNG);
;   3. _MF_RecordWAV records the microphone to PCM WAV;
;   4. _MF_CaptureToFile records the camera with an explicit frame rate and bitrate.
;
; Exit code: 0 = everything done (or no camera: nothing to do), 1 = failure.
; Forward-slash paths: "\t..." and "\e..." inside an AutoIt string are escape characters.
#EndRegion

#include "../MediaFoundation.au3"

Global Const $fNoBox = StringInStr($CmdLineRaw, "-noBox") > 0
Global $sFolder = @ScriptDir
For $i = 1 To $CmdLine[0]
	If $CmdLine[$i] <> "-noBox" Then $sFolder = $CmdLine[$i]
Next
Global Const $fSeconds = 2.0

Func Show($sText, $iIcon = 64)
	ConsoleWrite($sText & @CRLF)
	If Not $fNoBox Then MsgBox($iIcon, "Ex_9_CaptureExt - MediaFoundation.au3 " & _MF_Version(), $sText)
EndFunc   ;==>Show

_MF_Startup()
Local $sReport = "Devices:" & @CRLF
Local $aDevices = _MF_EnumDevices($MF_DEVICE_ALL)
If IsArray($aDevices) Then
	For $i = 0 To UBound($aDevices) - 1
		$sReport &= "  " & $aDevices[$i][$MF_DEVICE_KIND] & ": " & $aDevices[$i][$MF_DEVICE_NAME] & @CRLF
	Next
EndIf

; 1. by name instead of the symbolic link
Local $sCam = _MF_FindDevice("camera", $MF_DEVICE_VIDEO)
If $sCam = "" Then $sCam = _MF_FindDevice("integrated", $MF_DEVICE_VIDEO)
Local $sMic = _MF_FindDevice("micro", $MF_DEVICE_AUDIO)
$sReport &= @CRLF & "Found camera: " & ($sCam <> "" ? "yes" : "no") & ", microphone: " & ($sMic <> "" ? "yes" : "no") & @CRLF
If $sCam = "" Then
	Show($sReport & "No camera: nothing to capture.")
	_MF_Shutdown()
	Exit 0
EndIf

; 2. one still frame
Local $sPhoto = $sFolder & "/ex9_photo.png"
Local $bPhoto = _MF_CapturePhoto($sCam, $sPhoto)
$sReport &= "Photo: " & ($bPhoto ? FileGetSize($sPhoto) & " bytes" : "failed, error=" & @error) & @CRLF
Local $bAll = $bPhoto

; 3. microphone to WAV
If $sMic <> "" Then
	Local $sWav = $sFolder & "/ex9_mic.wav"
	Local $iWav = _MF_RecordWAV($sMic, $sWav, $fSeconds)
	$sReport &= "WAV: " & ($iWav > 0 ? $iWav & " PCM bytes" : "failed, error=" & @error) & @CRLF
	If $iWav <= 0 Then $bAll = 0
EndIf

; 4. camera clip with an explicit rate and bitrate
Local $sClip = $sFolder & "/ex9_clip.mp4"
Local $bClip = _MF_CaptureToFile($sCam, $sClip, $fSeconds, $sMic, -1, -1, 0, 15)
$sReport &= "Clip: " & ($bClip ? FileGetSize($sClip) & " bytes" : "failed, error=" & @error & " HRESULT=0x" & Hex(@extended, 8)) & @CRLF
If $bClip Then
	Local $aProbe = _MF_Probe($sClip)
	If IsArray($aProbe) Then
		$sReport &= "  probe: " & Round($aProbe[0][$MF_PROBE_DURATION], 3) & " s, " & (UBound($aProbe) - 1) & " stream(s)" & @CRLF
		For $i = 1 To UBound($aProbe) - 1
			$sReport &= "  " & $aProbe[$i][$MF_PROBE_KIND] & ": " & $aProbe[$i][$MF_PROBE_SUBTYPE]
			If $aProbe[$i][$MF_PROBE_WIDTH] > 0 Then $sReport &= " " & $aProbe[$i][$MF_PROBE_WIDTH] & "x" & $aProbe[$i][$MF_PROBE_HEIGHT] & " @" & $aProbe[$i][$MF_PROBE_FPS] & " fps"
			If $aProbe[$i][$MF_PROBE_AUDIO_RATE] > 0 Then $sReport &= " " & $aProbe[$i][$MF_PROBE_AUDIO_CHANNELS] & " ch " & $aProbe[$i][$MF_PROBE_AUDIO_RATE] & " Hz"
			$sReport &= @CRLF
		Next
	EndIf
Else
	$bAll = 0
EndIf

_MF_Shutdown()
Show($sReport, $bAll ? 64 : 16)
Exit $bAll ? 0 : 1
