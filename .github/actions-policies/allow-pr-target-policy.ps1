<#
  Allow pull_request_target for the four audited SkillBot workflows.
  Run as an AOSSIE-Org repository admin with an admin token:

    $env:GH_TOKEN = "ghp_..."
    .\allow-pr-target-policy.ps1

  Idempotent: creates the policy if missing, updates it if present.
#>
$ErrorActionPreference = 'Stop'

$api = 'https://api.github.com/repos/AOSSIE-Org/SkillBot/actions/policies'
$policyName = 'Allow audited pull_request_target workflows'
$token = $env:GH_TOKEN
if (-not $token) { throw 'Set $env:GH_TOKEN to an AOSSIE-Org admin token first.' }

$headers = @{
    'User-Agent'           = 'skillbot-actions-policy'
    'Accept'               = 'application/vnd.github+json'
    'Authorization'        = "Bearer $token"
    'X-GitHub-Api-Version' = '2026-03-10'
}

# Event rules are an allowlist: include every event used by the targeted workflows.
$body = @{
    name        = $policyName
    enforcement = 'active'
    conditions  = @{
        workflow_path = @{
            include = @(
                '.github/workflows/sync-pr-labels.yml',
                '.github/workflows/danger.yml',
                '.github/workflows/anti-slop-pr.yaml',
                '.github/workflows/label-merge-conflicts.yml'
            )
            exclude = @()
        }
    }
    rules       = @(
        @{
            type       = 'restrict_action_events'
            parameters = @{
                allowed_events = @('pull_request_target', 'push')
            }
        }
    )
} | ConvertTo-Json -Depth 10

$existing = $null
for ($page = 1; $page -le 10; $page++) {
    $list = Invoke-RestMethod -Uri "$api?per_page=100&page=$page" -Headers $headers
    $existing = $list.policies | Where-Object { $_.name -eq $policyName } | Select-Object -First 1
    if ($existing -or $list.policies.Count -lt 100) { break }
}

if ($existing) {
    $res = Invoke-RestMethod -Method Put -Uri "$api/$($existing.id)" -Headers $headers -Body $body -ContentType 'application/json'
    Write-Host "Updated policy #$($existing.id) ($policyName), enforcement=$($res.enforcement)"
} else {
    $res = Invoke-RestMethod -Method Post -Uri $api -Headers $headers -Body $body -ContentType 'application/json'
    Write-Host "Created policy #$($res.id) ($policyName), enforcement=$($res.enforcement)"
}
