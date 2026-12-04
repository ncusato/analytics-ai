# ReAct to OCI Alarms with Resource Analytics

## Short description

Build a read-only incident investigator in Compute Wingmate with OCI Resource Analytics, Monitoring, and Select AI Agent. Test what it reports when a critical measurement is missing.

## Long description

A CPU alarm fires on a compute instance. Was this VM the only one running hot? Did the workload recover, or did the VM stop reporting? The alarm alone cannot answer either question.

Extend Compute Wingmate in Oracle APEX with a read-only incident investigator. OCI Monitoring supplies metric readings and alarm transitions. Resource Analytics identifies the instance and its relationships. A database-native Select AI agent chooses tools and uses their results to decide what to check next. You will compare its incident brief with the evidence in the OCI Console.

## Thesis

An alarm is a signal, not a diagnosis. A trustworthy investigator cites observations, separates relationships from measured impact, and changes its conclusion when it lacks evidence.

## Workshop outline

1. Check Wingmate readiness (15 minutes)
2. Create and register a compute alarm (40 minutes)
3. Build a read-only ReAct investigator (35 minutes)
4. Compare affected resources (20 minutes)
5. Verify recovery and test the investigator (25 minutes)

## Audience and setup

For cloud operators and APEX or database developers. Allow 135 minutes after provisioning as a pilot target. Reuse Part 1 or prepare a fresh tenancy; both paths converge on the same readiness checkpoint.

## Publication status

Draft. No workshop registration or delivery date assigned. Confirm credits, service access, and runtime in both pilots before submission.
