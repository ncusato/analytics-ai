# Build a read-only ReAct investigator

## Introduction

Use the results of one tool call to choose what to investigate next. This page outlines the intended learner workflow for the draft workshop.

Estimated Time: 35 minutes

### Objectives

- Configure a Select AI agent with resource, monitoring, and runbook tools.

## Task 1: Define the tool boundaries

1. Scope the resource lookup to approved Resource Analytics views in the lab compartment. Return instance identity, shape, and relevant relationships.
2. Scope the Monitoring reader to the registered alarm and UTC window. Return the rule, one-minute CPU readings, transition history, and source timestamps.
3. Give the agent a retrieval tool for a short CPU troubleshooting runbook. Treat retrieved advice as guidance, never as proof of an event.

## Task 2: Investigate from APEX

1. Use the planned agent setup and APEX page to ask: What happened to this VM, and what evidence should I check next?
2. Inspect the tool calls and returned observations. Match the cited resource ID and peak one-minute reading against the Console.
3. Ask which process caused the spike. Check that the agent identifies the missing process evidence rather than naming a cause.

### Checkpoint

Capture a brief with a source, resource, time window, observed symptom, and one unanswered question.

## Acknowledgements

Based on the Oracle LiveLabs Compute Wingmate workshop.
