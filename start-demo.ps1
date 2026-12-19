
# Start the agent memory demo on Windows.
#
#   .\start-demo.ps1            # login check -> tunnel -> health -> test recall
#   .\start-demo.ps1 -Reset     # same, plus: empty memory, preload team rules,
#                               # restore demo code, refresh the control copy
#
# If scripts are blocked:  powershell -ExecutionPolicy Bypass -File .\start-demo.ps1
param(
   [switch]$Reset,
   [string]$Project = "project-934e2ca1-6839-4646-984",
   [string]$Region  = "us-central1",
   [string]$Bank    = "gdg-demo",
   [int]$Port       = 8080
)
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
$Base = "http://localhost:$Port"


function Step($msg) { Write-Host "`n==> $msg" -ForegroundColor Cyan }


# --- find gcloud (works even if it's not on PATH) ---
$gcloud = (Get-Command gcloud -ErrorAction SilentlyContinue).Source
if (-not $gcloud) { $gcloud = "$env:LOCALAPPDATA\Google\Cloud SDK\google-cloud-sdk\bin\gcloud.cmd" }
if (-not (Test-Path $gcloud)) { throw "gcloud not found. Install the Google Cloud SDK first." }


# --- 1. login ---
Step "1/4 Checking Google login"
& $gcloud auth print-access-token *> $null
if ($LASTEXITCODE -ne 0) { & $gcloud auth login }
& $gcloud config set project $Project *> $null
Write-Host "    ok"


# --- 2. tunnel (own window, so it keeps running) ---
Step "2/4 Starting tunnel to Cloud Run on $Base"
$listening = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue
if ($listening) {
   Write-Host "    port $Port already in use - assuming the tunnel is running"
} else {
   $cmd = "`$host.UI.RawUI.WindowTitle='Hindsight tunnel (keep open)'; & '$gcloud' beta run services proxy hindsight --region $Region --project $Project --port $Port"
   Start-Process powershell -ArgumentList "-NoExit", "-Command", $cmd
   Write-Host "    opened in a new window - leave it open"
}


# --- 3. wait until Hindsight answers (first call wakes Cloud Run, ~20-30 s) ---
Step "3/4 Waiting for Hindsight"
$ready = $false
for ($i = 0; $i -lt 40; $i++) {
   try { Invoke-RestMethod "$Base/health" -TimeoutSec 10 | Out-Null; $ready = $true; break }
   catch { Start-Sleep -Seconds 3 }
}
if (-not $ready) { throw "Hindsight did not answer within 2 minutes. Check the tunnel window for errors." }
Write-Host "    ok"


# --- optional reset ---
if ($Reset) {
   Step "Reset: empty memory + preload team rules"
   try { Invoke-RestMethod -Method Delete "$Base/v1/default/banks/$Bank" | Out-Null } catch { }
   $env:BASE_URL = $Base; $env:BANK = $Bank
   python scenarios\preload\preload.py
   if ($LASTEXITCODE -ne 0) { throw "Preload failed." }


   Step "Reset: restore demo code (empty seats.py/fees.py, timezone bugs back)"
   git checkout -- demo-app/src demo-app/tests


   $control = Join-Path (Split-Path $PSScriptRoot) "gdg-demo-control"
   Step "Reset: refresh control copy at $control"
   if (Test-Path $control) {
       Copy-Item demo-app\src\*   "$control\src"   -Recurse -Force
       Copy-Item demo-app\tests\* "$control\tests" -Recurse -Force
   } else {
       Copy-Item demo-app $control -Recurse
       foreach ($f in "AGENTS.md", ".clinerules", ".vscode\mcp.json", "cline_mcp_settings.example.json", ".github\skills") {
           $p = Join-Path $control $f
           if (Test-Path $p) { Remove-Item $p -Recurse -Force }
       }
       "# Agent instructions`n`nRun tests with: ``python -m pytest -q``" | Set-Content (Join-Path $control "AGENTS.md")
   }


   Write-Host "    waiting 60 s for memory consolidation..."
   Start-Sleep -Seconds 60
}


# --- 4. test recall ---
Step "4/4 Test recall: 'seat label conventions'"
$body = @{ query = "seat label conventions"; max_tokens = 400 } | ConvertTo-Json
$res = (Invoke-RestMethod -Method Post "$Base/v1/default/banks/$Bank/memories/recall" -ContentType "application/json" -Body $body).results
if (-not $res) {
   Write-Host "    no memories found - run: .\start-demo.ps1 -Reset" -ForegroundColor Yellow
} else {
   $res | Select-Object -First 3 | ForEach-Object {
       $t = $_.text; if ($t.Length -gt 100) { $t = $t.Substring(0, 100) + "..." }
       Write-Host ("    [{0:N2}] {1}" -f $_.scores.semantic, $t)
   }`
}


Write-Host "`nReady. In VS Code: check Cline's 'memory' server has a green dot." -ForegroundColor Green
Write-Host "  With memory:    code demo-app            (Cline memory ON)"
Write-Host "  Without memory: code ..\gdg-demo-control (Cline memory OFF)"


