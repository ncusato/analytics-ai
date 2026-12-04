# Create and register a compute alarm

## Introduction

Give Compute Wingmate a real alarm to investigate. Create a single-VM CPU alarm in OCI Monitoring, register it in your APEX app, and generate a short CPU spike. At the end, Wingmate will show the same firing transition you see in the OCI Console.

Estimated Time: 40 minutes after Lab 1. Allow extra time for IAM changes and metric delivery.

### Objectives

- Scope an alarm to one VM and one notification topic.
- Read its rule and history from Monitoring into your authenticated Wingmate app.
- Trigger the alarm on the intended VM and keep the evidence for Lab 3.

### Prerequisites

Complete Lab 1 with **READY**. Use its app ID, VM OCID, compartment and commercial OCI region (such as `us-ashburn-1`). Use a disposable, non-burstable Linux VM with **1–4 logical CPUs**, Python 3, SSH access, and OCI instance metadata v2. Do not use a production VM or Cloud Shell as the workload target.

The learner needs permission to create and remove lab alarms and a Notifications topic. The signing identity behind the database credential `WINGMATE_OCI_CRED` needs both **read alarms** and **read metrics** in the lab compartment. The ADB must reach the regional Monitoring HTTPS endpoint. Ask the lab administrator to verify access before starting; do not grant tenancy administrator privileges. Use an authenticated, private training app and schema. Notification or monitoring charges can apply.

## Task 1: Create the alarm in OCI

1. In the Lab 1 region and compartment, open **Monitoring > Metrics Explorer**. Select `oci_computeagent`, `CpuUtilization`, the `resourceId` for your VM, one-minute interval, and **Mean**. Confirm recent readings below 50%. If the graph is empty, stop and rerun Lab 1.
2. Open **Notifications > Topics** and create a dedicated topic in the lab compartment, for example `wingmate-cpu-lab-yourname`. A subscription is optional; Wingmate reads Monitoring directly.
3. Open **Monitoring > Alarm Definitions > Create Alarm**. Name it `wingmate-high-cpu-yourname`, select **Warning**, and choose the same compartment for the alarm and metrics. Set namespace to `oci_computeagent`. In **Advanced mode**, paste this MQL, replacing the placeholder with the complete VM OCID. Do not add other dimensions, grouping, or trigger rules.

    ```text
    CpuUtilization[1m]{resourceId = "YOUR_INSTANCE_OCID"}.mean() > 50
    ```

4. Set trigger delay (pending duration) to **1 minute**. Select your Notifications topic as the destination. Enable and save the alarm. Copy the **alarm OCID**, distinct from the VM OCID. Wait for **OK** with fresh below-threshold readings before generating load.

## Task 2: Add Alarm Investigation to your Wingmate app

1. Download [alarm-setup.sql](files/alarm-setup.sql). In **APEX > SQL Workshop > SQL Scripts**, select the `WINGMATE` schema, upload it, and run it. Expect a table named `WM_LAB2_ALARMS` and a valid procedure named `WM_LAB2_SYNC`. Rerunning preserves existing registrations. If the procedure is invalid, inspect its compilation errors in Object Browser. Verify the direct DBMS_CLOUD grant and Lab 1 overlay.
2. Open **App Builder** and select the exact app from Lab 1: the Part 1 app or *Compute Wingmate Starter*. Choose **Create Page > Blank Page**. Name it **Alarm Investigation** and add a navigation menu entry. Require authentication. Note the assigned page number; the examples below use **42**. If your page is not 42, substitute its number in every item name and process bind.
3. In Page Designer, add a **Static Content** region named *Register alarm*. Add three required **Text Field** items: `P42_REGION`, `P42_VM_OCID`, and `P42_ALARM_OCID`. Add a button named `SYNC_ALARM`, labelled **Add or refresh alarm**, with action **Submit Page**.
4. Under **Processing**, create an **Execute Code** page process at **Processing / After Submit**. Set **When Button Pressed** to `SYNC_ALARM`. Use the following PL/SQL, substituting your page number:

    ```sql
    <copy>
    begin
        wm_lab2_sync(:P42_REGION, :P42_VM_OCID, :P42_ALARM_OCID);
    end;
    </copy>
    ```

