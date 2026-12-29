# Context Memory — Lro3-Android

> Última actualización: 2026-12-29
> Repositorio público: `k3ldon/Lro3-Android` (rama `main`, ruta física `D:\Lro3-Android`, junction en `C:\Users\Carlos\Downloads\Lro3-Android`)
> Repositorio privado de ensamblados CI: `k3ldon/Lro3-Android-Assets` (`v1-assemblies` → `game-assemblies-android.tar.gz`, 144 DLLs parcheadas, 11.13 MB)

---

## 1. Estado Actual del Proyecto

- **Último Release completo jugable**: **`v1.0.92`** (`ro3emu.aab`, 58.46 MB, compilado 100% en GitHub Actions):
  - `libil2cpp.so`: **137.08 MB** (144 ensamblados del juego AOT ARM64)
  - `global-metadata.dat`: **21.50 MB**
  - `libunity.so`: **24.01 MB** (`-ro3Release`)
  - `libxlua.so`: **3.82 MB** (`Lua 5.4.1` + `ro3_chunk.c` + `pb` extras + `cmsgpack` + `-DANDROID_STL=c++_static`)
  - `libro3_tex.so`: **0.47 MB** (`etcpak` + `bcdec` + `crn_decomp` → `ETC2_RGB`/`ETC2_RGBA8`, `-static-libstdc++`)
  - `libfsni.so`: **0.02 MB** (POSIX VFS en C)
- **Cumplimiento Google Play**: `targetSdkVersion 36`, `foregroundServiceType="dataSync"` en `UpdateService`, sin permisos restringidos (`REQUEST_INSTALL_PACKAGES`, `MANAGE_EXTERNAL_STORAGE`, `QUERY_ALL_PACKAGES`).

---

## 2. Paridad Implementada con `Lro3-iOS` (`v1.0.90`)

- **Multi-servidor y Autenticación 2FA**:
  - `unity-template/Assets/Shell/Resources/Ro3Servers.json` (`lro3`, `dawnro3`, `chronicles`).
  - `hooks/Servers.cs`, `hooks/ServerEndpoints.cs`, `hooks/ServerPickerOverlay.cs`, `hooks/Auth.cs`, `hooks/OverlayUi.cs`, `hooks/Logs.cs`, `hooks/Paths.cs` (`ClientHooksDataPath()`).
  - `tools/AndroidPatch.cs`: parches IL para `ColliderBaker` (CPU), `GPUDrivenTerrainSetterController.SetAtlas`, `TerrainLightmapVTLoader`, `TerrainRenderTextureUpdater`, enrutamiento multi-servidor (`MetaSDKUtil`, `GMTManager`, `Obf_dI`, `HappyEngineClient`, `GateConnector`, `GameClient`, `KcpClient`), `GenEncryptKeyFromToken`, `HttpNetworkManager` y `Ro3Emu.ClientHooks`.
- **Texturas y Shaders**:
  - `native/tex/` + `native/tex/build-tex.ps1` (`libro3_tex.so`) + `hooks/Textures.cs`.
  - `unity-template/Assets/link.xml`, `RemoteLogger.cs`, `CoroutineManager.cs`, `GameInit.cs` (`UIAnimationSettings` + `ServerPickerOverlay.Install()`).
- **Optimizaciones Android (adoptadas tras análisis de `Genesis-3-NA-2026112504.apk`)**:
  - `BootConfigPostProcessor` en `BuildAndroid.cs`: inyecta afinidad `big.LITTLE` (`unitymain=big`, `gfxdeviceworker=big`, `jobworker=little`, `job-worker-count=6`), `gc-max-time-slice=3`, `max-chunks-per-shader=10`, `startInFullscreen`, `renderOutsideSafeArea`, `gcIncremental`.
  - `Ro3Updater.androidlib/AndroidManifest.xml`: `unityplayer.SkipPermissionsDialog=true`.

---

## 3. Automatización y Pruebas

| Suite | Comando / Workflow | Estado |
|---|---|---|
| **Unit Tests (.NET 10)** | `dotnet test tools/serverlist-tests/Ro3Android.ServerList.Tests.csproj` | **35/35 en verde** |
| **Compilación Hooks** | `dotnet build hooks/Ro3Android.Hooks.csproj --no-incremental` | **0 errores** |
| **E2E Emulador Android** | `.github/workflows/e2e-emulator.yml` (`tools/run-e2e-emulator.sh` + `LauncherActivity.java`) | **15/15 aserciones en verde** (~2 min en `ubuntu-latest` API 29 KVM; valida UI, ES/EN/PT, selector de servidores, persistencia `custom-servers.json`, SHA-256 y carga de `libfsni.so`, `libro3_tex.so`, `libxlua.so`) |
| **Build APK/AAB (GameCI)** | `.github/workflows/build-apk.yml` | **Verde** (`.apk` por defecto, `.aab` con `release_build: true`; requiere secrets `UNITY_EMAIL`, `UNITY_PASSWORD`, `UNITY_LICENSE`, `UNITY_SERIAL`, `ASSETS_REPO_TOKEN`) |

---

## 4. Entorno Local Instalado (`C:\Dev\`)

- **JDK 17**: `C:\Dev\jdk17` (Eclipse Temurin 17)
- **Android SDK + NDK**: `C:\Dev\Android\sdk` (`cmdline-tools`, `platform-tools`, `build-tools;34.0.0`, `platforms;android-34`, `ndk;25.2.9519653`)
- **Cliente PC base**: `D:\Lagnarok\Client\ro3_Data\Managed`
- **Script de empaquetado de DLLs**: `tools/package-game-assemblies.ps1` → `build/game-assemblies-android.tar.gz`

---

## 5. Pendientes / Próximos Pasos

1. **Pruebas en dispositivo físico** del APK/AAB completo (`v1.0.92`+) contra `lagnarok.online` / `dawnro3.com` (login → selección de personaje → Prontera).
2. **Audio Wwise Android (opcional)**: evaluar integrar `libAkUnitySoundEngine.so` oficial de Android para habilitar sonido completo (actualmente stubbeado para arranque limpio).
3. **Rotación de seguridad**: rotar el PAT `ASSETS_REPO_TOKEN` cuando se desee y mantener actualizado `v1-assemblies` en `k3ldon/Lro3-Android-Assets` cada vez que cambien las DLLs del cliente PC.
