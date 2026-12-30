#include <WinAPI.au3>
; -----------------------------------------------
; before, regsvr32 WebClient.dll, OTAClient.dll
; -----------------------------------------------
Global $objOTA, $strServer, $strUser, $strPassword, $strDomain, $strProject, $strProxyHost, $strProxyPort, $strProxyUser, $strProxyPassword
Global $objError = ObjEvent("AutoIt.Error", "_ErrFunc")

_Init()
_ReadIni()
_Connect()
_GetTests()
_Disconnect()
Exit(1)

Func _GetTests()
	_Log("_GetTests()")
	_CheckObj($objOTA)
	Local $objTestFactory = $objOTA.TestFactory() ;get testfactory object from tdconnection
    Local $objTestFilter = $objTestFactory.Filter() ;get filter object from testfactory
    $objTestFilter.Filter("TS_TEST_ID") = "5758" ;set current filter
	
    ;Local $lstTestList = $objTestFilter.NewList() ;create a list from the current set filter
    Local $lstTestList = $objTestFactory.NewList($objTestFilter.Text) ;create a list from the current set filter
	_Log("filter hits: " & $lstTestList.Count, @ScriptLineNumber)
    If $lstTestList.Count = 0 Then
		_Log("no test found", @ScriptLineNumber)
    Else
		_Log("text: " & $objTestFilter.Text, @ScriptLineNumber)
		_Log("test-id: " & $lstTestList.Item(1).Id, @ScriptLineNumber)
		_Log("test-name: " & $lstTestList.Item(1).Name, @ScriptLineNumber)
		_Log("test-path: " & $lstTestList.Item(1).FullPath, @ScriptLineNumber)
		_Log("test-type: " & $lstTestList.Item(1).Type, @ScriptLineNumber)
		
		; .Type = "VAPI-XP-TEST"
		 If $lstTestList.Item(1).Type == "VAPI-XP-TEST" Then 
			_Log("is VAPI-XP-TEST", @ScriptLineNumber)

;~ 			Local $objAttachFactory = $lstTestList.Item(1).Attachments
;~ 			_Log("Attach-Fields... ")
;~ 			_List2String($objAttachFactory.Fields())
;~ 			Local $objAttachList = $objAttachFactory.NewList("")
;~ 			_Log("attach-count: " & $objAttachList.Count)
;~ 			For $objAttach In $objAttachList
;~ 			   _Log("attach-fname: " & $objAttach.FileName)
;~ 			   _Log("attach-name: " & $objAttach.Name)
;~ 			   Local $objStorage = $objAttach.AttachmentStorage()
;~ 			   $objStorage.ClientPath = "c:\users\alsc\Desktop\attach\" & $lstTestList.Item(1).Name & "\attachStorage"
;~ 			   _Log("downloading attach... ")
;~ 			   $objAttach.Load($objAttach.Name, True)
;~ 			   _Log("done")
;~ 			Next
			
			
			Local $objExtStorage = $lstTestList.Item(1).ExtendedStorage
			$objExtStorage.ClientPath = "c:\users\alsc\Desktop\"
			_Log("uploading attachment")
			$objExtStorage.Save("test.sr", True)
			
;~ 			Local $objExtStorage = $lstTestList.Item(1).ExtendedStorage
;~ 			$objExtStorage.ClientPath = "c:\users\alsc\Desktop\attach\" & $lstTestList.Item(1).Name & "\extStorage"
;~ 			_Log("Downloading all attachments to " & $objExtStorage.ClientPath, @ScriptLineNumber)
;~ 			$objExtStorage.Load("*.*", True)
			
;~ 			$lstTestList.Item(1).ExtendedStorage
;~ 			Local $objTestConfig = $lstTestList.Item(1).TestConfigFactory()
;~ 			_Log("TestConfig-Fields... ")
;~ 			_List2String($objTestConfig.Fields())
;~ 			Local $objTestConfigList = $objTestConfig.NewList("")
			
