# Runs a Godot scene of this project with a hard timeout.
#   powershell -File tools\run_godot.ps1 <timeoutSec> <scene or flags...> [-- user args]
param([int]$Timeout = 120, [Parameter(ValueFromRemainingArguments = $true)][string[]]$Rest)
$godot = "D:\Godot\4.7.2-stable\Godot_v4.7.2-stable_win64_console.exe"
$proj = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$log = Join-Path $env:TEMP ("jk_godot_" + $PID + ".log")
$err = Join-Path $env:TEMP ("jk_godot_" + $PID + ".err")
$a = @('--path', ('"' + $proj + '"')) + ($Rest | ForEach-Object { if ($_ -eq 'ARGS') { '--' } else { $_ } })
$p = Start-Process -FilePath $godot -ArgumentList $a -RedirectStandardOutput $log -RedirectStandardError $err -PassThru
if (-not $p.WaitForExit($Timeout * 1000)) {
	"TIMEOUT"
	Get-CimInstance Win32_Process -Filter "ParentProcessId=$($p.Id)" | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
	Stop-Process -Id $p.Id -Force
}
Get-Content $log -Encoding utf8 -Tail 40
"--ERR"
Get-Content $err -Encoding utf8 -TotalCount 50 | Out-String -Width 250
