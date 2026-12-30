#include <Math.au3>
#include <String.au3>
#include <File.au3>
#include <WinAPI.au3>
#include <Date.au3>
#include "OTA_Test_Common.au3"

; check all necessary arguments are given
If ($CmdLine[0] <> 8) Then
	__Log("Invalid arguments, given only " & $CmdLine[0]  & ", but expecting 8.")
    __Log("Usage: " & @ScriptName & _
		" <path of testlab folder>" & _
		" <name of testset>" & _
		" <id of testcase>" & _
		" <test status>" & _
		" <path to result text>" & _
		" <path to current response file>" & _
		" <path to expected response file>" & _
		" <path to diff file>")
    __Log("Example: " & @ScriptName & _
		" ""DFS PoS\DFS PoS Release 2.1\DFS-CoCo\Regressionstests""" & _
		" ""SupplyProductBundles""" & _
		" ""FIN001""" & _
		" ""C:\FeatureTestExecution\SoapUIOutput\getProductLines\Run_2012-08-23 16_55_01_INT1_CH\TCPRODLINE.01.01.xml-resulttext.xml""" & _
		" ""C:\FeatureTestExecution\SoapUIOutput\getProductLines\Run_2012-08-23 16_55_01_INT1_CH\TCPRODLINE.01.01.xml-request.xml""" & _
		" ""C:\FeatureTestExecution\SoapUIOutput\getProductLines\Run_2012-08-23 16_55_01_INT1_CH\TCPRODLINE.01.01.xml-current.xml""" & _
		" ""C:\FeatureTestExecution\SoapUIOutput\getProductLines\Run_2012-08-23 16_55_01_INT1_CH\TCPRODLINE.01.01.xml-expected.xml""" & _
		" ""C:\FeatureTestExecution\SoapUIOutput\getProductLines\Run_2012-08-23 16_55_01_INT1_CH\TCPRODLINE.01.01.xml-diff.xml""" & _
		"")
	Exit(-1)
EndIf

; convert arguments to global constants
Global Const $PARAM_PATH_TESTFOLDER = "Root\" & StringReplace(StringReplace($CmdLine[1], "/", "\"), "//", "\") ; convert slashes
Global Const $PARAM_NAME_TESTSET = $CmdLine[2]
Global Const $PARAM_ID_TESTCASE = $CmdLine[3]
Global Const $PARAM_STATUS_TEST = $CmdLine[4]
Global Const $PARAM_PATH_RESULTTEXT = $CmdLine[5]
Global Const $PARAM_PATH_XMLRESPONSE = $CmdLine[6]
Global Const $PARAM_PATH_XMLEXPECTED = $CmdLine[7]
Global Const $PARAM_PATH_XMLDIFF = $CmdLine[8]

; check if given filepaths are valid
If Not FileExists($PARAM_PATH_RESULTTEXT) Then __Halt("file not found: " & $PARAM_PATH_RESULTTEXT)
If Not FileExists($PARAM_PATH_XMLRESPONSE) Then __Halt("file not found: " & $PARAM_PATH_XMLRESPONSE)
If Not FileExists($PARAM_PATH_XMLEXPECTED) Then __Halt("file not found: " & $PARAM_PATH_XMLEXPECTED)
If Not FileExists($PARAM_PATH_XMLDIFF) Then __Halt("file not found: " & $PARAM_PATH_XMLDIFF)

; dont post results to HP ALM, for debugging (default: False)
Global Const $DEBUG_DONT_POST_RESULTS = False


__ReadIni() ; get hp login
__Init() ; initialize hp alm connection
__Connect() ; connect to hp alm
__Soap2Alm() ; post results to hp alm
__Disconnect() ; disconnect from hp alm

Exit (1)


Func __Soap2Alm()
	__CheckObj($objOTA)
	__Log("__Soap2Alm()")
	Local $objTestSetFolder = $objOTA.TestSetTreeManager().NodeByPath($PARAM_NAME_TESTSET)
;~ 	adjust sql to use also $PARAM_NAME_TESTSET and $PARAM_ID_TESTCASE
	Local $sqlResultTestCase = __GetTestSetsBySql($objTestSetFolder, $PARAM_ID_TESTCASE) ;SQL not rewritten

	If $sqlResultTestCase == Null Then
		; If NoResults Then CreateTestSetFromTestPlan()...
	EndIf

	; Update TestSet if TestSetCreation was successful
	$sqlResultTestCase = __GetTestSetsBySql($objTestSetFolder, $PARAM_ID_TESTCASE)

	; get test case object
	Local $objTestInstance = __GetTestInstanceByCycleId($sqlResultTestCase.FieldValue("TS_TEST_ID"))

	__Post2Alm($objTestInstance.Item(1))

	__Log("done.")
