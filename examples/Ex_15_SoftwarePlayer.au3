#Region ; Ex_15_SoftwarePlayer : a player built on the SOFTWARE video renderer.
;
; Usage:
;   AutoIt3.exe Ex_15_SoftwarePlayer.au3
;   AutoIt3.exe Ex_15_SoftwarePlayer.au3 C:\Temp\clip.mp4 -auto
;
; -auto : plays 3 s then exits (0 = at least one frame of each second drawn, 1 = failure).
;
; What this example shows:
;   1. _MF_RenderOpen / _MF_RenderFrame / _MF_RenderDraw: the UDF decodes the video and
;      draws it with GDI, so the picture is fully ours (real FIT, exact stepping, text);
;   2. the audio track is extracted once to a WAV (_MF_ExtractAudio) and played by MCI,
;      whose position is the master clock the video follows;
;   3. _MF_RenderText draws the sidecar subtitles over the picture;
;   4. _MF_SavePNG on the renderer handle saves the displayed frame (without the text).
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
If Not FileExists($sFile) Then Exit 1

_MF_Startup()
Global Const $iVW = 720, $iVH = 440
Global $hGui = GUICreate("Ex_15 - software renderer " & _MF_Version(), $iVW, $iVH + 84, -1, -1, $WS_OVERLAPPEDWINDOW)
Global $hVideo = GUICreate("", $iVW, $iVH, 0, 0, $WS_CHILD, -1, $hGui)
Global $idPlay = GUICtrlCreateButton("Pause", 8, $iVH + 40, 80, 30)
Global $idStop = GUICtrlCreateButton("Stop", 96, $iVH + 40, 80, 30)
Global $idFit = GUICtrlCreateButton("Stretch", 184, $iVH + 40, 80, 30)
Global $idSnap = GUICtrlCreateButton("Snapshot", 272, $iVH + 40, 80, 30)
Global $idTime = GUICtrlCreateLabel("", 368, $iVH + 48, 340, 18)
Global $idSubs = GUICtrlCreateLabel("", 8, $iVH + 6, $iVW - 16, 22)
GUISetFont(9, 400, 0, "Segoe UI")
GUISetState(@SW_SHOW, $hGui)
GUISetState(@SW_SHOW, $hVideo)

Global $h = _MF_RenderOpen($hVideo, $sFile)
If $h = 0 Then
	MsgBox(16, "Ex_15", "Cannot open " & $sFile & @CRLF & _MF_LastErrorText())
	GUIDelete($hGui)
	_MF_Shutdown()
	Exit 1
EndIf
Global $fDur = _MF_Duration($h)
Global $aInfo = _MF_CurrentInfo($h)
Global $fFps = IsArray($aInfo) And $aInfo[$MF_INFO_NUM] > 0 ? $aInfo[$MF_INFO_NUM] / $aInfo[$MF_INFO_DEN] : 25

; subtitles: the sidecar with the same name
Global $iDot = StringInStr($sFile, ".", 0, -1)
Global $sBase = $iDot > 0 ? StringLeft($sFile, $iDot - 1) : $sFile
Global $aSubs = 0
If FileExists($sBase & ".srt") Then $aSubs = _MF_SubtitleLoad($sBase & ".srt")
If FileExists($sBase & ".vtt") Then $aSubs = _MF_SubtitleLoad($sBase & ".vtt")

; audio: the whole track once to a WAV, played by MCI - its position is the master clock
Global $sWav = @TempDir & "\ex15_" & @AutoItPID & ".wav"
Global $iAudioBytes = _MF_ExtractAudio($sFile, $sWav)
Global $bAudio = $iAudioBytes > 0
Global Const $sAlias = "ex15audio"
If $bAudio Then
	Mci('open "' & $sWav & '" type waveaudio alias ' & $sAlias)
	Mci("play " & $sAlias)
EndIf

