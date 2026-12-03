# Check Wingmate readiness

## Introduction

Before you create an alarm, prove that the app, collector, and OCI Monitoring see the same real compute instance. Returning learners reuse their app. New learners build a small Compute Wingmate report without importing the Part 1 chatbot. Both paths finish with the same checks.

Estimated Time: 15 minutes **after provisioning and the first collection cycle**. Fresh setup takes additional time and can incur OCI charges.

### Objectives

- Open an APEX app that can read the target VM from the Wingmate schema.
- Verify a recent CPU sample for that VM in both the collector and OCI Monitoring.
- Test the database-side Select AI connection and record the handoff for Lab 2.

## Task 1: Choose your entry path

1. **Returning from Part 1:** Open App Builder and run your existing Compute Wingmate page. Confirm its parsing schema is `WINGMATE`. Do not import a page, recreate profiles, or reinstall the collector. Go to Task 3.
2. **Starting fresh:** Use an approved lab compartment, a disposable running VM, and a Generative AI model your tenancy can access. Arrange database, network, and IAM setup with your lab administrator. Complete Task 2 first.

## Task 2: Build the fresh baseline

1. Follow Tasks 1–6 of [Provision Resource Analytics and prepare Wingmate data](https://github.com/oracle-livelabs/analytics-ai/blob/main/wingmate/1-provision-resource-analytics/provision-resource-analytics.md). Use a Resource Analytics deployment that includes your VM's compartment and region. Create the `WINGMATE` schema, its APEX workspace, and the compute inventory views. Download the Wingmate Data ZIP from the same guide for the profile setup scripts. Use the guide's supporting DDL if your profile setup references those objects. Synthetic CSV rows do not count as evidence here.
2. In [Build Operations Wingmate](https://github.com/oracle-livelabs/analytics-ai/blob/main/wingmate/2-build-operations-wingmate/build-operations-wingmate.md), follow Tasks 1, 4, and 5 for the database credential, package grants, and `WINGMATE_COMPUTE` profile. Keep private keys in your approved secret-handling workflow. The readiness test uses the database profile, not the APEX chat service. You do not need the chatbot export, agent team, Security lab, or Multicloud lab.
3. Follow Tasks 3–5 of [Build Compute Wingmate](https://github.com/oracle-livelabs/analytics-ai/blob/main/wingmate/5-build-compute-wingmate/build-compute-wingmate.md) for the collector, metrics table, and overlay. Select the target region and run one successful collection cycle. Create the latest-metric and overlay views in Task 5; skip the assistant configuration. If you created the VM after taking the inventory snapshot, refresh the compute inventory view using the provisioning guide.
4. In the Wingmate APEX workspace, use **App Builder > Create** to create a new application named *Compute Wingmate Starter*. Choose the `WINGMATE` parsing schema. Add an **Interactive Report** page named *Compute Wingmate* with source type **SQL Query**. Paste this query without a trailing semicolon:

    ```sql
    <copy>
    SELECT instance_id, instance_name, collection_time, cpu_utilization_pct
    FROM compute_wingmate_overlay_v
    </copy>
    ```

5. Run the report. Filter by the exact VM OCID and keep this application for later labs. It is a live report, not an import of Part 1 or the future Alarm Investigation page.

## Task 3: Check the app, inventory, and collector

1. In the OCI Console, open your disposable VM. Copy its instance OCID and record the region and compartment. In APEX, confirm the same VM in the compute report or the existing Compute Wingmate page. Do not rely on a display name alone.
2. Open **APEX > SQL Workshop > SQL Commands** and choose the `WINGMATE` schema. Run the following single query ([SQL source](files/readiness.sql)). When prompted for `instance_ocid`, paste the OCID **without quotes**. The check reads only this VM and treats 0% CPU as valid. It uses the standard Part 1 collector's UTC collection timestamps.

    ```sql
    <copy>
    WITH target AS (
        SELECT TRIM(:instance_ocid) AS id FROM dual
    ), bounds AS (
        SELECT SYS_EXTRACT_UTC(SYSTIMESTAMP) AS now_utc,
               SYS_EXTRACT_UTC(SYSTIMESTAMP) - INTERVAL '15' MINUTE AS oldest_utc
        FROM dual
    ), sample AS (
        SELECT MAX(m.collection_time) AS last_cpu_utc
        FROM oci_compute_metrics m JOIN target t ON m.instance_id = t.id
        WHERE m.cpu_utilization_pct BETWEEN 0 AND 100
    )
    SELECT t.id AS instance_ocid, s.last_cpu_utc,
           CASE
             WHEN t.id IS NULL OR t.id NOT LIKE 'ocid1.instance.%' THEN 'CHECK_OCID'
             WHEN NOT EXISTS (SELECT 1 FROM compute_wingmate_overlay_v v
                              WHERE v.instance_id = t.id) THEN 'NOT_IN_INVENTORY'
             WHEN s.last_cpu_utc IS NULL THEN 'NO_CPU_SAMPLE'
             WHEN s.last_cpu_utc > b.now_utc THEN 'FUTURE_SAMPLE'
             WHEN s.last_cpu_utc < b.oldest_utc THEN 'STALE_SAMPLE'
             ELSE 'PASS'
           END AS data_status
    FROM target t CROSS JOIN sample s CROSS JOIN bounds b
    </copy>
    ```

3. Expect one row with your OCID, a recent collector timestamp, and `PASS`. The 15-minute window is the lab threshold. If you run the collector on demand, use the existing collector configuration to run one cycle, then retry.

    | Result | What to check |
    | --- | --- |
    | CHECK_OCID | Copy the instance OCID, not the compartment, alarm, or instance name. |
    | NOT_IN_INVENTORY | Confirm the region, compartment scope, and inventory refresh. |
    | NO_CPU_SAMPLE | Check the VM's monitoring plugin, collector scope, and ADB destination. |
    | STALE_SAMPLE / FUTURE_SAMPLE | Check the last successful collector cycle and UTC clock. |
    | ORA-00942 or ORA-04063 | Verify the parsing schema, metrics table, and overlay from Task 2. Do not grant administrator access to fix this. |

4. In **Monitoring > Metrics Explorer**, choose the same region and compartment. Select namespace `oci_computeagent`, metric `CpuUtilization`, and dimension `resourceId` equal to the recorded OCID. Choose one-minute mean and inspect the last 15 minutes. Record a nonempty CPU point and its UTC time. A collector timestamp tells you when collection ran; it does not prove that Monitoring has a current metric. A blank chart fails this check even if SQL returns `PASS`.

## Task 4: Exercise Select AI and record the handoff

1. In **Database Actions > SQL**, sign in as `WINGMATE`. Run this probe once. It calls the configured model and can incur a small charge. The `showsql` action returns SQL text without executing generated SQL or sending the VM OCID in the prompt.

    ```sql
    <copy>
    SELECT DBMS_CLOUD_AI.GENERATE(
        prompt       => 'Show compute instance IDs and display names from the compute inventory',
        profile_name => 'WINGMATE_COMPUTE',
        action       => 'showsql'
    ) AS proposed_sql
    FROM dual;
    </copy>
    ```

2. Expect a read-only query referencing the compute inventory in the profile. An error, empty answer, or unrelated query does not pass. Check the profile's status and object list in Part 1 Operations Task 5, then its database credential, model access, and region. Do not paste credentials into the prompt.
3. Mark **READY** only when all four checks pass: APEX opens for the correct VM, SQL returns `PASS`, Metrics Explorer has a recent CPU point, and Select AI returns the expected SQL. Otherwise record **NOT READY** and the failed check. For Lab 2, keep the app ID, VM OCID, region, compartment, collector UTC time, Monitoring UTC time and CPU percentage. Do not create an alarm yet.

## Learn More

- [Compute Instance Metrics](https://docs.oracle.com/en-us/iaas/Content/Compute/References/computemetrics.htm)
- [DBMS_CLOUD_AI.GENERATE](https://docs.oracle.com/en-us/iaas/autonomous-database-serverless/doc/dbms-cloud-ai-package.html)

## Acknowledgements

Based on the Oracle LiveLabs Compute Wingmate workshop.
