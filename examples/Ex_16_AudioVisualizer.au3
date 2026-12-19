#Region ; Ex_16_AudioVisualizer : a spectrum visualizer driven by the audio of a media file.
;
; Usage:
;   AutoIt3.exe Ex_16_AudioVisualizer.au3
;   AutoIt3.exe Ex_16_AudioVisualizer.au3 C:\Temp\song.mp4 -auto
;
; -auto : exits when the audio ends (or after 5 s), code 0 when frames were drawn and
;         the spectrum was analysed at least once.
;
; What this example shows:
;   1. _MF_Open + _MF_SetPCM: the audio track as 16-bit PCM, read at the pace of the
;      playback - an audio-only _MF_PlayOpen session plays the sound;
;   2. a 256-point FFT written in AutoIt turns the samples into 8 band energies;
;   3. the bands drive particles (a small physics: gravity, damping, life) and an
;      animated L-System fractal, drawn with GDI into a double-buffered DIB;
;
; The particle and fractal ideas come from the GamesData projects (Physik Engine,
; L-System Fractals) rewritten from scratch, and the drawing uses the same DIB path
; as the MediaFoundation software renderer.
;
; Forward-slash paths: "\t..." and "\e..." inside an AutoIt string are escape characters.
#EndRegion

#include <GUIConstantsEx.au3>
#include <WindowsConstants.au3>
#include "../MediaFoundation.au3"

Global Const $iVW = 900, $iVH = 520
Global Const $iFFT = 256
Global Const $iMaxParts = 150
Global Const $fAuto = StringInStr($CmdLineRaw, "-auto") > 0

Global $sFile = @ScriptDir & "/../media/synth.mp4"
For $i = 1 To $CmdLine[0]
	If $CmdLine[$i] <> "-auto" Then $sFile = $CmdLine[$i]
Next
If Not FileExists($sFile) Then
	ConsoleWrite("file not found: " & $sFile & @CRLF)
	Exit 1
EndIf

; --- state ----------------------------------------------------------------------------------
Global $hGui, $hCanvas, $hMemDC, $hDIB, $pBits, $hDC
Global $aBrush[8], $hBrushBg, $hBrushBar, $hPenFrac, $hFont
Global $aRe[$iFFT], $aIm[$iFFT], $aHann[$iFFT], $aBands[8] = [0, 0, 0, 0, 0, 0, 0, 0], $aBandsPeak[8] = [0, 0, 0, 0, 0, 0, 0, 0]
Global $aPX[$iMaxParts], $aPY[$iMaxParts], $aVX[$iMaxParts], $aVY[$iMaxParts], $aPC[$iMaxParts], $aPL[$iMaxParts]
Global $iParts = 0
Global $aFrac[257][2], $iFracPts = 0, $tFracDraw
Global $fFracAngle = 0
Global $iFrames = 0, $bAnalysed = False

Main()
Exit 0

