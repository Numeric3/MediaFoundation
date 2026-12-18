#Region ; Ex_1_Image : one frame of a video, as BMP and PNG, at a second passed as a parameter
;
; Usage :
;   AutoIt3.exe Ex_1_Image.au3                            (uses the kit's test clip)
;   AutoIt3.exe Ex_1_Image.au3 C:\folder\my_video.mp4
;   AutoIt3.exe Ex_1_Image.au3 C:\folder\my_video.mp4 7.5
;   AutoIt3.exe Ex_1_Image.au3 C:\folder\my_video.mp4 7.5 -noBox
;
; -noBox : no dialog box, console output only (used by automated tests).
;
; What this example proves, in order:
;   1. open a media and read its stream table (the test clip has AUDIO as stream 0);
;   2. ask for the global duration (stream index 0xFFFFFFFF, not 0);
;   3. seek to a given second -- the reader returns the keyframe that PRECEDES it;
;   4. ask for RGB32: $MF_OPEN_ADVANCED_PROCESSING is needed at open time (measurement: the basic video
;      processor crashes intermittently on the synthetic clip, the advanced one is stable);
;   5. write a BMP and a PNG, with no external dependency.
;
; Exit code: 0 = frame written, 1 = failure (the message says where).
; Remark: OUTPUT paths are built with forward slashes. In AutoIt, "\t..." inside a
; string is a tab and "\s..." a space: a backslash path is destroyed before the system call.
#EndRegion

#include "../MediaFoundation.au3"

Global Const $fNoBox = StringInStr($CmdLineRaw, "-noBox") > 0

; main-body variables, declared here (the Local keyword at global scope is a style error Au3Check reports)
Global $eO = 0, $eF = 0, $aStreamInfo = 0

; positional ones, switch excepted: -noBox can slip anywhere in the line
Global $aArgs[2] = ["", ""]
Global $nArgs = 0
For $i = 1 To $CmdLine[0]
	If $CmdLine[$i] = "-noBox" Then ContinueLoop
	$nArgs += 1
	If $nArgs <= 2 Then $aArgs[$nArgs - 1] = $CmdLine[$i]
Next

Func Show($sText, $iIcon = 64)
	ConsoleWrite($sText & @CRLF)
	If Not $fNoBox Then MsgBox($iIcon, "Ex_1_Image - MediaFoundation.au3 " & _MF_Version(), $sText)
EndFunc   ;==>Show

Global Const $sVideo = ($nArgs >= 1) ? $aArgs[0] : (@ScriptDir & "/../media/synth.mp4")
Global Const $fSecond = ($nArgs >= 2) ? Number($aArgs[1]) : 1.0
Global Const $sBmp = @ScriptDir & "/ex1_image.bmp"
Global Const $sPng = @ScriptDir & "/ex1_image.png"

Global $iRC = 1
Global $hMF = 0

If Not FileExists($sVideo) Then
	Show("File not found: " & $sVideo, 16)
	Exit 1
EndIf

If Not _MF_Startup() Then
	Show("_MF_Startup a echoue : " & _MF_LastErrorText(), 16)
	Exit 1
EndIf

; $MF_OPEN_ADVANCED_PROCESSING: without video processing, the RGB32 request is refused with 0xC00D36B4
; (MF_E_INVALIDMEDIATYPE).
$hMF = _MF_Open($sVideo, $MF_OPEN_ADVANCED_PROCESSING)
If $hMF = 0 Then
	$eO = @error
	Show("Ouverture refusee (@error " & $eO & ") : " & _MF_LastErrorText(), 16)
	_MF_Shutdown()
	Exit 1
EndIf

; --- stream table ----------------------------------------------------------------------------------------------
Global $sReport = "File: " & $sVideo & @CRLF & @CRLF
Global $aTypes = _MF_StreamTypes($hMF)
If IsArray($aTypes) Then
	For $i = 0 To UBound($aTypes) - 1
		$aStreamInfo = _MF_StreamInfo($hMF, $i)
		If IsArray($aStreamInfo) Then
			$sReport &= "  stream " & $i & ": " & $aStreamInfo[0] & " " & $aStreamInfo[1]
			If $aStreamInfo[0] = "Video" Then $sReport &= " " & $aStreamInfo[2] & "x" & $aStreamInfo[3] & " a " & _
					Round($aStreamInfo[4] / ($aStreamInfo[5] ? $aStreamInfo[5] : 1), 3) & " i/s"
			$sReport &= @CRLF
		EndIf
	Next
EndIf
Global $fDuration = _MF_Duration($hMF)
$sReport &= @CRLF & "  duration: " & ($fDuration >= 0 ? Round($fDuration, 3) & " s" & @CRLF : "unreadable" & @CRLF)

; --- seek, then format, then read -------------------------------------------------------------------------------
Global $fTarget = $fSecond
If $fDuration > 0 And $fTarget > $fDuration Then $fTarget = $fDuration - 0.5
If Not _MF_Seek($hMF, $fTarget) Then
	$sReport &= "  seek " & $fTarget & " s refused (" & _MF_LastErrorText() & "): keeping position 0." & @CRLF
EndIf

If Not _MF_SetFormat($hMF, "RGB32", $MF_STREAM_FIRST_VIDEO) Then
	$eF = @error
	Show("_MF_SetFormat RGB32 refuse (@error " & $eF & ") : " & _MF_LastErrorText(), 16)
	_MF_Close($hMF)
	_MF_Shutdown()
	Exit 1
EndIf

Global $bRead = _MF_ReadSample($hMF, $MF_STREAM_FIRST_VIDEO)
Global $eRead = @error
If Not $bRead Then
	Show("_MF_ReadSample returned nothing (@error " & $eRead & "): " & _MF_LastErrorText(), 16)
	_MF_Close($hMF)
	_MF_Shutdown()
	Exit 1
EndIf

Global $aSample = _MF_SampleInfo($hMF)
$sReport &= @CRLF & "  requested: " & Round($fTarget, 3) & " s" & @CRLF
$sReport &= "  returned : timestamp " & Round($aSample[2] / 10000000, 3) & " s (the reader returns the preceding keyframe)" & @CRLF
$sReport &= "  format  : " & $aSample[4] & " " & $aSample[5] & "x" & $aSample[6] & _
		" stride " & $aSample[7] & " (" & $aSample[1] & " bytes)" & @CRLF

; --- writes ----------------------------------------------------------------------------------------------------
Global $bBmp = _MF_SaveBMP($hMF, $sBmp)
Global $eBmp = @error
Global $bPng = _MF_SavePNG($hMF, $sPng)
Global $ePng = @error
$sReport &= @CRLF
$sReport &= "  BMP: " & ($bBmp ? $sBmp & " (" & FileGetSize($sBmp) & " bytes)" : "failure @error " & $eBmp & ", Win32 " & _MF_LastWinError()) & @CRLF
$sReport &= "  PNG: " & ($bPng ? $sPng & " (" & FileGetSize($sPng) & " bytes)" : "failure @error " & $ePng) & @CRLF

_MF_Close($hMF)
_MF_Shutdown()

$iRC = ($bBmp Or $bPng) ? 0 : 1
Show($sReport, $iRC = 0 ? 64 : 48)
Exit $iRC
