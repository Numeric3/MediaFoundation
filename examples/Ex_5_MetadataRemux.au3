#Region ; Ex_5_MetadataRemux : tag a clip, remux it without re-encoding, export a JPEG
;
; Usage:
;   AutoIt3.exe Ex_5_MetadataRemux.au3                       (source ../media/synth.mp4)
;   AutoIt3.exe Ex_5_MetadataRemux.au3 C:\folder\clip.mp4
;   AutoIt3.exe Ex_5_MetadataRemux.au3 C:\folder\clip.mp4 -noBox
;
; -noBox : no dialog box, console output only (used by automated tests).
;
; What this example proves, in order:
;   1. _MF_MetadataRead enumerates the Windows property store of the source clip;
;   2. _MF_MetadataWrite tags a COPY (Title, Music.Artist, Media.Year) and the tags read back;
;   3. the tagged copy still opens in Media Foundation, with the same duration;
;   4. _MF_Remux copies the compressed H.264 and AAC samples into a new MP4, no decode, no encode;
;   5. _MF_SaveJPEG exports one frame at two quality levels, and the sizes follow the setting.
;
; Exit code: 0 = metadata, remux and JPEG all succeeded, 1 = failure (the message says where).
; Forward-slash paths: "\t..." and "\e..." inside an AutoIt string are escape characters.
#EndRegion

#include "../MediaFoundation.au3"

Global Const $fNoBox = StringInStr($CmdLineRaw, "-noBox") > 0

Global $aArgs[1] = [""]
Global $nArgs = 0
For $i = 1 To $CmdLine[0]
	If $CmdLine[$i] = "-noBox" Then ContinueLoop
	$nArgs += 1
	If $nArgs <= 1 Then $aArgs[$nArgs - 1] = $CmdLine[$i]
Next

Func Show($sText, $iIcon = 64)
	ConsoleWrite($sText & @CRLF)
	If Not $fNoBox Then MsgBox($iIcon, "Ex_5_MetadataRemux - MediaFoundation.au3 " & _MF_Version(), $sText)
EndFunc   ;==>Show

Global Const $sSource = ($nArgs >= 1) ? $aArgs[0] : (@ScriptDir & "/../media/synth.mp4")
Global Const $sTagged = @ScriptDir & "/ex5_tagged.mp4"
Global Const $sRemux = @ScriptDir & "/ex5_remux.mp4"
Global Const $sJpg90 = @ScriptDir & "/ex5_frame_q90.jpg"
Global Const $sJpg20 = @ScriptDir & "/ex5_frame_q20.jpg"

If Not FileExists($sSource) Then
	Show("Source not found: " & $sSource, 16)
	Exit 1
EndIf
If Not _MF_Startup() Then
	Show("_MF_Startup failed: " & _MF_LastErrorText(), 16)
	Exit 1
EndIf

Global $sReport = "Source: " & $sSource & @CRLF

; --- 1. metadata: what the property store exposes ---------------------------------------------------------------
Global $aMeta = _MF_MetadataRead($sSource)
Global $eMeta = @error
If Not IsArray($aMeta) Then
	Show($sReport & "Metadata enumeration failed (@error " & $eMeta & "): " & _MF_LastErrorText(), 16)
	_MF_Shutdown()
	Exit 1
EndIf
Global $vDuration = _MF_MetadataRead($sSource, "System.Media.Duration")
$sReport &= "  properties: " & $aMeta[0][$MF_META_NAME] & @CRLF
$sReport &= "  duration tag: " & $vDuration & " (100 ns)" & @CRLF

; --- 2. write tags on a copy: never modify the source ------------------------------------------------------------
FileCopy($sSource, $sTagged, 1)
Global $bTag1 = _MF_MetadataWrite($sTagged, "System.Title", "Remuxed by MediaFoundation.au3")
Global $bTag2 = _MF_MetadataWrite($sTagged, "System.Music.Artist", "Numeric1")
Global $bTag3 = _MF_MetadataWrite($sTagged, "System.Media.Year", 2026)
If Not ($bTag1 = 1 And $bTag2 = 1 And $bTag3 = 1) Then
	Show($sReport & "Tag write failed: " & $bTag1 & " " & $bTag2 & " " & $bTag3 & " (" & _MF_LastErrorText() & ")", 16)
	_MF_Shutdown()
	Exit 1
