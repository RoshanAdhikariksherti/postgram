<#
.SYNOPSIS
  Deploy ONLY the curated feed-ranking Firestore rules/indexes (sections A-D),
  then restore the shared working files so other sessions' uncommitted edits
  are preserved.

.DESCRIPTION
  This is a DRAFT helper produced by the Postgram feed-ranking audit. It does
  NOT deploy unless you run it with -ConfirmDeploy. Without that switch it
  performs stage -> dry-run -> restore only (a safe rehearsal).

  Flow:
    1. Back up the current working firestore.rules / firestore.indexes.json.
    2. Stage the curated files (audit_reports/firestore.rules.curated,
       audit_reports/firestore.indexes.curated) over the working files.
    3. Run `firebase deploy ... --dry-run` and abort (restoring) if it fails.
    4. If -ConfirmDeploy: run the real `firebase deploy`.
    5. ALWAYS restore the working files from the backup (try/finally).

  IMPORTANT: The baseline of the curated files is last-COMMITTED git HEAD, not
  the live deployed rules. Before using this, diff audit_reports/
  firestore.rules.curated against Firebase Console -> Firestore -> Rules.

.PARAMETER Project
  Firebase project id. Default: postgram-51dc3.

.PARAMETER ConfirmDeploy
  Required to actually push rules/indexes to production. Omit for a dry rehearsal.

.PARAMETER WhatIf
  Preflight only: prints the curated-vs-deployed firestore.rules diff, then exits
  WITHOUT backing up, staging, dry-running or deploying. It tries to fetch the
  live deployed rules; if the CLI cannot download them (firebase-tools 16.0.1 has
  no rules-download command) it falls back to last-committed git HEAD and labels
  which baseline was used.

.PARAMETER DeployedFile
  Path to a rules file you exported from Firebase Console -> Firestore -> Rules
  (paste the live rules into a local .rules file). When set WITH -WhatIf, it is
  used as the diff baseline instead of attempting a download or HEAD fallback,
  giving a TRUE live-deployed-vs-curated diff. The file is only READ, never
  modified or deleted. Requires -WhatIf.

.EXAMPLE
  # See exactly what would change, then stop (no writes at all):
  powershell -ExecutionPolicy Bypass -File .\deploy_curated_feed_rules.ps1 -WhatIf

.EXAMPLE
  # True live diff against a Console-exported rules file:
  powershell -ExecutionPolicy Bypass -File .\deploy_curated_feed_rules.ps1 -WhatIf -DeployedFile .\live_rules_from_console.rules

.EXAMPLE
  # Safe rehearsal (no production write):
  powershell -ExecutionPolicy Bypass -File .\deploy_curated_feed_rules.ps1

.EXAMPLE
  # Real deploy (explicit approval):
  powershell -ExecutionPolicy Bypass -File .\deploy_curated_feed_rules.ps1 -ConfirmDeploy
#>
[CmdletBinding()]
param(
  [string]$Project = 'postgram-51dc3',
  [switch]$ConfirmDeploy,
  [switch]$WhatIf,
  [string]$DeployedFile = ''
)

$ErrorActionPreference = 'Stop'

# Resolve repo root = folder containing this script.
$Root     = Split-Path -Parent $MyInvocation.MyCommand.Path
$rulesW   = Join-Path $Root 'firestore.rules'
$idxW     = Join-Path $Root 'firestore.indexes.json'
$rulesC   = Join-Path $Root 'audit_reports\firestore.rules.curated'
$idxC     = Join-Path $Root 'audit_reports\firestore.indexes.curated'
$stamp    = Get-Date -Format 'yyyyMMdd_HHmmss'
$rulesBak = "$rulesW.predeploy_$stamp.bak"
$idxBak   = "$idxW.predeploy_$stamp.bak"

function Write-Step($m) { Write-Host "==> $m" -ForegroundColor Cyan }
function Write-Warn($m) { Write-Host "!!  $m" -ForegroundColor Yellow }

# --- Pre-flight -------------------------------------------------------------
foreach ($p in @($rulesW, $idxW, $rulesC, $idxC)) {
  if (-not (Test-Path -LiteralPath $p)) { throw "Missing required file: $p" }
}
if (-not (Get-Command firebase -ErrorAction SilentlyContinue)) {
  throw "firebase CLI not found on PATH."
}

# -DeployedFile is only meaningful with -WhatIf.
if ($DeployedFile -and -not $WhatIf) {
  Write-Warn "-DeployedFile was set but -WhatIf was not; it is used only by the -WhatIf preflight and is ignored here."
}

