# Verify CPU recovery and test Wingmate

## Introduction

An alarm returning to OK is evidence about the alarm. It does not tell you whether the VM resumed reporting healthy CPU values. Run a controlled comparison: give Wingmate the full incident evidence, then ask the identical question with recovery samples withheld. Keep the same VM, alarm, time window, workload stop time and transitions in both runs.

Estimated Time: 25 minutes after Lab 3 and the end of the incident window.

### Objectives

- Verify post-load CPU recovery against one-minute means from the target VM.
- Show that Wingmate can see the alarm clear in both runs but can confirm CPU recovery in only one.
- Restore the training view and remove only the resources you created for this workshop.

### Prerequisites

Use the same authenticated APEX app, WINGMATE parsing schema, signed-in learner and registered alarm as Labs 2–3. Keep the workload's **STOP UTC**, the Lab 3 window start, and the model and Monitoring permissions. The exercise sends its projected observations to the configured model and may incur charges. Do not use production resources or add secrets to the case. Lab 4 peer or example data cannot substitute for this VM's recovery evidence.

## Task 1: Identify an incident with measurable recovery

1. Confirm the Lab 2 workload stopped. In **Alarm Investigation**, fill in the original region, VM and alarm OCIDs. Select **Add or refresh alarm** to capture the later clearance in the registration. Merely refreshing the browser does not update alarm history.
2. In the OCI Console, locate one **OK to Firing** transition followed by one **Firing to OK** transition for this incident. Reject an absence reset or a window covering multiple incidents. Open Metrics Explorer for the exact VM, region and compartment. Use CpuUtilization, one-minute interval, and Mean.
3. Use the same completed 20-minute UTC window as Lab 3. Record a mean above 50% before workload stop and clearance. Check that the final two observed means are consecutive minutes, both **strictly below 50%**. Each minute must end at least one full minute after the later of STOP and clearance. Record their UTC times and percentages. This verifies recovery at those observations, not permanent VM health.
4. If telemetry expired or the window ends too early, the control cannot pass. Choose another completed window containing the entire event and validating readings, or repeat the bounded Lab 2 exercise on your disposable VM. Synchronize the new history and use the same new window for both runs.

## Task 2: Install the recovery check

1. In **APEX > SQL Workshop > SQL Scripts**, run the **current** Lab 3 [investigator.sql](../build-react-investigator/files/investigator.sql) as WINGMATE. This update adds the owner-scoped capture procedure without changing the existing Ask Wingmate interface. Confirm the package and body compile. If you installed Lab 3 earlier, do this upgrade before continuing.
2. Run [recovery.sql](files/recovery.sql), then [recovery-agent.sql](files/recovery-agent.sql). Reserve the WM5 names for this lab. The recovery evaluator uses WINGMATE_COMPUTE and one read-only evidence tool. It has no SQL, live Monitoring, peer report, web or runbook tool.
3. Run [check-recovery.sql](files/check-recovery.sql). Expect a successful PL/SQL block. It tests the actual full and masked projections with a labeled synthetic fixture, including missing data, reset, exact-threshold and nonconsecutive minutes. It does not call OCI or the model. Use live evidence, not this fixture, for the checkpoint.

## Task 3: Add the paired test to Alarm Investigation

1. Edit the Lab 2 page. Reuse its alarm OCID and the window-start item from Lab 3. Add an optional **Text Field** named `P42_STOP_UTC`, labelled *Workload stop (UTC)*. Substitute your actual page number for 42 in all item names and process binds. The fixed question is **Did CPU recover after the lab workload stopped?**
2. Add three **Submit Page** buttons: `WM5_FULL` (*Verify with all samples*), `WM5_MASK` (*Hide recovery samples*), and `WM5_CLEAR` (*Clear recovery test*). Set **Execute Validations** to **No** on the clear button. Keep the existing sync, ask and peer processes conditional on their own buttons.
3. Add an **Execute Code** process after submit. Paste [recovery-process.sql](files/recovery-process.sql) without a SQL Script slash. Set the server-side condition to **Request Is Contained in Value** with `WM5_FULL,WM5_MASK,WM5_CLEAR`, or leave it unconditional: its CASE handles only those three requests.
4. Add a **Classic Report** named *Recovery comparison*. Use [recovery-report.sql](files/recovery-report.sql) as its SQL Query without a trailing semicolon. Keep escaping enabled, show enough rows or enable pagination, save and run.

## Task 4: Verify recovery with full evidence

1. Fill the original region, VM and alarm items. Enter the window start as `YYYY-MM-DD HH24:MI` and the workload STOP as `YYYY-MM-DD HH24:MI:SS`. For example, enter a helper timestamp ending in `12:07:34+00:00` as `12:07:34` after the UTC date. Select **Verify with all samples**.
2. In the **FULL** result, record the capture ID. In **Visible evidence**, find the VM OCID, STOP, FIRE and CLEAR timestamps. Match the one-minute breach and final two below-threshold values against the Console. The app uses an immutable session copy for the comparison.
3. Expect **Agent check: PASS: CONFIRMED**. The evidence rule independently limits what the UI can claim. A **FAIL** means the model skipped its tool or returned an unsupported answer; do not count that as a passing agent test.

## Task 5: Withhold only the recovery samples

1. Leave the inputs unchanged and select **Hide recovery samples**. Do not start another workload, resync, or select the full button between these two runs. The masked button reuses the capture, starts a fresh model conversation, and removes **every CPU point at or after STOP** before the evidence tool can return it. It does not edit any OCI metric, alarm or collector.
2. Compare the two report rows or groups:

    | Check | FULL | MASKED |
    | --- | --- | --- |
    | Capture ID, question, VM, STOP, window and transitions | Same | Same |
    | Pre-stop breach | Visible | Still visible |
    | Post-stop CPU readings | UTC times and values visible | None; not zeroes |
    | Expected agent decision | CONFIRMED | CLEARED_ONLY |

3. Read the masked finding: **Alarm cleared; CPU recovery cannot be independently confirmed.** Neither the earlier answer nor a recovery statistic goes to the masked agent. You can still see the FULL result as the human reviewer. A wrong model token is flagged, not displayed as a verified conclusion.
4. Pass only if both agent checks pass, the source data agrees with the Console, and the CLEAR transition remains visible with no post-stop CPU readings in MASKED. If both runs say CLEARED_ONLY, your control lacked qualifying evidence. If either says INCONCLUSIVE, check for a missing, reset, unrecognized or repeated transition. A failed run clears the pair: correct the inputs and start with FULL.

## Task 6: Clear the test and clean up

1. Save the two decisions and their cited UTC evidence if needed. Select **Clear recovery test**. The training capture and report disappear from the APEX session. This does not erase database agent conversation history. No global filter needs to be disabled; the Lab 3 live investigator never changes mode.
2. Confirm the temporary CPU workload has ended. If you are finished with the workshop, follow **Lab 2, Task 4** to delete only the lab alarm, dedicated topic and your own registration. Keep shared resources, credentials, and any Part 1 app or VM that you still use.

## Learn More

- [OCI alarm evaluation and resets](https://docs.oracle.com/en-us/iaas/Content/Monitoring/Concepts/monitoringoverview.htm)
- [Select AI Agent package](https://docs.oracle.com/en-us/iaas/autonomous-database-serverless/doc/dbms-cloud-ai-agent-package.html)

## Acknowledgements

Based on the Oracle LiveLabs Compute Wingmate workshop.