EndIf
Global $sTitle = _MF_MetadataRead($sTagged, "System.Title")
Global $sArtist = _MF_MetadataRead($sTagged, "System.Music.Artist")
Global $iYear = _MF_MetadataRead($sTagged, "System.Media.Year")
$sReport &= "  tagged copy: """ & $sTitle & """ / " & $sArtist & " / " & $iYear & @CRLF

; --- 3. the tagged file is still a valid MP4 ---------------------------------------------------------------------
Global $hT = _MF_Open($sTagged)
Global $eT = @error
If $hT = 0 Then
	Show($sReport & "Tagged MP4 no longer opens (@error " & $eT & "): " & _MF_LastErrorText(), 16)
	_MF_Shutdown()
	Exit 1
EndIf
Global $fDuration = _MF_Duration($hT)
$sReport &= "  tagged duration: " & Round($fDuration, 3) & " s, " & _MF_StreamCount($hT) & " streams" & @CRLF
_MF_Close($hT)

; --- 4. remux: compressed samples copied, no re-encode -----------------------------------------------------------
FileDelete($sRemux)
Global $aRem = _MF_Remux($sTagged, $sRemux)
Global $eRem = @error
If Not IsArray($aRem) Then
	Show($sReport & "Remux failed (@error " & $eRem & "): " & _MF_LastErrorText(), 16)
	_MF_Shutdown()
	Exit 1
EndIf
$sReport &= "Remux: " & $aRem[$MF_REMUX_SAMPLES] & " samples (" & $aRem[$MF_REMUX_VIDEO] & " video, " & _
		$aRem[$MF_REMUX_AUDIO] & " audio), " & $aRem[$MF_REMUX_BYTES] & " bytes, " & _
		Round($aRem[$MF_REMUX_SECONDS], 3) & " s" & @CRLF

Global $hO = _MF_Open($sRemux)
If $hO = 0 Then
	Show($sReport & "Remuxed MP4 does not open: " & _MF_LastErrorText(), 16)
	_MF_Shutdown()
	Exit 1
EndIf
Global $aV = _MF_StreamInfo($hO, $MF_STREAM_FIRST_VIDEO)
Global $aA = _MF_StreamInfo($hO, $MF_STREAM_FIRST_AUDIO)
If IsArray($aV) Then
	$sReport &= "  read back: " & _MF_StreamCount($hO) & " streams, " & $aV[$MF_INFO_SUBTYPE] & " " & _
			$aV[2] & "x" & $aV[3] & ", " & (IsArray($aA) ? $aA[$MF_INFO_SUBTYPE] : "no audio") & @CRLF
EndIf
_MF_Close($hO)

; --- 5. JPEG: one decoded frame, two quality levels --------------------------------------------------------------
Global $hJ = _MF_Open($sTagged, $MF_OPEN_ADVANCED_PROCESSING)
Global $bFmt = _MF_SetFormat($hJ, "RGB32", $MF_STREAM_FIRST_VIDEO)
Global $bRead = _MF_ReadSample($hJ, $MF_STREAM_FIRST_VIDEO)
If Not ($hJ > 0 And $bFmt = 1 And $bRead = 1) Then
	Show($sReport & "Frame read failed: handle=" & $hJ & " format=" & $bFmt & " read=" & $bRead & " (" & _MF_LastErrorText() & ")", 16)
	If $hJ > 0 Then _MF_Close($hJ)
	_MF_Shutdown()
	Exit 1
EndIf
Global $bJ90 = _MF_SaveJPEG($hJ, $sJpg90, 90)
Global $bJ20 = _MF_SaveJPEG($hJ, $sJpg20, 20)
_MF_Close($hJ)
Global $iJ90 = FileGetSize($sJpg90)
Global $iJ20 = FileGetSize($sJpg20)
$sReport &= "JPEG: q90 = " & $iJ90 & " B, q20 = " & $iJ20 & " B" & @CRLF

_MF_Shutdown()

Global $bOk = ($sTitle = "Remuxed by MediaFoundation.au3") And ($sArtist = "Numeric1") And ($iYear = 2026) And _
		($aRem[$MF_REMUX_VIDEO] > 0) And ($aRem[$MF_REMUX_AUDIO] > 0) And _
		($bJ90 = 1) And ($bJ20 = 1) And ($iJ90 > $iJ20) And ($iJ20 > 0)
Show($sReport & @CRLF & "Outputs: " & $sTagged & ", " & $sRemux & ", " & $sJpg90 & ", " & $sJpg20, $bOk ? 64 : 48)
Exit $bOk ? 0 : 1
