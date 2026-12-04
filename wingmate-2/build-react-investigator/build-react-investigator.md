# Build a read-only ReAct investigator

## Introduction

Ask Wingmate why your Lab 2 CPU alarm fired. The investigator looks up the VM, reads alarm history and checks one-minute CPU readings. Your APEX page shows the answer followed by the observations the tools actually returned. Compare them with the OCI Console before accepting the explanation.

Estimated Time: 35 minutes after Lab 2, excluding service setup.

### Objectives

- Run a database-native Select AI Agent team from your existing Alarm Investigation page.
- Trace a firing explanation to its VM, rule, measured CPU value and UTC timestamp.
- Identify questions the evidence cannot answer, such as which process consumed CPU.

### Prerequisites

Use the same authenticated APEX application and username as Lab 2. Keep your alarm, VM, region, alarm OCID and workload start time. You need a retained firing transition and one-minute metrics. You do not need to repeat the workload unless the metrics have expired.

Use a private training schema with the enabled WINGMATE_COMPUTE profile, direct access to DBMS_CLOUD, DBMS_CLOUD_AI and DBMS_CLOUD_AI_AGENT, and a database release that supports custom agent tools and conversations. The model must be approved for operational data: questions, OCIDs, tool evidence and responses can reach the model and database conversation history. Do not enter secrets. Model and Monitoring calls may incur charges.

## Task 1: Pick the incident

1. In **Alarm Investigation**, enter the region, VM and alarm from Lab 2. Select **Add or refresh alarm**. Find the firing transition for your workload. A browser refresh does not sync history.
2. Choose a start minute two minutes before the workload began. Use **UTC** and the format `YYYY-MM-DD HH24:MI`. For example, for a 15:04 UTC start, use 15:02 on the same UTC date. The investigator checks the next 20 minutes, excluding the end minute.
3. In Metrics Explorer, set that window, the same resourceId, CpuUtilization, one-minute interval and Mean. Note the peak one-minute mean and its UTC time.

## Task 2: Install and check the tools

1. As WINGMATE, use **APEX > SQL Workshop > SQL Scripts** to upload and run [investigator.sql](files/investigator.sql). It installs the scoped investigation package. No tool takes a URL, SQL statement, OCID or compartment from the model.
2. Run [register-agent.sql](files/register-agent.sql). It registers three custom tools, one agent, one task and one team. Reserve the named WM3 objects for this workshop; reruns replace those definitions. Do not install as ADMIN.
3. Run [check-install.sql](files/check-install.sql). Expect a successful PL/SQL block. It verifies compilation and tests that all three tools reject calls outside a running case. It calls neither OCI nor the model. On failure inspect **Object Browser > WM3_CASE > Errors** and the SQL Scripts results.

    | Tool | What the learner can verify |
    | --- | --- |
    | RESOURCE | The VM ID, name and shape from the Resource Analytics overlay. |
    | MONITORING | The Lab 2 rule and history sync time, transitions in the window, and fresh one-minute means from OCI Monitoring for this VM. An empty array means no observations, not zero CPU. |
    | RUNBOOK | A short CPU troubleshooting checklist. This is advice, not evidence of what happened. |

## Task 3: Add the investigator to the Lab 2 page

1. In App Builder, edit **Alarm Investigation**. Keep its existing items and sync button. The examples use page 42. Substitute your actual page number in all item names and process binds.
2. Add a **Text Field** named `P42_WINDOW_UTC` and a **Textarea** named `P42_QUESTION` with a 500-character limit. Label them *Window start (UTC)* and *Investigation question*. Leave them optional at page level so Lab 2 can still sync without a question.
3. Add a button named `ASK_CASE`, labelled **Ask Wingmate**, with action **Submit Page**. Under **Processing**, add an **Execute Code** process after submit. Paste [ask-process.sql](files/ask-process.sql) without a trailing slash. Set **When Button Pressed** to `ASK_CASE`. Keep the old sync process conditional on `SYNC_ALARM`.
4. Add a **Classic Report** region named *Answer and tool evidence*. Choose **SQL Query** and paste [results-report.sql](files/results-report.sql) without a trailing semicolon. Keep column escaping enabled and allow pagination. Save and run the page.
5. Each question starts a separate conversation. The report replaces the previous result in this APEX session. **Answer** contains the brief or a missing-evidence message. **Tool evidence** lists the actual tool returns in call order. Long results span numbered rows.

## Task 4: Ask why the alarm fired

1. Fill the original region, VM and alarm items, plus your UTC start. Ask **Why did my Lab 2 alarm fire? Give the peak one-minute mean, its UTC time and the firing transition.** Select **Ask Wingmate**.
2. Find the VM in RESOURCE. In MONITORING, compare the rule, peak meanPct and timestamp with your Console readings. Match the transition with **Alarm data > Alarm transition history**. The peak need not be the first reading that crossed 50%.
3. Ask **Which process caused the spike?** using the same window. These tools cannot identify a process. Knowing that you ran the workload is separate evidence. Reject a process name if the only supporting source is runbook advice.
4. Repeat with an earlier, quiet 20-minute window. Without both a measured breach and a matching firing transition, expect an insufficient-evidence answer. Try an unregistered OCID: expect a failed run with no previous brief or other learner's data.

### Checkpoint

Keep the question, answer, tool outputs, alarm and VM OCIDs, and UTC window for Lab 4. Pass when you can independently verify the cited CPU breach and firing transition for the same incident. A convincing answer without matching observations does not pass.

### Troubleshooting

| Result | Next check |
| --- | --- |
| Run failed, -20110 | Use the exact alarm, application and signed-in user that registered it in Lab 2. |
| Incomplete investigation | Check setup results and model access. Inspect which tools returned evidence, then retry the example question. |
| Metric evidence unavailable | Check the returned error code, regional HTTPS access, database credential, and read-alarms and read-metrics permissions. Verify the alarm rule still matches Lab 2. |
| No points or no firing | Compare UTC dates, VM and resolution to the Console. Refresh Lab 2 history. Do not substitute five-minute collector readings for missing one-minute means. |
| Wording changes on retry | Grade the cited observations, not identical wording or a fixed tool order. |

## Learn More

- [Select AI Agent package and custom tools](https://docs.oracle.com/en-us/iaas/autonomous-database-serverless/doc/dbms-cloud-ai-agent-package.html)
- [OCI Monitoring metric queries](https://docs.oracle.com/en-us/iaas/Content/Monitoring/Concepts/monitoringoverview.htm)
- [Select AI capability matrix](https://docs.oracle.com/en/database/oracle/oracle-database/26/saicm/index.html)

## Acknowledgements

Based on the Oracle LiveLabs Compute Wingmate workshop.
