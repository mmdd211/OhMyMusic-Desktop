param(
    [string] $Mpv = (Join-Path $PSScriptRoot '../.validation/mpv/mpv.exe'),
    [string] $Fixtures = (Join-Path $PSScriptRoot '../.validation/audio'),
    [int] $ContinuousSeconds = 0,
    [switch] $RequireSignal
)

$ErrorActionPreference = 'Stop'
$fixtureRoot = (Resolve-Path -LiteralPath $Fixtures).Path
$mpvPath = (Resolve-Path -LiteralPath $Mpv).Path
if ($RequireSignal) {
    $libraries = Join-Path $PSScriptRoot '../.validation/naudio'
    Add-Type -Path (Resolve-Path (Join-Path $libraries 'naudio.core/lib/netstandard2.0/NAudio.Core.dll'))
    Add-Type -Path (Resolve-Path (Join-Path $libraries 'naudio.wasapi/lib/netstandard2.0/NAudio.Wasapi.dll'))
}
$pipeName = "ohmymusic-probe-$([guid]::NewGuid())"
$start = [Diagnostics.ProcessStartInfo]::new($mpvPath)
$start.UseShellExecute = $false
$start.CreateNoWindow = $true
foreach ($argument in @('--no-config', '--no-terminal', '--no-video', '--idle=yes', '--audio-fallback-to-null=no', '--volume=15', "--input-ipc-server=\\.\pipe\$pipeName")) {
    $start.ArgumentList.Add($argument)
}

$process = [Diagnostics.Process]::Start($start)
$pipe = [IO.Pipes.NamedPipeClientStream]::new('.', $pipeName, [IO.Pipes.PipeDirection]::InOut)
try {
    $pipe.Connect(8000)
    $reader = [IO.StreamReader]::new($pipe, [Text.UTF8Encoding]::new($false), $false, 1024, $true)
    $writer = [IO.StreamWriter]::new($pipe, [Text.UTF8Encoding]::new($false), 1024, $true)
    $writer.NewLine = "`n"
    $writer.AutoFlush = $true
    $script:requestId = 0

    function Send-Player([object[]] $Command) {
        $script:requestId++
        $writer.WriteLine((@{ command = $Command; request_id = $script:requestId } | ConvertTo-Json -Compress -Depth 6))
        do {
            $pending = $reader.ReadLineAsync()
            if (-not $pending.Wait(5000)) { throw "IPC timed out: $($Command[0])" }
            if ($null -eq $pending.Result) { throw 'mpv IPC closed' }
            $reply = $pending.Result | ConvertFrom-Json
        } until ($reply.request_id -eq $script:requestId)
        if ($reply.error -eq 'property unavailable') { return $null }
        if ($reply.error -ne 'success') { throw "$($Command[0]): $($reply.error)" }
        return $reply.data
    }

    function Wait-Playing {
        $limit = [Diagnostics.Stopwatch]::StartNew()
        do {
            $played = Send-Player @('get_property', 'time-pos')
            $backend = Send-Player @('get_property', 'current-ao')
            if ($played -gt 0.1 -and $backend -eq 'wasapi') {
                return [pscustomobject]@{ position = $played; backend = $backend; elapsedMs = $limit.ElapsedMilliseconds }
            }
            Start-Sleep -Milliseconds 120
        } while ($limit.Elapsed.TotalSeconds -lt 8)
        throw "Audio is not advancing on WASAPI (position=$played backend=$backend)"
    }

    $results = foreach ($ext in @('wav', 'flac', 'mp3', 'm4a')) {
        $fixture = Join-Path $fixtureRoot "fixture.$ext"
        $null = Send-Player @('loadfile', $fixture)
        $observed = Wait-Playing
        $null = Send-Player @('set_property', 'pause', $true)
        $position = Send-Player @('get_property', 'time-pos')
        Start-Sleep -Milliseconds 350
        $paused = Send-Player @('get_property', 'time-pos')
        if ([Math]::Abs($paused - $position) -gt 0.15) { throw "Pause position changed for $ext" }
        $null = Send-Player @('seek', 8, 'absolute+exact')
        $null = Send-Player @('set_property', 'pause', $false)
        Start-Sleep -Milliseconds 450
        $seek = Send-Player @('get_property', 'time-pos')
        if ($seek -lt 7.8) { throw "Seek did not reach target for $ext" }
        $codec = Send-Player @('get_property', 'audio-codec-name')
        $null = Send-Player @('stop')
        [pscustomobject]@{ Format = $ext; Codec = $codec; Backend = $observed.backend; StartMs = $observed.elapsedMs; SeekSeconds = [Math]::Round($seek, 2) }
    }
    $results

    $null = Send-Player @('loadfile', (Join-Path $fixtureRoot 'missing-fixture.wav'))
    Start-Sleep -Milliseconds 600
    if ((Send-Player @('get_property', 'idle-active')) -ne $true) { throw 'Missing input did not return to idle' }
    $null = Send-Player @('loadfile', (Join-Path $fixtureRoot 'fixture.wav'))
    $null = Wait-Playing
    Write-Host 'Missing input / subsequent recovery: passed'

    if ($RequireSignal) {
        $devices = [NAudio.CoreAudioApi.MMDeviceEnumerator]::new()
        $endpoint = $devices.GetDefaultAudioEndpoint('Render', 'Console')
        $sessions = $endpoint.AudioSessionManager.Sessions
        $meterSession = for ($index = 0; $index -lt $sessions.Count; $index++) {
            if ($sessions[$index].GetProcessID -eq $process.Id) { $sessions[$index] }
        }
        if (-not $meterSession) { throw 'No WASAPI session for this mpv process' }
        $activeSamples = foreach ($sample in 1..6) {
            Start-Sleep -Milliseconds 90
            $meterSession.AudioMeterInformation.MasterPeakValue
        }
        $active = ($activeSamples | Measure-Object -Maximum).Maximum
        $null = Send-Player @('set_property', 'pause', $true)
        Start-Sleep -Milliseconds 600
        $silent = $meterSession.AudioMeterInformation.MasterPeakValue
        if ($active -le 0.00001 -or $silent -ge $active / 10) { throw "WASAPI meter did not confirm signal (playing=$active paused=$silent)" }
        $null = Send-Player @('set_property', 'pause', $false)
        Write-Host "WASAPI session signal confirmed, playing=$active paused=$silent"
    }

    if ($ContinuousSeconds -gt 0) {
        $null = Send-Player @('set_property', 'loop-file', 'inf')
        $watch = [Diagnostics.Stopwatch]::StartNew()
        $samples = 0
        while ($watch.Elapsed.TotalSeconds -lt $ContinuousSeconds) {
            $null = Wait-Playing
            $samples++
            Start-Sleep -Seconds 2
        }
        Write-Host "Continuous WASAPI playback observed for $ContinuousSeconds seconds, $samples samples"
    }
} finally {
    $pipe.Dispose()
    if (-not $process.HasExited) { $process.Kill(); $process.WaitForExit() }
    $process.Dispose()
}
