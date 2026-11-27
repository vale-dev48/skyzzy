# Compila Skyzzy (Qt 6.12 MinGW). Uso: .\build.ps1 [-Test] [-Run] [-Deploy]
param([switch]$Test, [switch]$Run, [switch]$Deploy)
$ErrorActionPreference = 'Stop'
$qt = 'C:\Qt\6.12.0\mingw_64'
$env:PATH = "$qt\bin;C:\Qt\Tools\mingw1310_64\bin;C:\Qt\Tools\Ninja;C:\Qt\Tools\CMake_64\bin;$env:PATH"
$build = Join-Path $PSScriptRoot 'build'
# MinGW si ferma oltre ~250 caratteri: con percorsi lunghi si compila in TEMP.
if ($PSScriptRoot.Length -gt 80) { $build = Join-Path $env:TEMP 'skyzzy-build' }

cmake -S $PSScriptRoot -B $build -G Ninja -DCMAKE_BUILD_TYPE=Release "-DCMAKE_PREFIX_PATH=$qt" -DCMAKE_CXX_COMPILER=g++
if ($LASTEXITCODE) { exit $LASTEXITCODE }
cmake --build $build
if ($LASTEXITCODE) { exit $LASTEXITCODE }

if ($Test) {
    ctest --test-dir $build --output-on-failure
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
}
if ($Deploy) {
    # Cartella autonoma: gira anche senza Qt nel PATH.
    $dist = Join-Path $PSScriptRoot 'dist'
    New-Item -ItemType Directory -Force $dist | Out-Null
    Copy-Item "$build\skyzzy.exe" $dist -Force
    windeployqt --release --compiler-runtime --qmldir "$PSScriptRoot\qml" "$dist\skyzzy.exe"
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
}
if ($Run) { & "$build\skyzzy.exe" }
