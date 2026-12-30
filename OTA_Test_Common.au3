Global $objError = ObjEvent("AutoIt.Error", "_ErrFunc")
Global $strServer, $strUser, $strPassword, $strDomain, $strProject, $strProxyHost, $strProxyPort, $strProxyUser, $strProxyPassword

; get parameters necessary for connection from INI
Func __ReadIni()
	__Log("__ReadIni()")
	Global $strServer = __ReadIniNotEmpty("OTA" & ".cfg", "Login", "Server")
	Global $strUser = __ReadIniNotEmpty("OTA" & ".cfg", "Login", "User")
	Global $strPassword = __ReadIniNotEmpty("OTA" & ".cfg", "Login", "Password")

	Global $strDomain = __ReadIniNotEmpty("OTA" & ".cfg", "Project", "Domain")
	Global $strProject = __ReadIniNotEmpty("OTA" & ".cfg", "Project", "Project")

;~ 	Global $strProxyHost = __ReadIniNotEmpty("OTA" & ".cfg", "Proxy", "Host")
;~ 	Global $strProxyPort = __ReadIniNotEmpty("OTA" & ".cfg", "Proxy", "Port")
;~ 	Global $strProxyUser = __ReadIniNotEmpty("OTA" & ".cfg", "Proxy", "User")
;~ 	Global $strProxyPassword = __ReadIniNotEmpty("OTA" & ".cfg", "Proxy", "Password")
EndFunc   ;==>__ReadIni

Global $objOTA


; converting YYYYMMDDHHMMSS to YYYY/MM/DD HH:MM:SS
Func __ConvertDateString($strDate)
	Local $yyyy = StringLeft($strDate, 4)
	Local $mo = StringMid($strDate, 5, 2)
	Local $dd = StringMid($strDate, 7, 2)
	Local $hh = StringMid($strDate, 9, 2)
	Local $mm = StringMid($strDate, 11, 2)
	Local $ss = StringMid($strDate, 13, 2)
	Return $yyyy & "/" & $mo & "/" & $dd & " " & $hh & ":" & $mm & ":" & $ss
EndFunc

; check for INI, if non-existent create INI, initialize COM object
Func __Init($strScriptName="", $strScriptPath="")
	$strScriptName = "OTA"
	$strScriptPath = @ScriptFullPath

	__Log("__Init()")
	If Not FileExists("OTA" & ".cfg") Then
		IniWrite("OTA" & ".cfg", "Login", "Server", "http://<servername>:8080/qcbin")
		IniWrite("OTA" & ".cfg", "Login", "User", "")
		IniWrite("OTA" & ".cfg", "Login", "Password", "")

		IniWrite("OTA" & ".cfg", "Project", "Domain", "")
		IniWrite("OTA" & ".cfg", "Project", "Project", "")

;~ 		IniWrite($strScriptName & ".cfg", "Proxy", "Host", "")
;~ 		IniWrite($strScriptName & ".cfg", "Proxy", "Port", "3128")
;~ 		IniWrite($strScriptName & ".cfg", "Proxy", "User", "")
;~ 		IniWrite($strScriptName & ".cfg", "Proxy", "Password", "")
		MsgBox(48, "Settings not found", "Please enter settings into: " & "OTA" & ".cfg")
		ShellExecuteWait("OTA" & ".cfg")
	EndIf
	$objOTA = ObjCreate("TDApiOle80.TDConnection") ;TDApiOle80.TDConnection ; OTAClient.dll from Client Side Connectivity Add-In
EndFunc   ;==>__Init


Func __PrintSetData($objTest, $strAdditional="")
	__Log("set-id #" & $objTest.Id & " - " & $objTest.Name & " [auto:" & $objTest.Field('TC_USER_01') & ", test:" & $objTest.Field('TC_TEST_ID') & ")" & $strAdditional)
EndFunc

Func __PrintTestData($objTest, $strAdditional="")
	__Log("test-id #" & $objTest.Id & " - " & $objTest.Name & " [type:" & $objTest.Type & ", steps:" & $objTest.DesStepsNum & ")" & $strAdditional)
;~ 	__Log("test-path: " & $objTest.FullPath)
;~ 	__Log("test-type: " & $objTest.Type)
EndFunc   ;==>__PrintTestData

Func __PrintStepData($objStep)
	__Log("step-id: " & $objStep.ID & " - " & $objStep.StepName)
;~ 	__Log("step-desc2: " & $objStep.EvaluatedStepDescription, @ScriptLineNumber)
;~ 	__Log("step-desc: " & $objStep.StepDescription, @ScriptLineNumber)
;~ 	__Log("step-expect: " & $objStep.StepExpectedResult, @ScriptLineNumber)
;~ 	__Log("step-expect2: " & $objStep.EvaluatedStepExpectedResult, @ScriptLineNumber)
;~ 	__Log("step-link: " & $objStep.LinkTestID & " - " & $objStep.LinkTest, @ScriptLineNumber)
;~ 	__Log("step-parent: " & $objStep.ParentTest, @ScriptLineNumber)
EndFunc   ;==>__PrintStepData


