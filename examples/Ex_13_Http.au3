#Region ; Ex_13_Http : read a media file over HTTP exactly like a local file.
;
; Usage:
;   AutoIt3.exe Ex_13_Http.au3                      serves media\synth.mp4 locally and reads it back
;   AutoIt3.exe Ex_13_Http.au3 <url> [<png>]        reads that URL and writes a snapshot
;   AutoIt3.exe Ex_13_Http.au3 -auto                no interaction; exit 0 = read and snapshot OK
;
; What this example shows:
;   1. _MF_Open accepts an http:// or https:// URL as well as a local path (0.11.0);
;   2. _MF_Duration, _MF_ReadSample, _MF_SavePNG and _MF_Probe work on the network source;
;   3. a readable local server for the test: this same script, run as a child process in
;      "-serve" mode, serves the media folder with the built-in AutoIt TCP functions -
;      nothing to install.
;
; Notes:
;   - Media Foundation does PROGRESSIVE DOWNLOAD over HTTP. Seeking depends on the server
;     honouring range requests; the mini server of this example does not, which is enough
;     for a sequential read.
;   - Adaptive streaming (HLS/DASH) is a different technology, not supported here.
;
; Forward-slash paths: "\t..." and "\e..." inside an AutoIt string are escape characters.
#EndRegion

#include "../MediaFoundation.au3"

; --- internal server mode: no GUI, no Media Foundation, just TCP ------------------------
If $CmdLine[0] >= 3 And $CmdLine[1] = "-serve" Then
	Serve($CmdLine[2], Int($CmdLine[3]))
	Exit 0 ; Serve never returns; this line is only a safety net
EndIf

Global Const $fAuto = StringInStr($CmdLineRaw, "-auto") > 0
Global $aArgs[2] = ["", ""], $nArgs = 0
For $i = 1 To $CmdLine[0]
	If $CmdLine[$i] = "-auto" Then ContinueLoop
	$nArgs += 1
	If $nArgs <= 2 Then $aArgs[$nArgs - 1] = $CmdLine[$i]
Next
Global $sUrl = $aArgs[0]
Global $sPng = $nArgs >= 2 ? $aArgs[1] : (@ScriptDir & "/ex13_snapshot.png")

; --- 1. default: serve the media folder ourselves -----------------------------------------
Global $iServerPid = 0
If $sUrl = "" Then
	Global $sMedia = @ScriptDir & "/../media"
	If Not FileExists($sMedia & "/synth.mp4") Then
		Show("media/synth.mp4 is missing: pass a URL instead.", 16)
		Exit 1
	EndIf
	Global $iPort = FindFreePort(8480)
	If $iPort = 0 Then
		Show("No free TCP port for the local server.", 16)
		Exit 1
	EndIf
	$iServerPid = Run('"' & @AutoItExe & '" "' & @ScriptFullPath & '" -serve "' & $sMedia & '" ' & $iPort, @ScriptDir, @SW_HIDE)
	If @error Or $iServerPid = 0 Then
		Show("The local HTTP server could not be started.", 16)
		Exit 1
	EndIf
	$sUrl = "http://127.0.0.1:" & $iPort & "/synth.mp4"
EndIf

; --- 2. state released by Cleanup() whatever the exit path --------------------------------
Global $hReader = 0
Global $bCleaned = False
OnAutoItExitRegister("Cleanup")

; --- 3. read the URL through the UDF -------------------------------------------------------
If Not _MF_Startup() Then Fail("Media Foundation could not start", @error, @extended)
; the local server needs a moment to listen: a bounded retry keeps the example deterministic
For $kTry = 1 To 20
	$hReader = _MF_Open($sUrl, $MF_OPEN_ADVANCED_PROCESSING)
	If $hReader <> 0 Then ExitLoop
	Sleep(100)
Next
If $hReader = 0 Then Fail("Could not open " & $sUrl, @error, @extended)
; RGB32 is what _MF_SavePNG needs: without it the reader returns the compressed bitstream
If Not _MF_SetFormat($hReader, "RGB32") Then Fail("The stream refused the RGB32 output format", @error, @extended)

Global $fDuration = _MF_Duration($hReader)
Global $bRead = _MF_ReadSample($hReader, $MF_STREAM_FIRST_VIDEO)
Global $bSaved = 0
If $bRead Then $bSaved = _MF_SavePNG($hReader, $sPng)
Global $aProbe = _MF_Probe($sUrl)

; --- 4. report ---------------------------------------------------------------------------
Global $sReport = "URL: " & $sUrl & @CRLF & _
		"duration: " & ($fDuration >= 0 ? Round($fDuration, 3) & " s" : "failed (" & _MF_LastErrorText() & ")") & @CRLF & _
		"probe: " & (IsArray($aProbe) ? (UBound($aProbe) - 1) & " stream(s)" : "failed") & @CRLF & _
		"first video frame: " & ($bRead ? "read" : "failed") & @CRLF & _
		"snapshot: " & ($bSaved ? $sPng & " (" & FileGetSize($sPng) & " bytes)" : "not written")
