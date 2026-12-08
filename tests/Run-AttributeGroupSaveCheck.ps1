param(
    [string]$DelphiRoot = 'C:\Program Files (x86)\Embarcadero\Studio\37.0',
    [string]$DevExpressLibrary = 'C:\Delphi\Components\DevExpress vcl 25.1.5\DevExpressVCL\Library\RS37'
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$outputPath = Join-Path $projectRoot 'build\attribute-group-save-check'
New-Item -ItemType Directory -Path $outputPath -Force | Out-Null
$roots = @('src\client','src\foundation\src','src\modules\spring4d\Source','src\modules\WinCryptographyAPIs','src\modules\datavalidator\src') | ForEach-Object { Join-Path $projectRoot $_ }
$sourceDirs = Get-ChildItem -LiteralPath $roots -Recurse -File | Where-Object { $_.Extension -in '.pas', '.inc' } | ForEach-Object { $_.DirectoryName } | Sort-Object -Unique
$libraryPath = Join-Path $DelphiRoot 'lib\win32\release'
$searchPath = (@($outputPath, $libraryPath, $DevExpressLibrary) + $sourceDirs) -join ';'
& (Join-Path $DelphiRoot 'bin\dcc32.exe') '-Q' "-U$searchPath" "-I$searchPath" "-R$searchPath" '-NSSystem;Xml;Data;Datasnap;Web;Soap;Vcl;Vcl.Imaging;Vcl.Touch;Vcl.Samples;Vcl.Shell;Winapi' "-E$outputPath" "-N0$outputPath" (Join-Path $PSScriptRoot 'AttributeGroupSaveCheck.dpr')
if ($LASTEXITCODE -ne 0) { throw 'Product attribute test compilation failed.' }
& (Join-Path $outputPath 'AttributeGroupSaveCheck.exe')
if ($LASTEXITCODE -ne 0) { throw 'Product attribute tests failed.' }

