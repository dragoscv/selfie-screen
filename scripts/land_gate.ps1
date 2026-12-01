<#
Land gate for the selfie-screen (TikSee) repo - the `landGate.selfie-screen` entry in
agentq-config.json.

Why it exists: agentq runs a repo's land gate in a freshly reset slot and installs
dependencies only when the topic's diff touches pnpm-lock.yaml (Restore-LandDeps in
agentq-v2.ps1). A land that does not touch the lockfile therefore reaches the gate with
NO node_modules, so a bare `pnpm ...` gate would fail there and block every land. This
wrapper makes the slot self-sufficient: it installs when node_modules is missing, then
runs the repo's own CI gate and exits with ITS exit code.

What it runs: the non-build phases of the CI `js` job's `pnpm verify`
(= turbo run typecheck lint test build) - `pnpm typecheck`, `pnpm lint`, `pnpm test`.
`build` and the follow-up `node scripts/check-budgets.mjs` are deliberately NOT run: they
need the built apps/desktop + apps/sidecar dist artefacts, which a bare land slot does not
produce (check-budgets even imports apps/desktop/dist/assets). VERIFIED 2026-12-01 in a
freshly installed bare slot: typecheck 0, lint 0, test 0.

Exit 0 = the branch may land. Non-zero = it may not.
#>
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'

# This script lives at <repo>\scripts\land_gate.ps1, so the repo root is its parent.
# Resolve everything from the SCRIPT's directory: the caller's cwd is not our cwd.
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
Write-Host "land_gate: repo root $root"

if (-not (Test-Path (Join-Path $root 'node_modules'))) {
    Write-Host 'land_gate: node_modules missing - installing (pnpm install --frozen-lockfile --prefer-offline)'
    pnpm install --frozen-lockfile --prefer-offline
    if ($LASTEXITCODE -ne 0) {
        Write-Host "land_gate: INSTALL FAILED ($LASTEXITCODE)"
        exit $LASTEXITCODE
    }
    Write-Host 'land_gate: install OK'
} else {
    Write-Host 'land_gate: node_modules present - skipping install'
}

# The `pnpm verify` phases that need no production build.
foreach ($phase in @('typecheck', 'lint', 'test')) {
    Write-Host "land_gate: pnpm $phase"
    pnpm $phase
    if ($LASTEXITCODE -ne 0) {
        Write-Host "land_gate: $($phase.ToUpper()) FAILED ($LASTEXITCODE)"
        exit $LASTEXITCODE
    }
}

Write-Host 'land_gate: PASS'
exit $LASTEXITCODE
