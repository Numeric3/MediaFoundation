#Region ; Ex_8_CaptureGui : a capture window built on the cooperative API.
;
; Usage:
;   AutoIt3.exe Ex_8_CaptureGui.au3
;   AutoIt3.exe Ex_8_CaptureGui.au3 C:\Temp\clip.mp4 5
;   AutoIt3.exe Ex_8_CaptureGui.au3 C:\Temp\clip.mp4 5 -auto
;
; -auto : no interaction, no visible window: records the requested seconds with the
;         first camera and the first microphone, then exits (0 = saved, 1 = failure).
;
; What this example shows:
;   1. _MF_EnumDevices once, to fill the camera and microphone lists;
;   2. _MF_CaptureStart on the Record button, with the chosen devices;
;   3. _MF_CapturePoll on every pass of the message loop, so the window keeps
;      answering while the capture runs (progress, time, frame count);
;   4. _MF_CaptureCancel on Cancel or close: the partial file is discarded and any
;      previous destination file survives.
;
; Forward-slash paths: "\t..." and "\e..." inside an AutoIt string are escape characters.
#EndRegion

#include <GUIConstantsEx.au3>
#include <ComboConstants.au3>
#include "../MediaFoundation.au3"

Global Const $fAuto = StringInStr($CmdLineRaw, "-auto") > 0
Global $aArgs[2] = ["", ""], $nArgs = 0
For $i = 1 To $CmdLine[0]
	If $CmdLine[$i] = "-auto" Then ContinueLoop
	$nArgs += 1
	If $nArgs <= 2 Then $aArgs[$nArgs - 1] = $CmdLine[$i]
Next
Global Const $sOutput = ($nArgs >= 1) ? $aArgs[0] : (@ScriptDir & "/ex8_capture.mp4")
Global Const $fSeconds = ($nArgs >= 2) ? Number($aArgs[1]) : 5.0

If Not _MF_Startup() Then
	ConsoleWrite("Startup failed: " & _MF_LastErrorText() & @CRLF)
	Exit 1
EndIf

; --- devices: every camera and microphone, for the two lists --------------------------
Local $aDevices = _MF_EnumDevices($MF_DEVICE_ALL)
Local $aCamNames[1] = [""], $aCamIds[1] = [""], $aMicNames[1] = [""], $aMicIds[1] = [""]
Local $iCams = 0, $iMics = 0
If IsArray($aDevices) Then
	For $k = 0 To UBound($aDevices) - 1
		If $aDevices[$k][$MF_DEVICE_KIND] = "Video" Then
			$iCams += 1
			ReDim $aCamNames[$iCams]
			ReDim $aCamIds[$iCams]
			$aCamNames[$iCams - 1] = $aDevices[$k][$MF_DEVICE_NAME]
			$aCamIds[$iCams - 1] = $aDevices[$k][$MF_DEVICE_ID]
		ElseIf $aDevices[$k][$MF_DEVICE_KIND] = "Audio" Then
			$iMics += 1
			ReDim $aMicNames[$iMics]
			ReDim $aMicIds[$iMics]
			$aMicNames[$iMics - 1] = $aDevices[$k][$MF_DEVICE_NAME]
			$aMicIds[$iMics - 1] = $aDevices[$k][$MF_DEVICE_ID]
		EndIf
	Next
EndIf
If $iCams = 0 Then
	ConsoleWrite("No camera on this machine." & @CRLF)
	_MF_Shutdown()
	Exit 1
EndIf

; --- the window -----------------------------------------------------------------------
Global $g_hGui = GUICreate("MediaFoundation - capture", 580, 270)
GUICtrlCreateLabel("Camera", 14, 12, 100, 18)
Global $g_idCam = GUICtrlCreateCombo("", 120, 10, 440, 20, $CBS_DROPDOWNLIST)
GUICtrlSetData($g_idCam, _Join($aCamNames, "|"))
GUICtrlCreateLabel("Microphone", 14, 44, 100, 18)
Global $g_idMic = GUICtrlCreateCombo("", 120, 42, 440, 20, $CBS_DROPDOWNLIST)
GUICtrlSetData($g_idMic, "No microphone|" & _Join($aMicNames, "|"))
Global $g_idStatus = GUICtrlCreateLabel("Ready. Output: " & $sOutput, 14, 80, 550, 20)
Global $g_idTime = GUICtrlCreateLabel("", 14, 108, 550, 20)
Global $g_idProgress = GUICtrlCreateProgress(14, 140, 550, 18)
Global $g_idRecord = GUICtrlCreateButton("Record " & $fSeconds & " s", 14, 210, 150, 30)
Global $g_idCancel = GUICtrlCreateButton("Cancel", 176, 210, 150, 30)
GUICtrlSetState($g_idCancel, $GUI_DISABLE)
If Not $fAuto Then GUISetState(@SW_SHOW, $g_hGui)

