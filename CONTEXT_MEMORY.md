# Context Memory — Lro3-Android

> Última actualización: 2026-12-30
> Repositorio público: `k3ldon/Lro3-Android` (rama `main`, HEAD `84a834c`, ruta física `D:\Lro3-Android`, junction en `C:\Users\Carlos\Downloads\Lro3-Android`)
> Repositorio privado de ensamblados CI: `k3ldon/Lro3-Android-Assets` (`v1-assemblies` → `game-assemblies-android.tar.gz`, 144 DLLs parcheadas + `XLuaScripts`, 11.13 MB)

---

## 1. Estado Actual del Proyecto

- **Último Release completo jugable**: **`v1.0.92`** (`ro3emu.aab`, 58.46 MB, compilado 100% en GitHub Actions) + parches recientes en `main` (`25ee25d`..`84a834c`):
  - `libil2cpp.so`: **137.08 MB** (144 ensamblados del juego AOT ARM64)
  - `global-metadata.dat`: **21.50 MB** | `libunity.so`: **24.01 MB** (`-ro3Release`)
  - `libxlua.so`: **3.82 MB** (`Lua 5.4.1` + `ro3_chunk.c` + `pb` + `cmsgpack`, `-DANDROID_STL=c++_static`)
  - `libro3_tex.so`: **0.47 MB** (`etcpak` + `bcdec` + `crn_decomp` → `ETC2_RGB`/`ETC2_RGBA8`, `-static-libstdc++`)
  - `libfsni.so`: **0.02 MB** (POSIX VFS en C)
- **Cumplimiento Google Play**: `targetSdkVersion 36`, `foregroundServiceType="dataSync"` en `UpdateService`, sin permisos restringidos (`REQUEST_INSTALL_PACKAGES`, `MANAGE_EXTERNAL_STORAGE`, `QUERY_ALL_PACKAGES`).

---

## 2. Paridad con `Lro3-iOS` y Avances Recientes (`25ee25d`..`84a834c`)

- **Multi-servidor, 2FA y UI (`hooks/Auth.cs`, `Servers.cs`, `ServerEndpoints.cs`, `ServerPickerOverlay.cs`, `GameInit.cs`)**:
  - Lista embebida en `Ro3Servers.json` (`lro3`, `dawnro3`, `chronicles`) + servidores custom.
  - Campo de contraseña siempre visible para login multijugador 2FA (`AndroidPatch.cs`: desactiva `HidePassword`/`LoginGmBox` y stubbea `SocketExt.SetKeepAlive`), auto-submit del código 2FA al pulsar Enter/OK (`84a834c`).
  - Inicialización de `TMP_Settings` + fuente de respaldo antes de `ServerPickerOverlay` (`ac4200e`) y eliminación automática del `EventSystem` bootstrap duplicado al cargar escena (`84a834c`).
- **Audio, Recursos y Estabilidad (`AndroidPatch.cs`, `package-game-assemblies.ps1`, `build-apk.yml`)**:
  - `AkInitializer.OnEnable` stubbeado y liberación de callbacks pendientes en `AD_WwiseManager` para evitar bloqueos de arranque (`6694103`).
  - Inclusión de `XLuaScripts` (TextAssets PC) y `TagManager.asset` (capas/tags) en el build CI (`db7abf1`).
  - `BootConfigPostProcessor` en `BuildAndroid.cs` con afinidad `big.LITTLE` (`unitymain=big`, `gfxdeviceworker=big`, `jobworker=little`, `job-worker-count=6`), `gc-max-time-slice=3`, `max-chunks-per-shader=10` y `unityplayer.SkipPermissionsDialog=true`.
- **Emulador local y GLES3 (`build-apk.yml`, `tools/start-emulator.ps1`)**:
  - Input `gles_emulator` (`-ro3Gles`) en CI y script local `tools/start-emulator.ps1` que preserva automáticamente el VFS de 22 GB durante reinstalaciones debug (`c34209f`, `25ee25d`).

---

## 3. Automatización y Pruebas

| Suite | Comando / Workflow | Estado |
|---|---|---|
| **Unit Tests (.NET 10)** | `dotnet test tools/serverlist-tests/Ro3Android.ServerList.Tests.csproj` | **35/35 en verde** |
| **Compilación Hooks** | `dotnet build hooks/Ro3Android.Hooks.csproj --no-incremental` | **0 errores** |
| **E2E Emulador Android** | `.github/workflows/e2e-emulator.yml` (`tools/run-e2e-emulator.sh`) | **15/15 en verde** (~2 min en `ubuntu-latest` API 29 KVM) |
| **Build APK/AAB (GameCI)** | `.github/workflows/build-apk.yml` | **Verde** (`.apk` por defecto, `.aab` con `release_build: true`, GLES con `gles_emulator: true`) |

---

## 4. Entorno Local (`C:\Dev\`)

- **JDK 17**: `C:\Dev\jdk17` | **Android SDK/NDK**: `C:\Dev\Android\sdk` (`build-tools;34.0.0`, `platforms;android-34`, `ndk;25.2.9519653`)
- **Cliente PC base**: `D:\Lagnarok\Client\ro3_Data\Managed` | **Empaquetado DLLs**: `tools/package-game-assemblies.ps1`

---

## 5. Próximos Pasos

1. **Pruebas en dispositivo físico** del APK/AAB (`v1.0.92` + `84a834c`) contra `lagnarok.online` / `dawnro3.com` (login 2FA → selección de personaje → Prontera).
2. **Subtítulos EN/ES y Audio Wwise Android**: portar `.srt` de `Lro3` y evaluar integrar `libAkUnitySoundEngine.so` oficial de Android.
3. **Sincronización de ensamblados**: refrescar `v1-assemblies` en `k3ldon/Lro3-Android-Assets` cuando cambien DLLs del cliente PC (`official-140105`).