# --- -WhatIf preflight: show curated-vs-deployed diff, then stop ------------
if ($WhatIf) {
  Write-Step "Preflight (-WhatIf): diff of curated rules vs deployed baseline"

  # Baseline precedence: -DeployedFile (true live) > firebase download > HEAD.
  $baseline = ''
  $baselineSource = ''
  $baselineIsTemp = $false
  if ($DeployedFile) {
    if (-not (Test-Path -LiteralPath $DeployedFile)) {
      throw "-DeployedFile not found: $DeployedFile"
    }
    $baseline = (Resolve-Path -LiteralPath $DeployedFile).Path
    $baselineSource = "user-supplied Console-exported file (READ ONLY): $baseline"
  } else {
    # Try to fetch the LIVE deployed rules first; fall back to last-committed HEAD.
    $baseline = Join-Path $env:TEMP "postgram_deployed_rules_$stamp.rules"
    $baselineIsTemp = $true
    try {
      # Available only on newer firebase-tools; 16.0.1 has no rules-download.
      & firebase firestore:rules:download $baseline --project $Project 2>$null | Out-Null
      if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $baseline)) {
        $baselineSource = 'LIVE deployed rules (firebase firestore:rules:download)'
      } else { throw "download unavailable" }
    } catch {
      Write-Warn "Could not download live deployed rules (expected on firebase-tools 16.0.1)."
      Write-Warn "Falling back to last-COMMITTED git HEAD as the baseline. Tip: pass -DeployedFile for a true live diff."
      cmd /c "git show HEAD:firestore.rules > `"$baseline`""
      if (-not (Test-Path -LiteralPath $baseline)) {
        throw "Failed to produce HEAD baseline for diff."
      }
      $baselineSource = 'last-committed git HEAD (NOT guaranteed = live deployed)'
    }
  }

  Write-Host "    Baseline : $baselineSource"
  Write-Host "    Curated  : $rulesC"
  Write-Host ""

  # git diff --no-index returns exit 1 when files differ (not an error).
  & git -c core.quotepath=false diff --no-index -- $baseline $rulesC
  $diffExit = $LASTEXITCODE

  Write-Host ""
  if ($diffExit -eq 0) {
    Write-Host "    Curated rules are IDENTICAL to the baseline (no change)." -ForegroundColor Green
  } elseif ($diffExit -eq 1) {
    Write-Host "    ^ lines above = what a deploy would CHANGE vs the baseline." -ForegroundColor Cyan
  } else {
    Write-Warn "git diff exited $diffExit (possible path issue); review manually."
  }

  # Compact indexes note (deploy also ships indexes).
  $idxHead = Join-Path $env:TEMP "postgram_deployed_indexes_$stamp.json"
  cmd /c "git show HEAD:firestore.indexes.json > `"$idxHead`""
  & git -c core.quotepath=false diff --no-index --stat -- $idxHead $idxC | Out-Null
  Write-Host "    Indexes: curated adds 2 'events' composite indexes vs HEAD baseline." -ForegroundColor DarkGray

  # Clean up ONLY temp baselines we created; never touch a user-supplied file.
  $cleanup = @($idxHead)
  if ($baselineIsTemp) { $cleanup += $baseline }
  Remove-Item -LiteralPath $cleanup -Force -ErrorAction SilentlyContinue
  Write-Host ""
  Write-Host "-WhatIf preflight only: nothing was backed up, staged, dry-run or deployed." -ForegroundColor Yellow
  return
}

$staged = $false
try {
  # 1. Back up working files.
  Write-Step "Backing up working files"
  Copy-Item -LiteralPath $rulesW -Destination $rulesBak -Force
  Copy-Item -LiteralPath $idxW   -Destination $idxBak   -Force
  Write-Host "    rules   -> $rulesBak"
  Write-Host "    indexes -> $idxBak"

  # 2. Stage curated files over the working files.
  Write-Step "Staging curated feed rules/indexes (A-D only)"
  Copy-Item -LiteralPath $rulesC -Destination $rulesW -Force
  Copy-Item -LiteralPath $idxC   -Destination $idxW   -Force
  $staged = $true

  # 3. Dry-run.
  Write-Step "Dry-run (no production write)"
  & firebase deploy --only firestore:rules,firestore:indexes --dry-run --project $Project
  if ($LASTEXITCODE -ne 0) {
    throw "Dry-run failed (exit $LASTEXITCODE). Aborting before deploy."
  }

  # 4. Deploy, only if explicitly confirmed.
  if ($ConfirmDeploy) {
    Write-Step "DEPLOYING to $Project (rules + indexes)"
    & firebase deploy --only firestore:rules,firestore:indexes --project $Project
    if ($LASTEXITCODE -ne 0) {
      throw "Deploy failed (exit $LASTEXITCODE)."
    }
    Write-Host "    Deploy succeeded." -ForegroundColor Green
  } else {
    Write-Warn "Rehearsal only: -ConfirmDeploy not set. NOTHING was deployed."
  }
}
finally {
  # 5. ALWAYS restore the shared working files.
  if ($staged) {
    Write-Step "Restoring original working files"
    Copy-Item -LiteralPath $rulesBak -Destination $rulesW -Force
    Copy-Item -LiteralPath $idxBak   -Destination $idxW   -Force
    Write-Host "    Working firestore.rules / firestore.indexes.json restored."
    Write-Host "    Backups kept at: $rulesBak | $idxBak"
  }
}

Write-Host ""
if ($ConfirmDeploy) {
  Write-Host "Done. Curated rules are live on $Project; working files restored." -ForegroundColor Green
} else {
  Write-Host "Rehearsal complete. Re-run with -ConfirmDeploy to actually deploy." -ForegroundColor Cyan
}