Func Main()
	_MF_Startup()
	$hGui = GUICreate("Ex_16 - audio visualizer " & _MF_Version(), $iVW, $iVH + 28, -1, -1, $WS_CAPTION)
	$hCanvas = GUICreate("", $iVW, $iVH, 0, 0, $WS_CHILD, -1, $hGui)
	Global $idInfo = GUICtrlCreateLabel("starting...", 8, $iVH + 6, $iVW - 16, 18)
	GUISetState(@SW_SHOW, $hGui)
	GUISetState(@SW_SHOW, $hCanvas)
	If Not CreateCanvas() Then Exit 1
	MakePalette()
	MakeFractal()
	For $k = 0 To $iFFT - 1 ; the Hann window never changes: compute it once
		$aHann[$k] = 0.5 - 0.5 * Cos(2 * 3.14159265358979 * $k / ($iFFT - 1))
	Next

	; the reader gives the audio as PCM, the session plays it
	Global $hRead = _MF_Open($sFile, $MF_OPEN_ADVANCED_PROCESSING)
	If $hRead = 0 Then Exit 1
	If Not _MF_SetPCM($hRead, $MF_STREAM_FIRST_AUDIO, 16) Then
		GUICtrlSetData($idInfo, "No audio track in this file: the visualizer needs one.")
		Sleep(2000)
		Exit 1
	EndIf
	Global $iSlot = __MF_Lookup($hRead, $MF_KIND_READER)
	Global $iRate = $aMF_Handle[$iSlot][$MF_H_RATE], $iCh = $aMF_Handle[$iSlot][$MF_H_CHANNELS], $iBlock = $aMF_Handle[$iSlot][$MF_H_STRIDE]
	If $iRate <= 0 Or $iBlock <= 0 Then Exit 1
	Global $hPlay = _MF_PlayOpen($hGui, $sFile, $MF_PLAY_NONE, -1)
	If $hPlay Then _MF_PlayStart($hPlay)

	Global $hTimer = TimerInit(), $iConsumed = 0, $fElapsed = 0
	Global $bEnd = False
	While True
		Switch GUIGetMsg()
			Case $GUI_EVENT_CLOSE
				ExitLoop
		EndSwitch
		$fElapsed = TimerDiff($hTimer) / 1000
		; read exactly the audio that should have played by now: the picture follows the sound
		Local $iWant = Int($fElapsed * $iRate), $iLoops = 0, $aLatest = 0
		While $iConsumed < $iWant And $iLoops < 4
			If Not _MF_ReadSample($hRead) Then
				$bEnd = True
				ExitLoop
			EndIf
			Local $aS = _MF_SampleInfo($hRead)
			If IsArray($aS) And $aS[$MF_SAMPLE_SIZE] > 0 Then
				$aLatest = $aS ; the last sample stays locked until the next read
				$iConsumed += $aS[$MF_SAMPLE_SIZE] / $iBlock
			EndIf
			$iLoops += 1
		WEnd
		; the audio session tells when the media really ends: the reader then keeps
		; answering stream ticks (no sample), which used to block the loop
		If $hPlay Then
			Local $aPlay = _MF_PlayState($hPlay)
			If IsArray($aPlay) And $aPlay[$MF_PS_DONE] Then $bEnd = True
		EndIf
		If IsArray($aLatest) Then Analyse($aLatest[$MF_SAMPLE_ADDR], $aLatest[$MF_SAMPLE_SIZE], $iBlock, $iCh)
		UpdateParticles()
		DrawFrame()
		$iFrames += 1
		GUICtrlSetData($idInfo, $sFile & "   " & Round($fElapsed, 1) & " s   " & $iFrames & " frames   bands: " & BandText())
		If $bEnd Or ($fAuto And $fElapsed > 5) Then ExitLoop
		Sleep(5)
	WEnd
	If $hPlay Then _MF_PlayClose($hPlay)
	_MF_Close($hRead)
	ReleaseCanvas()
	GUIDelete($hGui)
	_MF_Shutdown()
	Local $iCode = ($iFrames > 0 And $bAnalysed) ? 0 : 1
	Exit $iCode
EndFunc   ;==>Main

; --- audio analysis: a 256-point FFT on the newest block, 8 log bands -------------------------
Func Analyse($pData, $iSize, $iBlock, $iChannels)
	Local $iFrames = Int($iSize / $iBlock)
	If $iFrames < $iFFT Then Return
	; the last 256 frames, first channel, as mono floats
	Local $tBytes = DllStructCreate("short[" & ($iFrames * $iChannels) & "]", $pData)
	If @error Then Return
	Local $iStart = $iFrames - $iFFT
	For $k = 0 To $iFFT - 1
		Local $iVal = DllStructGetData($tBytes, 1, ($iStart + $k) * $iChannels + 1)
		$aRe[$k] = ($iVal / 32768) * $aHann[$k]
		$aIm[$k] = 0
	Next
	Fft()
	; 8 log bands over the useful bins (1 to 48: about 80 Hz to 8 kHz at 44 kHz)
	Local $aEdges[9] = [1, 2, 3, 5, 8, 12, 20, 32, 48]
	For $b = 0 To 7
		Local $fSum = 0, $n = 0
		For $k = $aEdges[$b] To $aEdges[$b + 1] - 1
			$fSum += Sqrt($aRe[$k] * $aRe[$k] + $aIm[$k] * $aIm[$k])
			$n += 1
		Next
		Local $fVal = $n > 0 ? $fSum / $n : 0
		; smoothing: fast attack, slow decay, normalised to 0..1
		$fVal = $fVal * 6
		If $fVal > 1 Then $fVal = 1
		If $fVal > $aBands[$b] Then
			$aBands[$b] = $fVal
		Else
			$aBands[$b] = $aBands[$b] * 0.82 + $fVal * 0.18
		EndIf
		If $aBands[$b] > $aBandsPeak[$b] Then $aBandsPeak[$b] = $aBands[$b]
	Next
	If $aBands[0] + $aBands[3] + $aBands[7] > 0.01 Then $bAnalysed = True
EndFunc   ;==>Analyse

