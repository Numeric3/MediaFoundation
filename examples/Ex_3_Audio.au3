#Region ; Ex_3_Audio : the whole audio track of a media as .wav, plus a report of what the container announced
;
; Usage:
;   AutoIt3.exe Ex_3_Audio.au3                       (kit test clip)
;   AutoIt3.exe Ex_3_Audio.au3 C:\folder\my_video.mp4
;   AutoIt3.exe Ex_3_Audio.au3 C:\folder\my_video.mp4 output.wav -noBox
;
; What this example shows, in order:
;   1. find the real audio stream index: on the test clip it is stream 0, NOT stream 1;
;   2. read what the CONTAINER announces (AAC mono 48 kHz) -- and know that its blockalign/sample_size are
;      wrong (it announces 1 and 1 for 16 bits): the library does not use them;
;   3. request PCM: NO creation attribute is needed, the AAC decoder inserts itself;
;   4. write the WAV (_MF_ExtractWAV): header written with its sizes at zero, rewritten at the end;
;   5. read the header back byte by byte and check that the file says the same as the library.
;
; -noBox : no dialog box, console output only (used by automated tests).
; Exit codes: 0 = wav written and read back correctly, 1 = failure.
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
	If Not $fNoBox Then MsgBox($iIcon, "Ex_3_Audio - MediaFoundation.au3 " & _MF_Version(), $sText)
EndFunc   ;==>Show

; 4 ASCII bytes read at a given offset of a byte[] structure
Func ChunkText($t, $iOff)
	Local $s = ""
	For $i = 0 To 3
		$s &= Chr(DllStructGetData($t, 1, $iOff + $i + 1))
	Next
	Return $s
EndFunc   ;==>ChunkText

Func ReadU16($t, $iOff)
	Return BitOR(DllStructGetData($t, 1, $iOff + 1), BitShift(DllStructGetData($t, 1, $iOff + 2), -8))
EndFunc   ;==>ReadU16

Func ReadU32($t, $iOff)
	Local $v = 0
	For $k = 3 To 0 Step -1
		$v = BitOR(BitShift($v, -8), DllStructGetData($t, 1, $iOff + $k + 1))
	Next
	Return $v
EndFunc   ;==>ReadU32

Global Const $sVideo = ($nArgs >= 1) ? $aArgs[0] : (@ScriptDir & "/../media/synth.mp4")
Global Const $sOutput = ($nArgs >= 2) ? $aArgs[1] : (@ScriptDir & "/ex3_track.wav")

If Not FileExists($sVideo) Then
	Show("File not found: " & $sVideo, 16)
	Exit 1
EndIf
If Not _MF_Startup() Then
	Show("_MF_Startup failed: " & _MF_LastErrorText(), 16)
	Exit 1
EndIf

; no creation attribute: PCM audio needs none
Global $hMF = _MF_Open($sVideo, $MF_OPEN_NONE)
If $hMF = 0 Then
	Show("Open refused (@error " & @error & "): " & _MF_LastErrorText(), 16)
	_MF_Shutdown()
	Exit 1
EndIf

Global $sReport = "File: " & $sVideo & @CRLF
Global $aTypes = _MF_StreamTypes($hMF)
If IsArray($aTypes) Then
	For $i = 0 To UBound($aTypes) - 1
		$sReport &= "  stream " & $i & ": " & $aTypes[$i] & @CRLF
	Next
EndIf

; --- 1. what the container announces ------------------------------------------------------------------------------
Global $aA = _MF_AudioInfo($hMF, $MF_STREAM_FIRST_AUDIO)
Global $eA = @error
If Not IsArray($aA) Then
	$sReport &= @CRLF & "  no usable audio stream (@error " & $eA & "): " & _MF_LastErrorText()
	Show($sReport, 48)
	_MF_Close($hMF)
	_MF_Shutdown()
	Exit 1
EndIf
$sReport &= @CRLF & "  container announcement: " & $aA[0] & " channel, " & $aA[1] & " Hz, " & $aA[2] & " bits (" & $aA[6] & ")" & @CRLF
$sReport &= "    announced blockalign = " & $aA[3] & ", announced sample_size = " & $aA[5] & _
		": the container lies, the decoder returns " & $aA[2] & " bits." & @CRLF

; --- 2. extraction -----------------------------------------------------------------------------------------------
Global $fDuration = _MF_Duration($hMF)
Global $iBytes = _MF_ExtractWAV($hMF, $sOutput)
Global $eW = @error
Global $xW = @extended
If $iBytes = 0 Then
	$sReport &= @CRLF & "  extraction refused: @error " & $eW & " (@extended " & $xW & "), Win32 " & _MF_LastWinError()
	Show($sReport, 16)
	_MF_Close($hMF)
	_MF_Shutdown()
	Exit 1
EndIf
$sReport &= @CRLF & "  written: " & $sOutput & @CRLF
$sReport &= "    PCM = " & $iBytes & " bytes, file = " & FileGetSize($sOutput) & " bytes (expected " & (44 + $iBytes) & ")" & @CRLF
$sReport &= "    " & Round($iBytes / ($aA[1] * $aA[0] * $aA[2] / 8), 3) & " s of sound, for " & _
		($fDuration > 0 ? Round($fDuration, 3) & " s of video" & @CRLF : "unknown duration" & @CRLF)

; --- 3. read back, byte by byte -----------------------------------------------------------------------------------
Global $tH = DllStructCreate("byte[44]")
Global $hR = FileOpen($sOutput, 16) ; 16 ALONE: 1+16 is a binary WRITE open, which returns nothing on read-back
If $hR <> -1 Then
	DllStructSetData($tH, 1, FileRead($hR, 44))
	FileClose($hR)
EndIf
Global $iBlockAlign = $aA[0] * $aA[2] / 8
Global $bCorrect = (ChunkText($tH, 0) = "RIFF") And (ChunkText($tH, 8) = "WAVE") And (ChunkText($tH, 12) = "fmt ") And _
		(ChunkText($tH, 36) = "data") And ReadU32($tH, 16) = 16 And ReadU16($tH, 20) = 1 And ReadU16($tH, 22) = $aA[0] And _
		ReadU32($tH, 24) = $aA[1] And ReadU16($tH, 34) = $aA[2] And ReadU16($tH, 32) = $iBlockAlign And _
		ReadU32($tH, 28) = $aA[1] * $iBlockAlign And ReadU32($tH, 4) = 36 + $iBytes And ReadU32($tH, 40) = $iBytes
$sReport &= @CRLF & "  read back: [" & ChunkText($tH, 0) & "][" & ChunkText($tH, 8) & "][" & ChunkText($tH, 12) & _
		"] tag=" & ReadU16($tH, 20) & " ch=" & ReadU16($tH, 22) & " rate=" & ReadU32($tH, 24) & " byterate=" & ReadU32($tH, 28) & _
		" block=" & ReadU16($tH, 32) & " bits=" & ReadU16($tH, 34) & " [" & ChunkText($tH, 36) & "] data=" & ReadU32($tH, 40) & @CRLF
$sReport &= "  the file says the same as the library: " & ($bCorrect ? "YES" : "NO") & @CRLF

_MF_Close($hMF)
_MF_Shutdown()

Show($sReport, ($bCorrect And $iBytes > 0) ? 64 : 48)
Exit ($bCorrect And $iBytes > 0) ? 0 : 1
