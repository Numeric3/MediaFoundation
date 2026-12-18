#Region ; Ex_2_ContactSheet : 12 decoded thumbnails, recomposed into ONE BMP, without GDI+ and without dependency
;
; Usage:
;   AutoIt3.exe Ex_2_ContactSheet.au3
;   AutoIt3.exe Ex_2_ContactSheet.au3 C:\folder\my_video.mp4 ex2_sheet.bmp
;
; Goal of the example: show that the library is enough to compose an image, asking nothing from anyone.
;   - ONE seek to zero then SEQUENTIAL READING of the video stream up to 12 frames spread over the duration;
;     per-thumbnail seeking is unusable here: it lands on the preceding keyframe and the synthetic clip
;     contains only ONE (2 s, 50 frames);
;   - nearest-neighbor reduction (every Nth pixel, every Nth row) done by RtlMoveMemory of
;     3 bytes at a time: in a BGRA pixel, B G R are CONTIGUOUS, so one thumbnail = one copy per pixel;
;   - assembly of a 4 x 3 sheet in a single 2 MB memory buffer;
;   - 24-bit BMP written by hand: header set field by field, rows BOTTOM to TOP, row aligned on
;     4 bytes, written with FileOpen(16 + 2) = binary with overwrite.
;
; Exit codes: 0 = sheet written, 1 = failure.
; Forward-slash paths: "\t..." and "\e..." inside an AutoIt string are escape characters.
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
	If Not $fNoBox Then MsgBox($iIcon, "Ex_2_ContactSheet - MediaFoundation.au3 " & _MF_Version(), $sText)
EndFunc   ;==>Show

Global Const $iCOLS = 4
Global Const $iROWS = 3
Global Const $iThumb = 240 ; target side, in pixels, of a thumbnail
Global Const $iNB = $iCOLS * $iROWS

; --- BMP header laid out byte by byte: AutoIt aligns structures, a header is not improvised -------------
Func PutU16($t, $iByte, $iV)
	DllStructSetData($t, 1, BitAND($iV, 0xFF), $iByte + 1)
	DllStructSetData($t, 1, BitAND(BitShift($iV, 8), 0xFF), $iByte + 2)
EndFunc   ;==>PutU16

Func PutU32($t, $iByte, $iV)
	PutU16($t, $iByte, BitAND($iV, 0xFFFF))
	PutU16($t, $iByte + 2, BitAND(BitShift($iV, 16), 0xFFFF))
EndFunc   ;==>PutU32

; $pPixels: 3 bytes per pixel (B G R), rows TOP to BOTTOM. BMP wants the opposite.
Func WriteBMP24($sPath, $pPixels, $iW, $iH)
	Local $iRowBytes = $iW * 3
	Local $iPad = Mod(4 - Mod($iRowBytes, 4), 4) ; 960 x 3 = 2880: already aligned, $iPad = 0
	Local $iBody = ($iRowBytes + $iPad) * $iH
	Local $tHead = DllStructCreate("byte[54]")
	DllStructSetData($tHead, 1, 0x42, 1) ; B
	DllStructSetData($tHead, 1, 0x4D, 2) ; M
	PutU32($tHead, 2, 54 + $iBody)
	PutU32($tHead, 10, 54)
	PutU32($tHead, 14, 40) ; biSize
	PutU32($tHead, 18, $iW)
	PutU32($tHead, 22, $iH)
	PutU16($tHead, 26, 1) ; biPlanes
	PutU16($tHead, 28, 24) ; biBitCount
	PutU32($tHead, 34, $iBody)
	PutU32($tHead, 38, 2835) ; 72 dpi expressed in pixels/metre
	PutU32($tHead, 42, 2835)

	Local $hF = FileOpen($sPath, 16 + 2) ; binary + write with overwrite
	If $hF = -1 Then Return 0
	Local $bOk = (FileWrite($hF, DllStructGetData($tHead, 1)) <> 0)
	Local $tPadding = DllStructCreate("byte[" & ($iPad ? $iPad : 1) & "]")
	For $y = $iH - 1 To 0 Step -1
		If Not $bOk Then ExitLoop
		Local $tView = DllStructCreate("byte[" & $iRowBytes & "]", $pPixels + $y * $iRowBytes) ; view, not a copy
		If FileWrite($hF, DllStructGetData($tView, 1)) = 0 Then $bOk = False
		If $iPad Then FileWrite($hF, DllStructGetData($tPadding, 1))
	Next
	FileClose($hF)
	Return $bOk ? 1 : 0