; in-place iterative radix-2 FFT
Func Fft()
	Local $n = $iFFT, $j = 0, $iTmp, $t
	For $i = 0 To $n - 2
		If $i < $j Then
			$t = $aRe[$i]
			$aRe[$i] = $aRe[$j]
			$aRe[$j] = $t
			$t = $aIm[$i]
			$aIm[$i] = $aIm[$j]
			$aIm[$j] = $t
		EndIf
		Local $m = Int($n / 2)
		While $j >= $m And $m >= 1
			$j -= $m
			$m = Int($m / 2)
		WEnd
		$j += $m
	Next
	Local $len = 2
	While $len <= $n
		Local $fAng = -2 * 3.14159265358979 / $len
		Local $wRe = Cos($fAng), $wIm = Sin($fAng)
		For $i = 0 To $n - 1 Step $len
			Local $uRe = 1, $uIm = 0
			For $k = 0 To Int($len / 2) - 1
				Local $a = $i + $k, $b = $a + Int($len / 2)
				Local $vRe = $aRe[$b] * $uRe - $aIm[$b] * $uIm
				Local $vIm = $aRe[$b] * $uIm + $aIm[$b] * $uRe
				$aRe[$b] = $aRe[$a] - $vRe
				$aIm[$b] = $aIm[$a] - $vIm
				$aRe[$a] += $vRe
				$aIm[$a] += $vIm
				$t = $uRe * $wRe - $uIm * $wIm
				$uIm = $uRe * $wIm + $uIm * $wRe
				$uRe = $t
			Next
		Next
		$len *= 2
	WEnd
EndFunc   ;==>Fft

Func BandText()
	Local $s = ""
	For $b = 0 To 7
		$s &= $aBands[$b] > 0.66 ? "#" : ($aBands[$b] > 0.33 ? "+" : ".")
	Next
	Return $s
EndFunc   ;==>BandText

; --- physics particles ------------------------------------------------------------------------
Func UpdateParticles()
	Local $iSpawn = 1 + Int($aBands[0] * 8)
	For $k = 1 To $iSpawn
		If $iParts >= $iMaxParts Then ExitLoop
		$iParts += 1
		$aPX[$iParts - 1] = Random($iVW / 2 - 30, $iVW / 2 + 30, 1)
		$aPY[$iParts - 1] = $iVH - 60
		$aVX[$iParts - 1] = Random(-4, 4) * (0.4 + $aBands[3])
		$aVY[$iParts - 1] = -Random(2, 7) * (0.5 + $aBands[0])
		$aPC[$iParts - 1] = Random(0, 7, 1)
		$aPL[$iParts - 1] = Random(40, 90, 1)
	Next
	For $k = 0 To $iParts - 1
		$aVY[$k] += 0.12 ; gravity
		$aVX[$k] *= 0.992 ; damping
		$aVY[$k] *= 0.992
		$aPX[$k] += $aVX[$k]
		$aPY[$k] += $aVY[$k]
		$aPL[$k] -= 1
	Next
	; compact the dead ones
	Local $n = 0
	For $k = 0 To $iParts - 1
		If $aPL[$k] > 0 And $aPY[$k] < $iVH Then
			$aPX[$n] = $aPX[$k]
			$aPY[$n] = $aPY[$k]
			$aVX[$n] = $aVX[$k]
			$aVY[$n] = $aVY[$k]
			$aPC[$n] = $aPC[$k]
			$aPL[$n] = $aPL[$k]
			$n += 1
		EndIf
	Next
	$iParts = $n
EndFunc   ;==>UpdateParticles

