# Compare affected resources

## Introduction

Test whether the evidence supports a single-VM incident or a wider pattern. This page outlines the intended learner workflow for the draft workshop.

Estimated Time: 20 minutes

### Objectives

- Separate a measured peer symptom from a shared resource relationship.

## Task 1: Compare the same interval

1. Ask Wingmate which monitored peers in the compartment crossed the same threshold during the incident. Inspect the generated read-only SQL and its time and resource filters.
2. Use the same metric interval and aggregation for all peers. With one VM, use the planned labeled example peer data as a separate exercise. Never present it as live tenancy telemetry.

## Task 2: Check the relationships

1. Look up the affected VM and identify its subnet and attached storage in Resource Analytics.
2. Classify each result as measured above threshold, measured below threshold, related but unmeasured, or unknown. Explain why a shared subnet alone does not establish impact.

### Checkpoint

Produce a peer comparison that states which resources have no usable measurements.

## Acknowledgements

Based on the Oracle LiveLabs Compute Wingmate workshop.
