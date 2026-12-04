# ReAct to OCI Alarms with Resource Analytics

## Introduction

A CPU alarm fires on a compute instance. Was this VM the only one running hot? Did the workload recover, or did the VM stop reporting? The alarm alone cannot answer either question.

Extend Compute Wingmate in Oracle APEX with a read-only incident investigator. OCI Monitoring supplies metric readings and alarm transitions. Resource Analytics identifies the instance and its relationships. A database-native Select AI agent chooses tools and uses their results to decide what to check next. You will compare its incident brief with the evidence in the OCI Console.

**Preview status:** All five labs include learner instructions and runnable assets. The final lab tests CPU recovery twice against one captured incident, first with all evidence and then with recovery readings withheld. Live tenancy pilot pending.

Estimated Workshop Time: 135 minutes after setup (pilot target)

### Objectives

- Register and investigate a real CPU alarm.
- Build a read-only Select AI agent and inspect its tool results.
- Verify recovery and recognize when evidence is missing.

### Prerequisites

Use a lab tenancy with OCI Monitoring, Notifications, Resource Analytics, an Autonomous AI Database with Select AI Agent access, APEX, and a monitored disposable compute instance. Use compartment-scoped permissions. An operator creates the alarm; the agent only reads evidence.

Start in **Lab 1: Check Wingmate readiness**. Returning learners use their existing Compute Wingmate app. New learners configure the required services and build a small APEX report. Both paths use the same checks before Lab 2.

## Acknowledgements

Based on the Oracle LiveLabs Compute Wingmate workshop.
