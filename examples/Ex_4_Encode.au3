#Region ; Ex_4_Encode : build an H.264 + AAC MP4 with the writer, then read it back with the reader
;
; Usage:
;   AutoIt3.exe Ex_4_Encode.au3                              (2 s, 320x240, output ex4_encode.mp4)
;   AutoIt3.exe Ex_4_Encode.au3 C:\folder\output.mp4
;   AutoIt3.exe Ex_4_Encode.au3 C:\folder\output.mp4 5
;   AutoIt3.exe Ex_4_Encode.au3 C:\folder\output.mp4 5 -noBox
;
; -noBox : no dialog box, console output only (used by automated tests).
;
; What this example proves, in order:
;   1. _MF_WriterCreate opens an MP4 and returns a handle of the SAME table as the reader;
;   2. _MF_WriterAddVideo declares H.264 High as OUTPUT and RGB32 as INPUT (no external codec);
;   3. _MF_WriterAddAudio declares AAC as OUTPUT and 16-bit PCM as INPUT;
;   4. _MF_WriterWriteSample pushes RGB32 frames and PCM blocks; times are automatic (-1);
;   5. _MF_WriterStats re-reads what was REALLY accepted, before Finalize;
;   6. the file is closed, then REOPENED by the reader: duration, streams and formats must agree.
;
; Exit code: 0 = MP4 written and read back, 1 = failure (the message says where).
; Forward-slash paths: "\t..." and "\e..." inside an AutoIt string are escape characters.
#EndRegion

#include "../MediaFoundation.au3"

Global Const $fNoBox = StringInStr($CmdLineRaw, "-noBox") > 0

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
	If Not $fNoBox Then MsgBox($iIcon, "Ex_4_Encode - MediaFoundation.au3 " & _MF_Version(), $sText)
EndFunc   ;==>Show

Global Const $iWidth = 320
Global Const $iHeight = 240
Global Const $iFPS = 25
Global Const $iChannels = 1
Global Const $iFreq = 48000
Global Const $iBits = 16
Global Const $iSizeRGB = $iWidth * $iHeight * 4
Global Const $iSamples = 1024 ; per PCM block
Global Const $iSizePCM = $iSamples * $iChannels * $iBits / 8

Global Const $sOutput = ($nArgs >= 1) ? $aArgs[0] : (@ScriptDir & "/ex4_encode.mp4")
Global Const $fSeconds = ($nArgs >= 2) ? Number($aArgs[1]) : 2.0
If $fSeconds <= 0 Or $fSeconds > 120 Then
	Show("Invalid requested duration: " & $fSeconds & " s (expected: 0 < duration <= 120)", 16)
	Exit 1
EndIf

If Not _MF_Startup() Then
	Show("_MF_Startup failed: " & _MF_LastErrorText(), 16)
	Exit 1
EndIf

; --- 1. writer ----------------------------------------------------------------------------------------------------
Global $hW = _MF_WriterCreate($sOutput)
Global $eCreate = @error
If $hW = 0 Then
	Show("_MF_WriterCreate failed (@error " & $eCreate & "): " & _MF_LastErrorText(), 16)
	_MF_Shutdown()
	Exit 1
EndIf

; H.264 High, 800 kbit/s, RGB32 input. AddVideo returns the WRITER's stream index (0 here).
Global $iV = _MF_WriterAddVideo($hW, $iWidth, $iHeight, $iFPS, 1, 800000)
Global $eV = @error
If $iV < 0 Then
	Show("_MF_WriterAddVideo failed (@error " & $eV & "): " & _MF_LastErrorText(), 16)
	_MF_WriterClose($hW)
	_MF_Shutdown()
	Exit 1
EndIf

; AAC 96 kbit/s, PCM mono 48 kHz 16 bits input. The returned index is 1.
Global $iA = _MF_WriterAddAudio($hW, $iChannels, $iFreq, $iBits, 96000)
Global $eA = @error
If $iA < 0 Then
	Show("_MF_WriterAddAudio failed (@error " & $eA & "): " & _MF_LastErrorText(), 16)
	_MF_WriterClose($hW)
	_MF_Shutdown()
	Exit 1
EndIf

Global $bBegin = _MF_WriterBegin($hW)
Global $eBegin = @error
If Not $bBegin Then
	Show("_MF_WriterBegin failed (@error " & $eBegin & "): " & _MF_LastErrorText(), 16)
	_MF_WriterClose($hW)
	_MF_Shutdown()
	Exit 1
EndIf

; --- 2. audio: 440 Hz sine, blocks of 1024 samples ------------------------------------------------------
Global $tAudio = DllStructCreate("byte[" & $iSizePCM & "]")
Global $iBlocks = Int($fSeconds * $iFreq / $iSamples) + 1 ; +1: audio covers the video, never the opposite
For $c = 0 To $iBlocks - 1
	For $s = 0 To $iSamples - 1
		Local $t = ($c * $iSamples + $s) / $iFreq
		Local $v = Int(Sin(2 * 3.14159265358979 * 440 * $t) * 12000)
		DllStructSetData($tAudio, 1, BitAND($v, 0xFF), $s * 2 + 1)
		DllStructSetData($tAudio, 1, BitAND(BitShift($v, 8), 0xFF), $s * 2 + 2)
	Next
	If Not _MF_WriterWriteSample($hW, $iA, DllStructGetPtr($tAudio), $iSizePCM) Then
		Show("PCM write " & $c & " refused (@error " & @error & "): " & _MF_LastErrorText(), 16)
		_MF_WriterClose($hW)
		_MF_Shutdown()
		Exit 1
	EndIf
