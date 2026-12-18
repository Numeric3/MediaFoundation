#Region ; Ex_7_Capture : record a short clip from the camera (and the microphone when present).
;
; Usage:
;   AutoIt3.exe Ex_7_Capture.au3
;   AutoIt3.exe Ex_7_Capture.au3 C:\Temp\capture.mp4 3
;   AutoIt3.exe Ex_7_Capture.au3 C:\Temp\capture.mp4 3 -noBox
;
; -noBox : no dialog box, console output only (used by automated tests).
;
; What this example shows:
;   1. _MF_EnumDevices lists the cameras and microphones;
;   2. _MF_CaptureToMP4 records the first camera, with the first microphone, to MP4;
;   3. _MF_Probe reads the result back.
;
; Exit code: 0 = recorded (or no camera: nothing to record), 1 = failure.
; Forward-slash paths: "\t..." and "\e..." inside an AutoIt string are escape characters.
#EndRegion

#include "../MediaFoundation.au3"

Global Const $fNoBox = StringInStr($CmdLineRaw, "-noBox") > 0
Global $aArgs[2] = ["", ""], $nArgs = 0
For $i = 1 To $CmdLine[0]
	If $CmdLine[$i] = "-noBox" Then ContinueLoop
	$nArgs += 1
	If $nArgs <= 2 Then $aArgs[$nArgs - 1] = $CmdLine[$i]
Next
Global Const $sOutput = ($nArgs >= 1) ? $aArgs[0] : (@ScriptDir & "/ex7_capture.mp4")
Global Const $fSeconds = ($nArgs >= 2) ? Number($aArgs[1]) : 2.0

Func Show($sText, $iIcon = 64)
	ConsoleWrite($sText & @CRLF)
	If Not $fNoBox Then MsgBox($iIcon, "Ex_7_Capture - MediaFoundation.au3 " & _MF_Version(), $sText)
EndFunc   ;==>Show

Local $aDevices = _MF_EnumDevices($MF_DEVICE_ALL)
If Not IsArray($aDevices) Then
	Show("Device enumeration failed: " & _MF_LastErrorText(), 16)
	Exit 1
EndIf
Local $sVideo = "", $sAudio = ""
Local $sList = "Devices:" & @CRLF
For $i = 0 To UBound($aDevices) - 1
	$sList &= "  " & $aDevices[$i][$MF_DEVICE_KIND] & ": " & $aDevices[$i][$MF_DEVICE_NAME] & @CRLF
	If $aDevices[$i][$MF_DEVICE_KIND] = "Video" And $sVideo = "" Then $sVideo = $aDevices[$i][$MF_DEVICE_ID]
	If $aDevices[$i][$MF_DEVICE_KIND] = "Audio" And $sAudio = "" Then $sAudio = $aDevices[$i][$MF_DEVICE_ID]
Next
If $sVideo = "" Then
	Show($sList & "No camera: nothing to record.")
	Exit 0
EndIf

Local $bCapture = _MF_CaptureToMP4($sVideo, $sOutput, $fSeconds, $sAudio)
Local $eCapture = @error, $xCapture = @extended
If Not $bCapture Then
	Show($sList & "Capture failed: @error=" & $eCapture & " HRESULT=0x" & Hex($xCapture, 8), 16)
	Exit 1
EndIf

Local $aProbe = _MF_Probe($sOutput)
Local $sReport = $sList & @CRLF & "Recorded: " & FileGetSize($sOutput) & " bytes, " & _
		Round($aProbe[0][$MF_PROBE_DURATION], 3) & " s" & @CRLF
For $i = 1 To UBound($aProbe) - 1
	$sReport &= "  " & $aProbe[$i][$MF_PROBE_KIND] & ": " & $aProbe[$i][$MF_PROBE_SUBTYPE]
	If $aProbe[$i][$MF_PROBE_WIDTH] > 0 Then
		$sReport &= " " & $aProbe[$i][$MF_PROBE_WIDTH] & "x" & $aProbe[$i][$MF_PROBE_HEIGHT] & " @" & $aProbe[$i][$MF_PROBE_FPS] & " fps"
	EndIf
	If $aProbe[$i][$MF_PROBE_AUDIO_RATE] > 0 Then
		$sReport &= " " & $aProbe[$i][$MF_PROBE_AUDIO_CHANNELS] & " ch " & $aProbe[$i][$MF_PROBE_AUDIO_RATE] & " Hz"
	EndIf
	$sReport &= @CRLF
Next
Show($sReport, 64)
Exit 0
