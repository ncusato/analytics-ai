# Create and register a compute alarm

## Introduction

Create the real incident that you will investigate throughout the workshop. This page outlines the intended learner workflow for the draft workshop.

Estimated Time: 25 minutes

### Objectives

- Connect one OCI Monitoring alarm to a specific VM in Wingmate.

## Task 1: Create a scoped alarm

1. In Metrics Explorer, confirm that your disposable VM is idle below 50% CPU. Select the oci_computeagent namespace and filter resourceId to that VM.
2. Create a Warning threshold alarm on mean CpuUtilization over one minute, above 50% for one minute. Use a dedicated lab Notifications topic. Record the alarm OCID and wait for OK.

## Task 2: Register and trigger the alarm

1. Design target: open Alarm Investigation in Wingmate and add the alarm OCID. Check that its region and resource filter match the VM.
2. Run the planned five-minute, self-stopping CPU exercise only on the disposable lab VM. Record the workload start and stop times in UTC.
3. Refresh the investigation. Compare the rule and firing transition with OCI Monitoring. Allow for evaluation delay and keep the alarm for the remaining labs.

### Checkpoint

Save the alarm OCID and the UTC times of the breach and transition. The metric timestamp need not equal the notification time.

## Acknowledgements

Based on the Oracle LiveLabs Compute Wingmate workshop.