; --- drawing ------------------------------------------------------------------------------------
Func DrawFrame()
	; background
	Local $tAll = DllStructCreate("long left; long top; long right; long bottom")
	DllStructSetData($tAll, "right", $iVW)
	DllStructSetData($tAll, "bottom", $iVH)
	Local $hOld = DllCall("gdi32.dll", "handle", "SelectObject", "handle", $hMemDC, "handle", $hBrushBg)[0]
	DllCall("user32.dll", "int", "FillRect", "handle", $hMemDC, "ptr", DllStructGetPtr($tAll), "handle", $hBrushBg)
	DllCall("gdi32.dll", "handle", "SelectObject", "handle", $hMemDC, "handle", $hOld)

	; the L-System fractal, rotated and scaled by the middle bands
	$fFracAngle += 0.004 + $aBands[4] * 0.02
	Local $fScale = 0.8 + $aBands[2] * 0.8
	Local $fCos = Cos($fFracAngle), $fSin = Sin($fFracAngle)
	Local $fCx = $iVW * 0.5, $fCy = $iVH * 0.42
	For $k = 0 To $iFracPts - 1
		Local $x = $aFrac[$k][0] * $fScale, $y = $aFrac[$k][1] * $fScale
		DllStructSetData($tFracDraw, 1, Int($fCx + $x * $fCos - $y * $fSin), $k * 2 + 1)
		DllStructSetData($tFracDraw, 1, Int($fCy + $x * $fSin + $y * $fCos), $k * 2 + 2)
	Next
	$hOld = DllCall("gdi32.dll", "handle", "SelectObject", "handle", $hMemDC, "handle", $hPenFrac)[0]
	DllCall("gdi32.dll", "bool", "Polyline", "handle", $hMemDC, "ptr", DllStructGetPtr($tFracDraw), "int", $iFracPts)
	DllCall("gdi32.dll", "handle", "SelectObject", "handle", $hMemDC, "handle", $hOld)

	; the particles
	For $c = 0 To 7 ; one brush selection per colour, then its particles
		Local $bAny = False
		For $k = 0 To $iParts - 1
			If $aPC[$k] <> $c Then ContinueLoop
			If Not $bAny Then
				$hOld = DllCall("gdi32.dll", "handle", "SelectObject", "handle", $hMemDC, "handle", $aBrush[$c])[0]
				$bAny = True
			EndIf
			Local $iR = 2 + Int($aBands[$c] * 5)
			DllCall("gdi32.dll", "bool", "Ellipse", "handle", $hMemDC, "int", $aPX[$k] - $iR, "int", $aPY[$k] - $iR, "int", $aPX[$k] + $iR, "int", $aPY[$k] + $iR)
		Next
		If $bAny Then DllCall("gdi32.dll", "handle", "SelectObject", "handle", $hMemDC, "handle", $hOld)
	Next

	; the 8 band bars at the bottom
	Local $iBW = Int(($iVW - 20) / 8)
	For $b = 0 To 7
		Local $iH = Int($aBands[$b] * 120)
		Local $tBar = DllStructCreate("long left; long top; long right; long bottom")
		DllStructSetData($tBar, "left", 10 + $b * $iBW)
		DllStructSetData($tBar, "top", $iVH - 10 - $iH)
		DllStructSetData($tBar, "right", 10 + $b * $iBW + $iBW - 6)
		DllStructSetData($tBar, "bottom", $iVH - 10)
		DllCall("user32.dll", "int", "FillRect", "handle", $hMemDC, "ptr", DllStructGetPtr($tBar), "handle", $aBrush[$b])
	Next

	; present
	DllCall("gdi32.dll", "bool", "BitBlt", "handle", $hDC, "int", 0, "int", 0, "int", $iVW, "int", $iVH, "handle", $hMemDC, "int", 0, "int", 0, "dword", 0x00CC0020)
EndFunc   ;==>DrawFrame

Func MakeFractal()
	; a dragon curve, depth 8 -> 256 segments, cached as unit points
	Local $s = "FX"
	For $d = 1 To 8
		Local $o = ""
		For $k = 1 To StringLen($s)
			Local $c = StringMid($s, $k, 1)
			Switch $c
				Case "X"
					$o &= "X+YF+"
				Case "Y"
					$o &= "-FX-Y"
				Case Else
					$o &= $c
			EndSwitch
		Next
		$s = $o
	Next
	Local $fX = 0, $fY = 0, $fAng = 0, $i = 0
	$aFrac[0][0] = 0
	$aFrac[0][1] = 0
	For $k = 1 To StringLen($s)
		Local $c = StringMid($s, $k, 1)
		If $c = "F" Then
			$fX += Cos($fAng)
			$fY += Sin($fAng)
			$i += 1
			If $i > 256 Then ExitLoop
			$aFrac[$i][0] = $fX
			$aFrac[$i][1] = $fY
		ElseIf $c = "+" Then
			$fAng += 3.14159265358979 / 2
		ElseIf $c = "-" Then
			$fAng -= 3.14159265358979 / 2
		EndIf
	Next
	$iFracPts = $i + 1
	; centre the points
	Local $fMinX = 1e9, $fMaxX = -1e9, $fMinY = 1e9, $fMaxY = -1e9
	For $k = 0 To $iFracPts - 1
		If $aFrac[$k][0] < $fMinX Then $fMinX = $aFrac[$k][0]
		If $aFrac[$k][0] > $fMaxX Then $fMaxX = $aFrac[$k][0]
		If $aFrac[$k][1] < $fMinY Then $fMinY = $aFrac[$k][1]
		If $aFrac[$k][1] > $fMaxY Then $fMaxY = $aFrac[$k][1]
	Next
	Local $fCx = ($fMinX + $fMaxX) / 2, $fCy = ($fMinY + $fMaxY) / 2
	Local $fMax = $fMaxX - $fMinX
	If $fMaxY - $fMinY > $fMax Then $fMax = $fMaxY - $fMinY
	If $fMax <= 0 Then $fMax = 1
	For $k = 0 To $iFracPts - 1
		$aFrac[$k][0] = ($aFrac[$k][0] - $fCx) / $fMax * 320
		$aFrac[$k][1] = ($aFrac[$k][1] - $fCy) / $fMax * 320
	Next
	$tFracDraw = DllStructCreate("long[" & ($iFracPts * 2) & "]")
