# Runs the title / pause screenshot harness with a hard timeout.
#   powershell -File game\ui\tests\run_shots.ps1 [idle save chapters settings keys confirm pause]
# Output: game\ui\tests\shots\*.png ; engine log in %TEMP%\titleshots.log / .err
param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Shots)
$godot = "D:\Godot\4.7.2-stable\Godot_v4.7.2-stable_win64_console.exe"
$proj = (Resolve-Path (Join-Path $PSScriptRoot "..\..\..")).Path
$log = Join-Path $env:TEMP "titleshots.log"
$err = Join-Path $env:TEMP "titleshots.err"
$a = @('--path', ('"' + $proj + '"'), 'res://game/ui/tests/TitleShots.tscn')
if ($Shots) { $a += '--'; $a += $Shots }
$p = Start-Process -FilePath $godot -ArgumentList $a -RedirectStandardOutput $log -RedirectStandardError $err -PassThru -WindowStyle Hidden
if (-not $p.WaitForExit(90000)) {
	"TIMEOUT"
	Get-CimInstance Win32_Process -Filter "ParentProcessId=$($p.Id)" | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
	Stop-Process -Id $p.Id -Force
}
Get-Content $log -Tail 30
"--ERR"
Get-Content $err -TotalCount 60 | Out-String -Width 250