Global $g_hCapture = 0
If $fAuto Then GUICtrlSetData($g_idCam, $aCamNames[0])
If $fAuto Then GUICtrlSetData($g_idMic, $iMics > 0 ? $aMicNames[0] : "No microphone")

; _Join: "a|b|c" from an array, the separator the combo boxes expect.
Func _Join($a, $sSep)
	Local $s = ""
	For $i = 0 To UBound($a) - 1
		If $i > 0 Then $s &= $sSep
		$s &= $a[$i]
	Next
	Return $s
EndFunc

; _IndexOf: position of a text in an array, -1 when absent.
Func _IndexOf($a, $sText)
	For $i = 0 To UBound($a) - 1
		If $a[$i] = $sText Then Return $i
	Next
	Return -1
EndFunc

Func StartCapture()
	If $g_hCapture Then Return
	Local $iCam = _IndexOf($aCamNames, GUICtrlRead($g_idCam))
	If $iCam < 0 Then
		GUICtrlSetData($g_idStatus, "Choose a camera first.")
		Return
	EndIf
	Local $iMic = _IndexOf($aMicNames, GUICtrlRead($g_idMic))
	Local $sMic = $iMic >= 0 ? $aMicIds[$iMic] : ""
	$g_hCapture = _MF_CaptureStart($aCamIds[$iCam], $sOutput, $fSeconds, $sMic)
	If $g_hCapture = 0 Then
		GUICtrlSetData($g_idStatus, "Capture could not start: " & _MF_LastErrorText())
		ConsoleWrite("Capture could not start: @error=" & @error & " HRESULT=0x" & Hex(@extended, 8) & @CRLF)
		Return
	EndIf
	GUICtrlSetState($g_idRecord, $GUI_DISABLE)
	GUICtrlSetState($g_idCancel, $GUI_ENABLE)
	GUICtrlSetData($g_idStatus, "Recording...")
EndFunc

Func StepCapture()
	If Not $g_hCapture Then Return
	Local $a = _MF_CapturePoll($g_hCapture)
	If Not IsArray($a) Then
		$g_hCapture = 0
		GUICtrlSetData($g_idStatus, "Capture lost: " & _MF_LastErrorText())
		GUICtrlSetState($g_idRecord, $GUI_ENABLE)
		GUICtrlSetState($g_idCancel, $GUI_DISABLE)
		Return
	EndIf
	GUICtrlSetData($g_idTime, "Recorded " & Round($a[$MF_CAPTURE_SECONDS], 2) & " s, " & $a[$MF_CAPTURE_FRAMES] & " video frames")
	GUICtrlSetData($g_idProgress, Int(100 * $a[$MF_CAPTURE_SECONDS] / $fSeconds))
	If $a[$MF_CAPTURE_STATE] <> $MF_CAPTURE_RUNNING Then
		Local $bDone = ($a[$MF_CAPTURE_STATE] = $MF_CAPTURE_DONE)
		$g_hCapture = 0
		GUICtrlSetState($g_idRecord, $GUI_ENABLE)
		GUICtrlSetState($g_idCancel, $GUI_DISABLE)
		If $bDone Then
			GUICtrlSetData($g_idStatus, "Saved: " & $sOutput & " (" & FileGetSize($sOutput) & " bytes)")
			ConsoleWrite("Saved: " & $sOutput & " (" & FileGetSize($sOutput) & " bytes)" & @CRLF)
		Else
			GUICtrlSetData($g_idStatus, "Capture failed: " & _MF_ErrorText($a[$MF_CAPTURE_HRESULT]))
			ConsoleWrite("Capture failed: @error=" & $a[$MF_CAPTURE_ERROR] & " HRESULT=0x" & Hex($a[$MF_CAPTURE_HRESULT], 8) & @CRLF)
		EndIf
	EndIf
EndFunc

Func CancelCapture()
	If Not $g_hCapture Then Return
	_MF_CaptureCancel($g_hCapture)
	$g_hCapture = 0
	GUICtrlSetData($g_idStatus, "Cancelled; the previous file, if any, is untouched.")
	GUICtrlSetData($g_idTime, "")
	GUICtrlSetData($g_idProgress, 0)
	GUICtrlSetState($g_idRecord, $GUI_ENABLE)
	GUICtrlSetState($g_idCancel, $GUI_DISABLE)
EndFunc

If $fAuto Then StartCapture()

While 1
	Switch GUIGetMsg()
		Case $GUI_EVENT_CLOSE
			CancelCapture()
			ExitLoop
		Case $g_idRecord
			StartCapture()
		Case $g_idCancel
			CancelCapture()
			If $fAuto Then ExitLoop
	EndSwitch
	StepCapture()
	If $fAuto And $g_hCapture = 0 Then ExitLoop
WEnd

GUIDelete($g_hGui)
_MF_Shutdown()
If $fAuto Then Exit(FileExists($sOutput) ? 0 : 1)
