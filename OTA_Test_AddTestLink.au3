#include <WinAPI.au3>
#include "OTA_Test_Common.au3"

; -----------------------------------------------
; before: regsvr32 WebClient.dll, OTAClient.dll via Connectivity Add-In
; -----------------------------------------------

__ReadIni()
__Init(@ScriptName, @ScriptFullPath)
__Connect()
__AlterData()
__Disconnect()

Exit (1)

Func __AlterData()
	Local $sPathForDuplicates = "Subject\Temporary Tests\Duplicates"
	Local $sPathOfTests = "Subject\NGCC-InternetCalculator\TestPool\TestCases\eMB&Popup\"
	Local $lstTestList = __GetTests($sPathOfTests)

	For $j = 1 To $lstTestList.Count
		Local $objCurrentTest = $lstTestList.Item($j)
		__Log($j & "/" & $lstTestList.Count & "... ")
		__PrintTestData($objCurrentTest)

		Local $objTestStepFactory = $lstTestList.Item($j).DesignStepFactory() ; get teststepfactory from test
		Local $lstTestSteps = $objTestStepFactory.NewList("")

		For $i = 1 To $lstTestSteps.Count
			Local $objTestStep = $lstTestSteps.Item($i)
			__Log("test #" & $j & "/" & $lstTestList.Count & ": checking teststep #" & $i & "/" & $lstTestSteps.Count & " from test-id #" & $objCurrentTest.Id & "... ")
			__PrintStepData($objTestStep)
			If $objTestStep.LinkTestID <> 0 Then
				__Log("teststep has already a link")
				ContinueLoop ; teststep has already linked test, so skippy
			EndIf
			__Log("teststep has no link, trying to find to-be-linked test " & $objTestStep.StepName)

			Local $objTestFactory = $objOTA.TestFactory() ;get testfactory object from tdconnection
			Local $objTestFilter = $objTestFactory.Filter() ;get filter object from testfactory
			$objTestFilter.Filter("TS_TEMPLATE") = "1" ;set current filter
			$objTestFilter.Filter("TS_USER_01") = $objTestStep.StepName ;set current filter to stepname of testcase

			Local $lstTestStepCaseList = $objTestFilter.NewList() ;create a list from the current set filter, should only have 1 entry