Show($sReport, ($fDuration > 0 And $bRead And $bSaved) ? 64 : 16)
Global $bOk = ($fDuration > 0 And $bRead And $bSaved)
Cleanup()
Exit $bOk ? 0 : 1

; =========================================================================================
; Functions
; =========================================================================================

; Serve($sRoot, $iPort): a minimal HTTP/1.0 file server, never returns.
; One request per connection, headers then the whole file. Range requests are ignored
; (the answer is a plain 200 with the full body), which is enough for progressive reading.
Func Serve($sRoot, $iPort)
	TCPStartup()
	Local $hListen = TCPListen("127.0.0.1", $iPort, 10)
	If $hListen = -1 Then Exit 1
	While True
		Local $hClient = TCPAccept($hListen)
		If $hClient = -1 Then
			Sleep(5)
			ContinueLoop
		EndIf
		; read the request head (request line + headers, ended by an empty line)
		Local $sReq = "", $hTimer = TimerInit()
		While Not StringInStr($sReq, @CRLF & @CRLF) And TimerDiff($hTimer) < 3000
			Local $sChunk = TCPRecv($hClient, 4096)
			If $sChunk <> "" Then $sReq &= $sChunk
			Sleep(2)
		WEnd
		Local $aLine = StringSplit(StringSplit($sReq, @CRLF, 1)[1], " ", 1)
		Local $sMethod = $aLine[0] >= 2 ? $aLine[1] : "GET"
		Local $sPath = $aLine[0] >= 3 ? $aLine[2] : "/"
		$sPath = StringTrimLeft($sPath, 1)
		If StringInStr($sPath, "?") Then $sPath = StringLeft($sPath, StringInStr($sPath, "?") - 1)
		Local $sFile = $sRoot & "\" & StringReplace($sPath, "/", "\")
		If FileExists($sFile) Then
			Local $hF = FileOpen($sFile, 16) ; 16 = binary read
			Local $bData = FileRead($hF)
			FileClose($hF)
			Local $bHead = StringToBinary("HTTP/1.0 200 OK" & @CRLF & "Content-Type: video/mp4" & @CRLF & _
					"Content-Length: " & BinaryLen($bData) & @CRLF & "Connection: close" & @CRLF & @CRLF, 4)
			TCPSend($hClient, $bHead)
			If $sMethod <> "HEAD" Then
				; TCPSend may accept less than the whole file: loop on what is really sent
				Local $iSent = 0, $iLen = BinaryLen($bData)
				While $iSent < $iLen
					Local $iCount = TCPSend($hClient, BinaryMid($bData, $iSent + 1, 8192))
					If $iCount = 0 Then ExitLoop
					$iSent += $iCount
				WEnd
			EndIf
		Else
			TCPSend($hClient, StringToBinary("HTTP/1.0 404 Not Found" & @CRLF & "Content-Length: 0" & @CRLF & @CRLF, 4))
		EndIf
		TCPCloseSocket($hClient)
	WEnd
EndFunc   ;==>Serve

; FindFreePort($iStart): first TCP port that can be bound on the loopback, 0 if none.
Func FindFreePort($iStart)
	TCPStartup()
	For $iPort = $iStart To $iStart + 50
		Local $hTry = TCPListen("127.0.0.1", $iPort, 1)
		If $hTry <> -1 Then
			TCPCloseSocket($hTry)
			Return $iPort
		EndIf
	Next
	Return 0
EndFunc   ;==>FindFreePort

; Show($sText, $iIcon): console always, dialog unless -auto.
Func Show($sText, $iIcon = 64)
	ConsoleWrite($sText & @CRLF)
	If Not $fAuto Then MsgBox($iIcon, "Ex_13_Http - MediaFoundation.au3 " & _MF_Version(), $sText)
EndFunc   ;==>Show

; Fail($sWhat, $iError, $iExtended): reports a fatal error and exits 1.
Func Fail($sWhat, $iError, $iExtended)
	Local $sMsg = $sWhat & @CRLF & @CRLF & "AutoIt @error = " & $iError
	If $iExtended <> 0 Then $sMsg &= @CRLF & "Raw HRESULT = 0x" & Hex($iExtended, 8) & " (" & _MF_ErrorText($iExtended) & ")"
	If _MF_LastError() <> 0 Then $sMsg &= @CRLF & "Last Media Foundation error: " & _MF_LastErrorText()
	Show($sMsg, 16)
	Cleanup()
	Exit 1
EndFunc   ;==>Fail

; Cleanup(): closes the reader, stops Media Foundation and the local server, once.
Func Cleanup()
	If $bCleaned Then Return
	$bCleaned = True
	If $hReader Then
		_MF_Close($hReader)
		$hReader = 0
	EndIf
	_MF_Shutdown()
	If $iServerPid Then
		ProcessClose($iServerPid)
		$iServerPid = 0
	EndIf
EndFunc   ;==>Cleanup
