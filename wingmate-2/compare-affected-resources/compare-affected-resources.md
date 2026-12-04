# Compare affected resources

## Introduction

One VM fired the Lab 2 alarm. Did any of its peers cross the same CPU threshold at the same time? Add a comparison report to Alarm Investigation. Resource Analytics supplies the candidate VMs, including VMs without metrics. OCI Monitoring supplies the one-minute CPU means. The report shows which observations support each finding.

Estimated Time: 20 minutes after Lab 3.

### Objectives

- Compare the alarm VM and peer VMs over the same completed 20-minute UTC window.
- Distinguish a measured threshold crossing from a quiet VM, incomplete coverage, and a failed read.
- Verify a peer finding against Metrics Explorer without creating another alarm or workload.

### Prerequisites

Use the authenticated WINGMATE app, signed-in learner, registered alarm OCID, and UTC start from Lab 3. Keep the Lab 2 alarm until you finish. The database signing identity needs the existing compartment-level read access to alarms and metrics, including the peers. Use an approved training compartment. Requests may incur Monitoring charges. The comparison does not call the model or change any cloud resource.

## Task 1: Identify the window and peer group

1. Open **Alarm Investigation**. Select **Add or refresh alarm** with the Lab 2 inputs. Find the firing transition and copy the exact **Window start (UTC)** used for the successful Lab 3 investigation. Wait until the full 20-minute window has elapsed.
2. Use the registered VM as the reference. A peer here means a different VM in the Resource Analytics inventory with the same regional instance-OCID prefix and metric compartment. The report includes the reference plus the first five peers sorted by OCID. The scope column gives the number shown and the total inventory count. It is not a fleet-wide conclusion.
3. In **SQL Workshop > SQL Commands**, select WINGMATE. Confirm the overlay from Part 1 or the Lab 1 fresh path exposes these columns:

    ```sql
    <copy>
    select instance_id, instance_name, compartment_id, shape
    from compute_wingmate_overlay_v
    where 1=0
    </copy>
    ```

    Expect the four headings and no rows. If a column is missing, check the Lab 1 overlay before installing the comparison.

## Task 2: Add the report to Wingmate

1. In **SQL Workshop > SQL Scripts**, upload and run [peer-setup.sql](files/peer-setup.sql) as WINGMATE. It installs the WM4_PEERS package. A rerun replaces that lab package, not registrations or app pages. In Object Browser, confirm both the package and body are valid.
2. In App Builder, edit the Lab 2 **Alarm Investigation** page. Reuse the alarm OCID item and the Lab 3 window item. Add a **Submit Page** button named `COMPARE_PEERS`, labelled **Compare live peers**.
3. Under **Processing**, create an **Execute Code** process after submit. Paste [peer-process.sql](files/peer-process.sql). Change 42 in both binds to your page number. Set **When Button Pressed** to `COMPARE_PEERS`. Keep the existing sync and agent processes conditional on their own buttons.
4. Add a **Classic Report** named *CPU threshold comparison*. Choose **SQL Query** and paste [peer-report.sql](files/peer-report.sql) without a trailing semicolon. Keep column escaping enabled and show at least six rows. Save the page.
5. To support one-VM tenancies, add a second **Submit Page** button named `EXAMPLE_PEERS`, labelled **Try example only**. Set **Execute Validations** to **No** on this button. Give it a separate after-submit **Execute Code** process, conditional only on `EXAMPLE_PEERS`:

    ```sql
    <copy>
    begin
        wm4_peers.compare_example;
    end;
    </copy>
    ```

## Task 3: Compare the live VMs

