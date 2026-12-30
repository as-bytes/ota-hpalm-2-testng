#Region ;**** Directives created by AutoIt3Wrapper_GUI ****
#AutoIt3Wrapper_Change2CUI=y
#EndRegion ;**** Directives created by AutoIt3Wrapper_GUI ****
#include <WinAPI.au3>
#include "OTA_Test_Common.au3"
; ---------------------------------------------------------------------------------------------------------------------------------------------
;  to be able to use OTA_Test_Common, make sure HP ALM OTA DLL's are registered via: regsvr32 WebClient.dll, OTAClient.dll
; ---------------------------------------------------------------------------------------------------------------------------------------------


Global $objOTA, $strServer, $strUser, $strPassword, $strDomain, $strProject, $strProxyHost, $strProxyPort, $strProxyUser, $strProxyPassword
;~ Global $objError = ObjEvent("AutoIt.Error", "__ErrFunc")

Local $iRet = MsgBox(3+32, "Test-Case or Test-Step?", "You want to find the last free TestCase ID's?" & @CRLF & "[Yes] - TestCase" & @CRLF & "[No] - TestStep")
If $iRet == 2 Then Exit(-1)

__Init()
__ReadIni()
__Connect()
__GetTests($iRet)
__Disconnect()
Exit(1)

Func __GetTests($iRet)
	__Log("__GetTests()")
	__CheckObj($objOTA)

	Local $iShowLast = __ReadIniNotEmpty("OTA" & ".cfg", "Filter", "Show_Free")

	Local $sPrefix = __ReadIniNotEmpty("OTA" & ".cfg", "Filter", "TS_Prefix") ; for S-XXXXX use S-10 | S-
	Local $iLeadingZero = __ReadIniNotEmpty("OTA" & ".cfg", "Filter", "TS_LeadingZero") ; for S-XXXXX use 3 | 4

	If $iRet == 6 Then ;yes->tc
		$sPrefix = __ReadIniNotEmpty("OTA" & ".cfg", "Filter", "TC_Prefix")
		$iLeadingZero = __ReadIniNotEmpty("OTA" & ".cfg", "Filter", "TC_LeadingZero")	; for T-XXXX use 4 | 3
	EndIf

	Local $objTestFactory = $objOTA.TestFactory() ;get testfactory object from tdconnection
    Local $objTestFilter = $objTestFactory.Filter() ;get filter object from testfactory
	; $objTestFilter.Filter("TS_TEMPLATE") = "1" ;set current filter
	__Log("checking tests", @ScriptLineNumber)
	Local $iCurrentId = 0
	Local $sCurrentId = ""
	Local $iCountEmpty = 0
	Local $sHits = ""
	While 1
		$iCurrentId += 1 ;count up until a testcase id was found that does not exist
		; "variable format" is; %[flags] [width] [.precision] type
		$sCurrentId = StringFormat("%0" & $iLeadingZero & "d", $iCurrentId) ;add leading zeros
;~ 		__Log("id : " & $iCurrentId & " => " & $sCurrentId)
;~ 		__Log("(checking: " & $sPrefix & $sCurrentId & ")")
		__Log("... ")
		$objTestFilter.Filter("TS_USER_01") = $sPrefix & $sCurrentId
		If @error <> 0 Then
			__Log("error occured")
			ExitLoop
		EndIf
		Local $lstFiltered = $objTestFilter.NewList()
		If $lstFiltered.Count == 0 Then
			__Log(@LF & "no entry found for ID: """ & $sPrefix & $sCurrentId & """")
			$iCountEmpty+=1
			$sHits &=  $sPrefix & $sCurrentId & " "
			If $iCountEmpty == $iShowLast Then ExitLoop
		ElseIf $lstFiltered.Count <> 1 Then
			__Log("found " & $lstFiltered.Count & " entries for ID: """ & $sPrefix & $sCurrentId & """, please investigate... ")
			Local $sIds = "[ "
			For $i=1 To $lstFiltered.Count
				$sIds &= $lstFiltered.Item($i).ID() & " "
			Next
			__Log($sIds & "]")
		EndIf
	WEnd
	If ($sHits == "") Then
		MsgBox(64, @ScriptName, "no hits")
	Else
		InputBox(@ScriptName, "Hits found", $sHits)
	EndIf

 EndFunc