; will display MsgBox then Disconnect and exit with error code -1
Func __Halt($strTitle = "", $strText = "")
	ProgressOff()
	__Disconnect(True)
	If $strTitle & $strText <> "" Then
		If ($strText == "") Then
			$strText = $strTitle
			$strTitle = "Halt - Error occured"
		EndIf
		__Log($strText)
		MsgBox(16, $strTitle, $strText)
	EndIf
	Exit (-1)
EndFunc   ;==>__Halt


; connect to HP ALM via data provided by INI
Func __Connect()
	__Log("__Connect()")
	__CheckObj($objOTA)

;~ 	__Log("setting proxy " & $strProxyHost & ":" & $strProxyPort & " for " & $strProxyUser, @ScriptLineNumber)
;~ 	$objOTA.SetProxyCredentials($strProxyHost, Number($strProxyPort), $strProxyUser, $strProxyPassword)

	__Log("connecting to server " & $strServer & "... ", @ScriptLineNumber)
	$objOTA.initConnectionEx($strServer)
	__Log(__IfTrueElse($objOTA.Connected(), "connected", "not connected", True))

	__Log("logging in as " & $strUser & "... ", @ScriptLineNumber)
	$objOTA.Login($strUser, $strPassword)
	__Log(__IfTrueElse($objOTA.LoggedIn(), "logged in", "not logged in - " & $objOTA.GetLastError, True))

	__Log("connecting to " & $strProject & " from " & $strDomain & "... ", @ScriptLineNumber)
	$objOTA.Connect($strDomain, $strProject)
	__Log(__IfTrueElse($objOTA.ProjectConnected(), "connected to project", "not connected to project", True))
EndFunc   ;==>__Connect

Func __IfTrueElse($blnIfTrue, $strTrue, $strFalse, $blnHaltOnFalse = False)
	If $blnIfTrue Then Return $strTrue
	If $blnHaltOnFalse Then
		__Log()
		__Log("Halt after IfTrueElse eval due to " & $strFalse, @ScriptLineNumber)
		__Halt()
	EndIf
	Return $strFalse
EndFunc   ;==>__IfTrueElse

; disconnect all connections made, Project, User, COM
Func __Disconnect($bWasHalt = False)
	__Log("__Disconnect()")

	If Not IsObj($objOTA) Then Return

	If $objOTA.ProjectConnected() Then
		__Log("disconnecting from project... ", @ScriptLineNumber)
		$objOTA.Disconnect()
		__Log(__IfTrueElse($objOTA.ProjectConnected(), "connected", "disconnected"))
	EndIf

	If $objOTA.LoggedIn() Then
		__Log("logging user out... ", @ScriptLineNumber)
		$objOTA.Logout()
		__Log(__IfTrueElse($objOTA.LoggedIn(), "logged in", "logged out"))
	EndIf

	If $objOTA.Connected() Then
		__Log("disconnecting from ALM... ", @ScriptLineNumber)
		$objOTA.ReleaseConnection()
		__Log(__IfTrueElse($objOTA.Connected(), "connected", "disconnected"))
	EndIf

	$objOTA = ""
EndFunc   ;==>__Disconnect

; show error message if ini value is empty
Func __ReadIniNotEmpty($strFile, $strSection, $strKey)
	If Not FileExists($strFile) Then
		__Halt("INI file not found: " & $strFile)
	EndIf
	Local $strData = IniRead($strFile, $strSection, $strKey, "")
	If $strData == "" Then
		ShellExecuteWait(@ScriptFullPath & ".cfg")
		__Halt("INI Key empty", "No data found for [" & $strSection & "] - """ & $strKey & """ in " & $strFile)
	EndIf
	Return $strData
EndFunc   ;==>__ReadIniNotEmpty

; print string to console, differentiate between function and simple text
Func __Log($strText="", $inLine = 0)
	$strText = StringReplace($strText, @CRLF, " ")
	If StringRight($strText, 2) == "()" Then
		ConsoleWrite("- |== " & $strText & @CRLF)
	Else
		If $inLine <> 0 Then
			ConsoleWrite("(" & $inLine & ") :  " & @TAB & "|-- " & $strText)
		Else
			ConsoleWrite($strText)
		EndIf
		If StringRight($strText, 4) <> "... " Then ConsoleWrite(@CRLF)
	EndIf
EndFunc   ;==>__Log

; abort script if object is none
Func __CheckObj($obj, $haltReason="")
	If Not IsObj($obj) Then __Halt("Non-Object", "Given variable contains no object, aborting. " & @CR & $haltReason)
EndFunc   ;==>__CheckObj


Func __ErrFunc()
	__Log("error occured, disconnecting. " & @CR & "err.number is: " & @TAB & Hex($objError.number, 8) & @CR & _
			"err.windescription:" & @TAB & $objError.windescription & @CR & _
			"err.description is: " & @TAB & $objError.description & @CR & _
			"err.source is: " & @TAB & $objError.source & @CR & _
			"err.helpfile is: " & @TAB & $objError.helpfile & @CR & _
			"err.helpcontext is: " & @TAB & $objError.helpcontext & @CR & _
			"err.lastdllerror is: " & @TAB & $objError.lastdllerror & @CR & _
			"err.scriptline is: " & @TAB & $objError.scriptline & @CR & _
			"err.retcode is: " & @TAB & $objError.retcode & @CR)
	SetError(1)
	;__Disconnect()
	;Exit(-1)
EndFunc   ;==>__ErrFunc