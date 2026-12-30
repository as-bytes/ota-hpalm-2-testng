#Region ;**** Directives created by AutoIt3Wrapper_GUI ****
#AutoIt3Wrapper_Res_Fileversion=0.0.0.0
#AutoIt3Wrapper_Res_Fileversion_AutoIncrement=y
#AutoIt3Wrapper_Add_Constants=n
#EndRegion ;**** Directives created by AutoIt3Wrapper_GUI ****

#include <WinAPI.au3>
#include "OTA_Test_Common.au3"
; -----------------------------------------------
; before: regsvr32 WebClient.dll, OTAClient.dll via Connectivity Add-In
; -----------------------------------------------

__ReadIni()
__Init(@ScriptName, @ScriptFullPath)
__Connect()

Local $sPathOfTests = ">=Subject\NGCC-InternetCalculator\TestPool\TestSteps\eMB&Popup"
Local $sTypeShould = "MANUAL"
__AlterData_ChangeType(__GetTests($sPathOfTests), $sTypeShould)

__Disconnect()
Exit (1)

Func __AlterData_ChangeType($lstTestList, $sTypeShould)
	__Log("__AlterData_ChangeType()")

	For $j = 1 To $lstTestList.Count
		Local $objCurrentTest = $lstTestList.Item($j)
		__Log($j & "/" & $lstTestList.Count & "... ")
		__PrintTestData($objCurrentTest, ", changing from " & $objCurrentTest.Type & " to " & $sTypeShould & "... ")
		If $objCurrentTest.Type == $sTypeShould Then ContinueLoop
		$objCurrentTest.Type = $sTypeShould
		$objCurrentTest.Post()
		__Log(__IfTrueElse($objCurrentTest.Type == $sTypeShould, "changed", "not changed", True))
	Next
	__Log("all tests have been handled")
EndFunc   ;==>__AlterData_ChangeType


Func __GetTests($sPath)
	__Log("__GetTests()")
	__CheckObj($objOTA)

	Local $objTestFactory = $objOTA.TestFactory() ;get testfactory object from tdconnection
	Local $objTestFilter = $objTestFactory.Filter() ;get filter object from testfactory

	; read tests from HP ALM
	$objTestFilter.Filter("TS_TYPE") = "VAPI-XP-TEST" ;set current filter
	$objTestFilter.Filter("TS_TEMPLATE") = "1" ;set current filter
	$objTestFilter.Filter("TS_SUBJECT") = $sPath ;set current filter
	Local $lstTestList =$objTestFilter.NewList() ;create a list from the current set filter
;~ 	__Log("filter: " & StringReplace($objTestFilter.Text, "{", @CR & "{") & @CR &
	__Log("hits: " & $lstTestList.Count, @ScriptLineNumber)

	If $lstTestList.Count = 0 Then
		__Log("no test found", @ScriptLineNumber)
		__Halt("No test found", "no tests found for filter: " & $objTestFilter.Text)
	EndIf

	Return $lstTestList
EndFunc   ;==>__GetTests
