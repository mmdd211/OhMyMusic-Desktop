param(
    [string] $Libraries = (Join-Path $PSScriptRoot '../.validation/naudio'),
    [int] $Seconds = 2
)
$ErrorActionPreference = 'Stop'
$assemblies = @(
    (Resolve-Path (Join-Path $Libraries 'naudio.core/lib/netstandard2.0/NAudio.Core.dll')).Path
    (Resolve-Path (Join-Path $Libraries 'naudio.wasapi/lib/netstandard2.0/NAudio.Wasapi.dll')).Path
)
foreach ($assembly in $assemblies) { Add-Type -Path $assembly }
$references = @(Get-ChildItem (Join-Path $PSHOME 'ref') -Filter '*.dll' | ForEach-Object FullName)
Add-Type -Path (Join-Path $PSScriptRoot 'ProbeLoopback.cs') -ReferencedAssemblies ($references + $assemblies)
[ProbeLoopback]::Capture($Seconds)
