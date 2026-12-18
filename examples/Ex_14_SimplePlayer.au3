#Region ; Ex_14_SimplePlayer : the shortest complete player, with the two convenience calls.
;
; Usage:
;   AutoIt3.exe Ex_14_SimplePlayer.au3
;   AutoIt3.exe Ex_14_SimplePlayer.au3 C:\Temp\clip.mp4 -auto
;
; -auto : closes when the media ends (used by the automated tests); exit 0 = played to the end.
;
; What this example shows:
;   1. _MF_PlayFile: open + start in ONE call (the "three-line player");
;   2. _MF_PlayState in the loop: state, position, duration and the done flag ($MF_PS_*);
;   3. _MF_PlayClose at the end.
;
; The detailed transport (pause, seek, rate, volume) is in Ex_10_Playback.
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

If Not _MF_Startup() Then Exit 1
Global $hGui = GUICreate("Ex_14_SimplePlayer - MediaFoundation.au3 " & _MF_Version(), 720, 480, -1, -1, $WS_OVERLAPPEDWINDOW)
Global $hVideo = GUICreate("", 720, 432, 0, 0, $WS_CHILD, -1, $hGui)
Global $idStop = GUICtrlCreateButton("Stop", 8, 440, 80, 28)
GUISetState(@SW_SHOW, $hGui)
GUISetState(@SW_SHOW, $hVideo)

; ONE call instead of _MF_PlayOpen + _MF_PlayStart
Global $hPlay = _MF_PlayFile($hVideo, $sFile)
If $hPlay = 0 Then
	MsgBox(16, "Ex_14_SimplePlayer", "Cannot play " & $sFile & @CRLF & _MF_LastErrorText())
	GUIDelete($hGui)
	_MF_Shutdown()
	Exit 1
EndIf

Global $hTitle = TimerInit()
While True
	Switch GUIGetMsg()
		Case $GUI_EVENT_CLOSE, $idStop
			ExitLoop
	EndSwitch
	Local $aState = _MF_PlayState($hPlay) ; [state, position, duration, done]
	If IsArray($aState) Then
		If $aState[$MF_PS_DONE] Then ExitLoop
		If TimerDiff($hTitle) >= 200 Then ; a readable title, no flicker
			$hTitle = TimerInit()
			WinSetTitle($hGui, "", "Ex_14 - " & Round($aState[$MF_PS_POSITION], 1) & " / " & Round($aState[$MF_PS_DURATION], 1) & " s")
		EndIf
	EndIf
	Sleep(30)
WEnd

_MF_PlayClose($hPlay)
GUIDelete($hGui)
_MF_Shutdown()
Exit 0
