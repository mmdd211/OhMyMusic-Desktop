$ErrorActionPreference = 'Stop'
$root = New-Item -ItemType Directory -Force (Join-Path $PSScriptRoot '../.validation/smtc')
$framework = Join-Path $env:WINDIR 'Microsoft.NET/Framework64/v4.0.30319'
$metadata = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits/10/UnionMetadata/Facade/Windows.WinMD'
$contracts = Join-Path $PSScriptRoot '../.validation/sdk-metadata/ref/netstandard2.0'
$interop = Get-ChildItem (Join-Path $env:WINDIR 'Microsoft.NET/assembly/GAC_MSIL/System.Runtime.WindowsRuntime') -Recurse -Filter 'System.Runtime.WindowsRuntime.dll' | Select-Object -First 1
$runtime = Get-ChildItem (Join-Path $env:WINDIR 'Microsoft.NET/assembly/GAC_MSIL/System.Runtime') -Recurse -Filter 'System.Runtime.dll' | Select-Object -First 1
$tokens = Get-ChildItem (Join-Path $env:WINDIR 'Microsoft.NET/assembly/GAC_MSIL/System.Runtime.InteropServices.WindowsRuntime') -Recurse -Filter '*.dll' | Select-Object -First 1
$references = @(
    'System.Windows.Forms.dll'
    $interop.FullName
    $runtime.FullName
    $tokens.FullName
    $metadata
    (Join-Path $contracts 'Windows.Foundation.FoundationContract.winmd')
    (Join-Path $contracts 'Windows.Foundation.UniversalApiContract.winmd')
)
$program = Join-Path $root 'SmtcProbe.exe'
$options = @('/nologo','/target:exe',"/out:$program") + @($references | ForEach-Object { "/reference:$_" })
& (Join-Path $framework 'csc.exe') @options (Join-Path $PSScriptRoot 'SmtcProbe.cs')
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $program
exit $LASTEXITCODE