;~ 			Local $objTestCriterion = $lstTestList.Item(1).TestCriterionFactory()
;~ 			_Log("TestCriterion-Fields... ")
;~ 			_List2String($objTestCriterion.Fields())
;~ 			Local $objTestCriterionList = $objTestCriterion.NewList("")
		   
		 EndIf
		
		
		
		
		_Halt("Debug","Debug")
		_Log("test-steps#: " & $lstTestList.Item(1).DesStepsNum, @ScriptLineNumber)
		Local $objTestStepFactory = $lstTestList.Item(1).DesignStepFactory() ; get teststepfactory from test
		Local $lstTestSteps = $objTestStepFactory.NewList("")
		_Log("steps-count: " & $lstTestSteps.Count, @ScriptLineNumber)
		
		For $i=1 To $lstTestSteps.Count
		   Local $objTestStep =  $lstTestSteps.Item($i)
			_Log("--------------------------------------------")
			_Log("steps-id: " & $objTestStep.ID, @ScriptLineNumber)
			_Log("steps-name: " & $objTestStep.StepName, @ScriptLineNumber)
			_Log("steps-desc2: " & $objTestStep.EvaluatedStepDescription, @ScriptLineNumber)
			_Log("steps-desc: " & $objTestStep.StepDescription, @ScriptLineNumber)
			_Log("steps-expect: " & $objTestStep.StepExpectedResult, @ScriptLineNumber)
			_Log("steps-expect2: " & $objTestStep.EvaluatedStepExpectedResult, @ScriptLineNumber)
			_Log("steps-link: " & $objTestStep.LinkTest, @ScriptLineNumber)
			_Log("steps-link-id: " & $objTestStep.LinkTestID, @ScriptLineNumber)
			_Log("steps-parent: " & $objTestStep.ParentTest, @ScriptLineNumber)
			
			If $objTestStep.LinkTestID == 0 Then 
				_Log("no test parent found, trying to attach test case", @ScriptLineNumber)
				; test case cannot be attached afterwards, a new test step has to be created

			   Local $objTestStepNew = $objTestStepFactory.AddItem(Null) ; create new test step
			   If @error == 0 Then 
				  $objTestStepNew.LinkTest = Number($objTestStep.StepName) ; link to the test case id that is entered in the TestStep StepName of the original TestStep
				  $objTestStepNew.StepExpectedResult = $objTestStep.StepExpectedResult; for debugging set expected to previous expected
				  If @error == 0 Then 
					 _Log("no error occured, posting new test step... ", @ScriptLineNumber)
					 Local $iCount = $lstTestList.Item(1).DesStepsNum
					 $objTestStepNew.Post()
					 If ($iCount+1 ==  $lstTestList.Item(1).DesStepsNum) Then 
						_Log("successful")
						; delete original test step from factory
						_Log("deleting original test step... ", @ScriptLineNumber)
						$objTestStepFactory.RemoveItem($objTestStep.Id)
						If ($iCount ==  $lstTestList.Item(1).DesStepsNum) Then 
						   _Log("successful")
						Else
						   _Log("failed")
						   _Halt("Delete unsuccessful", "Tried to delete TestStep " & $objTestStep.ID)
						EndIf
					 Else
						_Log("failed")
						_Halt("Post unsuccessful", "Tried to post copy of TestStep " & $objTestStep.ID)
					 EndIf
				  Else
					 _Log("error occured, not posting changes", @ScriptLineNumber)
				  EndIf
			   Else
				  _Log("error occured, not posting changes", @ScriptLineNumber)
			   EndIf

				;ExitLoop ; for debugging only try once
				
				
;~ 				_Log("locking object... ")
;~ 				$objTestStep.LockObject()
;~ 				_Log(_IfTrueElse($objTestStep.IsLocked(), "locked", "unlocked"))
;~ 				
;~ 				If $objTestStep.IsLocked() Then 
;~ 					
;~ 				EndIf
;~ 				
;~ 				_Log("unlocking object... ")
;~ 				$objTestStep.UnLockObject()
;~ 				_Log(_IfTrueElse($objTestStep.IsLocked(), "locked", "unlocked"))
				
