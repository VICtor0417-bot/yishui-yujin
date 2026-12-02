function Rep {
	param($f, $a, $b)
	$p = (Resolve-Path $f).Path
	$s = [IO.File]::ReadAllText($p)
	$a = $a.Replace("`r`n", "`n"); $b = $b.Replace("`r`n", "`n")
	$crlf = $s.Contains("`r`n")
	if ($crlf) { $s = $s.Replace("`r`n", "`n") }
	$i = $s.IndexOf($a)
	if ($i -lt 0) { Write-Output "NOT FOUND in $f : $($a.Substring(0,[Math]::Min(60,$a.Length)))"; return }
	if ($s.IndexOf($a, $i + 1) -ge 0) { Write-Output "AMBIGUOUS in $f : $($a.Substring(0,[Math]::Min(60,$a.Length)))"; return }
	$s = $s.Replace($a, $b)
	if ($crlf) { $s = $s.Replace("`n", "`r`n") }
	[IO.File]::WriteAllText($p, $s, (New-Object Text.UTF8Encoding $false))
	Write-Output "ok $f"
}
