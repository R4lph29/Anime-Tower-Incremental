# Run one or more prop builds in headless Blender at below-normal priority.
#   powershell -File run.ps1 Crate_Wood Crate_Gold
param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Names)
$blender = "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe"
$src = Split-Path -Parent $MyInvocation.MyCommand.Path
$log = Join-Path $src ("_log_" + ($Names -join "_") + ".txt")
$args = @("-b", "--factory-startup", "-t", "6", "-P", (Join-Path $src "props.py"), "--") + $Names
$p = Start-Process -FilePath $blender -ArgumentList $args -NoNewWindow -PassThru -RedirectStandardOutput $log -RedirectStandardError ($log + ".err")
try { $p.PriorityClass = 'BelowNormal' } catch {}
$p.WaitForExit()
Get-Content $log | Select-String -Pattern "QUAIS_REPORT|Error|Traceback|GAM_WARN|line \d+" | ForEach-Object { $_.Line }
Get-Content ($log + ".err") | Select-Object -Last 30