EndFunc   ;==>WriteBMP24

Global Const $sVideo = ($nArgs >= 1) ? $aArgs[0] : (@ScriptDir & "/../media/synth.mp4")
Global Const $sOutput = ($nArgs >= 2) ? $aArgs[1] : (@ScriptDir & "/ex2_sheet.bmp")

If Not FileExists($sVideo) Then
	Show("File not found: " & $sVideo, 16)
	Exit 1
EndIf
If Not _MF_Startup() Then
	Show("_MF_Startup : " & _MF_LastErrorText(), 16)
	Exit 1
EndIf

Global $hMF = _MF_Open($sVideo, $MF_OPEN_ADVANCED_PROCESSING) ; RGB32 = mandatory attribute at creation
If $hMF = 0 Then
	$eO = @error
	Show("Ouverture refusee (@error " & $eO & ") : " & _MF_LastErrorText(), 16)
	_MF_Shutdown()
	Exit 1
EndIf
If Not _MF_SetFormat($hMF, "RGB32", $MF_STREAM_FIRST_VIDEO) Then
	$eF = @error
	Show("RGB32 refuse (@error " & $eF & ") : " & _MF_LastErrorText(), 16)
	_MF_Close($hMF)
	_MF_Shutdown()
	Exit 1
EndIf

Global $aInfo = _MF_CurrentInfo($hMF, $MF_STREAM_FIRST_VIDEO)
If Not IsArray($aInfo) Then
	Show("No current format: " & _MF_LastErrorText(), 16)
	_MF_Close($hMF)
	_MF_Shutdown()
	Exit 1
EndIf
Global $iSW = $aInfo[2]
Global $iSH = $aInfo[3]

; no reduction: an integer that fits the thumbnail, identical in width and height (no stretching)
Global $iStep = Int(($iSW < $iSH) ? $iSW / $iThumb : $iSH / $iThumb)
If $iStep < 1 Then $iStep = 1
Global $iSide = Int(($iSW < $iSH) ? $iSW / $iStep : $iSH / $iStep)

Global $iSheetW = $iSide * $iCOLS
Global $iSheetH = $iSide * $iROWS
Global $tSheet = DllStructCreate("byte[" & ($iSheetW * $iSheetH * 3) & "]")
Global $pSheet = DllStructGetPtr($tSheet)
Global $tSource = DllStructCreate("byte[" & ($iSW * $iSH * 4) & "]") ; 2 MB on the clip, one reused buffer
Global $fDuration = _MF_Duration($hMF)
If $fDuration <= 0 Then $fDuration = 10 ; file with no announced duration: fall back to 10 s

Global $sReport = "File: " & $sVideo & @CRLF
$sReport &= "Source: " & $iSW & "x" & $iSH & " RGB32, duration " & Round($fDuration, 3) & " s" & @CRLF
$sReport &= "Thumbnails: " & $iSide & " px side (one pixel every " & $iStep & "), sheet " & $iSheetW & "x" & $iSheetH & @CRLF & @CRLF

Global $iWritten = 0
Global $iCol = 0, $iRow = 0, $y = 0, $x = 0
Global $fT = 0, $fTs = 0, $pSrc = 0, $pLigneSrc = 0, $pLigneDest = 0
Global $iStride = 0, $nRead = 0, $nMax = 0
Global $aSample = 0, $bEnd = False, $bRead = 0, $eRead = 0

