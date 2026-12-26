param(
    [Parameter(Mandatory)][string] $Executable,
    [Parameter(Mandatory)][string] $Name,
    [string] $OutDirectory = (Join-Path $PSScriptRoot '../.validation/results'),
    [string] $PresentMon,
    [switch] $Interact
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class ProbeWindows {
    [StructLayout(LayoutKind.Sequential)]
    public struct Rect { public int Left, Top, Right, Bottom; }
    [DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr window, int attribute, out Rect rect, int size);
    [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr window, IntPtr after, int x, int y, int width, int height, uint flags);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
}
'@

[void][ProbeWindows]::SetThreadDpiAwarenessContext([IntPtr](-4))
$output = New-Item -ItemType Directory -Path $OutDirectory -Force
$start = [Diagnostics.ProcessStartInfo]::new((Resolve-Path -LiteralPath $Executable).Path)
$start.UseShellExecute = $false
$start.WorkingDirectory = (Get-Location).Path
$start.Environment['OHM_PROBE_MPV'] = (Resolve-Path (Join-Path $PSScriptRoot '../.validation/mpv/mpv.exe')).Path
$start.Environment['OHM_PROBE_AUDIO'] = (Resolve-Path (Join-Path $PSScriptRoot '../.validation/audio/fixture.wav')).Path

function Snapshot([Diagnostics.Process] $Target, [string] $Suffix) {
    $Target.Refresh()
    $rect = [ProbeWindows+Rect]::new()
    if ([ProbeWindows]::DwmGetWindowAttribute($Target.MainWindowHandle, 9, [ref]$rect, 16) -ne 0) { throw 'Window is not available' }
    $size = [Drawing.Size]::new($rect.Right - $rect.Left, $rect.Bottom - $rect.Top)
    $image = [Drawing.Bitmap]::new($size.Width, $size.Height)
    $graphics = [Drawing.Graphics]::FromImage($image)
    try {
        $graphics.CopyFromScreen($rect.Left, $rect.Top, 0, 0, $size)
        $file = Join-Path $output "$Name-$Suffix.png"
        $image.Save($file, [Drawing.Imaging.ImageFormat]::Png)
        $file
    } finally {
        $graphics.Dispose()
        $image.Dispose()
    }
}

function Get-Tree([int] $RootId) {
    $all = @(Get-CimInstance Win32_Process -Property ProcessId,ParentProcessId)
    $ids = [Collections.Generic.HashSet[int]]::new()
    $null = $ids.Add($RootId)
    do {
        $count = $ids.Count
        foreach ($item in $all) {
            if ($ids.Contains([int]$item.ParentProcessId)) { $null = $ids.Add([int]$item.ProcessId) }
        }
    } while ($ids.Count -gt $count)
    Get-Process -Id @($ids) -ErrorAction SilentlyContinue
}

$clock = [Diagnostics.Stopwatch]::StartNew()
$process = [Diagnostics.Process]::Start($start)
try {
    do {
        Start-Sleep -Milliseconds 100
        $process.Refresh()
        if ($process.HasExited) { throw "Process exited before window: $($process.ExitCode)" }
        if ($clock.Elapsed.TotalSeconds -gt 30) { throw 'No interactive window in 30 seconds' }
    } while ($process.MainWindowHandle -eq [IntPtr]::Zero)
    $launch = $clock.ElapsedMilliseconds
    $workingArea = [Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $width = [Math]::Min(1600, $workingArea.Width - 32)
    $height = [Math]::Min(1030, $workingArea.Height - 32)
    if (-not [ProbeWindows]::SetWindowPos($process.MainWindowHandle, [IntPtr]::Zero, $workingArea.Left + 14, $workingArea.Top + 14, $width, $height, 0x0014)) {
        throw 'Could not place the test window on the primary display'
    }
    $shell = New-Object -ComObject WScript.Shell
    $activated = $shell.AppActivate($process.Id)
    Start-Sleep -Milliseconds 800
    if (-not $activated -or [ProbeWindows]::GetForegroundWindow() -ne $process.MainWindowHandle) {
        throw 'The test window did not become the foreground window'
    }
    $screenshots = @(Snapshot $process 'initial')
    $baseline = @(Get-Tree $process.Id)
    $idleCpuStart = ($baseline | Measure-Object CPU -Sum).Sum
    $idleClock = [Diagnostics.Stopwatch]::StartNew()
    $idleSample = foreach ($sample in 1..3) {
        Start-Sleep -Milliseconds 800
        $tree = @(Get-Tree $process.Id)
        [Math]::Round((($tree | Measure-Object PrivateMemorySize64 -Sum).Sum / 1MB), 1)
    }
    if ($Interact) {
        foreach ($key in @('{F2}', '{F3}', '{F4}', '{F6}', ' ')) {
            if ([ProbeWindows]::GetForegroundWindow() -ne $process.MainWindowHandle) { throw 'Test window lost focus' }
            [Windows.Forms.SendKeys]::SendWait($key)
            Start-Sleep -Milliseconds 90
        }
        Start-Sleep -Milliseconds 1200
        $screenshots += Snapshot $process 'interaction'
    }
    $playing = @(Get-Tree $process.Id)
    $idleCpuPercent = [Math]::Round(100 * ((($tree | Measure-Object CPU -Sum).Sum) - $idleCpuStart) /
        ($idleClock.Elapsed.TotalSeconds * [Environment]::ProcessorCount), 2)
    $captureResult = $null
    if ($PresentMon) {
        $capturePath = Join-Path $output "$Name-frames.csv"
        $captureStart = [Diagnostics.ProcessStartInfo]::new((Resolve-Path -LiteralPath $PresentMon).Path)
        $captureStart.UseShellExecute = $false
        $captureStart.CreateNoWindow = $true
        foreach ($argument in @('--process_id', [string]$process.Id, '--session_name', "OhMyMusicProbe-$($process.Id)",
            '--timed', '8', '--terminate_after_timed', '--no_console_stats', '--v1_metrics', '--output_file', $capturePath)) {
            $captureStart.ArgumentList.Add($argument)
        }
        $capture = [Diagnostics.Process]::Start($captureStart)
        try {
            $activity = [Diagnostics.Stopwatch]::StartNew()
            while (-not $capture.HasExited -and $activity.Elapsed.TotalSeconds -lt 7) {
                if ([ProbeWindows]::GetForegroundWindow() -ne $process.MainWindowHandle) { throw 'Test window lost focus during motion capture' }
                [Windows.Forms.SendKeys]::SendWait('{F2}{F6}')
                Start-Sleep -Milliseconds 230
            }
            if (-not $capture.WaitForExit(6000)) { throw 'PresentMon did not finish' }
            $captureResult = [ordered]@{ exit = $capture.ExitCode; csv = $capturePath; frames = 0; p95PresentMs = $null }
            if (Test-Path -LiteralPath $capturePath) {
                $times = @(Import-Csv -LiteralPath $capturePath | ForEach-Object {
                    if ($_.MsBetweenPresents -ne '') { [double]$_.MsBetweenPresents }
                } | Sort-Object)
                $captureResult.frames = $times.Count
                if ($times.Count -gt 0) {
                    $captureResult.p95PresentMs = $times[[Math]::Ceiling(0.95 * $times.Count) - 1]
                }
            }
        } finally {
            if (-not $capture.HasExited) { $capture.Kill(); $capture.WaitForExit() }
            $capture.Dispose()
        }
    }
    $gpu = @(Get-CimInstance -Class Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine -ErrorAction SilentlyContinue |
        Where-Object { $engine = $_.Name; $playing.Id | Where-Object { $engine -like "pid_${_}_*" } })
    $data = [ordered]@{
        name = $Name
        firstWindowMs = $launch
        idlePrivateMiB = $idleSample
        idleWorkingSetMiB = [Math]::Round((($baseline | Measure-Object WorkingSet64 -Sum).Sum / 1MB), 1)
        idleCpuPercent = $idleCpuPercent
        afterPrivateMiB = [Math]::Round((($playing | Measure-Object PrivateMemorySize64 -Sum).Sum / 1MB), 1)
        afterWorkingSetMiB = [Math]::Round((($playing | Measure-Object WorkingSet64 -Sum).Sum / 1MB), 1)
        processNames = @($playing.ProcessName)
        sampleGpuEngines = @($gpu | Select-Object -Property Name, UtilizationPercentage)
        frameCapture = $captureResult
        screenshots = $screenshots
    }
    $data | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $output "$Name.json")
    $data | ConvertTo-Json -Depth 4
} finally {
    if (-not $process.HasExited) {
        $null = $process.CloseMainWindow()
        if (-not $process.WaitForExit(5000)) { $process.Kill($true); $process.WaitForExit() }
    }
    $process.Dispose()
}