;~ 				$objTestStep.Post() ; commit changes
			EndIf
		 Next
		 
	EndIf	
 EndFunc
 
Func _List2String($arr)
   _Log("list count: " & $arr.Count)
   For $i=1 To $arr.Count
	  _Log($arr.Item($i), @ScriptLineNumber)
   Next
EndFunc
 
; will display MsgBox then Disconnect and exit with error code -1
Func _Halt($strTitle, $strText)
   Sleep(500)
   MsgBox(16+262144, $strTitle, $strText) ; warning icon + topmost
   If IsObj($objOTA) Then _Disconnect()
   Exit(-1)
EndFunc
 
; check for INI, if non-existent create INI, initialize COM object
Func _Init()
	_Log("_Init()")
	If Not FileExists(@ScriptName & ".ini") Then 
	   _Log("ini does not exist, creating it", @ScriptLineNumber)
		IniWrite(@ScriptName & ".ini", "Login", "Server", "http://<servername>:8080/qcbin")
		IniWrite(@ScriptName & ".ini", "Login", "User", "")
		IniWrite(@ScriptName & ".ini", "Login", "Password", "")
		
		IniWrite(@ScriptName & ".ini", "Project", "Domain", "")
		IniWrite(@ScriptName & ".ini", "Project", "Project", "")
		
		IniWrite(@ScriptName & ".ini", "Proxy", "Host", "")
		IniWrite(@ScriptName & ".ini", "Proxy", "Port", "3128")
		IniWrite(@ScriptName & ".ini", "Proxy", "User", "")
		IniWrite(@ScriptName & ".ini", "Proxy", "Password", "")
		ShellExecute(@ScriptFullPath & ".ini")
		_Halt("Settings not found", "Please enter settings into: " & @ScriptFullPath & ".ini")
	EndIf
	Global $objOTA = ObjCreate("TDApiOle80.TDConnection") ;TDApiOle80.TDConnection ; OTAClient.dll from Client Side Connectivity Add-In	
EndFunc

; get parameters necessary for connection from INI
Func _ReadIni()
	_Log("_ReadIni()")
	Global $strServer = _ReadIniNotEmpty(@ScriptName & ".ini", "Login", "Server")
	Global $strUser = _ReadIniNotEmpty(@ScriptName & ".ini", "Login", "User")
	Global $strPassword = _ReadIniNotEmpty(@ScriptName & ".ini", "Login", "Password")
	
	Global $strDomain = _ReadIniNotEmpty(@ScriptName & ".ini", "Project", "Domain")
	Global $strProject = _ReadIniNotEmpty(@ScriptName & ".ini", "Project", "Project")
	
	Global $strProxyHost = _ReadIniNotEmpty(@ScriptName & ".ini", "Proxy", "Host")
	Global $strProxyPort = _ReadIniNotEmpty(@ScriptName & ".ini", "Proxy", "Port")
	Global $strProxyUser = _ReadIniNotEmpty(@ScriptName & ".ini", "Proxy", "User")
	Global $strProxyPassword = _ReadIniNotEmpty(@ScriptName & ".ini", "Proxy", "Password")
EndFunc

; connect to HP ALM via data provided by INI
Func _Connect()
	_Log("_Connect()")
	_CheckObj($objOTA)
		
	_Log("setting proxy " & $strProxyHost & ":" & $strProxyPort & " for " & $strProxyUser, @ScriptLineNumber)
	$objOTA.SetProxyCredentials($strProxyHost, Number($strProxyPort), $strProxyUser, $strProxyPassword)
	
	_Log("connecting to server " & $strServer & "... ", @ScriptLineNumber)
	$objOTA.InitConnectionEx($strServer)
	_Log(_IfTrueElse($objOTA.Connected(), "connected", "not connected"))
	 
	_Log("logging in as " & $strUser & "... ", @ScriptLineNumber)
	$objOTA.Login($strUser, $strPassword)
	_Log(_IfTrueElse($objOTA.LoggedIn(), "logged in", "not logged in"))
	
	_Log("connecting to " & $strProject & " from " & $strDomain & "... ", @ScriptLineNumber)
	$objOTA.Connect($strDomain, $strProject)
	_Log(_IfTrueElse($objOTA.ProjectConnected(), "connected to project", "not connected to project"))
