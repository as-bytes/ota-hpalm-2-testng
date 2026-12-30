#Region ;**** Directives created by AutoIt3Wrapper_GUI ****
#AutoIt3Wrapper_UseUpx=n
#AutoIt3Wrapper_Change2CUI=Y
#AutoIt3Wrapper_Res_Fileversion=0.0.0.1
#AutoIt3Wrapper_Res_Fileversion_AutoIncrement=y
#AutoIt3Wrapper_Run_Tidy=n
#EndRegion ;**** Directives created by AutoIt3Wrapper_GUI ****
#include <Math.au3>
#include <String.au3>
#include <File.au3>
#include <WinAPI.au3>
#include <Date.au3>
#include "OTA_Test_Common.au3"

#cs
	; ---------------------------------------------------------------------------------------------------------------------------------------------
	;  to be able to use OTA_Test_Common, make sure HP ALM OTA Connectivity Add-In DLL's are registered via: regsvr32 WebClient.dll, OTAClient.dll
	; ---------------------------------------------------------------------------------------------------------------------------------------------

	Structure in HP ALM vs. Test NG
	|=================================
	|
	| TestFolder "TestAutomationTest"
	| (simple TestFolder in HP, 1st part of TestNG Suite Name)
	|_________
	|		  | TestSets "TestSuite1"
	|		  | (for each testset a TestNG testsuite.xml is generated, run separately and evaluated, right now each suite is run after the other, no parallisation implemented but possible)
	|		  |_______________________
	|		  |						  | TestCase "TC-150"
	|		  |						  | (each TestCase is a <test> in TestNG)
	|		  |						  |___________________
	|		  |						  |					  | TestCaseLink "Step-0122
	|		  |						  |                   | (each TestStep is a java class (ie. dfs.steps.TestStep_0122.java)
	|		  | 				      |                   |___________________________________________________________________
	|_...     |_...                   |_...               |_...
#ce

Global Const $strBrowser = "ie" ; ie | firefox | chrome

; dont post results to HP ALM, for debugging (default: False)
Global Const $DEBUG_DONT_POST_RESULTS = False ;True
; dont create full testsuite, only use 1 step per testcase to speed up execution, for debugging (default: False)
Global Const $DEBUG_ONLY_ONE_STEP = True ;True
; dont create testsuite (will only be shown in console (will cause Halt after xml creation)
Global Const $DEBUG_ONLY_SHOW_XML = False ;True

ProgressOn("HPALM2TestNG", "Initializing", "reading login data")
__ReadIni() ; get hp login and proxy data
ProgressSet(25, "connecting to HP ALM")
__Init() ; initialize hp alm connection
ProgressSet(50, "logging into HP ALM")
__Connect() ; connect to hp alm
__AutomatedTests() ; get testset from hp alm, generate xml suite, start testng, post results to hp alm
__Disconnect() ; disconnect from hp alm

Exit (1)


Func __AutomatedTests()
	__CheckObj($objOTA)
	__Log("__GetAutomatedTests()")
	ProgressSet(90, "connecting to HP ALM database")
	Local $objAutomationFolder = $objOTA.TestSetTreeManager().NodeByPath("Root\Archiv\NGCC\TestAutomationTest")
	__CheckObj($objAutomationFolder)
	Local $sqlResultTestSets = __GetTestSetsBySql($objAutomationFolder)

	; for each test set, create testsuite.xml, run testsuite.xml, evaluate results back into HP ALM
	; testsets from testautomationfolder
	For $i = 1 To $sqlResultTestSets.RecordCount
		; get test set object
		Local $objTestSet = __GetTestSetByCycleId($sqlResultTestSets.FieldValue("CY_CYCLE_ID"))
		; generate test suite name for testsuite.xml and for the results.xml to have a unique name for the current test
		Local $strSuiteName = $objAutomationFolder.Name & "." & $objTestSet.Name
		; create the testsuite.xml from the test set and return the filepath
		; a test set can have multiple tests!
		Local $strXmlSuite = __CreateXmlFromTestSets($strSuiteName, $objTestSet)
		; execute the given testsuite.xml and return the filepath to its report.xml
		Local $strReport = __ExecuteSelenium($strXmlSuite)
		; evaluate given report.xml and enter according run and results into HP ALM, return run object

;~ 		$strReport = "D:\Dropbox\Java\Test Automation Selenium\reports\120830-130022.27"

		; if a report should be attached, i would attach per run, a good report is: [reportFolder]/[TestSetFolder.TestSetName}/[TestCaseID].html (e.g. /TestAutomationTest.TestSuite2/TC-150.html)
		; a suite related report would be [reportFolder]/emailable-report.html
		__EvaluateResultXml($strSuiteName, $strReport, $objTestSet)
		$sqlResultTestSets.Next
	Next

	__Log("all tests have been checked")
EndFunc   ;==>__AutomatedTests


Func __CreateXmlFromTestSets($strSuiteName, $objTestSet)
	__Log("__CreateXmlFromTestSets()")

	Local $strXml = StringFormat("<suite verbose=""-1"" name=""%s"" configfailurepolicy=""%s"" preserve-order=""%s"">", $strSuiteName, "skip", "true")
	$strXml &= StringFormat(@CR & @TAB & "<parameter name=""timeout.msecWaitElementAppear"" value=""%s"" />", 4000)
	$strXml &= StringFormat(@CR & @TAB & "<parameter name=""timeout.msecCheckElementExists"" value=""%s"" />", 500)
	$strXml &= StringFormat(@CR & @TAB & "<parameter name=""timeout.msecWaitPageLoaded"" value=""%s"" />", 30000)

	; ie|firefox|chrome(disabled -no advanced user input)
	$strXml &= StringFormat(@CR & @TAB & "<parameter name=""selenium.browser"" value=""%s"" />", "ie")
	; http://ch-int2-emb-cda.mercedes....

	Local $strUrl = ""
	Local $strAutoTestEnv = $objTestSet.Field("CY_USER_04")
	__Log("checking url and package for:" & $strAutoTestEnv)
	Local $arrAutoTestEnv = StringSplit($strAutoTestEnv, "-", 1 + 2)
	Local $strTarget = $arrAutoTestEnv[0] ; TargetWebsite: EMB, IC, MBC...
	Local $strEnv = $arrAutoTestEnv[1] ; TargetEnvironment: PROD, INT1, INT2, DEV1, DEV2...
	Local $strSLD = "";$arrAutoTestEnv[2] ; TargetSubLevelDomain: CH, DE, NL, IT...


	; Environment is declared as field in TestSets (CY_USER_04 -> AutoTest Env)
	Local $strPackage = ""
	Local $strUrl = ""
	If $strTarget == "EMB" Then
		$strPackage = "emb"
		Switch ($strEnv)
			Case "PROD"
				$strUrl = "http://www.mercedes-benz.ch"
			Case "INT1"
				$strUrl = "http://ch-int1-emb-cda.mercedes-benz.com/content/switzerland/mpc/mpc_switzerland_website/de/home_mpc/passengercars.flash.html"
			Case "INT2"
				$strUrl = "http://ch-int2-emb-cda.mercedes-benz.com/content/switzerland/mpc/mpc_switzerland_website/de/home_mpc/passengercars.flash.html"
			Case Else
				__Halt("AutoTestEnv given not listed: " & $strAutoTestEnv)
		EndSwitch
	ElseIf $strTarget == "IC" Then
		$strPackage = "internetcaluclator"
		Switch ($strEnv)
			Case "PROD"
				$strUrl = "http://www.mercedes-benz.ch"
			Case "INT1"
				$strUrl = "http://ch-int1-emb-cda.mercedes-benz.com/content/switzerland/mpc/mpc_switzerland_website/de/home_mpc/passengercars.flash.html"
			Case "INT2"
				$strUrl = "http://ch-int2-emb-cda.mercedes-benz.com/content/switzerland/mpc/mpc_switzerland_website/de/home_mpc/passengercars.flash.html"
			Case Else
				__Halt("AutoTestEnv given not listed: " & $strAutoTestEnv)
		EndSwitch
	ElseIf $strTarget == "MBC" Then
		$strPackage = "mbc"
		Switch ($strEnv)
			Case "INT1"
				$strUrl = "https://mbcpos-int1.i.daimler.com"
			Case "INT2"
				$strUrl = "https://mbcpos-int2.i.daimler.com"
			Case Else
				__Halt("AutoTestEnv given not listed: " & $strAutoTestEnv)
		EndSwitch
	Else
		__Halt("AutoTestEnv given not listed: " & $strAutoTestEnv)
	EndIf


	$strXml &= StringFormat(@CR & @TAB & "<parameter name=""selenium.url"" value=""%s"" />", $strUrl)
	; combine below (e.g. 1 & 2 = debug=3)
	; 0: off, 1: don't close browser @aftertest, bug: firefox test won't stop, 2: increase tc timeout (ie. for step-by-step debug
	$strXml &= StringFormat(@CR & @TAB & "<parameter name=""debug"" value=""%s"" />", 0)

	; get test instances assigned to this testset
	Local $lstTestInstances = $objTestSet.TSTestFactory.NewList("")
	For $r = 1 To $lstTestInstances.Count
		Local $objTestInstance = $lstTestInstances.Item($r)
		Local $strTestCaseName = $objTestInstance.Field("TS_NAME")
		Local $strTestCaseStatus = $objTestInstance.Field("TS_STATUS")
		Local $strTestCaseExecStatus = $objTestInstance.Field("TS_EXEC_STATUS")
		Local $strTestCaseId = $objTestInstance.Field("TS_USER_01")
		Local $strTestCaseSteps = $objTestInstance.Field("TS_STEPS")
		ProgressSet($r / $lstTestInstances.Count * 100, "reading TestSteps", $strTestCaseId)

		__Log(@TAB & "#" & $r & ": " & $strTestCaseName)
		__Log(StringFormat(@TAB & "Status: %s, Execution: %s, TC-Id: %s, TestSteps #: %s", $strTestCaseStatus, $strTestCaseExecStatus, $strTestCaseId, $strTestCaseSteps))

		$strXml &= StringFormat(@CR & @TAB & "<test time-out=""%s"" enabled=""true"" name=""%s"" preserve-order=""true"" >", 60 * 5 * 1000, $strTestCaseId)
		$strXml &= @CR & @TAB & @TAB & "<classes>"

		Local $lstTestSteps = $objTestInstance.Test.DesignStepFactory().NewList("")

		; @TODO
		; allow to disable TestCases (TestSteps) by not using the Status "Ready" instead ie. using Status "In Review"
		; print out the skipping in AutoIt Log

		For $j = 1 To $lstTestSteps.Count
			; get test id (TC-XXX) from original linked test
			Local $objTestFactory = $objOTA.TestFactory
			__CheckObj($objTestFactory, "no object factory")
			Local $objTestFilter = $objTestFactory.Filter()
			__CheckObj($objTestFilter, "no filter object")
			Local $objLinkedTest
			If $lstTestSteps.Item($j).LinkTestId <> 0 Then
				__Log(@TAB & "test is linked, looking up original test")
				$objTestFilter.Filter("TS_TEST_ID") = $lstTestSteps.Item($j).LinkTestId
				Local $lstLinkedTests = $objTestFactory.NewList($objTestFilter.Text)
				__CheckObj($lstLinkedTests, "linked test list is no object")
				If ($lstLinkedTests.Count == 0) Then __Halt("linked test list is empty")
				$objLinkedTest = $lstLinkedTests.Item(1)

				; @TODO package is defined as test suite wide parameter, needs to be specified for each test case, somehow or even each test step
				Local $strTestObject = $strPackage

				__Log(@TAB & @TAB & "#" & $j & ": " & $objLinkedTest.Name & " [Status: " & $objLinkedTest.Field("TS_STATUS") & "]")
				Local $strTestStepNumber = StringRight($objLinkedTest.Field("TS_USER_01"), 4) ; pattern is always S-XXXX

				Local $strClassLine = StringFormat("<class name=""com.daimler.dfs.%s.teststeps.TestStep_%s"" />", $strTestObject, $strTestStepNumber)
				Local $strClassDesc = "<!-- " & $objLinkedTest.Field("TS_NAME") & " -->"

				If $objLinkedTest.Field("TS_STATUS") <> "Ready" Then
					$strXml &= @CR & @TAB & @TAB & @TAB & "<!-- Status: " & $objLinkedTest.Field("TS_STATUS") & " -->"
					$strXml &= @CR & @TAB & @TAB & @TAB & $strClassDesc
					$strXml &= @CR & @TAB & @TAB & @TAB & "<!-- " & $strClassLine & "-->"
				Else
					$strXml &= @CR & @TAB & @TAB & @TAB & $strClassDesc
					$strXml &= @CR & @TAB & @TAB & @TAB & $strClassLine
				EndIf
			Else
				__Log(@TAB & "no linked tests, given test step is original test")
;~ 				$objLinkedTest = $lstTestSteps.Item($j).ParentTest

;~ 				Local $strTestObject = $objLinkedTest.Field("TS_USER_03")

;~ 				Local $strTestStepNumber = $objLinkedTest.Field("TS_USER_01"); pattern is always S-XXXX
;~ 				$strXml &= StringFormat(@CR & @TAB & @TAB & @TAB & "<class name=""%s.TestStep_%s"" />", "com.daimler.dfs.teststeps", $strTestStepNumber)
			EndIf


;~ 			Local $strTestStepNumber = StringRight($objLinkedTest.Field("TS_USER_01"), 4) ; pattern is always S-XXXX
			ProgressSet($r / $lstTestInstances.Count * 100, "S-" & $strTestStepNumber)

			If $DEBUG_ONLY_ONE_STEP Then ExitLoop
		Next
		$strXml &= @CR & @TAB & @TAB & "</classes>"
		$strXml &= @CR & @TAB & "</test>"
	Next
	$strXml &= @CR & "</suite>"

	__Log($strXml)
	Local $strLogTemp = @TempDir & "\" & @ScriptName & ".tmp"
	; need file open to set encoding
	__Log("creating file at: " & $strLogTemp & "... ")

	Const $CREATE_DIR_IF_NOT_EXISTS = 8
	Const $WRITE_MODE = 2
	Const $UTF8 = 256

	Local $objFile = FileOpen($strLogTemp, $CREATE_DIR_IF_NOT_EXISTS+$WRITE_MODE+$UTF8)
	__Log("Result: " & $objFile)
	FileWrite($objFile, $strXml)
	FileClose($objFile)

	If Not $DEBUG_ONLY_SHOW_XML Then
		Local $strFilePath = @TempDir & "\testng." & $strSuiteName & ".xml"
		If FileExists($strFilePath) Then FileMove($strFilePath, $strFilePath & ".bak", 1) ; back up prev. suite
		FileCopy($strLogTemp, $strFilePath, 1)
		;FileWrite($strFilePath, $strXml)
		__Log("created test suite xml at: " & $strFilePath)
	Else
		Run("notepad """ & $strLogTemp & """")
		Sleep(1000)
		__Halt("Debug - XML created")
	EndIf
	Return $strFilePath
EndFunc   ;==>__CreateXmlFromTestSets


Func __ExecuteSelenium($strXmlSuite)
	__Log("__ExecuteSelenium()")

	Local $strTimeOfExecution = @YEAR & @MON & @MDAY & @HOUR & @MIN & @SEC

	Local $strPathToProject = "C:/Users/kime/Documents/NetBeansProjects/UNITE-TestTools/Test Automation Selenium"
	Local $strPathToJava = """""C:\Program Files\Java\jdk1.7.0_17"""""
	Local $strPathToMaven = """C:\Program Files\NetBeans 7.3\java\maven\bin\mvn.bat"""
	Local $strPathToLog = """" & @TempDir & "\maven.log"""
;~ 	Local $strMavenCommands = "--offline --errors test > " & $strPathToLog
	Local $strMavenCommands = "-DreportFolder=reports/" & $strTimeOfExecution & " -o clean test  > " & $strPathToLog
	Local $strPathResults = $strPathToProject & "\reports"
	Local $strBatch = "mode con cols=140 lines=50 & set JAVA_HOME=" & $strPathToJava
	Local $strSuiteNameAsDefinedInPom = "testng-suite.xml"

	__Log("deleting previous maven log at: " & $strPathToLog)
	If FileExists($strPathToLog) Then FileDelete($strPathToLog)
	__Log("copying test suite into project folder: " & $strPathToProject & " as " & $strSuiteNameAsDefinedInPom)

	Local $prevSuite = ""
	Local $i = 0
	Do
		$i += 1
		$prevSuite = StringFormat("%s\%s_%04d.bak", $strPathToProject, $strSuiteNameAsDefinedInPom, $i)
	Until Not FileExists($prevSuite)

	If $prevSuite <> "" Then
		FileMove($strPathToProject & "\" & $strSuiteNameAsDefinedInPom, $prevSuite)
	Else
		__Log("could not backup previous suite")
	EndIf

	FileMove($strXmlSuite, $strPathToProject & "\" & $strSuiteNameAsDefinedInPom, 1)

	; for debug use /k, in production use /c
	Local $strCmd = @ComSpec & " /c " & $strBatch & "&" & $strPathToMaven & " " & $strMavenCommands
	__Log("executing tests via: " & $strCmd)


	ProgressSet(0, "waiting for Selenium to finish", "Executing TestSuite")

	Sleep(1000)
	ProgressOff()

	RunWait($strCmd, $strPathToProject)

	ProgressOn("HPALM2TestNG", "Executing TestSuite", "waiting for Selenium to finish")

	__Log("Maven Log: " & @CRLF & FileRead($strPathToLog))
;~ 	RunWait("notepad " & $strPathToLog)
	__Log("checking for reports at: " & $strPathResults)
	Local $arrReports = _FileListToArray($strPathResults, "*", 2) ; 2=folders only
	If Not IsArray($arrReports) Then
		; No report was generated, oh oh, waht toooo dooooooo?
		; this can be caused if selenium doesnt even start up
		__Log("no report found")
	Else
		__Log("test was executed at: " & $strTimeOfExecution)
		Local $strNewestReport = ""
		For $i = 1 To $arrReports[0]
			Local $strTimeOfReport = FileGetTime($strPathResults & "\" & $arrReports[$i], 1, 1)
			Local $dateDiff = _DateDiff("s", __ConvertDateString($strTimeOfExecution), __ConvertDateString($strTimeOfReport))
;~ 			__Log("diff of " & @CR & __ConvertDateString($strTimeOfExecution) & @CR & "and" & @CR & __ConvertDateString($strTimeOfReport))
;~ 			__Log("report: " & $arrReports[$i] & " from " & FileGetTime($strPathResults & "\" & $arrReports[$i], 1, 1) & " with diff (in s): " & $dateDiff)  ;1=creation date, 1=timestring
			If ($dateDiff > 0) Then
				__Log("last report was: " & $arrReports[$i])
				$strNewestReport = $arrReports[$i]
				ExitLoop
			EndIf
		Next

		If FileExists($strPathToLog) Then
			__Log("copying maven log into report folder: " & $strPathResults & "\" & $strNewestReport)
			FileCopy($strPathToLog, $strPathResults & "\" & $strNewestReport, 1)
		EndIf

		__Log("Maven Log: " & @CRLF & FileRead($strPathToLog))

		If ($strNewestReport == "") Then
			; what to do? try to evaluate data from maven log??
			__Halt("no new report folder was found, cannot evaluate results")
		Else
			Return $strPathResults & "\" & $strNewestReport
		EndIf
	EndIf

EndFunc   ;==>__ExecuteSelenium


; current problem, run for each test is put into the same test and not into extra test ie testinstance tc-150 contains runs for tc-150 and tc-056
Func __EvaluateResultXml($strSuite, $strFolderReports, $objTestSet)
	__Log("__EvaluateResultXml()")
	Local Const $FILESONLY = 1

	Local $strReportIni = $strFolderReports & "\" & $strSuite & ".ini" ; hardcoded in surefire, cannot choose dynamic name :( it seems

	If Not FileExists($strReportIni) Then __Halt("Report missing at: " & $strReportIni)

	Local $arrReport
	_FileReadToArray($strReportIni, $arrReport)

	Local $dicReport = ObjCreate("Scripting.Dictionary")
	For $i = 1 To $arrReport[0]
		Local $strCurrentLine = $arrReport[$i]
		If StringLeft($strCurrentLine, 1) == "#" Then ContinueLoop
		Local $arrKeyVal = StringSplit($strCurrentLine, "=", 1 + 2)
		__Log("create dict: key -> val => " & $arrKeyVal[0] & " -> " & $arrKeyVal[1])
		$dicReport.add($arrKeyVal[0], $arrKeyVal[1])
	Next

	Local $intTestDuration = 0 ;only int allowed

	If $DEBUG_DONT_POST_RESULTS Then __Log("DONT POST is set, not saving any changes!")

	; get test instances assigned to this testset
	Local $lstTestInstances = $objTestSet.TSTestFactory.NewList("")
	Local $strTestSetName = $objTestSet.Name
	; go through all test instances from the current test set

	Local $strEnv = $objTestSet.Field("CY_USER_04")

	If $strEnv == "" Then $strEnv = "NoEnv"

	For $r = 1 To $lstTestInstances.Count
		Local $objTestInstance = $lstTestInstances.Item($r)
		Local $strTestCaseName = $objTestInstance.Name
		Local $strTestId = $objTestInstance.Field("TS_USER_01")

		ProgressSet($r / $lstTestInstances.Count * 100, "reading results", $strTestId)
		; create run for current test instance
		__Log("trying to create run for testset '" & $strTestSetName & "' and test '" & $strTestCaseName & "'")

		Local $strRunStatus = "No Run" ; default state is no run
		Local $strTimeOfExecution = @YEAR & @MON & @MDAY & @HOUR & @MIN & @SEC ; get timestamp of execution to determine report folder
;~ 		Local $objTestInstance = $objTSTestInstances.Item(1)  ; since we filter by id, only 1 can be found
		; add empty virtual run to current test instance
		Local $objRun = $objTestInstance.RunFactory.AddItem(Null)
;~ 		Local $objRun = $objRunFactory.AddItem(Null)
		$objRun.Status = $strRunStatus ; Failed,Blocked,No Run,Not Completed,Passed
		$objRun.Name = $strSuite & "." & $strTestId & "." & $strEnv & "-[" & $strBrowser & "]." & $strTimeOfExecution

		$objRun.Field("RN_HOST") = "n/a"
		$objRun.Field("RN_TESTER_NAME") = __ReadIniNotEmpty("OTA" & ".cfg", "Login", "User")
		If Not $DEBUG_DONT_POST_RESULTS Then $objRun.Post()
		__Log("new run created: " & $objRun.Name)
		__Log("run status: " & $objRun.Status)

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
		For $j = 1 To $lstRunSteps.Count
			; will only work if 1 step per Parent => TestCase

			Local $strStepId = StringRight($lstRunSteps.Item($j).Name, 4)
			Local $dataId = $strTestId & ".TestStep_" & $strStepId
			ProgressSet($r / $lstTestInstances.Count * 100, "reading S-" & $strStepId)

;~ 			If test step was skipped in suite creation due to e.g. status In Review, it will show status = "" here, catch this problem:
			Local $strStepStatus = $objDic.Item($dicReport.Item($dataId & "-result")) ; convert status via dictionary to hp alm status
			If $strStepStatus == "" Then $strStepStatus = "N/A"

			__Log("#" & $j & ": Name = " & $lstRunSteps.Item($j).Name & ", Status = """ & $strStepStatus & """ from " & $dataId & "-result => " & $dicReport.Item($dataId & "-result"))

			$lstRunSteps.Item($j).Status = $strStepStatus ; Failed,Blocked,No Run,Not Completed,Passed
			$intTestDuration += Int($dicReport.Item($dataId & "-duration"))
			Local $strReason = $dicReport.Item($dataId & "-reason")
			If $strReason <> "none" Then $strRunCommentFail &= $strReason & @CRLF


			If Not $DEBUG_DONT_POST_RESULTS Then $lstRunSteps.Item($j).Post()

			; run status is no run, assign negative status to run
			If $strRunStatus == "No Run" And $strStepStatus == "" Then $strRunStatus = "Not Completed"
			If $strRunStatus == "No Run" And $strStepStatus == "N/A" Then $strRunStatus = "Not Completed"
			If $strRunStatus == "No Run" And ($strStepStatus == "Not Completed" Or $strStepStatus == "Failed") Then $strRunStatus = $strStepStatus
		Next ; loop to next test step

		; still no run therefore no negative run status, go passed
		If $strRunStatus == "No Run" Then $strRunStatus = "Passed"
		; save final run status
		$objRun.Status = $strRunStatus
		$objRun.Field("RN_COMMENTS") = $strRunCommentFail
		$objRun.Field("RN_DURATION") = $intTestDuration

;~ 		Local $objRunAttachments = $objRun.Attachments
;~ 		Local $objRunAttachment = $objRunAttachments.AddItem(Null)
;~ 		$objRunAttachment.FileName = $strReport & "\" & $strSuite & "\" & $strTestCaseName & ".html"
;~ 		$objRunAttachment.Type = 1 ; 1 = TDATT_FILE, 2 = TDATT_INTERNET
;~ 		$objRunAttachment.Post()

		If Not $DEBUG_DONT_POST_RESULTS Then $objRun.Post()

	Next ; loop to next test case
EndFunc   ;==>__EvaluateResultXml


; current problem, run for each test is put into the same test and not into extra test ie testinstance tc-150 contains runs for tc-150 and tc-056
Func __EvaluateResultXml2($strSuite, $strFolderReports, $objTestSet)
	__Log("__EvaluateResultXml()")
	Local Const $FILESONLY = 1

	Local $strReportXml = $strFolderReports & "\" & "TEST-TestSuite.xml" ; hardcoded in surefire, cannot choose dynamic name :( it seems

	If Not FileExists($strReportXml) Then __Halt("Report missing at: " & $strReportXml)

	Local $arrReport
	_FileReadToArray($strReportXml, $arrReport)

	Local $strTestDuration = Int(__GetTestDurationFromXmlData($arrReport)) ;only int allowed

	If $DEBUG_DONT_POST_RESULTS Then __Log("DONT POST is set, not saving any changes!")

	; get test instances assigned to this testset
	Local $lstTestInstances = $objTestSet.TSTestFactory.NewList("")
	Local $strTestSetName = $objTestSet.Name
	; go through all test instances from the current test set
	For $r = 1 To $lstTestInstances.Count
		Local $objTestInstance = $lstTestInstances.Item($r)
		Local $strTestCaseName = $objTestInstance.Name
		Local $strTestId = $objTestInstance.Field("TS_USER_01")

		; create run for current test instance
		__Log("trying to create run for testset '" & $strTestSetName & "' and test '" & $strTestCaseName & "'")


		Local $strRunStatus = "No Run" ; default state is no run
		Local $strTimeOfExecution = @YEAR & @MON & @MDAY & @HOUR & @MIN & @SEC ; get timestamp of execution to determine report folder
;~ 		Local $objTestInstance = $objTSTestInstances.Item(1)  ; since we filter by id, only 1 can be found
		; add empty virtual run to current test instance
		Local $objRun = $objTestInstance.RunFactory.AddItem(Null)
;~ 		Local $objRun = $objRunFactory.AddItem(Null)
		$objRun.Status = $strRunStatus ; Failed,Blocked,No Run,Not Completed,Passed
		$objRun.Name = $strSuite & "." & $strTestId & "." & $strTimeOfExecution
		$objRun.Field("RN_DURATION") = $strTestDuration
		$objRun.Field("RN_HOST") = "n/a"
		$objRun.Field("RN_TESTER_NAME") = "aschikora"
		If Not $DEBUG_DONT_POST_RESULTS Then $objRun.Post()
		__Log("new run created: " & $objRun.Name)
		__Log("run status: " & $objRun.Status)

		$objRun.CopyDesignSteps ; copy test steps from design steps from test instance
		If Not $DEBUG_DONT_POST_RESULTS Then $objRun.Post()

		; dictionary teststep result in xml to teststep result in hp alm
		Local $objDic = ObjCreate("Scripting.Dictionary")
		$objDic.add("failure", "Failed")
		$objDic.add("testcase", "Passed")
		$objDic.add("skipped", "Not Completed")

		; get steps of run
		__Log("updating test steps of run...")
		Local $lstRunSteps = $objRun.StepFactory().NewList("")

		For $j = 1 To $lstRunSteps.Count
			Local $strStepId = StringRight($lstRunSteps.Item($j).Name, 4)
			Local $strStepStatus = __GetTestCaseStatusFromXmlData($strStepId, $arrReport) ; find teststep in report and get result
			$strStepStatus = $objDic.Item($strStepStatus) ; convert status via dictionary to hp alm status

;~ 			If test step was skipped in suite creation due to e.g. status In Review, it will show status = "" here, catch this problem:
			If $strStepStatus == "" Then $strStepStatus = "N/A"

			__Log("#" & $j & ": Name = " & $lstRunSteps.Item($j).Name & ", Status = " & $strStepStatus)

			$lstRunSteps.Item($j).Status = $strStepStatus ; Failed,Blocked,No Run,Not Completed,Passed
			If Not $DEBUG_DONT_POST_RESULTS Then $lstRunSteps.Item($j).Post()

			; run status is no run, assign negative status to run
			If $strRunStatus == "No Run" And ($strStepStatus == "Not Completed" Or $strStepStatus == "Failed") Then $strRunStatus = $strStepStatus
		Next ; loop to next test step

		; still no run therefore no negative run status, go passed
		If $strRunStatus == "No Run" Then $strRunStatus = "Passed"
		; save final run status
		$objRun.Status = $strRunStatus
		If Not $DEBUG_DONT_POST_RESULTS Then $objRun.Post()

	Next ; loop to next test case
EndFunc   ;==>__EvaluateResultXml2

;~ Given string: <a href="123">
;~ Usage: __GetValueOfAttribute("<a href='123'>", "href")
;~ Returns: "123"
Func __GetValueOfAttribute($strSource, $strAttribute)
	If StringLen($strSource) == 0 Then Return "no attribute given"
	Local $intLenAttribute = StringLen($strAttribute)
	If StringLen($strAttribute) == 0 Then Return "no attribute given"
	Local $intPosAttribute = StringInStr($strSource, $strAttribute, 1)
	If ($intPosAttribute == 0 Or $intLenAttribute == 0) Then Return "attribute """ & $strAttribute & """ not found"
	Local $intPosValue = $intPosAttribute + $intLenAttribute + 2
	If (StringMid($strSource, $intPosValue - 2, 2) <> "=""") Then Return "source malformed (must be: attribute=""value"""
	Local $intEndValue = StringInStr($strSource, """", 1, 1, $intPosValue + 1)
	Local $strValue = StringMid($strSource, $intPosValue, $intEndValue - $intPosValue)
	Return $strValue
EndFunc   ;==>__GetValueOfAttribute

Func __GetTestDurationFromXmlData($arrReport)
	Local $iLen = $arrReport[0]
	; -1 to allow reading result without exception
	For $i = 1 To $iLen - 1
		Local $strLine = StringStripWS($arrReport[$i], 1 + 2)
		Local $isTestSuite = StringInStr($strLine, "<testsuite", 2) <> 0
		Local $hasTime = StringInStr($strLine, "time=""", 2) <> 0

		; next line contains results
		If $isTestSuite And $hasTime Then Return __GetValueOfAttribute($strLine, "time")
	Next
EndFunc   ;==>__GetTestDurationFromXmlData

; returns skipped for blocked
; return failure for failed
; returns testcase for passed

Func __GetTestCaseStatusFromXmlData($strNumber, $arrReport)
	Local $iLen = $arrReport[0]
	; -1 to allow reading result without exception
	For $i = 1 To $iLen - 1
		Local $strLine = StringStripWS($arrReport[$i], 1 + 2)
		Local $strResult = StringStripWS($arrReport[$i + 1], 1 + 2)
		Local $isTestCase = StringInStr($strLine, "<testcase", 2) <> 0
		Local $isCurrentTest = StringInStr($strLine, "name=""TestStep_" & $strNumber, 2) <> 0

		; next line contains results
		If $isTestCase And $isCurrentTest Then
			; find beginning of tag
			Local $intResultStart = StringInStr($strResult, "<") + 1
			; find ending of tag by searching for " " or "/"
			Local $intResultEnd = StringInStr($strResult, " ", 2, 1, $intResultStart)
			; return the lower number, assuming this is closer to the tagname
			If ($intResultEnd == 0) Then $intResultEnd = StringInStr($strResult, "/", 2, 1, $intResultStart)
			Local $strReturn = StringMid($strResult, $intResultStart, $intResultEnd - $intResultStart)
			__Log($strNumber & " contains xml-result: " & $strReturn)
			Return $strReturn
		EndIf
	Next
EndFunc   ;==>__GetTestCaseStatusFromXmlData

Func __ExecSQL($sql)
	__Log("__ExecSQL()")
	__CheckObj($objOTA)
	__Log("running: " & $sql)
	Local $objCmd = $objOTA.Command()
	$objCmd.CommandText = $sql;
	Local $objResult = $objCmd.Execute()
	__CheckObj($objResult, "Problem in Query. Could not get result for: " & @CR & $objCmd.CommandText)

	Return $objResult
EndFunc   ;==>__ExecSQL

Func __GetTestSetByCycleId($strId)
	__Log("__GetTestSetByCycleId()")
	__CheckObj($objOTA)
	Local $objTestSetFactory = $objOTA.TestSetFactory
	Local $objTestSetFilter = $objTestSetFactory.Filter
	$objTestSetFilter.Filter("CY_CYCLE_ID") = $strId
	Local $lstTestSets = $objTestSetFactory.NewList($objTestSetFilter.Text)
	If $lstTestSets.Count <> 1 Then __Halt($lstTestSets.Count & " test set found for cycle id: " & $strId)
	Return $lstTestSets.Item(1)
EndFunc   ;==>__GetTestSetByCycleId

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
EndFunc   ;==>__GetTestSetsBySql

