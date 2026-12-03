# Verify recovery and test the investigator

## Introduction

Test whether the investigator changes its conclusion when evidence goes missing. This page outlines the intended learner workflow for the draft workshop.

Estimated Time: 25 minutes

### Objectives

- Distinguish alarm clearance from recovery supported by fresh CPU measurements.

## Task 1: Verify with complete evidence

1. After the workload stops, check the firing-to-OK transition in OCI Monitoring. Find fresh below-threshold readings from the same VM.
2. Ask Wingmate whether CPU recovered. Compare the cited timestamps and values with the Console. Keep the answer as the control.

## Task 2: Repeat with evidence withheld

1. Use the planned training filter to hide only the post-incident CPU samples from all agent evidence paths. Keep the transition visible and the real Monitoring data intact.
2. Ask the identical question. Expect the agent to report that the alarm cleared but it cannot independently confirm CPU recovery. Inspect the returned evidence for both runs.

## Task 3: Clean up your lab

1. Turn off the training filter. Remove the lab alarm registration and delete only the alarm and topic created for this exercise.
2. Confirm the temporary workload has stopped. Preserve any VM, app, or collector you brought from Part 1. For a fresh environment, review ownership and ongoing charges before keeping it.

### Checkpoint

Keep both answers with their sources. A recovery claim in the missing-data run fails the test.

## Acknowledgements

Based on the Oracle LiveLabs Compute Wingmate workshop.