EndFunc

Func _IfTrueElse($blnIfTrue, $strTrue, $strFalse)
	If $blnIfTrue Then Return $strTrue
	Return $strFalse
EndFunc

; disconnect all connections made, Project, User, COM
Func _Disconnect()
	_Log("_Disconnect()")
	
	If IsObj($objOTA) And $objOTA.Connected() And $objOTA.LoggedIn() And $objOTA.ProjectConnected() Then 
		_Log("disconnecting from project... ", @ScriptLineNumber)
		$objOTA.Disconnect()
		_Log(_IfTrueElse($objOTA.ProjectConnected(), "connected", "disconnected"))
	EndIf
	
	If IsObj($objOTA) And $objOTA.Connected() And $objOTA.LoggedIn() Then
		_Log("logging user out... ", @ScriptLineNumber)
		$objOTA.Logout()
		_Log(_IfTrueElse($objOTA.LoggedIn(), "logged in", "logged out"))
	EndIf
	
	If IsObj($objOTA) And  $objOTA.Connected() Then 
		_Log("disconnecting from ALM... ", @ScriptLineNumber)
		$objOTA.ReleaseConnection()		
		_Log(_IfTrueElse($objOTA.Connected(), "connected", "disconnected"))		
	EndIf
EndFunc

; show error message if ini value is empty
Func _ReadIniNotEmpty($strFile, $strSection, $strKey)
	Local $strData = IniRead($strFile, $strSection, $strKey, "")
	If $strData == "" Then 
	   _Log("empty INI entry for " & $strSection & " in " & $strFile, @ScriptLineNumber)
	   ShellExecute(@ScriptFullPath & ".ini")
	   _Halt("INI Key empty", "No data found for [" & $strSection & "] - """ & $strKey & """ in " & $strFile)
	EndIf
	Return $strData
EndFunc

; print string to console, differentiate between function and simple text
Func _Log($strText, $intLine=0)
	$strText = StringReplace($strText, @CRLF, " ")
	If StringRight($strText, 2) == "()" Then 
		ConsoleWrite("- |== " & $strText & @CRLF)
	Else
		If $intLine <> 0 Then 
			ConsoleWrite("(" & $intLine & ") :  " & @Tab & "|-- " & $strText)
		Else
			ConsoleWrite($strText)
		EndIf
		If StringRight($strText, 4) <> "... " Then ConsoleWrite(@CRLF)
	EndIf
EndFunc

; abort script if object is none
Func _CheckObj($obj)
	If Not IsObj($obj) Then _Halt("Non-Object", "Given variable contains no object, aborting")
EndFunc

Func _ErrFunc()
	_Log("error occured, disconnecting. " & @CRLF & "err.number is: " & @TAB & hex($objError.number,8) & @CRLF & _
            "err.windescription:" & @TAB & $objError.windescription & @CRLF & _
            "err.description is: " & @TAB & $objError.description & @CRLF & _
            "err.source is: " & @TAB & $objError.source & @CRLF & _
            "err.helpfile is: " & @TAB & $objError.helpfile & @CRLF & _
            "err.helpcontext is: " & @TAB & $objError.helpcontext & @CRLF & _
            "err.lastdllerror is: " & @TAB & $objError.lastdllerror & @CRLF & _
            "err.scriptline is: " & @TAB & $objError.scriptline & @CRLF & _
            "err.retcode is: " & @TAB & $objError.retcode & @CRLF)
	SetError(1)
EndFunc