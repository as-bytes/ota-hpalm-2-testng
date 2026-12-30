#include <WinAPI.au3>
#include "OTA_Test_Common.au3"
; -----------------------------------------------
; before, regsvr32 WebClient.dll, OTAClient.dll
; -----------------------------------------------
Global $objOTA, $strServer, $strUser, $strPassword, $strDomain, $strProject, $strProxyHost, $strProxyPort, $strProxyUser, $strProxyPassword
Global $objError = ObjEvent("AutoIt.Error", "_ErrFunc")

__Init()
__ReadIni()
__Connect()
Local $iTimeBegin = TimerInit()
_GetTests()
__Log("done after:" & Round(TimerDiff($iTimeBegin)/1000, 2) & " sec.")
__Disconnect()
Exit(1)

Func _GetTests()
	__Log("_GetTests()")
	__CheckObj($objOTA)

	; Request TestStep
	Local $sStep = StringUpper(InputBox("User Data Required", "Please enter the to-be-searched Step-ID (ie. S-0123)"))
	If $sStep == "" Or StringLeft($sStep, 2) <> "S-" Then Return

	; Find TestStep ID
	Local $objTestFactory = $objOTA.TestFactory() ;get testfactory object from tdconnection
    Local $objTestFilter = $objTestFactory.Filter() ;get filter object from testfactory
	$objTestFilter.Filter("TS_USER_01") = $sStep ;set current filter
	Local Const $sList = $objTestFilter.NewList()

	If $sList.Count == 0 Then
		MsgBox(64, "Error", "Could not find any test case using """ & $sStep & """ as TestStep ID")
		Return
	EndIf

	Local $objTestStep = $sList.Item(1)
	__Log("found " & $sList.Count & " hits, using only first if multiple: " & @CR & $objTestStep.ID & " - " & $objTestStep.Name, @ScriptLineNumber)

	$objTestFilter.Clear()
	$objTestFilter.Filter("TS_SUBJECT") = ">Subject\NGCC-InternetCalculator\TestPool\TestCases" ; limit hits possible
	Local Const $sListTestCases = $objTestFilter.NewList()
	__Log("found " & $sListTestCases.Count & " hits for possible test cases... searching", @ScriptLineNumber)

	Local $iHits = 0
	ProgressOn("Searching TestCases", "please wait... ")
	Local Const $iCount = $sListTestCases.Count
	For $i=1 To $iCount
		Local $bHeaderShown = False
		Local $objCurrentTest = $sListTestCases.Item($i) ; get testcase object from list

		If StringLeft($objCurrentTest.Field("TS_USER_01"), 3) <> "TC-" Then ContinueLoop

		Local $objTestStepFactory = $objCurrentTest.DesignStepFactory()
		Local $lstTestSteps = $objTestStepFactory.NewList("") ; get list of all test steps

		ProgressSet(($i/$iCount*100),  "Steps: " & $objCurrentTest.DesStepsNum, $i & "/" & $iCount & ": " &  $objCurrentTest.Field("TS_USER_01"))
		Local $iCountSteps = $lstTestSteps.Count
		For $j=1 To $iCountSteps
			Local $objCurrentTestStep = $lstTestSteps.Item($j)
			If $objCurrentTestStep.LinkTestID == $objTestStep.ID Then
				$iHits += 1
				__Log(">>>... ")
				If $bHeaderShown Then ContinueLoop
				__Log($iHits & ": found hit for test: " & $objCurrentTest.Id & " - " & $objCurrentTest.Name, @ScriptLineNumber)
				$bHeaderShown = True
			EndIf
		Next
	Next
	ProgressOff()
	; Local $objTestStepFactory = $lstTestList.Item($j).DesignStepFactory() ; get teststepfactory from test
	; Local $lstTestSteps = $objTestStepFactory.NewList("")

	Return



;~ 	__Log("checking tests", @ScriptLineNumber)
;~ 	Local $iCurrentId = 0
;~ 	Local $sCurrentId = ""
;~ 	While 1
;~ 		$iCurrentId += 1 ;count up until a testcase id was found that does not exist
;~ 		$sCurrentId = StringFormat("%0" & $iLeadingZero &"i", $iCurrentId) ;add leading zeros
;~ 		$objTestFilter.Filter("TS_USER_01") = $sPrefix & $sCurrentId
;~ 		If @error <> 0 Then
;~ 			__Log("error occured")
;~ 			ExitLoop
;~ 		EndIf
;~ 		Local $lstFiltered = $objTestFilter.NewList()
;~ 		If $lstFiltered.Count == 0 Then
;~ 			__Log("no entry found for ID: """ & $sPrefix & $sCurrentId & """")
;~ 			ExitLoop
;~ 		ElseIf $lstFiltered.Count <> 1 Then
;~ 			__Log("found " & $lstFiltered.Count & " entries for ID: """ & $sPrefix & $sCurrentId & """, please investigate")
;~ 		EndIf
;~ 	WEnd
 EndFunc

; check for INI, if non-existent create INI, initialize COM object
