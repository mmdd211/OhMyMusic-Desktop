param(
    [string] $Image = (Join-Path $PSScriptRoot '../.validation/dist/OhMyMusicComposeProbe/OhMyMusicComposeProbe.exe'),
    [string] $Mpv = (Join-Path $PSScriptRoot '../.validation/mpv/mpv.exe'),
    [string] $Audio = (Join-Path $PSScriptRoot '../.validation/audio/fixture.wav')
)

$ErrorActionPreference = 'Stop'
$start = [Diagnostics.ProcessStartInfo]::new((Resolve-Path -LiteralPath $Image).Path)
$start.UseShellExecute = $false
$start.Environment['OHM_PROBE_MPV'] = (Resolve-Path -LiteralPath $Mpv).Path
$start.Environment['OHM_PROBE_AUDIO'] = (Resolve-Path -LiteralPath $Audio).Path
$process = [Diagnostics.Process]::Start($start)
$process.Dispose()