EndFunc   ;==>MakeFractal

Func MakePalette()
	; a warm-to-cold spectrum, one solid brush per band
	Local $aCols[8] = [0xFF3030, 0xFF7020, 0xFFB020, 0xF0E020, 0x60E040, 0x30C0C0, 0x4060FF, 0xA040FF]
	For $k = 0 To 7
		Local $c = $aCols[$k]
		Local $r = BitAND(BitShift($c, 16), 0xFF), $g = BitAND(BitShift($c, 8), 0xFF), $b = BitAND($c, 0xFF)
		$aBrush[$k] = DllCall("gdi32.dll", "handle", "CreateSolidBrush", "dword", $r + $g * 256 + $b * 65536)[0] ; COLORREF = BGR
	Next
	$hBrushBg = DllCall("gdi32.dll", "handle", "CreateSolidBrush", "dword", 0x0A0A12)[0]
	$hPenFrac = DllCall("gdi32.dll", "handle", "CreatePen", "int", 0, "int", 2, "dword", 0xC05040)[0]
EndFunc   ;==>MakePalette

Func CreateCanvas()
	$hDC = DllCall("user32.dll", "handle", "GetDC", "hwnd", $hCanvas)[0]
	If $hDC = 0 Then Return False
	$hMemDC = DllCall("gdi32.dll", "handle", "CreateCompatibleDC", "handle", $hDC)[0]
	If $hMemDC = 0 Then Return False
	Local $tBmi = DllStructCreate("dword biSize; long biWidth; long biHeight; word biPlanes; word biBitCount; dword biCompression; dword biSizeImage; long biXPelsPerMeter; long biYPelsPerMeter; dword biClrUsed; dword biClrImportant")
	DllStructSetData($tBmi, "biSize", 40)
	DllStructSetData($tBmi, "biWidth", $iVW)
	DllStructSetData($tBmi, "biHeight", -$iVH)
	DllStructSetData($tBmi, "biPlanes", 1)
	DllStructSetData($tBmi, "biBitCount", 32)
	Local $tBits = DllStructCreate("ptr")
	Local $aDib = DllCall("gdi32.dll", "handle", "CreateDIBSection", "handle", $hMemDC, "ptr", DllStructGetPtr($tBmi), "uint", 0, "ptr*", 0, "handle", 0, "dword", 0)
	If @error Or $aDib[0] = 0 Then Return False
	$hDIB = $aDib[0]
	$pBits = $aDib[4] ; DllCall returns every parameter in order: ppvBits is the 4th
	DllCall("gdi32.dll", "handle", "SelectObject", "handle", $hMemDC, "handle", $hDIB)
	Return True
EndFunc   ;==>CreateCanvas

Func ReleaseCanvas()
	If $hMemDC Then DllCall("gdi32.dll", "bool", "DeleteDC", "handle", $hMemDC)
	If $hDIB Then DllCall("gdi32.dll", "bool", "DeleteObject", "handle", $hDIB)
	If $hDC Then DllCall("user32.dll", "int", "ReleaseDC", "hwnd", $hCanvas, "handle", $hDC)
	For $k = 0 To 7
		If $aBrush[$k] Then DllCall("gdi32.dll", "bool", "DeleteObject", "handle", $aBrush[$k])
	Next
	If $hBrushBg Then DllCall("gdi32.dll", "bool", "DeleteObject", "handle", $hBrushBg)
	If $hPenFrac Then DllCall("gdi32.dll", "bool", "DeleteObject", "handle", $hPenFrac)
EndFunc   ;==>ReleaseCanvas
