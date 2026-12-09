param([string]$ConfigFile = '', [switch]$PortableOnly)
$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
Push-Location $projectRoot
try {
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
    if (-not (Test-Path -LiteralPath $vswhere)) {
        throw 'Install Visual Studio Build Tools with Desktop development with C++ on the BUILD computer first. Target teacher laptops do not need it.'
    }
    $vsPath = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    if (-not $vsPath) {
        # Prefer stable Visual Studio, but support builders with only Insiders installed.
        $vsPath = & $vswhere -latest -prerelease -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    }
    if (-not $vsPath) { throw 'The BUILD computer needs Visual Studio Desktop development with C++ and a Windows SDK.' }
    $buildArgs = @('build', 'windows', '--release', '--target', 'lib/teacher_main.dart')
    if ($ConfigFile) {
        $configPath = (Resolve-Path -LiteralPath $ConfigFile).Path
        $buildArgs += "--dart-define-from-file=$configPath"
    }
    & flutter @buildArgs
    if ($LASTEXITCODE -ne 0) { throw 'Windows build failed. Run flutter doctor -v and enable Windows desktop support on the build computer.' }
    $release = Join-Path $projectRoot 'build/windows/x64/runner/Release'
    if (-not (Test-Path -LiteralPath (Join-Path $release 'math_world.exe'))) { throw 'Release executable was not produced.' }
    $outputRoot = Join-Path $projectRoot ('dist/teacher/' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    $stage = Join-Path $outputRoot 'TimesUPTeacher'
    New-Item -ItemType Directory -Path $stage -Force | Out-Null
    Get-ChildItem -LiteralPath $release | ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $stage -Recurse -Force }
    Rename-Item -LiteralPath (Join-Path $stage 'math_world.exe') -NewName 'TimesUPTeacher.exe'
    # App-local Microsoft redistributables avoid a separate runtime installer
    # on teacher laptops. Use only the redistributables supplied by MSVC.
    $redistRoot = Join-Path $vsPath 'VC/Redist/MSVC'
    $crt = Get-ChildItem -LiteralPath $redistRoot -Directory | Sort-Object Name -Descending | ForEach-Object {
        $x64 = Join-Path $_.FullName 'x64'
        if (Test-Path -LiteralPath $x64) { Get-ChildItem -LiteralPath $x64 -Directory -Filter 'Microsoft.VC*.CRT' }
    } | Select-Object -First 1
    if (-not $crt) { throw 'MSVC redistributable DLLs are missing. Install the C++ redistributable component on the build computer.' }
    Get-ChildItem -LiteralPath $crt.FullName -File -Filter '*.dll' | ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $stage -Force }
    foreach ($required in @('msvcp140.dll','vcruntime140.dll','vcruntime140_1.dll')) {
        if (-not (Test-Path -LiteralPath (Join-Path $stage $required))) { throw "Missing $required; refusing to package an incomplete application." }
    }
    Compress-Archive -LiteralPath $stage -DestinationPath (Join-Path $outputRoot 'TimesUPTeacher-Portable-x64.zip')
    if (-not $PortableOnly) {
        $compiler = Get-Command ISCC.exe -ErrorAction SilentlyContinue
        $systemIscc = Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6/ISCC.exe'
        $userIscc = Join-Path $env:LOCALAPPDATA 'Programs/Inno Setup 6/ISCC.exe'
        $iscc = if ($compiler) {
            $compiler.Source
        } elseif (Test-Path -LiteralPath $systemIscc) {
            $systemIscc
        } else {
            $userIscc
        }
        if (-not (Test-Path -LiteralPath $iscc)) { throw "Portable ZIP created in $outputRoot. Install Inno Setup 6 on the build computer to also create Setup.exe, or use -PortableOnly." }
        & $iscc "/DReleaseDir=$stage" "/DInstallerDir=$outputRoot" (Join-Path $projectRoot 'packaging/teacher/MathLabTeacher.iss')
        if ($LASTEXITCODE -ne 0) { throw 'Installer compilation failed.' }
    }
    Write-Output "Teacher app artifacts: $outputRoot"
} finally { Pop-Location }