; ONE seek, to zero, then SEQUENTIAL reading: each sample is returned at its timestamp and kept
; as soon as it reaches the current thumbnail target. _MF_Seek is unfit here by nature: it lands on the
; KEYFRAME that PRECEDES, and the synthetic clip has only ONE (0.04 s) -- 12 regular
; seeks would return one frame only. A contact sheet is therefore built by reading the stream, not by jumping.
$nMax = Int($fDuration * 30) + 200 ; guard: even a file announced at 30 fps cannot exceed that count
If Not _MF_Seek($hMF, 0) Then $sReport &= "  seek 0 s refuse (" & _MF_LastErrorText() & ")" & @CRLF
While $iWritten < $iNB And $nRead < $nMax
	$fT = ($iWritten + 0.5) * $fDuration / $iNB ; target = center of the current thumbnail interval
	$bRead = _MF_ReadSample($hMF, $MF_STREAM_FIRST_VIDEO)
	$eRead = @error
	If Not $bRead Then
		$bEnd = ($eRead = $MF_ERR_EOF)
		$sReport &= "  read stopped at thumbnail " & ($iWritten + 1) & " (@error " & $eRead & _
				($bEnd ? ", fin de flux)" & @CRLF : ")" & @CRLF)
		ExitLoop
	EndIf
	$nRead += 1
	$aSample = _MF_SampleInfo($hMF)
	$fTs = $aSample[2] / 10000000
	If $fTs < $fT Then ContinueLoop ; frame too old for the current thumbnail: keep reading
	If _MF_CopySample($hMF, $tSource) = 0 Then
		$sReport &= "  vignette " & ($iWritten + 1) & " : copie impossible (@error " & @error & ")" & @CRLF
		ContinueLoop
	EndIf

	$iCol = Mod($iWritten, $iCOLS)
	$iRow = Int($iWritten / $iCOLS)
	$pSrc = DllStructGetPtr($tSource)
	$iStride = $aSample[7] ; 2880 on the clip -- we READ the stride, we do not assume 4 x width
	For $y = 0 To $iSide - 1
		$pLigneSrc = $pSrc + ($y * $iStep) * $iStride
		$pLigneDest = $pSheet + (($iRow * $iSide + $y) * $iSheetW + $iCol * $iSide) * 3
		For $x = 0 To $iSide - 1
			; B G R are contiguous in the source BGRA pixel: a 3-byte copy per pixel, zero intermediate
			DllCall("kernel32.dll", "none", "RtlMoveMemory", "ptr", $pLigneDest + $x * 3, _
					"ptr", $pLigneSrc + $x * $iStep * 4, "dword", 3)
		Next
	Next
	$iWritten += 1
	$sReport &= "  vignette " & StringFormat("%02d", $iWritten) & " : cible t=" & StringFormat("%6.2f", $fT) & _
			" s, frame returned at " & StringFormat("%6.2f", $fTs) & " s (" & $nRead & " frames read since the previous)" & @CRLF
	$nRead = 0
WEnd
If $iWritten < $iNB And Not $bEnd Then $sReport &= "  garde-fou $nMax = " & $nMax & " trames atteint" & @CRLF

Global $bWritten = WriteBMP24($sOutput, $pSheet, $iSheetW, $iSheetH)
$sReport &= @CRLF & $iWritten & " thumbnails decoded out of " & $iNB & @CRLF
$sReport &= "BMP: " & ($bWritten ? $sOutput & " (" & FileGetSize($sOutput) & " bytes, expected " & _
		(54 + $iSheetW * 3 * $iSheetH) & ")" : "WRITE FAILURE") & @CRLF

_MF_Close($hMF)
_MF_Shutdown()

Show($sReport, ($bWritten And $iWritten > 0) ? 64 : 48)
Exit ($bWritten And $iWritten > 0) ? 0 : 1
