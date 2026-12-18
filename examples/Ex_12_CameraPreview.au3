#Region ; Ex_12_CameraPreview : live camera frames in an AutoIt GUI.
;
; Usage:
;   AutoIt3.exe Ex_12_CameraPreview.au3
;   AutoIt3.exe Ex_12_CameraPreview.au3 -cam "Integrated" -auto
;
; -cam NAME : use the first camera whose friendly name contains NAME (default: the first camera)
; -auto     : no interaction: closes itself after 3 s (used by the automated tests).
;             Exit code 0 = at least 20 frames displayed, 1 = failure, 2 = no camera.
;
; What this example shows:
;   1. _MF_EnumDevices / _MF_OpenDevice: a camera opened as a reader handle;
;   2. _MF_SetFormat("RGB32") and _MF_CurrentInfo: the exact frame size and stride;
;   3. a NON-blocking read loop: _MF_ReadSample returns a stream tick between frames,
;      which is not an error, so the GUI keeps answering;
;   4. the RGB32 pixels drawn with GDI (StretchDIBits, SRCCOPY): no copy of the frame,
;      no temporary file, the Media Foundation buffer is the source of the blit;
;   5. professional error handling: every failure is checked, reported with its @error,
;      its raw HRESULT and the last Media Foundation error, and the cleanup is guaranteed
;      by OnAutoItExitRegister (idempotent, whatever the exit path).
;
; Forward-slash paths: "\t..." and "\e..." inside an AutoIt string are escape characters.
#EndRegion

#include <GUIConstantsEx.au3>
#include <WindowsConstants.au3>
#include "../MediaFoundation.au3"

; --- command line ----------------------------------------------------------------------
Global Const $fAuto = StringInStr($CmdLineRaw, "-auto") > 0
Global $sCamFilter = ""
For $i = 1 To $CmdLine[0]
	If $CmdLine[$i] = "-cam" And $i < $CmdLine[0] Then $sCamFilter = $CmdLine[$i + 1]
Next

; --- state, released by Cleanup() whatever the exit path --------------------------------
Global $hCam = 0 ; device reader handle
Global $hGui = 0 ; main window
Global $hVideo = 0 ; child window that receives the frames
Global $idSnapshot = 0 ; Snapshot button
Global $idStatus = 0 ; status line
Global $bSnapshotAsked = False
Global $bCleaned = False

OnAutoItExitRegister("Cleanup")

; --- 1. library and camera ---------------------------------------------------------------
If Not _MF_Startup() Then Fail("Media Foundation could not start", @error, @extended)
Local $aDevices = _MF_EnumDevices($MF_DEVICE_VIDEO)
If Not IsArray($aDevices) Then Fail("The camera list could not be read", @error, @extended)

