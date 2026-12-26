param(
    [string] $Output = (Join-Path $PSScriptRoot '../.validation/dist'),
    [string] $JavaHome = $env:JAVA_HOME,
    [switch] $Offline
)

$ErrorActionPreference = 'Stop'
$project = (Resolve-Path (Join-Path $PSScriptRoot '../compose')).Path
$jdk = (Resolve-Path -LiteralPath $JavaHome).Path
$jpackage = Join-Path $jdk 'bin/jpackage.exe'
if (-not (Test-Path -LiteralPath $jpackage -PathType Leaf)) { throw 'JDK with jpackage is required' }
$env:JAVA_HOME = $jdk
$destination = New-Item -ItemType Directory -Force -Path $Output
if (Test-Path -LiteralPath (Join-Path $destination 'OhMyMusicComposeProbe')) { throw 'Choose an empty output directory for the new app image' }
$arguments = @('-p', $project, '--no-daemon', '--console=plain', 'stageApp', 'runQuickJsProbe')
if ($Offline) { $arguments += '--offline' }
& (Join-Path $project 'gradlew.bat') @arguments
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

& $jpackage --type app-image --name OhMyMusicComposeProbe --dest $destination.FullName --input (Join-Path $project 'build/probe-app') --main-jar 'ohmymusic-compose-probe.jar' --main-class 'probe.MainKt' --app-version '0.1.0' --java-options '-Xmx256m'
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Get-Item -LiteralPath (Join-Path $destination 'OhMyMusicComposeProbe/OhMyMusicComposeProbe.exe')
