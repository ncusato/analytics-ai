# Sources and validation notes

| Scope | Authoritative reference | What to validate in the pilot |
| --- | --- | --- |
| Baseline | [Part 1 workshop](../wingmate/workshops/freetier/manifest.json) | VM identity matches across inventory and metrics. |
| Detection | [OCI threshold alarms](https://docs.oracle.com/en-us/iaas/Content/Monitoring/Tasks/create-alarm-threshold.htm) and [alarm history](https://docs.oracle.com/en-us/iaas/Content/Monitoring/Tasks/get-alarm-history.htm) | Alarm filter, actual metric window, trigger delay, transitions and cleanup. |
| Topology | [Resource Analytics compute views](https://docs.oracle.com/en-us/iaas/Content/resource-analytics/reference-compute.htm) | Confirm the required views, grants and relationship joins. |
| Investigator | [Select AI Agent Framework](https://docs.oracle.com/en/database/oracle/oracle-database/26/selai/select-ai-agent.html) and [capability matrix](https://docs.oracle.com/en/database/oracle/oracle-database/26/saicm/index.html) | Verify SQL, retrieval, tool history and agent permissions on the target database. |
| Verification | [Oracle A-Team AIOps framework](https://www.ateam-oracle.com/oci-ai-ops-framework-series-for-cloud-operation-autonomous-resilience) | Distinguish tool observations, hypotheses and missing evidence. |

The page, tools, sample data and workload are proposed workshop assets, not features supplied by these references. Use the learner's configured Autonomous AI Database for exercises that require tenancy data and credentials; no FreeSQL embed is needed.
