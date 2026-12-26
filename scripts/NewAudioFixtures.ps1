param([string] $Root = (Join-Path $PSScriptRoot '../.validation/audio'))

$ErrorActionPreference = 'Stop'
$ffmpeg = (Get-Command ffmpeg.exe).Source
$directory = New-Item -ItemType Directory -Path $Root -Force
$wave = Join-Path $directory 'fixture.wav'

& $ffmpeg -hide_banner -loglevel error -y -f lavfi -i 'sine=frequency=523.25:sample_rate=48000:duration=45' -af 'afade=in:st=0:d=0.03,afade=out:st=44.95:d=0.04' -c:a pcm_s16le $wave
if ($LASTEXITCODE -ne 0) { throw 'WAV generation failed' }

foreach ($format in @{ mp3 = 'libmp3lame'; flac = 'flac'; m4a = 'aac' }.GetEnumerator()) {
    & $ffmpeg -hide_banner -loglevel error -y -i $wave -c:a $format.Value (Join-Path $directory "fixture.$($format.Key)")
    if ($LASTEXITCODE -ne 0) { throw "$($format.Key) generation failed" }
}

Get-ChildItem $directory -File -Filter 'fixture.*' | Select-Object Name, Length