;~ 				__Log("filter: " & StringReplace($objTestFilter.Text, "{", @CR & "{") & @CR & "hits: " & $lstTestList.Count, @ScriptLineNumber)

			; if more than 1 test step was found, move the first test step to a duplicates folder and delete all following test steps
			If $lstTestStepCaseList.Count <> 1 Then
				__Log("found duplicates, expected 1 test, got " & $lstTestStepCaseList.Count, @ScriptLineNumber)
				Local $sList = ""
				For $i=1 To $lstTestStepCaseList.Count
					$sList &= @CR & "#" & $lstTestStepCaseList.Item($i).Id & " - " & $lstTestStepCaseList.Item($i).Name & _
					@CR & "(" & $lstTestStepCaseList.Item($i).Field("TS_SUBJECT").Path & ")"
				Next
				__Log("List: " & $sList, @ScriptLineNumber)

				If 6 <> MsgBox(4+32, "Deleting Duplicates", "Delete duplicates in the list, but move the first to the path """ & $sPathForDuplicates & """?" & @CRLF & $sList) Then
					__Halt("expected 1 test, got " & $lstTestStepCaseList.Count, "either none or more than 1 test found for filter: " & @CR & $objTestFilter.Text)
				EndIf

				;try to update subject path
				__Log("moving first duplicate from """ & $lstTestStepCaseList.Item(1).Field("TS_SUBJECT").Path & """ to """ & $sPathForDuplicates & """", @ScriptLineNumber)
				$lstTestStepCaseList.Item(1).Field("TS_SUBJECT") = $sPathForDuplicates
				$lstTestStepCaseList.Item(1).Post()
				$lstTestStepCaseList.Item(1).Refresh()
				__Log(__IfTrueElse($lstTestStepCaseList.Item(1).Field("TS_SUBJECT").Path == $sPathForDuplicates, "moved", "not moved", True))

				Msgbox(64, "Moved", "#" & $lstTestStepCaseList.Item(1).Id & " was moved")

				; delete other duplicates
				For $i=2 To $lstTestStepCaseList.Count
					__Log("deleting: " & "#" & $lstTestStepCaseList.Item($i).Id & " - " & $lstTestStepCaseList.Item($i).Name & @CRLF & _
						"(" & $lstTestStepCaseList.Item($i).Field("TS_SUBJECT") & ")... ", @ScriptLineNumber)
					$objTestFactory.RemoveItem($lstTestStepCaseList.Item($i).Id)
					Local $objTestFilterTemp = $objTestFactory.Filter() ;get filter object from testfactory
					$objTestFilterTemp.Filter("TS_TEST_ID") = $lstTestStepCaseList.Item($i).Id
					Local $lstTestFilterTemp = $objTestFilterTemp.NewList()
					__Log(__IfTrueElse($lstTestFilterTemp.Count == 0, "deleted", "not deleted", True))
				Next
				MsgBox(64, "Deleted", "Deleted " & ($lstTestStepCaseList.Count-1) & " of " & $lstTestStepCaseList.Count)
			EndIf


			Local $objToBeLinkedTestCaseTemplate = $lstTestStepCaseList.Item(1)

			__Log("found to-be-linked test #" & $objToBeLinkedTestCaseTemplate.Id & " - " &$objToBeLinkedTestCaseTemplate.Field("TS_USER_01") & ", trying to link", @ScriptLineNumber)

			__Log("creating new virtual teststep for test #" & $objCurrentTest.Id & "... ", @ScriptLineNumber)
			Local $objTestStepNew = $objTestStepFactory.AddItem(Null)
			__Log(__IfTrueElse($objTestStepNew.Virtual, "created", "not created", True))

			__Log("linking testcase #" &$objToBeLinkedTestCaseTemplate.Id & " to new virtual teststep... ", @ScriptLineNumber)
			$objTestStepNew.LinkTest = Number($objToBeLinkedTestCaseTemplate.Id)
			__Log(__IfTrueElse(Number($objTestStepNew.LinkTestID) = Number($objToBeLinkedTestCaseTemplate.Id), "linked", "not linked", True))

			Local $iTestStepCount_Before = $objCurrentTest.DesStepsNum
			__Log("posting new virtual teststep to test with " & $iTestStepCount_Before & " existing teststeps... ", @ScriptLineNumber)
			$objTestStepNew.Post()
			__Log(__IfTrueElse((Not $objTestStepNew.Virtual) And ($objCurrentTest.DesStepsNum == $iTestStepCount_Before + 1), "created|" & $objCurrentTest.DesStepsNum, "not created|" & $lstTestSteps.Count, True))

			__Log("deleting original test step... ", @ScriptLineNumber)
			$objTestStepFactory.RemoveItem($objTestStep.Id)
			__Log(__IfTrueElse(($objCurrentTest.DesStepsNum == $iTestStepCount_Before), "deleted", "not deleted", True))

			__Log("linking done, checking next test step", @ScriptLineNumber)
		Next
		__Log("starting to check next test case", @ScriptLineNumber)
		Sleep(500)
	Next
	__Log("all tests have been checked")
EndFunc   ;==>__AlterData

Func __GetTests($sPath)
	__Log("__GetTests()")
	__CheckObj($objOTA)

	Local $objTestFactory = $objOTA.TestFactory() ;get testfactory object from tdconnection
	Local $objTestFilter = $objTestFactory.Filter() ;get filter object from testfactory

	; read tests from HP ALM
	$objTestFilter.Filter("TS_TYPE") = "VAPI-XP-TEST" ;set current filter
	$objTestFilter.Filter("TS_TEMPLATE") = "1" ;set current filter
	$objTestFilter.Filter("TS_SUBJECT") = $sPath ;set current filter
	Local $lstTestList = $objTestFactory.NewList($objTestFilter.Text) ;create a list from the current set filter
	__Log("filter: " & StringReplace($objTestFilter.Text, "{", @CR & "{") & @CR & "hits: " & $lstTestList.Count, @ScriptLineNumber)

	If $lstTestList.Count = 0 Then
		__Log("no test found", @ScriptLineNumber)
		__Halt("No test found", "no tests found for filter: " & $objTestFilter.Text)
	EndIf

	Return $lstTestList
EndFunc   ;==>__GetTests

Func __OLD()



;~ 	Local $objTestStepFactory = $lstTestList.Item(1).DesignStepFactory() ; get teststepfactory from test
;~ 	Local $lstTestSteps = $objTestStepFactory.NewList("")
;~ 	__Log("steps-count: " & $lstTestSteps.Count, @ScriptLineNumber)

;~ 	For $i = 1 To $lstTestSteps.Count
;~ 		Local $objTestStep = $lstTestSteps.Item($i)
;~ 		__Log("--------------------------------------------")
;~ 		__Log("steps-id: " & $objTestStep.ID, @ScriptLineNumber)
;~ 		__Log("steps-name: " & $objTestStep.StepName, @ScriptLineNumber)
;~ 		__Log("steps-desc2: " & $objTestStep.EvaluatedStepDescription, @ScriptLineNumber)
;~ 		__Log("steps-desc: " & $objTestStep.StepDescription, @ScriptLineNumber)
;~ 		__Log("steps-expect: " & $objTestStep.StepExpectedResult, @ScriptLineNumber)
;~ 		__Log("steps-expect2: " & $objTestStep.EvaluatedStepExpectedResult, @ScriptLineNumber)
;~ 		__Log("steps-link: " & $objTestStep.LinkTest, @ScriptLineNumber)
;~ 		__Log("steps-link-id: " & $objTestStep.LinkTestID, @ScriptLineNumber)
;~ 		__Log("steps-parent: " & $objTestStep.ParentTest, @ScriptLineNumber)
;~ 		#cs
;~ 			If $objTestStep.LinkTestID == 0 Then
;~ 			_Log("no test parent found, trying to attach test case", @ScriptLineNumber)
;~ 			; test case cannot be attached afterwards, a new test step has to be created

;~ 			Local $objTestStepNew = $objTestStepFactory.AddItem(Null) ; create new test step
;~ 			If @error == 0 Then
;~ 			$objTestStepNew.LinkTest = Number($objTestStep.StepName) ; link to the test case id that is entered in the TestStep StepName of the original TestStep
;~ 			$objTestStepNew.StepExpectedResult = $objTestStep.StepExpectedResult; for debugging set expected to previous expected
;~ 			If @error == 0 Then
;~ 			_Log("no error occured, posting new test step... ", @ScriptLineNumber)
;~ 			Local $iCount = $lstTestList.Item(1).DesStepsNum
;~ 			$objTestStepNew.Post()
;~ 			If ($iCount+1 ==  $lstTestList.Item(1).DesStepsNum) Then
;~ 			_Log("successful")
;~ 			; delete original test step from factory
;~ 			_Log("deleting original test step... ", @ScriptLineNumber)
;~ 			$objTestStepFactory.RemoveItem($objTestStep.Id)
;~ 			If ($iCount ==  $lstTestList.Item(1).DesStepsNum) Then
;~ 			_Log("successful")
;~ 			Else
;~ 			_Log("failed")
;~ 			_Halt("Delete unsuccessful", "Tried to delete TestStep " & $objTestStep.ID)
;~ 			EndIf
;~ 			Else
;~ 			_Log("failed")
;~ 			_Halt("Post unsuccessful", "Tried to post copy of TestStep " & $objTestStep.ID)
;~ 			EndIf
;~ 			Else
;~ 			_Log("error occured, not posting changes", @ScriptLineNumber)
;~ 			EndIf
;~ 			Else
;~ 			_Log("error occured, not posting changes", @ScriptLineNumber)
;~ 			EndIf
;~ 		#ce
;~ 		;ExitLoop ; for debugging only try once


;~ 				_Log("locking object... ")
;~ 				$objTestStep.LockObject()
;~ 				_Log(_IfTrueElse($objTestStep.IsLocked(), "locked", "unlocked"))

;~ 				If $objTestStep.IsLocked() Then

;~ 				EndIf

;~ 				_Log("unlocking object... ")
;~ 				$objTestStep.UnLockObject()
;~ 				_Log(_IfTrueElse($objTestStep.IsLocked(), "locked", "unlocked"))

;~ 				$objTestStep.Post() ; commit changes
;~ 		; EndIf
;~ 	Next
EndFunc   ;==>__OLD