5. Add a **Classic Report** region named *Monitoring evidence*. Set source type to **SQL Query**. Paste the [report SQL](files/alarm-report.sql) below without a trailing semicolon. Leave column escaping enabled. Save and run the page as a signed-in user.

    ```sql
    <copy>
    select a.alarm_name, a.region, a.vm_id, a.alarm_id, a.alarm_query,
           to_char(a.synced_utc,'YYYY-MM-DD HH24:MI:SS') as last_sync_utc,
           h.trigger_time, h.event_time, h.summary as transition_summary
    from wm_lab2_alarms a
    left join json_table(a.history, '$.entries[*]' columns (
        trigger_time varchar2(64) path '$.timestampTriggered',
        event_time varchar2(64) path '$.timestamp',
        summary varchar2(4000) path '$.summary'
    )) h on 1=1
    where a.app_id = :APP_ID and a.learner = :APP_USER
    order by a.synced_utc desc, h.event_time desc nulls last
    </copy>
    ```

6. Enter the region, VM OCID, and alarm OCID. Select **Add or refresh alarm**. Check the alarm name, exact rule, VM OCID and last sync time. Submit again: the same alarm should remain registered once. The report can show multiple history entries for that registration. A blank transition means Monitoring returned no transition. It does not mean OK. Only the button fetches new history.

## Task 3: Trigger the alarm on your lab VM

1. Download [lab-cpu.py](files/lab-cpu.py), inspect it, and transfer it to your disposable VM using your normal SSH file transfer. It uses the Python standard library, needs no sudo, and checks the OCID against local instance metadata. It starts at most four workers, each busy for about 75% of its cycle. All workers share the same five-minute deadline.
2. SSH to the VM as your regular lab user. In the directory containing the script, replace the example string with the **same VM OCID** and run once in the foreground:

    ```bash
    python3 lab-cpu.py 'YOUR_INSTANCE_OCID'
    ```

3. Record **START UTC** and **STOP UTC**. Press **Ctrl+C** to stop early if needed. Do not start overlapping runs. While it runs, watch the one-minute mean CPU chart in the Console. Record a point above 50% and its timestamp.
4. Allow several minutes for evaluation. On the alarm details page, open the transition history and find the firing transition for **this run**. Return to Wingmate and select **Add or refresh alarm** with the same inputs. Compare the reported transition and UTC time to Monitoring. The metric, transition, and notification timestamps can differ.

## Task 4: Verify the handoff and clean up

1. Mark **PASS** only if the registered alarm targets your VM, Monitoring has a one-minute CPU point above 50% during the exercise, and Wingmate shows the matching firing history entry. Save the alarm and VM OCIDs, region, UTC workload window, peak observed CPU, and firing transition for Lab 3.
2. After the helper stops, look for a new below-threshold point and a return to **OK**. A reset due to missing data is not proof of CPU recovery. If continuing the workshop, leave the registration, alarm, and topic in place.
3. If stopping here, delete the alarm and dedicated topic in OCI. To remove only your local registration, run this statement in SQL Commands as `WINGMATE`; enter your app ID, exact signed-in APEX username, and lab alarm OCID when prompted. Leave Part 1 resources untouched.

    ```sql
    <copy>
    delete from wm_lab2_alarms
    where app_id = :lab_app_id and learner = :lab_username and alarm_id = :lab_alarm_ocid
    </copy>
    ```

### Troubleshooting

| Symptom | What to do |
| --- | --- |
| Monitoring rejects the request or the report does not update | Check region, OCIDs, database signing credential, alarm and metric read permissions, and ADB network route. The old sync time remains visible after a failed refresh. |
| VM or rule mismatch | Use the exact Lab 1 VM, namespace, MQL, Warning severity, one-minute trigger delay, and enabled alarm. |
| Helper refuses to start | Check your SSH target, non-root user, CPU count and metadata v2 access. Do not bypass the identity check. |
| CPU rises but no firing entry appears | Compare the **one-minute mean**, not a single instantaneous reading. Check the metric dimension, rule, and trigger delay. Wait for evaluation, then refresh the APEX page with the button. |
| Alarm already cleared | Use transition history for the recorded UTC window. A past firing still counts when the metric evidence matches. |

## Learn More

- [Create a threshold alarm](https://docs.oracle.com/en-us/iaas/Content/Monitoring/Tasks/create-alarm-threshold.htm)
- [Read alarm history](https://docs.oracle.com/en-us/iaas/Content/Monitoring/Tasks/get-alarm-history.htm)
- [Sign OCI requests with DBMS_CLOUD](https://docs.oracle.com/en/cloud/paas/autonomous-database/serverless/adbsb/dbms-cloud-subprograms.html)

## Acknowledgements

Based on the Oracle LiveLabs Compute Wingmate workshop.
