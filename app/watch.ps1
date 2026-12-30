# Lyrics bar helper: waits quietly, prints "NEW <id>" when an album needs a look, or "IDLE" after a long wait, then exits.
# Only looks at need.txt in this folder. No network, no other files.
$d = Split-Path -Parent $MyInvocation.MyCommand.Path
function Read-One($f) { $p = Join-Path $d $f; if (Test-Path $p) { try { ([IO.File]::ReadAllText($p)).Trim() } catch { '' } } else { '' } }
for ($i = 0; $i -lt 2000; $i++) {
  $n = Read-One 'need.txt'
  if ($n -and $n -ne (Read-One 'seen.txt')) { [IO.File]::WriteAllText((Join-Path $d 'seen.txt'), $n); Write-Output "NEW $n"; exit 0 }
  try { [IO.File]::WriteAllText((Join-Path $d 'alive.txt'), "$i") } catch {}
  Start-Sleep -Seconds 3
}
Write-Output 'IDLE'
