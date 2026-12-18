#Region ; Ex_10_Playback : play a media file in a window (EVR video, audio renderer), with controls.
;
; Usage:
;   AutoIt3.exe Ex_10_Playback.au3
;   AutoIt3.exe Ex_10_Playback.au3 C:\Temp\clip.mp4
;   AutoIt3.exe Ex_10_Playback.au3 C:\Temp\clip.mp4 -auto
;
; A sidecar .srt or .vtt file with the same name as the media ("clip.mp4" -> "clip.srt")
; is displayed under the video, synchronised with the playback position.
;
; -auto : no interaction: plays the whole file, then exits (0 = played to the end, 1 = failure).
;
; What this example shows:
;   1. _MF_PlayOpen on a child window, so the EVR draws only in the video area;
;   2. _MF_PlayStart / _MF_PlayPause / _MF_PlayStop / _MF_PlaySeek on the buttons;
;   3. _MF_PlayPoll in every pass of the message loop: state, position, duration;
;   4. _MF_PlaySetAspectRatio on the Fit button, _MF_PlaySetRate on 2x, _MF_PlaySetVolume on the
;      slider, _MF_SubtitleLoad / _MF_SubtitleAt for the text;
;   5. _MF_PlayClose at the end: stop, close, release.
;
; Forward-slash paths: "\t..." and "\e..." inside an AutoIt string are escape characters.
#EndRegion

#include <GUIConstantsEx.au3>
#include <WindowsConstants.au3>
#include "../MediaFoundation.au3"

Global Const $fAuto = StringInStr($CmdLineRaw, "-auto") > 0
Global $sFile = @ScriptDir & "/../media/synth.mp4"
For $i = 1 To $CmdLine[0]
	If $CmdLine[$i] <> "-auto" Then $sFile = $CmdLine[$i]
Next
If Not FileExists($sFile) Then
	ConsoleWrite("file not found: " & $sFile & @CRLF)
	Exit 1
EndIf

If Not _MF_Startup() Then
	ConsoleWrite("Startup failed: " & _MF_LastErrorText() & @CRLF)
	Exit 1
EndIf

; --- subtitles: a sidecar with the same base name, SRT or VTT --------------------------
Global $iDot = StringInStr($sFile, ".", 0, -1)
Global $sBase = $iDot > 0 ? StringLeft($sFile, $iDot - 1) : $sFile
Global $sSubsFile = ""
If FileExists($sBase & ".srt") Then $sSubsFile = $sBase & ".srt"
If FileExists($sBase & ".vtt") Then $sSubsFile = $sBase & ".vtt"
Global $g_aSubs = $sSubsFile <> "" ? _MF_SubtitleLoad($sSubsFile) : 0

; --- the window: a main window with a strip of controls, and a child window the EVR fills ---
Global Const $iVideoW = 720, $iVideoH = 420
Global $g_hGui = GUICreate("MediaFoundation - playback " & _MF_Version(), $iVideoW, $iVideoH + 84, -1, -1, $WS_OVERLAPPEDWINDOW)
Global $g_hVideo = GUICreate("", $iVideoW, $iVideoH, 0, 0, $WS_CHILD, -1, $g_hGui)
Global $g_idSubs = GUICtrlCreateLabel($sSubsFile <> "" ? "(subtitles: " & $sSubsFile & ")" : "(no sidecar subtitle file)", 8, $iVideoH + 6, 500, 18)
Global $g_idInfo = GUICtrlCreateLabel("", 520, $iVideoH + 6, 192, 18)
Global $g_idPlay = GUICtrlCreateButton("Play", 8, $iVideoH + 34, 64, 32)
Global $g_idPause = GUICtrlCreateButton("Pause", 76, $iVideoH + 34, 64, 32)
Global $g_idStop = GUICtrlCreateButton("Stop", 144, $iVideoH + 34, 64, 32)
Global $g_idSeek = GUICtrlCreateButton("Seek 1 s", 212, $iVideoH + 34, 64, 32)
Global $g_idRate = GUICtrlCreateButton("2x", 280, $iVideoH + 34, 64, 32)
Global $g_idFit = GUICtrlCreateButton("Stretch", 348, $iVideoH + 34, 64, 32)
Global $g_idVolLabel = GUICtrlCreateLabel("Vol", 424, $iVideoH + 42, 24, 18)
Global $g_idVol = GUICtrlCreateSlider(450, $iVideoH + 40, 120, 22)
Global $g_idClose = GUICtrlCreateButton("Close", $iVideoW - 88, $iVideoH + 34, 80, 32)
GUISetState(@SW_SHOW, $g_hGui)
GUISetState(@SW_SHOW, $g_hVideo)