EndFunc   ;==>__GetAutomatedTests


; current problem, run for each test is put into the same test and not into extra test ie testinstance tc-150 contains runs for tc-150 and tc-056
Func __Post2Alm($objTestInstance)
	__Log("__Post2Alm()")
	Local Const $FILESONLY = 1

	Local Const $VAL_HOST = @ComputerName
	Local Const $VAL_DURATION = 0 ;only int allowed
	Local Const $VAL_TESTER = IniRead(@ScriptName & ".cfg", "Login", "User", "n/a")

	If $DEBUG_DONT_POST_RESULTS Then __Log("DONT POST is set, not saving changes!")

	Local $strTestCaseName = $objTestInstance.Name
	Local $strTestId = $objTestInstance.Field("TS_USER_01")
	__Log("current TestCase: """ & $strTestId & """... ")
	If ($strTestId <> $PARAM_NAME_TESTCASE) Then
		__Log("not hit")
		ContinueLoop
	Else
		__Log("hit on " & $strTestCaseName)
	EndIf

	Local $strTimeOfExecution = @YEAR & @MON & @MDAY & @HOUR & @MIN & @SEC ; get timestamp of execution to determine report folder
	; add empty virtual run to current test instance
	Local $objRun = $objTestInstance.RunFactory.AddItem(Null)
;~ 		Local $objRun = $objRunFactory.AddItem(Null)
	__Log("creating new run... ")
	$objRun.Status = "No Run" ; Failed,Blocked,No Run,Not Completed,Passed
	$objRun.Name = $strTestId & "." & $strTimeOfExecution

	$objRun.Field("RN_HOST") = $VAL_HOST
	$objRun.Field("RN_TESTER_NAME") = $VAL_TESTER
	$objRun.Field("RN_DURATION") = $VAL_DURATION
	If Not $DEBUG_DONT_POST_RESULTS Then $objRun.Post()
	__Log("created: " & $objRun.Name & " with status " & $objRun.Status)

	$objRun.CopyDesignSteps ; copy test steps from design steps from test instance
	If Not $DEBUG_DONT_POST_RESULTS Then $objRun.Post()

	; dictionary teststep result in xml to teststep result in hp alm
	Local $objDic = ObjCreate("Scripting.Dictionary")
	$objDic.add("FAIL", "Failed")
	$objDic.add("PASS", "Passed")
	$objDic.add("SKIP", "Blocked")
	$objDic.add("ERROR", "Not Completed")

	; get steps of run
	__Log("updating test steps of run...")
	Local $lstRunSteps = $objRun.StepFactory().NewList("")

	Local $strRunCommentFail = ""
	For $j=1 To $lstRunSteps.Count
		Local $strStepId = StringRight($lstRunSteps.Item($j).Name, 4)
		Local $dataId = $strTestId & ".TestStep_" & $strStepId
		ProgressSet($r/$lstTestInstances.Count*100, "S-" & $strStepId)
;~ 			__Log("call dict: key => " & $dataId)

		Local $strStepStatus = "ERROR" ;$objDic.Item($dicReport.Item($dataId & "-result"))  ; convert status via dictionary to hp alm status
		__Log("#" & $j & ": Name = " & $lstRunSteps.Item($j).Name & ", Status = " & $strStepStatus)

		$lstRunSteps.Item($j).Status = $strStepStatus ; Failed,Blocked,No Run,Not Completed,Passed
;~ 			$intTestDuration += Int($dicReport.Item($dataId & "-duration"))
;~ 			Local $strReason = $dicReport.Item($dataId & "-reason")
;~ 			If $strReason <> "none" Then $strRunCommentFail &= $strReason & @CRLF


		If Not $DEBUG_DONT_POST_RESULTS Then $lstRunSteps.Item($j).Post()

		; run status is no run, assign negative status to run
		If $strRunStatus == "No Run" And ($strStepStatus == "Not Completed" Or $strStepStatus == "Failed") Then $strRunStatus = $strStepStatus
	Next ; loop to next test step

	; still no run therefore no negative run status, go passed
	If $strRunStatus == "No Run" Then $strRunStatus = "Passed"
	; save final run status
	$objRun.Status = $strRunStatus
	$objRun.Field("RN_COMMENTS") = $strRunCommentFail


	Local $objRunAttachments = $objRun.Attachments
	Local $objRunAttachment = $objRunAttachments.AddItem(Null)
	$objRunAttachment.FileName = $PARAM_PATH_XMLDIFF
	$objRunAttachment.Description = "diff xml"
	$objRunAttachment.Type = 1 ; 1 = TDATT_FILE, 2 = TDATT_INTERNET
	$objRunAttachment.Save(True) ; upload to server (True: wait for completion)
	$objRunAttachment.Post() ; update database

;~ 		Local $objExStrg = $objRunAttachment.AttachmentStorage
;~ 		$objExStrg.ClientPath = $PARAM_PATH_XMLDIFF
;~ 		$objExStrg.Save "diff.xml", True


;~ 		$objRunAttachment = $objRunAttachments.AddItem(Null)
;~ 		$objRunAttachment.FileName = $PARAM_PATH_XMLEXPECT
;~ 		$objRunAttachment.Description = ""
;~ 		$objRunAttachment.Type = 1 ; 1 = TDATT_FILE, 2 = TDATT_INTERNET
;~ 		$objRunAttachment.Post()

;~ 		$objRunAttachment = $objRunAttachments.AddItem(Null)
;~ 		$objRunAttachment.FileName = $PARAM_PATH_XMLRESULT
;~ 		$objRunAttachment.Description = ""
;~ 		$objRunAttachment.Type = 1 ; 1 = TDATT_FILE, 2 = TDATT_INTERNET
;~ 		$objRunAttachment.Post()

		If Not $DEBUG_DONT_POST_RESULTS Then $objRun.Post()

EndFunc


;~ Given string: <a href="123">
;~ Usage: __GetValueOfAttribute("<a href='123'>", "href")
;~ Returns: "123"
Func __GetValueOfAttribute($strSource, $strAttribute)
	If StringLen($strSource) == 0 Then Return "no attribute given"
	Local $intLenAttribute = StringLen($strAttribute)
	If StringLen($strAttribute) == 0 Then Return "no attribute given"
	Local $intPosAttribute = StringInStr($strSource, $strAttribute, 1)
	If ($intPosAttribute == 0 Or $intLenAttribute == 0) Then Return "attribute """ & $strAttribute & """ not found"
	Local $intPosValue = $intPosAttribute+$intLenAttribute+2
	If (StringMid($strSource, $intPosValue-2, 2) <> "=""") Then Return "source malformed (must be: attribute=""value"""
	Local $intEndValue = StringInStr($strSource, """", 1, 1, $intPosValue+1)
	Local $strValue = StringMid($strSource, $intPosValue, $intEndValue-$intPosValue)
	Return $strValue
EndFunc

Func __GetTestDurationFromXmlData($arrReport)
	Local $iLen = $arrReport[0]
	; -1 to allow reading result without exception
	For $i = 1 To $iLen-1
		Local $strLine = StringStripWS($arrReport[$i], 1+2)
		Local $isTestSuite = StringInStr($strLine, "<testsuite", 2) <> 0
		Local $hasTime = StringInStr($strLine, "time=""", 2) <> 0

		; next line contains results
		If $isTestSuite And $hasTime Then Return __GetValueOfAttribute($strLine, "time")
	Next
