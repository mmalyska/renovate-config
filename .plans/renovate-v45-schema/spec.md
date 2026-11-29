# Renovate 45 configuration and schema cleanup

## Goal

Remove obsolete syntax and misplaced global options from the shared presets
without changing dependency-management policy.

This version replaces the spec merged in PR #3. Merging it is the owner's
approval of the reduced verification described below.

## Why it was replaced

The earlier spec required a same-version equivalence proof before merge. That
needs a harness the repository does not have, and Renovate cannot resolve
`local>` presets with `--platform=local`. The first task never finished. This
version relies on the syntax migrator before merge and on official run logs
after merge.

## Current state (checked 2026-11-29)

- `default.json` sets `onboarding` and `requireConfig`, extends `config:base`
  and uses `dependencyDashboardTitle`.
- `generic-regex-manager.json5` and `devcontainer-regex-manager.json5` use
  `fileMatch`.
- The other presets pass `renovate-config-validator --strict --no-global`
  (Renovate 45.4.0).
- Official runs use `renovatebot/github-action` v48.0.0 and Renovate 45.4.0.
- A run reports both global options as "reserved only for Renovate's global
  configuration" and its environment config sets neither. The engine therefore
  uses its own defaults, not the values written in the preset.
- The engine already migrates the old syntax in memory on every run. The
  migrator's output is what this change writes to the files.

## Owner decisions

- Keep `onboarding: false` and `requireConfig: "optional"`, set as global
  options in the shared workflow, before removing them from the preset.
- Because the preset values are not effective today, setting them in the
  workflow is the first time they apply.
- Production edits are limited to `mmalyska/github-workflows`
  (`run-renovate.yaml`, `README.md`) and `mmalyska/renovate-config` (shared
  presets, `README.md`).
- Archived, forked and private repositories are excluded (see
  [inventory](inventory.md)).
- The owner merges every PR.

## Requirements

1. `run-renovate.yaml` sets `RENOVATE_ONBOARDING: "false"` and
   `RENOVATE_REQUIRE_CONFIG: "optional"` on the Renovate step. The README says
   that these are global options and that environment values override the
   configuration file.
2. A run after that merge shows both values in its environment config before
   any preset changes.
3. In `default.json`: replace `config:base` with `config:recommended`, replace
   `dependencyDashboardTitle` with `dependencyDashboard.title`, and remove
   `onboarding` and `requireConfig`.
4. In both regex-manager presets: replace `fileMatch` with
   `managerFilePatterns`, writing each pattern as `/<same regex>/`.
5. Change nothing else: no other preset keys, match strings, templates, package
   rules, schedules, workflow callers, action or engine versions, caches,
   credentials or permissions. The generic-regex `pinDigests: false` rule stays
   as it is.

## Acceptance criteria

- Every preset passes `renovate-config-validator --strict --no-global` with
  Renovate 45.4.0.
- After the preset merge, the home-ops and containers runs show no
  global-option warning and no config validation failure.
- For each of those two repositories, the extracted dependencies (manager,
  file, name, value, digest, skip reason) match the last run before the merge,
  except for files that changed between the two commits.
- No dependency gains a `pin` or `pinDigest` update that it did not have before.

## What is no longer required

These checks from the earlier spec are dropped, not passed:

- Pre-merge equivalence of extraction, rules and replacements on fixtures.
- Disposable-config tests of global option precedence.
- Resolved-configuration validation of every consumer.
- Post-merge comparison for consumers other than home-ops and containers.
- Local schema changes in consumer repositories. They remain unauthorized.

Regeneration of the home-ops docs lock on Renovate 45 is still unverified. It is
outside this project and extraction is not evidence of it.

## Risk and rollback

A policy difference would show only after merge, on a live run. Renovate opens
PRs and does not deploy. Rollback is a revert PR of the preset change. Keep the
workflow variables: they do not depend on the preset.