; --- the playback handle ----------------------------------------------------------------
Global $g_hPlay = _MF_PlayOpen($g_hVideo, $sFile)
If $g_hPlay = 0 Then
	ConsoleWrite("_MF_PlayOpen failed: @error=" & @error & " HRESULT=0x" & Hex(@extended, 8) & @CRLF)
	GUIDelete($g_hVideo)
	GUIDelete($g_hGui)
	_MF_Shutdown()
	Exit 1
EndIf

Func ShowStatus($a)
	If Not IsArray($a) Then Return
	Local $sState = "stopped"
	Switch $a[$MF_PLAY_STATE]
		Case $MF_PLAY_PLAYING
			$sState = "playing"
		Case $MF_PLAY_PAUSED
			$sState = "paused"
		Case $MF_PLAY_ENDED
			$sState = "ended"
		Case $MF_PLAY_CLOSED
			$sState = "closed"
		Case $MF_PLAY_FAILED
			$sState = "failed"
	EndSwitch
	GUICtrlSetData($g_idInfo, Round($a[$MF_PLAY_POSITION], 2) & " / " & Round($a[$MF_PLAY_DURATION], 2) & " s - " & $sState)
	If IsArray($g_aSubs) Then GUICtrlSetData($g_idSubs, _MF_SubtitleAt($g_aSubs, $a[$MF_PLAY_POSITION]))
EndFunc

; the slider starts on the current volume (0..100), when the renderer exposes one
Global $g_iVolume0 = _MF_PlayGetVolume($g_hPlay)
If $g_iVolume0 >= 0 Then GUICtrlSetData($g_idVol, $g_iVolume0)

If $fAuto Then _MF_PlayStart($g_hPlay)

Global $g_hTimer = TimerInit(), $g_hPoll = TimerInit(), $g_iExit = 0, $g_iCode = 0, $g_iAspect = $MFVideoARMode_PreservePicture, $g_b2x = False
While Not $g_iExit
	Switch GUIGetMsg()
		Case $GUI_EVENT_CLOSE, $g_idClose
			$g_iExit = 1
		Case $g_idPlay
			_MF_PlayStart($g_hPlay)
		Case $g_idPause
			_MF_PlayPause($g_hPlay)
		Case $g_idStop
			_MF_PlayStop($g_hPlay)
		Case $g_idSeek
			_MF_PlaySeek($g_hPlay, 1)
		Case $g_idRate
			$g_b2x = Not $g_b2x
			_MF_PlaySetRate($g_hPlay, $g_b2x ? 2.0 : 1.0)
			GUICtrlSetData($g_idRate, $g_b2x ? "1x" : "2x")
		Case $g_idVol
			_MF_PlaySetVolume($g_hPlay, GUICtrlRead($g_idVol))
		Case $g_idFit
			$g_iAspect = ($g_iAspect = $MFVideoARMode_PreservePicture) ? $MFVideoARMode_None : $MFVideoARMode_PreservePicture
			_MF_PlaySetAspectRatio($g_hPlay, $g_iAspect)
			GUICtrlSetData($g_idFit, $g_iAspect = $MFVideoARMode_PreservePicture ? "Stretch" : "Fit")
	EndSwitch
	; poll every 50 ms: drains the session events and keeps the window responsive
	If TimerDiff($g_hPoll) >= 50 Then
		$g_hPoll = TimerInit()
		Local $aStatus = _MF_PlayPoll($g_hPlay)
		ShowStatus($aStatus)
		If IsArray($aStatus) Then
			If $aStatus[$MF_PLAY_STATE] = $MF_PLAY_FAILED Then
				ConsoleWrite("playback failed: HRESULT=0x" & Hex($aStatus[$MF_PLAY_HRESULT], 8) & @CRLF)
				$g_iExit = 1
				$g_iCode = 1
			ElseIf $aStatus[$MF_PLAY_STATE] = $MF_PLAY_CLOSED Then
				$g_iExit = 1
			ElseIf $fAuto And $aStatus[$MF_PLAY_STATE] = $MF_PLAY_ENDED Then
				$g_iExit = 1
			EndIf
		EndIf
	EndIf
	If $fAuto And TimerDiff($g_hTimer) > 15000 Then
		ConsoleWrite("playback timeout" & @CRLF)
		$g_iExit = 1
		$g_iCode = 1
	EndIf
	Sleep(10)
WEnd

_MF_PlayClose($g_hPlay)
GUIDelete($g_hVideo)
GUIDelete($g_hGui)
_MF_Shutdown()
Exit $g_iCode
