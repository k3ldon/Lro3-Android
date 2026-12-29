# Packages patched PC client DLLs (Assets/Plugins/Game + Android-only .meta + link.xml) into
# build/game-assemblies-android.tar.gz for uploading to the private k3ldon/Lro3-Android-Assets repo.
param(
  [string]$Server = 'https://lagnarok.online',
  [string]$Client = 'D:\Lagnarok\Client',
  [string]$Pem = $(Join-Path (Split-Path $PSScriptRoot -Parent) 'data\gate_rsa_public.pem'),
  [string]$OutTar = $(Join-Path (Split-Path $PSScriptRoot -Parent) 'build\game-assemblies-android.tar.gz')
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$tools = Join-Path $PSScriptRoot 'ClientTools\Ro3Emu.ClientTools.exe'
foreach ($p in $Client, $Pem, $tools) { if (-not (Test-Path $p)) { throw "not found: $p" } }

$engine = '^(UnityEngine(\.[A-Za-z0-9]+Module)?|mscorlib|netstandard|System|System\.(Configuration|Core|Data|Drawing|IO\.Compression(\.FileSystem)?|Net\.Http|Numerics|Runtime\.Serialization|Transactions|Xml(\.Linq)?)|Mono\.Security)\.dll$'

$stage = Join-Path $root 'build\ci-stage'
if (Test-Path $stage) { Remove-Item -Recurse -Force $stage }
New-Item -ItemType Directory -Force (Join-Path $stage 'ro3_Data') | Out-Null
Copy-Item -Recurse (Join-Path $Client 'ro3_Data\Managed') (Join-Path $stage 'ro3_Data\Managed')
$backup = Join-Path $Client 'ro3emu-backup'
if (Test-Path $backup) { Copy-Item -Recurse $backup (Join-Path $stage 'ro3emu-backup') }
New-Item -ItemType File (Join-Path $stage 'ro3.exe') | Out-Null

Write-Host "== Patching client DLLs for $Server"
& $tools patch $stage $Server.TrimEnd('/') $Pem
if ($LASTEXITCODE) { throw 'ClientTools patch failed' }

Write-Host "== Building Ro3Android.Hooks and running AndroidPatch.cs"
& dotnet build (Join-Path $root 'hooks\Ro3Android.Hooks.csproj') -v q | Out-Null
if ($LASTEXITCODE) { throw 'build Ro3Android.Hooks failed' }
$hooks = Join-Path $root 'hooks\bin\Debug\netstandard2.1\Ro3Android.Hooks.dll'
& dotnet run (Join-Path $PSScriptRoot 'AndroidPatch.cs') -- (Join-Path $stage 'ro3_Data\Managed') $hooks
if ($LASTEXITCODE) { throw 'AndroidPatch failed' }

$pkgRoot = Join-Path $root 'build\ci-pkg'
$game = Join-Path $pkgRoot 'Game'
if (Test-Path $pkgRoot) { Remove-Item -Recurse -Force $pkgRoot }
New-Item -ItemType Directory -Force $game | Out-Null

$meta = @'
fileFormatVersion: 2
guid: {0}
PluginImporter:
  externalObjects: {{}}
  serializedVersion: 2
  iconMap: {{}}
  executionOrder: {{}}
  defineConstraints: []
  isPreloaded: 0
  isOverridable: 0
  isExplicitlyReferenced: 0
  validateReferences: 0
  platformData:
  - first:
      Android: Android
    second:
      enabled: 1
      settings: {{}}
  - first:
      Any:
    second:
      enabled: 0
      settings: {{}}
  - first:
      Editor: Editor
    second:
      enabled: 0
      settings:
        DefaultValueInitialized: true
  userData:
  assetBundleName:
  assetBundleVariant:
'@

$md5 = [System.Security.Cryptography.MD5]::Create()
$names = @()
foreach ($dll in Get-ChildItem (Join-Path $stage 'ro3_Data\Managed') -Filter *.dll) {
  if ($dll.Name -match $engine) { continue }
  Copy-Item $dll.FullName $game
  $guid = -join ($md5.ComputeHash([Text.Encoding]::UTF8.GetBytes("ro3android:" + $dll.Name)) | ForEach-Object { $_.ToString('x2') })
  [IO.File]::WriteAllText((Join-Path $game ($dll.Name + '.meta')), ($meta -f $guid) + "`n")
  $names += $dll.BaseName
}

$link = "<linker>`n" + (($names | Sort-Object | ForEach-Object { "  <assembly fullname=`"$_`" preserve=`"all`"/>" }) -join "`n") + "`n</linker>`n"
[IO.File]::WriteAllText((Join-Path $game 'link.xml'), $link)

New-Item -ItemType Directory -Force (Split-Path $OutTar) | Out-Null
if (Test-Path $OutTar) { Remove-Item -Force $OutTar }
& tar -czf $OutTar -C $pkgRoot Game
if ($LASTEXITCODE) { throw 'tar failed' }
$sizeMB = [math]::Round((Get-Item $OutTar).Length / 1MB, 2)
Write-Host "== Packaged $($names.Count) assemblies -> $OutTar ($sizeMB MB)"