Local $sCamId = ""
If $sCamFilter <> "" Then
	$sCamId = _MF_FindDevice($sCamFilter, $MF_DEVICE_VIDEO)
	If $sCamId = "" Then Fail("No camera matches -cam """ & $sCamFilter & """", @error, 0)
Else
	For $k = 0 To UBound($aDevices) - 1
		If $aDevices[$k][$MF_DEVICE_KIND] = "Video" Then
			$sCamId = $aDevices[$k][$MF_DEVICE_ID]
			ExitLoop
		EndIf
	Next
EndIf
If $sCamId = "" Then
	ConsoleWrite("No camera on this machine: nothing to preview." & @CRLF)
	Exit 2 ; not a failure of the code: there is simply no camera
EndIf

; --- 2. open the reader, ask for RGB32 -----------------------------------------------------
$hCam = _MF_OpenDevice($sCamId, $MF_DEVICE_VIDEO)
If $hCam = 0 Then Fail("The camera could not be opened (busy, or blocked by the Windows privacy settings)", @error, @extended)
If Not _MF_SetFormat($hCam, "RGB32", 0) Then Fail("The camera refused the RGB32 output format", @error, @extended)
Local $aInfo = _MF_CurrentInfo($hCam, 0)
If Not IsArray($aInfo) Then Fail("The frame size of the camera could not be read", @error, @extended)
Global $iWidth = $aInfo[$MF_INFO_WIDTH], $iHeight = $aInfo[$MF_INFO_HEIGHT]
If $iWidth <= 0 Or $iHeight <= 0 Then Fail("The camera announced an invalid frame size (" & $iWidth & "x" & $iHeight & ")", $MF_ERR_FORMAT, 0)

; --- 3. the window ------------------------------------------------------------------------
$hGui = GUICreate("Camera preview - MediaFoundation.au3 " & _MF_Version(), $iWidth, $iHeight + 64, -1, -1, $WS_OVERLAPPEDWINDOW)
If $hGui = 0 Then Fail("The GUI could not be created", 0, 0)
; The frames go into a CHILD window: the controls below stay usable and the video area has a
; handle of its own, which is what GetDC needs for the blit.
$hVideo = GUICreate("", $iWidth, $iHeight, 0, 0, $WS_CHILD, -1, $hGui)
If $hVideo = 0 Then Fail("The video window could not be created", 0, 0)
$idSnapshot = GUICtrlCreateButton("Snapshot (PNG)", 8, $iHeight + 8, 120, 28)
$idStatus = GUICtrlCreateLabel("Starting...", 136, $iHeight + 14, $iWidth - 144, 18)
If Not $fAuto Then GUISetState(@SW_SHOW, $hGui)
GUISetState(@SW_SHOW, $hVideo)

; --- 4. the preview loop ------------------------------------------------------------------
; BITMAPINFOHEADER: 32 bpp, BI_RGB, bottom-up coordinates with a NEGATIVE height, which is
; exactly how Media Foundation hands RGB32 over (rows top to bottom). No palette.
Local $tBmi = DllStructCreate("dword biSize; long biWidth; long biHeight; word biPlanes; word biBitCount; " & _
		"dword biCompression; dword biSizeImage; long biXPelsPerMeter; long biYPelsPerMeter; dword biClrUsed; dword biClrImportant")
DllStructSetData($tBmi, "biSize", 40)
DllStructSetData($tBmi, "biWidth", $iWidth)
DllStructSetData($tBmi, "biHeight", -$iHeight) ; negative = top-down, the Media Foundation order
DllStructSetData($tBmi, "biPlanes", 1)
DllStructSetData($tBmi, "biBitCount", 32)
DllStructSetData($tBmi, "biCompression", 0) ; BI_RGB
DllStructSetData($tBmi, "biSizeImage", $iWidth * $iHeight * 4)

Global $iFrames = 0, $iShown = 0, $iDrawFails = 0, $hFps = TimerInit(), $hAuto = TimerInit(), $bRunning = True
Global $sFatal = ""
While $bRunning
	Switch GUIGetMsg()
		Case $GUI_EVENT_CLOSE
			$bRunning = False
		Case $idSnapshot
			$bSnapshotAsked = True
	EndSwitch

	; One non-blocking read per pass. Between two camera frames the reader answers a stream
	; tick (0 with $MF_ERR_EOF): that is the normal case, not an error.
	If _MF_ReadSample($hCam, 0) Then
		Local $aSample = _MF_SampleInfo($hCam)
		If IsArray($aSample) And $aSample[$MF_SAMPLE_SIZE] > 0 Then
			If Draw($aSample) Then
				$iDrawFails = 0
			Else
				$iDrawFails += 1
				If $iDrawFails > 30 Then
					$sFatal = "The frames can no longer be drawn (GetDC or StretchDIBits failed)"
					$bRunning = False
				EndIf
			EndIf
			$iShown += 1
			If $bSnapshotAsked Then
				$bSnapshotAsked = False
				Local $sShot = @ScriptDir & "/ex12_snapshot.png"
				If _MF_SavePNG($hCam, $sShot) Then
					GUICtrlSetData($idStatus, "Snapshot saved: " & $sShot)
				Else
					GUICtrlSetData($idStatus, "Snapshot failed: " & _MF_LastErrorText())
				EndIf
			EndIf
		EndIf
	Else
		Local $eRead = @error
		; $MF_ERR_EOF and $MF_ERR_NONE are the two "no frame yet" answers.
		If $eRead <> $MF_ERR_EOF And $eRead <> $MF_ERR_NONE Then
			$sFatal = "The camera read failed: " & _MF_LastErrorText()
			$bRunning = False
		EndIf
	EndIf

	; frames per second, once per second
	If TimerDiff($hFps) >= 1000 Then
		GUICtrlSetData($idStatus, Round($iShown * 1000 / TimerDiff($hFps), 1) & " fps - " & $iWidth & "x" & $iHeight & " - " & $iShown & " frames")
		$iFrames += $iShown
		$iShown = 0
		$hFps = TimerInit()
	EndIf

	If $fAuto And TimerDiff($hAuto) > 3000 Then $bRunning = False
	Sleep(10)
WEnd

; --- 5. outcome ---------------------------------------------------------------------------
If $sFatal <> "" Then Fail($sFatal, $MF_ERR_HRESULT, _MF_LastError())
If $fAuto Then
	Local $iTotal = $iFrames + $iShown
	ConsoleWrite("Camera preview: " & $iTotal & " frames in 3 s." & @CRLF)
	Local $iCode = $iTotal >= 20 ? 0 : 1
	Cleanup()
	Exit $iCode
EndIf
Cleanup()
Exit 0

; =========================================================================================
; Functions
; =========================================================================================

; Draw($aSample): one RGB32 frame into the video window, zero copy.
; Parameters: $aSample - array returned by _MF_SampleInfo.
Func Draw($aSample)
	Local $hDC = DllCall("user32.dll", "handle", "GetDC", "hwnd", $hVideo)
	If @error Or $hDC[0] = 0 Then Return SetError(1, 0, 0)
	Local $aBlit = DllCall("gdi32.dll", "int", "StretchDIBits", _
			"handle", $hDC[0], _
			"int", 0, "int", 0, "int", $iWidth, "int", $iHeight, _
			"int", 0, "int", 0, "int", $iWidth, "int", $iHeight, _
			"ptr", $aSample[$MF_SAMPLE_ADDR], _
			"ptr", DllStructGetPtr($tBmi), _
			"uint", 0, _ ; DIB_RGB_COLORS
			"dword", 0x00CC0020) ; SRCCOPY
	Local $iBlit = @error ? -1 : $aBlit[0]
	DllCall("user32.dll", "int", "ReleaseDC", "hwnd", $hVideo, "handle", $hDC[0])
	If $iBlit = 0 Then Return SetError(2, 0, 0)
	Return SetError(0, 0, 1)
EndFunc   ;==>Draw

; Fail($sWhat, $iError, $iExtended): reports a fatal error and exits 1.
; The message always carries @error, the raw HRESULT (when there is one) and the last Media
; Foundation error, so the failure is never ambiguous.
Func Fail($sWhat, $iError, $iExtended)
	Local $sMsg = $sWhat & @CRLF & @CRLF & "AutoIt @error = " & $iError
	If $iExtended <> 0 Then $sMsg &= @CRLF & "Raw HRESULT = 0x" & Hex($iExtended, 8) & " (" & _MF_ErrorText($iExtended) & ")"
	If _MF_LastError() <> 0 Then $sMsg &= @CRLF & "Last Media Foundation error: " & _MF_LastErrorText()
	ConsoleWrite("! " & $sMsg & @CRLF)
	If Not $fAuto Then MsgBox(16, "Ex_12_CameraPreview", $sMsg)
	Cleanup()
	Exit 1
EndFunc   ;==>Fail

; Cleanup(): releases the camera and Media Foundation, once, whatever the exit path.
; Idempotent: OnAutoItExitRegister calls it again after an explicit call, with no effect.
Func Cleanup()
	If $bCleaned Then Return
	$bCleaned = True
	If $hCam Then
		_MF_Close($hCam)
		$hCam = 0
	EndIf
	_MF_Shutdown()
EndFunc   ;==>Cleanup
