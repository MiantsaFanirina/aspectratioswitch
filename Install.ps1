# One-click installer for the Cemu Auto Aspect Ratio watcher.
$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$watcherPath = Join-Path $scriptDir "AutoAspectWatcher.ps1"
if (-not (Test-Path $watcherPath)) { throw "AutoAspectWatcher.ps1 not found" }

$taskName = "CemuAutoAspectWatcher"
$action = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-WindowStyle Hidden -ExecutionPolicy Bypass -File `"$watcherPath`""
$trigger = New-ScheduledTaskTrigger -AtLogOn
$principal = New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType Interactive -RunLevel Highest
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -Hidden

Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Force | Out-Null
Write-Host "Scheduled task '$taskName' registered."
Write-Host "Starting watcher now..."
Start-ScheduledTask -TaskName $taskName
Write-Host "Done. The watcher runs hidden at logon."
