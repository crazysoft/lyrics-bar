# NetEase Cloud Music only reports the song to Windows when "SMTC" is ticked in its settings, and that is off by default.
# So read the title of its main window instead ("song - artist", also there while it sits in the tray) and print the same kind of line as media.ps1.
# Runs as its own process: if anything here fails, media.ps1 and the other players are not affected.
# ASCII only: Windows PowerShell 5.1 misreads UTF-8 scripts that have no BOM. The C# has to stay at version 5 for the same reason.
param([int]$Parent = 0, [int]$NoAudio = 0)
$ErrorActionPreference = 'Stop'
Add-Type -IgnoreWarnings -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
public static class LbTitle {
    delegate bool Each(IntPtr w, IntPtr x);
    [DllImport("user32.dll")] static extern bool EnumWindows(Each f, IntPtr x);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr w, out uint id);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr w, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr w, StringBuilder s, int n);
    public static string Read(int[] ids) {
        List<int> mine = new List<int>(ids); string main = null, other = null;
        Each f = delegate(IntPtr w, IntPtr x) {
            uint id; GetWindowThreadProcessId(w, out id); if (!mine.Contains((int)id)) return true;
            StringBuilder t = new StringBuilder(1024), c = new StringBuilder(128); GetWindowText(w, t, 1024); GetClassName(w, c, 128);
            string s = t.ToString().Trim(); int i = s.LastIndexOf(" - ", StringComparison.Ordinal); if (i < 1 || i + 3 >= s.Length) return true;
            if (c.ToString() == "OrpheusBrowserHost") main = s; else if (other == null) other = s;
            return true;
        };
        EnumWindows(f, IntPtr.Zero); GC.KeepAlive(f); return main != null ? main : other;
    }
}
'@
# The title stays the same while paused, so ask Windows whether the program is sending sound
$sound = $false
if (-not $NoAudio) {
  try {
    Add-Type -IgnoreWarnings -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
[ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface ILbDevices { [PreserveSig] int EnumAudioEndpoints(int flow, int mask, out ILbList list); }
[ComImport, Guid("0BD7A1BE-7A1A-44DB-8397-CC5392387B5E"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface ILbList { [PreserveSig] int GetCount(out uint n); [PreserveSig] int Item(uint i, out ILbDevice d); }
[ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface ILbDevice { [PreserveSig] int Activate(ref Guid id, int ctx, IntPtr p, [MarshalAs(UnmanagedType.IUnknown)] out object o); }
[ComImport, Guid("77AA99A0-1BD6-484F-8BC7-2C654C9A9B6F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface ILbManager { [PreserveSig] int GetAudioSessionControl(IntPtr a, int b, out IntPtr c); [PreserveSig] int GetSimpleAudioVolume(IntPtr a, int b, out IntPtr c); [PreserveSig] int GetSessionEnumerator(out ILbSessions s); }
[ComImport, Guid("E2F5BB11-0570-40CA-ACDD-3AA01277DEE8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface ILbSessions { [PreserveSig] int GetCount(out int n); [PreserveSig] int GetSession(int i, [MarshalAs(UnmanagedType.IUnknown)] out object s); }
[ComImport, Guid("BFB7FF88-7239-4FC9-8FA2-07C950BE9C6D"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface ILbSession {
    [PreserveSig] int GetState(out int s);
    [PreserveSig] int GetDisplayName(out IntPtr a); [PreserveSig] int SetDisplayName(IntPtr a, IntPtr b);
    [PreserveSig] int GetIconPath(out IntPtr a); [PreserveSig] int SetIconPath(IntPtr a, IntPtr b);
    [PreserveSig] int GetGroupingParam(out Guid a); [PreserveSig] int SetGroupingParam(IntPtr a, IntPtr b);
    [PreserveSig] int RegisterAudioSessionNotification(IntPtr a); [PreserveSig] int UnregisterAudioSessionNotification(IntPtr a);
    [PreserveSig] int GetSessionIdentifier(out IntPtr a); [PreserveSig] int GetSessionInstanceIdentifier(out IntPtr a);
    [PreserveSig] int GetProcessId(out uint id);
}
public static class LbSound {
    static void Free(object o) { if (o != null && Marshal.IsComObject(o)) Marshal.ReleaseComObject(o); }
    public static bool On(int[] ids) {
        List<int> mine = new List<int>(ids); object root = null; ILbList list = null; bool yes = false;
        try {
            root = Activator.CreateInstance(Type.GetTypeFromCLSID(new Guid("BCDE0395-E52F-467C-8E3D-C4579291692E"))); uint n;
            Marshal.ThrowExceptionForHR(((ILbDevices)root).EnumAudioEndpoints(0, 1, out list)); Marshal.ThrowExceptionForHR(list.GetCount(out n));
            for (uint i = 0; i < n && !yes; i++) {
                ILbDevice d = null; object m = null; ILbSessions all = null;
                try {
                    Guid g = typeof(ILbManager).GUID; int k;
                    if (list.Item(i, out d) != 0 || d.Activate(ref g, 23, IntPtr.Zero, out m) != 0 || ((ILbManager)m).GetSessionEnumerator(out all) != 0 || all.GetCount(out k) != 0) continue;
                    for (int j = 0; j < k && !yes; j++) {
                        object s = null; try { if (all.GetSession(j, out s) != 0) continue; ILbSession c = (ILbSession)s; uint id; int state; c.GetProcessId(out id); if (mine.Contains((int)id) && c.GetState(out state) == 0 && state == 1) yes = true; } finally { Free(s); }
                    }
                } finally { Free(all); Free(m); Free(d); }
            }
        } finally { Free(list); Free(root); }
        return yes;
    }
}
'@
    [void][LbSound]::On([int[]]@(0)); $sound = $true
  } catch { $sound = $false }
}
function Say($o) { [Console]::Out.WriteLine([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $o -Compress -Depth 5)))); [Console]::Out.Flush() }
while ($true) {
  if ($Parent -gt 0 -and -not (Get-Process -Id $Parent -ErrorAction SilentlyContinue)) { exit }
  $list = @(); $ids = [int[]]@(Get-Process -Name cloudmusic -ErrorAction SilentlyContinue | ForEach-Object { $_.Id })
  if ($ids.Count) {
    $s = [LbTitle]::Read($ids)
    if ($s) {
      $on = $true; if ($sound) { try { $on = [LbSound]::On($ids) } catch { $sound = $false } }
      $i = $s.LastIndexOf(' - '); $list += @{ app = 'cloudmusic.exe'; on = $on; name = $s.Substring(0, $i).Trim(); artist = $s.Substring($i + 3).Trim(); album = ''; at = 0; length = 0; stamp = 0 }
    }
  }
  Say @{ t = ([DateTime]::UtcNow - [DateTime]::new(1970, 1, 1, 0, 0, 0, [DateTimeKind]::Utc)).TotalSeconds; all = @($list) }
  Start-Sleep -Milliseconds 300
}