EndFunc

	; returns skipped for blocked
	; return failure for failed
	; returns testcase for passed

Func __GetTestCaseStatusFromXmlData($strNumber, $arrReport)
	Local $iLen = $arrReport[0]
	; -1 to allow reading result without exception
	For $i = 1 To $iLen-1
		Local $strLine = StringStripWS($arrReport[$i], 1+2)
		Local $strResult = StringStripWS($arrReport[$i+1], 1+2)
		Local $isTestCase = StringInStr($strLine, "<testcase", 2) <> 0
		Local $isCurrentTest = StringInStr($strLine, "name=""TestStep_" & $strNumber, 2) <> 0

		; next line contains results
		If $isTestCase And $isCurrentTest Then
			; find beginning of tag
			Local $intResultStart = StringInStr($strResult, "<")+1
			; find ending of tag by searching for " " or "/"
			Local $intResultEnd = StringInStr($strResult, " ", 2, 1, $intResultStart)
			; return the lower number, assuming this is closer to the tagname
			If ($intResultEnd == 0) Then $intResultEnd = StringInStr($strResult, "/", 2, 1, $intResultStart)
			Local $strReturn =  StringMid($strResult, $intResultStart, $intResultEnd-$intResultStart)
			__Log($strNumber & " contains xml-result: " & $strReturn)
			Return $strReturn
		EndIf
	Next
