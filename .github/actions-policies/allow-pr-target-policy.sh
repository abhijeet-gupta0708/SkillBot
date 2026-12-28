#!/usr/bin/env bash
# Allow pull_request_target for the four audited SkillBot workflows.
# Run as an AOSSIE-Org repository admin: gh auth login && ./allow-pr-target-policy.sh
# Idempotent: creates the policy if missing, updates it if present.
set -euo pipefail

API="repos/AOSSIE-Org/SkillBot/actions/policies"
NAME="Allow audited pull_request_target workflows"
VERSION="X-GitHub-Api-Version: 2026-03-10"

# Event rules are an allowlist: include every event used by the targeted files.
BODY=$(cat <<'JSON'
{
  "name": "Allow audited pull_request_target workflows",
  "enforcement": "active",
  "conditions": {
    "workflow_path": {
      "include": [
        ".github/workflows/sync-pr-labels.yml",
        ".github/workflows/danger.yml",
        ".github/workflows/anti-slop-pr.yaml",
        ".github/workflows/label-merge-conflicts.yml"
      ],
      "exclude": []
    }
  },
  "rules": [
    {
      "type": "restrict_action_events",
      "parameters": {
        "allowed_events": ["pull_request_target", "push"]
      }
    }
  ]
}
JSON
)

ID=$(gh api --paginate -H "$VERSION" "$API?per_page=100" \
  --jq '.policies[] | select(.name == "Allow audited pull_request_target workflows") | .id' | head -n 1 || true)

if [ -n "$ID" ]; then
  gh api -X PUT -H "$VERSION" "$API/$ID" --input - <<< "$BODY" \
    --jq '"Updated policy #\(.id) (\(.name)), enforcement=\(.enforcement)"'
else
  gh api -X POST -H "$VERSION" "$API" --input - <<< "$BODY" \
    --jq '"Created policy #\(.id) (\(.name)), enforcement=\(.enforcement)"'
fi
