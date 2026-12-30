# Reads "now playing" from Windows (the same data as the volume flyout) and prints one base64 JSON line at a time.
# ASCII only: Windows PowerShell 5.1 misreads UTF-8 scripts that have no BOM.
param([int]$Parent = 0)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$M = [Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager, Windows.Media.Control, ContentType = WindowsRuntime]
$P = [Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties, Windows.Media.Control, ContentType = WindowsRuntime]
$R = [Windows.Storage.Streams.IRandomAccessStreamWithContentType, Windows.Storage.Streams, ContentType = WindowsRuntime]
$asTask = @([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.IsGenericMethod -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
function Wait-Op($op, $type) { $t = $asTask.MakeGenericMethod($type).Invoke($null, @($op)); if (-not $t.Wait(4000)) { throw 'timeout' }; $t.Result }
function Say($o) { [Console]::Out.WriteLine([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $o -Compress -Depth 5)))); [Console]::Out.Flush() }
function Secs($d) { ($d.UtcDateTime - [DateTime]::new(1970, 1, 1, 0, 0, 0, [DateTimeKind]::Utc)).TotalSeconds }
$mgr = Wait-Op ($M::RequestAsync()) $M
$pics = @{}
while ($true) {
  if ($Parent -gt 0 -and -not (Get-Process -Id $Parent -ErrorAction SilentlyContinue)) { exit }
  $list = @(); $bad = ''
  $all = @(foreach ($x in $mgr.GetSessions()) { $x })
  if (-not $all.Count) { $x = $mgr.GetCurrentSession(); if ($x) { $all = @($x) } }
  foreach ($s in $all) {
    try {
      $app = [string]$s.SourceAppUserModelId; $i = Wait-Op ($s.TryGetMediaPropertiesAsync()) $P; $b = $s.GetPlaybackInfo(); $t = $s.GetTimelineProperties()
      $o = @{ app = $app; on = ([int]$b.PlaybackStatus -eq 4); name = [string]$i.Title; artist = [string]$i.Artist; album = [string]$i.AlbumTitle; at = $t.Position.TotalSeconds; length = ($t.EndTime - $t.StartTime).TotalSeconds; stamp = (Secs $t.LastUpdatedTime) }
      $key = $o.name + '|' + $o.artist
      if ($o.name -and $i.Thumbnail -and $pics[$app] -ne $key) {
        try {
          $net = [System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead((Wait-Op ($i.Thumbnail.OpenReadAsync()) $R)); $mem = New-Object System.IO.MemoryStream; $net.CopyTo($mem); $net.Dispose()
          if ($mem.Length -gt 0 -and $mem.Length -lt 6000000) { $o.pic = [Convert]::ToBase64String($mem.ToArray()) }
        } catch { }
        $pics[$app] = $key
      }
      $list += $o
    } catch { $bad = [string]$_ }
  }
  $open = @(); try { $open = @(Get-Process -Name cloudmusic, QQMusic, KuGou -ErrorAction SilentlyContinue | ForEach-Object { $_.ProcessName } | Select-Object -Unique) } catch { }
  Say @{ t = (Secs ([DateTimeOffset]::UtcNow)); all = @($list); bad = $bad; open = @($open) }
  Start-Sleep -Milliseconds 600
}
