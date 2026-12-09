# Run a Helion decor script in headless Blender at below-normal priority (copied from quais_decor/_src/run.ps1).
#   powershell -File run.ps1                      -> helion_props.py, the whole set (one shared atlas)
#   powershell -File run.ps1 -Script lineup_render.py
#   powershell -File run.ps1 -Script context_render.py
# The set shares ONE atlas, so helion_props.py always builds every prop together; names
# after the script only exist for debugging one builder (its atlas is then incomplete).
param([string]$Script = "helion_props.py", [Parameter(ValueFromRemainingArguments = $true)][string[]]$Names)
$blender = "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe"
$src = Split-Path -Parent $MyInvocation.MyCommand.Path
$tag = [IO.Path]::GetFileNameWithoutExtension($Script)
$log = Join-Path $src ("_log_" + $tag + ".txt")
$blArgs = @("-b", "--factory-startup", "-t", "6", "-P", (Join-Path $src $Script), "--")
if ($Names) { $blArgs += $Names }
$p = Start-Process -FilePath $blender -ArgumentList $blArgs -NoNewWindow -PassThru -RedirectStandardOutput $log -RedirectStandardError ($log + ".err")
try { $p.PriorityClass = 'BelowNormal' } catch {}
$p.WaitForExit()
Get-Content $log | Select-String -Pattern "HELION_DECOR|QA_REIMPORT|BUILT|PAINTED|SET_DONE|LINEUP|CONTEXT|Error|Traceback|GAM_WARN|line \d+" | ForEach-Object { $_.Line }
Get-Content ($log + ".err") | Select-Object -Last 30