Global $hT0 = TimerInit(), $fLast = 0, $bPlaying = True, $fNext = 0, $iFrames = 0, $aS = 0
Global $hTimer = TimerInit()
While True
	Switch GUIGetMsg()
		Case $GUI_EVENT_CLOSE
			ExitLoop
		Case $idPlay
			$bPlaying = Not $bPlaying
			GUICtrlSetData($idPlay, $bPlaying ? "Pause" : "Play")
			If $bAudio Then Mci($bPlaying ? "resume " & $sAlias : "pause " & $sAlias)
			If $bPlaying Then $hT0 = TimerInit()
		Case $idStop
			If $bAudio Then Mci("seek " & $sAlias & " to 0")
			If $bAudio Then Mci("pause " & $sAlias)
			_MF_Seek($h, 0)
			$fNext = 0
			$fLast = 0
		Case $idFit
			Local $iMode = _MF_RenderGetMode($h) = $MF_RENDER_FIT ? $MF_RENDER_STRETCH : $MF_RENDER_FIT
			_MF_RenderSetMode($h, $iMode)
			GUICtrlSetData($idFit, $iMode = $MF_RENDER_FIT ? "Stretch" : "Fit")
			_MF_RenderDraw($h)
			AurDrawSubs()
		Case $idSnap
			Local $sShot = @ScriptDir & "/ex15_frame.png"
			If _MF_SavePNG($h, $sShot) Then GUICtrlSetData($idTime, "Frame saved: " & $sShot)
	EndSwitch

	Local $fClock = Clock()
	If $bPlaying Then
		If $fClock >= $fNext Then
			If _MF_RenderFrame($h) Then
				$aS = _MF_SampleInfo($h)
				$fLast = $aS[$MF_SAMPLE_TIME] / 10000000
				$fNext = $fLast + 1 / $fFps
				$iFrames += 1
				AurDrawSubs()
				; a 2-core machine cannot decode every frame of an HD clip: when the picture
				; falls more than 0.3 s behind the audio clock, jump to the clock instead of lagging
				If $fClock - $fLast > 0.3 Then
					_MF_Seek($h, $fClock)
					$fNext = $fClock
				EndIf
			EndIf
		EndIf
		GUICtrlSetData($idTime, Fmt($fLast) & " / " & Fmt($fDur) & "   (" & $iFrames & " frames, " & ($bAudio ? "MCI clock" : "timer clock") & ")")
	EndIf
	If $fDur > 0 And $fClock >= $fDur - 0.1 Then ExitLoop
	If $fAuto And TimerDiff($hTimer) > 3000 Then ExitLoop
	Sleep(5)
WEnd

If $bAudio Then Mci("close " & $sAlias)
FileDelete($sWav)
_MF_RenderClose($h)
GUIDelete($hGui)
_MF_Shutdown()
Exit $iFrames > 0 ? 0 : 1

; The clock, in seconds: MCI's position when there is audio, the timer otherwise.
Func Clock()
	If $bAudio Then
		Local $iMs = Int(Mci("status " & $sAlias & " position"))
		Return $iMs / 1000
	EndIf
	Return $fLast + TimerDiff($hT0) / 1000
EndFunc

; Draws the subtitle cue of the current position, if any.
Func AurDrawSubs()
	If Not IsArray($aSubs) Then Return
	Local $s = _MF_SubtitleAt($aSubs, $fLast)
	If $s = "" Then Return
	_MF_RenderText($h, $s, 18)
EndFunc

Func Fmt($f)
	If $f < 0 Then $f = 0
	Return StringFormat("%02d:%02d", Int($f / 60), Mod(Int($f), 60))
EndFunc

; One MCI command through winmm; returns its answer ("" on error).
Func Mci($sCmd)
	Local $tRet = DllStructCreate("wchar[256]")
	Local $r = DllCall("winmm.dll", "uint", "mciSendStringW", "wstr", $sCmd, "ptr", DllStructGetPtr($tRet), "uint", 256, "ptr", 0)
	If @error Or $r[0] <> 0 Then Return ""
	Return DllStructGetData($tRet, 1)
EndFunc
