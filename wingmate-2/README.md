# ReAct to OCI Alarms with Resource Analytics

Standalone Wingmate Part 2 authoring framework. Status: draft, not a deployable workshop. Part 1 remains independent.

- [Workshop details and outline](WORKSHOP-DETAILS.md)
- [Learner introduction](introduction/introduction.md)
- [Sources and validation notes](TRACEABILITY.md)

## Preview

From this directory, run `python -m http.server 8000 --bind 127.0.0.1`. Open [the LiveLabs preview](http://127.0.0.1:8000/workshops/freetier/). The loader uses Oracle-hosted assets and needs network access. The directory name follows Part 1 and does not guarantee free service usage.

## Build backlog

1. [Pilot Lab 1](check-wingmate-readiness/check-wingmate-readiness.md) with a returning learner and a fresh tenancy. The readiness SQL and report setup are included. Confirm model access, collection cadence, and setup time.
2. [Pilot Lab 2](register-compute-alarm/register-compute-alarm.md) in both apps. Learners build an authenticated APEX page, sync real alarm history, and use a VM-checked five-minute workload. Verify compilation, signed Monitoring calls, firing, and recovery in a disposable tenancy.
3. [Pilot Lab 3](build-react-investigator/build-react-investigator.md) with a registered alarm. Check the Select AI team's brief and tool outputs against Metrics Explorer and the firing history. Repeat in a quiet window and with an unregistered alarm.
4. [Pilot Lab 4](compare-affected-resources/compare-affected-resources.md) with one VM and with real peers. Confirm the observed peaks and coverage against Metrics Explorer. The separate labeled fixture is included. The training-only missing-samples filter for Lab 5 is still pending.
5. Pilot the existing-app and fresh-install paths, capture screenshots, time the labs, and verify cleanup. Run both recovery tests before publishing.

## Acceptance test

Use the same alarm and question twice. Full data must produce a sourced recovery finding. With post-incident samples withheld, the investigator may confirm alarm clearance but must leave CPU recovery unverified.
