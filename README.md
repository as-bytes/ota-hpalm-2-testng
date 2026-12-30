# OTA-HPALM2TestNg (2012)

AutoIt bridge that turns HP ALM test sets into runnable TestNG suites and posts
the results back into HP ALM. No UI of its own — HP ALM is the UI; AutoIt is
the glue.

## Purpose

HP ALM stored test sets, test cases and test steps, but did not run them.
This script:

1. Reads automatable test sets from HP ALM via the OTA COM API.
2. Generates a `testsuite.xml` per test set — each TestCase becomes a
   `<test>`, each Ready test step becomes a Java test class.
3. Runs the suite with Maven / Selenium.
4. Parses the reports and posts runs and step statuses back into HP ALM.

## Flow

```mermaid
flowchart LR
    A["HP ALM<br/>TestSet / TestCase<br/>Steps S-XXXX"] --> B["AutoIt<br/>OTA_HPALM2TestNG.au3<br/>builds testsuite.xml"]
    B --> C["Maven + TestNG<br/>mvn clean test<br/>reports/&lt;timestamp&gt;"]
    C --> D["Selenium<br/>Java TestSteps<br/>com.daimler.dfs.*"]
    D --> E["Report parse<br/>.ini / TEST-TestSuite.xml"]
    E -->|"Post runs & step statuses<br/>PASS / FAIL / SKIP / ERROR"| A
```

## Tech stack

| Layer | Used |
|---|---|
| Scripting | AutoIt (.au3), compiled to `.exe` with AutoIt3Wrapper |
| HP ALM access | HP ALM OTA COM — `TDApiOle80.TDConnection` (`WebClient.dll`, `OTAClient.dll`) |
| Test definition | TestNG XML suites (`<suite>`, `<test>`, `<class>`) |
| Execution | Maven (`clean test`), Selenium, Java 7 / JDK 1.7 |
| Results | Surefire reports (`.ini`, `TEST-TestSuite.xml`), status mapping to HP ALM runs |
| Config | INI files (`OTA.cfg`: server, domain, project, login) |

## Structure mapping

| HP ALM | TestNG |
|---|---|
| TestFolder `TestAutomationTest` | suite name, first part |
| TestSet | one `testsuite.xml`, run separately |
| TestCase `TC-XXX` | `<test>` |
| TestStep `S-XXXX` | Java class `TestStep_XXXX` |

## Scripts

| File | Role |
|---|---|
| `OTA_HPALM2TestNG.au3` | Main driver: read test sets, generate XML, run, post results |
| `OTA_Test_Common.au3` | Shared INI login, connect/disconnect, logging, error handling |
| `soap2alm.au3` | Posts SoapUI results into HP ALM |
| `OTA_Test_AddTestLink.au3`, `OTA_Test_AddTestScript.au3` | Maintain test links / scripts in HP ALM |
| `OTA_Test_GetFreeTestStepID.au3`, `OTA_Test_GetTestCasesUsingTestStep.au3` | ID / usage lookups |
| `OTA_Test_Modify.au3` | Change test type (e.g. to `MANUAL`) |

## Prerequisites

- Register the HP ALM OTA Connectivity Add-In DLLs once:
  `regsvr32 WebClient.dll` and `regsvr32 OTAClient.dll`.
- Fill in `OTA.cfg` (server, user, password, domain, project).
- A Maven / Selenium project (Java 7, NetBeans 7.3 era) with the Java
  `TestStep_*` classes.

## Status

Legacy, pre-AI, 2012–2013. Kept as-is for reference.
