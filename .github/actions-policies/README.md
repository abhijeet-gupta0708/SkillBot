# Actions event policy for `pull_request_target`

Since **2 December 2026**, GitHub blocks `pull_request_target` by default in public
repositories unless an Actions event policy explicitly allows the event
([changelog](https://blog.github.com/changelog/2026-12-02-github-actions-will-block-pull-request-target-by-default-in-affected-public-repo/),
[docs](https://docs.github.com/en/actions/reference/security/securely-using-pull_request_target#default-policy-for-pull_request_target)).
Without such a policy, every `pull_request_target` run ends in `startup_failure`
with "No jobs were run", while `pull_request`, `push` and `schedule` runs are fine.

Four SkillBot workflows use `pull_request_target` so they can label, comment on
and validate pull requests from forks with a write-capable `GITHUB_TOKEN`:

| Workflow | Events | Why `pull_request_target` |
| --- | --- | --- |
| `.github/workflows/sync-pr-labels.yml` | `pull_request_target` | Applies labels to fork PRs |
| `.github/workflows/danger.yml` | `pull_request_target` | Danger posts PR template feedback on fork PRs |
| `.github/workflows/anti-slop-pr.yaml` | `pull_request_target` | Anti Slop comments on / closes low-quality fork PRs |
| `.github/workflows/label-merge-conflicts.yml` | `push`, `pull_request_target` | Labels PRs with merge conflicts |

Switching these to `pull_request` is **not** a substitute: for PRs from forks,
`pull_request` workflows get a read-only `GITHUB_TOKEN` even when `permissions`
requests write access, so none of the label, comment or close actions would work.

## Safety audit before allowing the event

None of the four workflows checks out, builds or executes code from the pull
request head (the "pwn request" pattern):

- `sync-pr-labels.yml`: `actions/github-script` + REST calls only; no checkout.
- `danger.yml`: `actions/checkout@v7` uses the default ref (base branch), so
  `dangerfile.js` comes from the trusted base branch; PR text is handled as data.
- `anti-slop-pr.yaml`: `peakoss/anti-slop@v0` reads the PR through the GitHub API
  and never checks out or runs PR code (see the action's README).
- `label-merge-conflicts.yml`: `eps1lon/actions-label-merge-conflict@v3` uses REST
  calls to inspect mergeable state and set labels.

## Allow the event (repository admin only)

Actions policies are a repository/organization setting, not a file in git, so
this step must be run by an `AOSSIE-Org` admin.

**Option 1 — script (idempotent):**

```bash
gh auth login
.github/actions-policies/allow-pr-target-policy.sh
```

On Windows PowerShell, set `$env:GH_TOKEN` to an admin token and run
`.\.github\actions-policies\allow-pr-target-policy.ps1`.

**Option 2 — GitHub UI:**

1. **Settings → Actions → Policies → New repository policy** on
   `AOSSIE-Org/SkillBot`, enforcement **Active**.
2. Target workflows (include patterns): the four paths in the table above.
3. **Restrict events** → allow `pull_request_target` and `push`.
   An event rule is an allowlist, so include every event used by the targeted
   workflows; omitting `push` would block `label-merge-conflicts.yml` on pushes.

If an organization-level policy restricts events for this repository, an org
owner must widen that policy too (policies layer; a repository policy cannot
relax an organization policy).

## Verify

```bash
gh api repos/AOSSIE-Org/SkillBot/actions/policies \
  -H "X-GitHub-Api-Version: 2026-03-10" \
  --jq '.policies[] | {id, name, enforcement, rules}'
```

Then trigger a new `pull_request_target` event (push a commit or edit a PR
description), or check **Settings → Actions → Policy insights**. Runs that
already failed with `startup_failure` have no jobs to re-run.
