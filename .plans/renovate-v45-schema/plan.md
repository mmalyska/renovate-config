---
status: proposed
size: big
profile: STANDARD
topology: HANDOFF
---

# Renovate 45 migration plan

Requirements are in [spec.md](spec.md). Tasks are in [tasks.md](tasks.md). The
repository snapshot is in [inventory.md](inventory.md); it is history, and its
T1, T3 and coverage gates no longer apply.

This plan replaces the one merged in PR #4.

## Sequence

1. W1: add the two global options to the shared workflow (one PR).
2. H1: the owner merges it and waits for a home-ops run.
3. W2: read that run and confirm the values reach the engine.
4. W3: migrate the three presets (one PR).
5. H2: the owner merges it and waits for home-ops and containers runs.
6. W4 and W5: compare runs before and after, one repository each.

Each worker task is one repository and one deliverable. No task builds a tool:
the only helper is [run-evidence.sh](run-evidence.sh), committed with this
plan and read-only.

## Design notes

- Removing the globals from the preset cannot change a run that uses the preset
  as repository configuration: Renovate rejects them there. In the checked log,
  the onboarding check also runs before config validation.
- Environment values override the configuration file, so a consumer cannot set
  these two options differently in `.github/renovate.json5`. No consumer does
  today.
- The comparisons use GitHub Actions logs of completed runs, so no task has to
  save a baseline for a later one.
- Scheduled runs must keep `LOG_LEVEL=debug`; the script depends on it.

## Stop conditions

- A task with a failed check blocks its card, so later tasks do not start. The
  owner decides what happens next.
- W2 fails: do not start W3.
- W4 or W5 fails: the owner reverts the preset PR. The worker and the
  orchestrator open no revert PR on their own.

## Completion

Both implementation PRs are merged and W4 and W5 have no failed check. Any check
reported NOT RUN stays listed for the owner.
