# Execution tasks

Requirements are in [spec.md](spec.md). Do only what a task names. A check a
tool cannot run is NOT RUN with the reason. If any check is FAIL, push nothing
more and block the card with `needs_input`, so that later tasks do not start.

W2, W4 and W5 change nothing: no branch, no commit, no PR. Their `EVIDENCE`
comment says `commit: none`. They use the helper script from the default branch:

```sh
mkdir -p /workspaces/evidence && cd /workspaces/evidence
dir=repos/mmalyska/renovate-config/contents/.plans/renovate-v45-schema
gh api -H 'Accept: application/vnd.github.raw' "$dir/run-evidence.sh" \
  > run-evidence.sh
```

## W1 - Set the global options in the shared workflow

- Repository: `mmalyska/github-workflows`
- Branch: `ci/renovate-v45-globals`
- Depends on: nothing
- Files: `.github/workflows/run-renovate.yaml`, `README.md`

Change:

1. In the step named `Renovate`, add to `env`:

   ```yaml
   RENOVATE_ONBOARDING: "false"
   RENOVATE_REQUIRE_CONFIG: "optional"
   ```

2. In `README.md`, add one short section: these are global Renovate options,
   they apply to every caller of `run-renovate.yaml`, they cannot be set from a
   repository preset, and they override the configuration file.

Checks:

- `yq '.jobs.renovate.steps[] | select(.name == "Renovate") | .env'
  .github/workflows/run-renovate.yaml` shows both values as strings.
- `markdownlint README.md`
- `git diff --check`

Done: branch pushed with only those two files changed.

## H1 - Merge the workflow PR (human)

Review and merge the W1 PR. Then wait until a home-ops `Renovate` run that
started after the merge has finished, and confirm in the thread.

Depends on: W1 and its PR.

## W2 - Confirm the values reach the engine

- Repository: `mmalyska/home-ops` (read-only run logs)
- Depends on: H1

Steps:

1. Merge time:
   `gh pr list --repo mmalyska/github-workflows --state merged
   --head ci/renovate-v45-globals --json number,mergedAt`
2. Take the newest successful run created after it:
   `gh run list --repo mmalyska/home-ops --workflow scheduled-renovate.yaml
   --status success --limit 20 --json databaseId,createdAt,headSha`
3. `bash run-evidence.sh mmalyska/home-ops <run id> globals`

Checks:

- The output has `"onboarding": false`.
- The output has `"requireConfig": "optional"`.

Done: evidence comment with the run URL and both lines.

## W3 - Migrate the shared presets

- Repository: `mmalyska/renovate-config`
- Branch: `chore/renovate-v45-schema`
- Depends on: W2
- Files: `default.json`, `generic-regex-manager.json5`,
  `devcontainer-regex-manager.json5`, `README.md`

Change exactly this. Keep comments, quoting style and everything else.

1. `default.json`:
   - `"config:base"` becomes `"config:recommended"`.
   - Delete the `"onboarding"` and `"requireConfig"` lines.
   - `"dependencyDashboardTitle": "Renovate Dashboard"` becomes
     `"dependencyDashboard": { "title": "Renovate Dashboard" }`.
2. `generic-regex-manager.json5`:
   - First manager: `"fileMatch": [".+\\.ya?ml$", "Dockerfile"]` becomes
     `"managerFilePatterns": ["/.+\\.ya?ml$/", "/Dockerfile/"]`.
   - Second manager: `"fileMatch": [".+\\.ya?ml$"]` becomes
     `"managerFilePatterns": ["/.+\\.ya?ml$/"]`.
3. `devcontainer-regex-manager.json5`:
   - `fileMatch` becomes `managerFilePatterns`.
   - `'^\\.devcontainer\\/devcontainer\\.json$'` becomes
     `'/^\\.devcontainer\\/devcontainer\\.json$/'`.
4. `README.md`: add one line saying that `onboarding` and `requireConfig` are
   set in `mmalyska/github-workflows`.

Checks:

- For every `*.json` and `*.json5` file in the repository root:
  `npm exec --yes --package=renovate@45.4.0 -- renovate-config-validator
  --strict --no-global <file>` exits 0.
- `markdownlint README.md`
- `git diff --check`

Done: branch pushed with only the listed files changed.

## H2 - Merge the preset PR (human)

Review and merge the W3 PR. Then wait until a home-ops run and a containers run
that started after the merge have finished, and confirm in the thread. If W4 or
W5 later fails, revert this PR.

Depends on: W3 and its PR.

## W4 - Compare home-ops before and after

- Repository: `mmalyska/home-ops` (read-only run logs)
- Depends on: H2

Steps:

1. Merge time:
   `gh pr list --repo mmalyska/renovate-config --state merged
   --head chore/renovate-v45-schema --json number,mergedAt`
2. List successful runs:
   `gh run list --repo mmalyska/home-ops --workflow scheduled-renovate.yaml
   --status success --limit 40 --json databaseId,createdAt,headSha`
3. `after` is the newest run created after the merge. `before` is the newest run
   created before it; prefer one with the same `headSha` as `after`.
4. `bash run-evidence.sh mmalyska/home-ops <after id> warnings`
5. For both runs:
   `bash run-evidence.sh mmalyska/home-ops <id> deps > before.tsv` (and
   `after.tsv`).
6. `cut -f1-6 before.tsv > before.deps`, the same for `after`, then
   `diff before.deps after.deps`.
7. If the `headSha` values differ, list the changed files:
   `gh api repos/mmalyska/home-ops/compare/<before sha>...<after sha>
   --jq '.files[].filename'`
8. Count pin updates in each file:
   `cut -f7 before.tsv | grep -cE '(^|,)(pin|pinDigest)@'`
9. `diff before.tsv after.tsv`, for the owner to read.

Checks:

- `global-option warnings: 0`
- `config validation failures: 0`
- Every line in the step 6 diff belongs to a file listed in step 7. No diff is
  also a PASS.
- The pin count did not rise, or every new pin belongs to a file listed in
  step 7.

Done: evidence comment with both run URLs, the four results and at most 20 lines
of the step 9 diff. Differences in column 7 alone are reported, not failed: new
upstream releases change it.

## W5 - Compare containers before and after

- Repository: `mmalyska/containers` (read-only run logs)
- Depends on: H2

Run the W4 steps and checks with `mmalyska/containers` in place of
`mmalyska/home-ops`.

Done: the same evidence for containers.