1. Run the page in the Lab 2 app with the same username. Fill any required Lab 2 region and VM fields. Enter the registered alarm OCID and Lab 3 UTC start in `YYYY-MM-DD HH24:MI` format. Select **Compare live peers**. The registration, not the typed VM or region, controls the query scope.
2. Confirm **DATA SOURCE = LIVE**, the expected alarm OCID in **COMPARISON SCOPE**, and the correct start and end. The start minute counts; the end minute does not. Find **ALARM VM**, then read the **PEER** rows. If you see only the target, report “no inventory peers in scope” and use Task 4 for practice.
3. Use **MINUTES ABOVE 50**, **PEAK MEAN PCT**, **PEAK UTC**, and **FIRST BREACH UTC** to explain each finding. A crossing means at least one one-minute mean strictly exceeded 50%. It does **not** mean a peer alarm fired: the Lab 2 alarm monitors only its registered VM.

    | Finding | What the measurements establish |
    | --- | --- |
    | CROSSED | At least one observed minute exceeded 50%, even if other minutes are missing. |
    | AT OR BELOW | All 20 distinct minutes have valid means and none exceeded 50%. Exactly 50% does not cross. |
    | INCOMPLETE | Some means exist, but no observed minute crossed. The missing minutes remain unknown. |
    | NO DATA | The request succeeded but returned no usable CPU readings for this VM in the window. Do not report zero CPU. |
    | UNKNOWN / RUN FAILED | The read failed, streams were ambiguous, data conflicted, or setup failed. Do not infer a threshold result. |

4. In **Metrics Explorer**, choose the report region and compartment, namespace `oci_computeagent`, metric `CpuUtilization`, one-minute interval, and **Mean**. Filter `resourceId` to a peer OCID and set the same UTC window. Match the peak point to the report; for a crossing, also check its first breach. If the Console includes the end minute, exclude it from the comparison.
5. To investigate a possible relationship, open the two VM detail pages and compare their primary VNIC subnet OCIDs or attached volume OCIDs. Note the relationship separately. Sharing a subnet does not prove that a peer crossed, or that the subnet caused either spike.

## Task 4: Verify the boundary cases

1. Select **Try example only**. Every row must say **EXAMPLE ONLY**. No OCI call occurs. The fixture replaces, rather than augments, the live report and passes through the same classifier.

    | Example VM | Expected evidence and finding |
    | --- | --- |
    | example-1 (reference) | 77% at 12:04 UTC: CROSSED. |
    | example-2 (peer) | 51% at 12:06 UTC: CROSSED. |
    | example-3 (peer) | Twenty means of exactly 50%: AT OR BELOW. |
    | example-4 (peer) | Four quiet minutes: INCOMPLETE. |
    | example-5 (peer) | No points: NO DATA. |

2. Select **Compare live peers** again before saving evidence. Both actions replace the session report. Save the live scope, UTC window, peer OCIDs, findings, and evidence times. For a single-VM tenancy, record that there was no live peer comparison; keep the example results clearly separate.

### Checkpoint

Answer: *Which observed peers crossed 50%, which had full quiet coverage, and which cannot be classified?* Give the numerator and scope (for example, one of three compared peers). Do not include the alarm VM in the peer count. Resource Analytics reflects available inventory now, not a historical roster of all VMs at incident time.

### Troubleshooting

| Symptom | What to check |
| --- | --- |
| RUN FAILED | Use the original signed-in app and alarm OCID. Check the UTC format, completed window, Lab 2 alarm rule, current inventory, and read access. A failed run clears prior results. |
| NO DATA or INCOMPLETE | Verify region, peer OCID, monitoring plugin and one-minute retention in Metrics Explorer. Do not substitute five-minute collector data. |
| More inventory VMs than report rows | This lab intentionally reads at most six VMs per submission. State which peer OCIDs you actually checked. |
| UNKNOWN on one VM | Inspect error detail and compare that VM directly in Metrics Explorer. Other successful peer reads are still usable. |

## Learn More

- [Compute inventory and relationships](https://docs.oracle.com/en-us/iaas/Content/resource-analytics/reference-compute.htm)
- [OCI Monitoring query concepts](https://docs.oracle.com/en-us/iaas/Content/Monitoring/Concepts/monitoringoverview.htm)

## Acknowledgements

Based on the Oracle LiveLabs Compute Wingmate workshop.