Next

; --- 3. video: sliding vertical bars, one row copied 240 times -----------------------------------------
Global $tFrame = DllStructCreate("byte[" & $iSizeRGB & "]")
Global $pFrame = DllStructGetPtr($tFrame)
Global $tRow = DllStructCreate("byte[" & ($iWidth * 4) & "]")
Global $iFrames = Int($fSeconds * $iFPS)
For $f = 0 To $iFrames - 1
	For $x = 0 To $iWidth - 1
		Local $v = BitAND($x + $f * 6, 255)
		Local $o = $x * 4
		DllStructSetData($tRow, 1, $v, $o + 1) ; B
		DllStructSetData($tRow, 1, 64, $o + 2) ; G
		DllStructSetData($tRow, 1, 255 - $v, $o + 3) ; R
		DllStructSetData($tRow, 1, 255, $o + 4) ; X
	Next
	For $y = 0 To $iHeight - 1
		DllCall("kernel32.dll", "none", "RtlMoveMemory", "ptr", $pFrame + $y * $iWidth * 4, _
				"ptr", DllStructGetPtr($tRow), "dword", $iWidth * 4)
	Next
	If Not _MF_WriterWriteSample($hW, $iV, $pFrame, $iSizeRGB) Then
		Show("RGB32 write " & $f & " refused (@error " & @error & "): " & _MF_LastErrorText(), 16)
		_MF_WriterClose($hW)
		_MF_Shutdown()
		Exit 1
	EndIf
Next

; --- 4. statistics BEFORE Finalize: what the writer really accepted -------------------------------------------
Global $aStats = _MF_WriterStats($hW)
Global $eStats = @error
Global $sReport = "File written: " & $sOutput & @CRLF
If IsArray($aStats) Then
	For $k = 0 To UBound($aStats) - 1
		$sReport &= "  " & $aStats[$k][$MF_STAT_KIND] & ": " & $aStats[$k][$MF_STAT_FRAMES] & " samples, " & _
				$aStats[$k][$MF_STAT_BYTES] & " bytes, " & Round($aStats[$k][$MF_STAT_SECONDS], 3) & " s (" & _
				$aStats[$k][$MF_STAT_DETAIL] & ")" & @CRLF
	Next
Else
	$sReport &= "  _MF_WriterStats failed (@error " & $eStats & ")" & @CRLF
EndIf

Global $bEnd = _MF_WriterFinalize($hW)
Global $eFin = @error
If Not $bEnd Then
	Show("_MF_WriterFinalize failed (@error " & $eFin & "): " & _MF_LastErrorText(), 16)
	_MF_WriterClose($hW)
	_MF_Shutdown()
	Exit 1
EndIf
_MF_WriterClose($hW)
Global $iSize = FileGetSize($sOutput)
$sReport &= "  file: " & $iSize & " bytes" & @CRLF

; --- 5. read back through the reader ------------------------------------------------------------------------------------
Global $hR = _MF_Open($sOutput, $MF_OPEN_ADVANCED_PROCESSING)
Global $eOpen = @error
If $hR = 0 Then
	Show($sReport & @CRLF & "Read-back refused (@error " & $eOpen & "): " & _MF_LastErrorText(), 16)
	_MF_Shutdown()
	Exit 1
EndIf

Global $aTypes = _MF_StreamTypes($hR)
Global $sTypes = ""
If IsArray($aTypes) Then
	For $i = 0 To UBound($aTypes) - 1
		$sTypes &= ($i ? ", " : "") & $aTypes[$i]
	Next
EndIf
Global $fDuration = _MF_Duration($hR)
Global $aVid = _MF_StreamInfo($hR, $MF_STREAM_FIRST_VIDEO)
$sReport &= @CRLF & "Read back:" & @CRLF
$sReport &= "  streams: " & $sTypes & @CRLF
If IsArray($aVid) Then
	$sReport &= "  video: " & $aVid[1] & " " & $aVid[2] & "x" & $aVid[3] & " " & $aVid[4] & "/" & $aVid[5] & " fps" & @CRLF
EndIf
$sReport &= "  duration: " & Round($fDuration, 3) & " s (requested " & $fSeconds & " s)" & @CRLF

_MF_Close($hR)
_MF_Shutdown()

Global $bOk = ($iSize > 1000) And ($fDuration > 0) And IsArray($aVid) And ($aVid[2] = $iWidth) And ($aVid[3] = $iHeight)
Show($sReport, $bOk ? 64 : 48)
Exit $bOk ? 0 : 1
