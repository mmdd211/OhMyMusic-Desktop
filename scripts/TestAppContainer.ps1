$ErrorActionPreference = 'Stop'
$root = New-Item -ItemType Directory -Force (Join-Path $PSScriptRoot "../.validation/sandbox/$([guid]::NewGuid())")
$program = Join-Path $root 'AppContainerProbe.exe'
$compiler = Join-Path $env:WINDIR 'Microsoft.NET/Framework64/v4.0.30319/csc.exe'
& $compiler /nologo /target:exe "/out:$program" (Join-Path $PSScriptRoot 'AppContainerProbe.cs')
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $program
exit $LASTEXITCODE
