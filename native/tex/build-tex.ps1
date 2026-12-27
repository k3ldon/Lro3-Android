# Compiles native/tex/ro3_tex.cpp + etcpak into unity-template/Assets/Plugins/Android/libs/<abi>/libro3_tex.so
# using the Android NDK bundled with Unity 2022.3.62f3.
param(
  [string]$Unity = 'C:\Dev\Unity\Editors\2022.3.62f3\Editor\Unity.exe',
  [switch]$X64
)
$ErrorActionPreference = 'Stop'
$ndk = Join-Path (Split-Path $Unity) 'Data\PlaybackEngines\AndroidPlayer\NDK'
if (-not (Test-Path $ndk)) {
  $ndk = Get-ChildItem 'C:\Dev\Android\sdk\ndk' -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1 -ExpandProperty FullName
}
$bin = Join-Path $ndk 'toolchains\llvm\prebuilt\windows-x86_64\bin'
if (-not (Test-Path $bin)) { throw "Android NDK not found at $bin" }

$texDir = $PSScriptRoot
$etcpak = Join-Path $texDir 'etcpak'
$cppFiles = @((Join-Path $texDir 'ro3_tex.cpp')) + (Get-ChildItem $etcpak -Filter '*.cpp' | ForEach-Object { $_.FullName })

$abis = @(@{ Abi = 'arm64-v8a'; Target = 'aarch64-linux-android29' })
if ($X64) { $abis += @{ Abi = 'x86_64'; Target = 'x86_64-linux-android29' } }

$libsRoot = Join-Path (Split-Path (Split-Path $texDir -Parent) -Parent) 'unity-template\Assets\Plugins\Android\libs'
foreach ($a in $abis) {
  $outDir = Join-Path $libsRoot $a.Abi
  New-Item -ItemType Directory -Force $outDir | Out-Null
  $outSo = Join-Path $outDir 'libro3_tex.so'
  $clang = Join-Path $bin "$($a.Target)-clang++.cmd"
  Write-Host "== Building $outSo"
  & $clang -O3 -fPIC -shared -static-libstdc++ -std=c++17 "-I$texDir" "-I$etcpak" @cppFiles -lm -o $outSo
  if ($LASTEXITCODE) { throw "Failed to compile libro3_tex.so for $($a.Abi)" }
}
