#Region ; Ex_11_Async : read a media file with the asynchronous reader.
;
; Usage:
;   AutoIt3.exe Ex_11_Async.au3
;   AutoIt3.exe Ex_11_Async.au3 C:\Temp\clip.mp4 -auto
;
; -auto : no dialog box, exit code only (0 = samples read, 1 = failure).
;
; What this example shows:
;   1. _MF_OpenAsync: the source reader is created with an IMFSourceReaderCallback object;
;   2. _MF_ReadSampleAsync asks for one sample, _MF_WaitSample collects it and locks it;
;   3. since 0.9.0 the callback runs on the Media Foundation worker thread as NATIVE
;      machine code, never as AutoIt code, so the script stays safe.
;
; Forward-slash paths: "\t..." and "\e..." inside an AutoIt string are escape characters.
#EndRegion

#include "../MediaFoundation.au3"

Global Const $fAuto = StringInStr($CmdLineRaw, "-auto") > 0 Or StringInStr($CmdLineRaw, "-noBox") > 0
Global $sFile = @ScriptDir & "/../media/synth.mp4"
For $i = 1 To $CmdLine[0]
	If $CmdLine[$i] <> "-auto" And $CmdLine[$i] <> "-noBox" Then $sFile = $CmdLine[$i]
Next

Func Show($sText, $iIcon = 64)
	ConsoleWrite($sText & @CRLF)
	If Not $fAuto Then MsgBox($iIcon, "Ex_11_Async - MediaFoundation.au3 " & _MF_Version(), $sText)
EndFunc   ;==>Show

If Not FileExists($sFile) Then
	Show("file not found: " & $sFile, 16)
	Exit 1
EndIf
If Not _MF_Startup() Then
	Show("Startup failed: " & _MF_LastErrorText(), 16)
	Exit 1
EndIf

Global $h = _MF_OpenAsync($sFile)
If $h = 0 Then
	Show("_MF_OpenAsync failed: " & _MF_LastErrorText(), 16)
	_MF_Shutdown()
	Exit 1
EndIf

Global $iFrames = 0, $iBytes = 0, $iLastTs = 0
For $k = 1 To 20
	If Not _MF_ReadSampleAsync($h) Then ExitLoop
	If Not _MF_WaitSample($h, 5000) Then ExitLoop
	Global $a = _MF_SampleInfo($h)
	If IsArray($a) Then
		$iFrames += 1
		$iBytes += $a[$MF_SAMPLE_SIZE]
		$iLastTs = $a[$MF_SAMPLE_TIME]
	EndIf
Next
_MF_Close($h)
_MF_Shutdown()

Show("Asynchronous reads: " & $iFrames & " samples, " & $iBytes & " bytes, last timestamp " & Round($iLastTs / 10000000, 3) & " s.", $iFrames > 0 ? 64 : 16)
Exit $iFrames > 0 ? 0 : 1