EndFunc

Func __ExecSQL($sql)
	__Log("__ExecSQL()")
	__CheckObj($objOTA)
	__Log("running: " & $sql)
	Local $objCmd = $objOTA.Command()
	$objCmd.CommandText = $sql;
	Local $objResult = $objCmd.Execute()
	If Not IsObj($objResult) Then __Halt("Problem in Query", "Could not get result for: " & @CR & $objCmd.CommandText)

	Return $objResult
EndFunc

Func __GetTestSetByCycleId($strId)
	__Log("__GetTestSetByCycleId()")
	__CheckObj($objOTA)
	Local $objTestSetFactory = $objOTA.TestSetFactory
    Local $objTestSetFilter = $objTestSetFactory.Filter
	$objTestSetFilter.Filter("CY_CYCLE_ID") = $strId
	Local $lstTestSets = $objTestSetFactory.NewList($objTestSetFilter.Text)
	If $lstTestSets.Count <> 1 Then
		__Log($lstTestSets.Count & " test set found for cycle id: " & $strId)
		Return Null
	EndIf
	Return $lstTestSets.Item(1)
EndFunc

; needs to be rewritten to use TestInstance
Func __GetTestInstanceByCycleId($strId)
	__Log("__GetTestSetByCycleId()")
	__CheckObj($objOTA)
	Local $objTestInstanceFactory = $objOTA.TestInstanceFactory
    Local $objTestInstanceFilter = $objTestInstanceFactory.Filter
	$objTestInstanceFilter.Filter("TS_TEST_ID") = $strId
	Local $lstTestInstance = $objTestInstanceFactory.NewList($objTestInstanceFilter.Text)
	If $lstTestInstance.Count <> 1 Then __Halt($lstTestInstance.Count & " test set found for cycle id: " & $strId)
	Return $lstTestInstance.Item(1)
EndFunc

Func __GetTestSetsBySql($objFolder)
	__Log("__GetTestSets()")
	Local $sPath = $objFolder.Path
	__Log("Looking up testsets in subject """ & $sPath & """ (" & $objFolder.NodeID & ")")

	; TC_USER_01 => Automatable? part of TestInstance, should be part of TestSet
	Local $sqlResultTestSets = __ExecSQL("" & _
		"SELECT " & _
		"CY_CYCLE_ID " & _
		"FROM " & _
		"TESTCYCL " & _
		@CR & "INNER JOIN CYCLE ON TC_CYCLE_ID = CY_CYCLE_ID " & _
		@CR & "INNER JOIN TEST ON TS_TEST_ID = TC_TEST_ID " & _
		@CR & "WHERE " & _
		"TC_USER_01='True' AND CY_FOLDER_ID=" & $objFolder.NodeID & _
		" GROUP BY CY_CYCLE_ID")
;~ 		"TC_STATUS='No Run' AND TC_USER_01='True' AND CY_FOLDER_ID=" & $objFolder.NodeID)
	__CheckObj($sqlResultTestSets)
	__Log("found testsets by SQL: " & $sqlResultTestSets.RecordCount)
	Return $sqlResultTestSets
EndFunc

; SQL NOT REWRITTEN
Func __GetTestInstanceBySql($objFolder)
	__Log("__GetTestSets()")
	Local $sPath = $objFolder.Path
	__Log("Looking up testsets in subject """ & $sPath & """ (" & $objFolder.NodeID & ")")

	; TC_USER_01 => Automatable? part of TestInstance, should be part of TestSet
	Local $sqlResultTestSets = __ExecSQL("" & _
		"SELECT " & _
		"CY_CYCLE_ID " & _
		"FROM " & _
		"TESTCYCL " & _
		@CR & "INNER JOIN CYCLE ON TC_CYCLE_ID = CY_CYCLE_ID " & _
		@CR & "INNER JOIN TEST ON TS_TEST_ID = TC_TEST_ID " & _
		@CR & "WHERE " & _
		"TC_USER_01='True' AND CY_FOLDER_ID=" & $objFolder.NodeID & _
		" GROUP BY CY_CYCLE_ID")
;~ 		"TC_STATUS='No Run' AND TC_USER_01='True' AND CY_FOLDER_ID=" & $objFolder.NodeID)
	__CheckObj($sqlResultTestSets)
	__Log("found testsets by SQL: " & $sqlResultTestSets.RecordCount)
	Return $sqlResultTestSets
EndFunc

Func _Halt($strReason)
	ConsoleWriteError($strReason & @CRLF)
	Exit(-1)
EndFunc