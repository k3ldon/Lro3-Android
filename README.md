# Lro3-Android — Port Nativo de Ragnarok Online 3 para Android (ARM64 IL2CPP)

Port nativo para **Android (ARM64 / Vulkan & GLES3)** del cliente PC de **Ragnarok Online 3 (LagnaroK / Lro3)**, compilado con **Unity 2022.3.62f3 IL2CPP**, librerías nativas propias (`libxlua.so`, `libro3_tex.so`, `libfsni.so`) y cumplimiento **Google Play (`targetSdk 36`)**.

> **Estado actual (`v1.0.92` + `84a834c` — APK/AAB ARM64 completo en CI, multi-servidor + 2FA, transcodificación ETC2 y E2E en emulador):**
> - **Build completo ARM64 IL2CPP en GitHub Actions** ([build-apk.yml](.github/workflows/build-apk.yml)): genera `.apk` (por defecto) o `.aab` (`release_build: true`, `58.46 MB` en `v1.0.92` con `libil2cpp.so` de `137 MB`, 144 DLLs del juego desde `k3ldon/Lro3-Android-Assets` + `XLuaScripts` + `TagManager.asset`) e incluye variante `gles_emulator` (`-ro3Gles`) para pruebas en emulador.
> - **Selector multi-servidor + Login 2FA**: lista embebida en [Ro3Servers.json](unity-template/Assets/Shell/Resources/Ro3Servers.json) (**Lro3** `https://lagnarok.online`, **DawnRO3** `https://dawnro3.com`, **Chronicles RO** `http://89.117.75.68:5380`) + servidores personalizados (`custom-servers.json`), selector in-game ([ServerPickerOverlay.cs](hooks/ServerPickerOverlay.cs)), campo de contraseña visible para login multijugador y auto-envío de código 2FA al pulsar Enter/OK ([Auth.cs](hooks/Auth.cs)).
> - **Librerías nativas ARM64 + x86_64**:
>   - `libxlua.so` (`3.82 MB`): Lua 5.4.1 + xLua + `ro3_chunk.c` (decodificación de los chunks cifrados del cliente) + `pb` + `cmsgpack` (`-DANDROID_STL=c++_static`).
>   - `libro3_tex.so` (`0.47 MB`): transcodificador nativo `etcpak` + `bcdec` + `crn_decomp` que convierte `DXT1/DXT5/BC7/Crunch` a **`ETC2_RGB` / `ETC2_RGBA8`** en runtime (`-static-libstdc++`), evitando OOM por descompresión `RGBA32`.
>   - `libfsni.so` (`0.02 MB`): reimplementación POSIX en C del lector VFS `fsni`.
> - **Rendimiento y cumplimiento Google Play**: `targetSdkVersion 36`, `foregroundServiceType="dataSync"` en `UpdateService`, sin permisos restringidos (`REQUEST_INSTALL_PACKAGES`, `MANAGE_EXTERNAL_STORAGE`, `QUERY_ALL_PACKAGES`), y `BootConfigPostProcessor` con afinidad `big.LITTLE` (`unitymain=big`, `gfxdeviceworker=big`, `jobworker=little`, `gc-max-time-slice=3`).
> - **Pruebas automatizadas**: **`35/35`** unit tests (`tools/serverlist-tests`) y **`15/15`** aserciones en emulador Android KVM ([e2e-emulator.yml](.github/workflows/e2e-emulator.yml)).
> - **Sin activos propietarios en el repositorio**: los datos del juego (`StreamingAssets` / VFS) se descargan en el dispositivo mediante el actualizador incremental o se transfieren desde tu cliente de PC.

---

## Hitos del Proyecto

| Hito | Descripción | Estado |
|---|---|---|
| **M0 — Toolchain** | Unity `2022.3.62f3` + Android SDK/NDK/JDK (`C:\Dev\` y GameCI Linux) | **Completado** |
| **M1 — Build IL2CPP** | APK y AAB ARM64 completos (`libil2cpp.so` 137 MB, `libunity.so` 24 MB) | **Completado (`v1.0.92`)** |
| **M2 — Libs nativas** | `libfsni.so`, `libxlua.so`, `libro3_tex.so` (`arm64-v8a` + `x86_64`) | **Completado** |
| **M3 — Arranque y Lua** | `GameInit` + `TMP_Settings` + `XLuaScripts` + `TagManager` + fix `AD_WwiseManager` + limpieza de `EventSystem` duplicado | **Completado** |
| **M4 — Assets y Shaders** | Retargeting de bundles `RO3V` (`m_TargetPlatform 19 → 13`), transcodificación `BCn → ETC2` y shaders de mundo | **Completado** |
| **M5 — Multi-servidor y 2FA** | `Ro3Servers.json`, `ServerEndpoints.cs`, `ServerPickerOverlay.cs`, `Auth.cs` con contraseña visible y 2FA | **Completado** |
| **M6 — CI/CD y E2E** | `build-apk.yml` + `e2e-emulator.yml` (`15/15`) + Google Play `targetSdk 36` + `start-emulator.ps1` | **Completado** |

---

## Arquitectura del Port

### 1. Parches CIL (`tools/AndroidPatch.cs`)
- **Rutas y almacenamiento**: redirige `Application.streamingAssetsPath` hacia almacenamiento externo escribible y `Application.dataPath` de `Ro3Emu.ClientHooks` hacia `Paths.ClientHooksDataPath()`.
- **Bundles VFS (`hooks/Bundles.cs`)**: intercepta `AssetBundle.LoadFromFile*`, desempaqueta `RO3V`, cambia `m_TargetPlatform` de `19` (`StandaloneWindows64`) a `13` (`Android`) y transcodifica texturas `DXT/BC7/Crunch` a `ETC2` vía `libro3_tex.so`.
- **Enrutamiento Multi-servidor y Red**: parchea `HttpNetworkManager`, `Phonest.Common.Utils.GenEncryptKeyFromToken`, `MetaSDKUtil`, `GMTManager`, `Obf_dI`, `HappyEngineClient`, `GateConnector`, `GameClient`, `KcpClient` y stubbea `SocketExt.SetKeepAlive`. Desactiva `UiTweaks.HidePassword` y `LoginGmBox.Tick` para permitir login multijugador con contraseña real.
- **Compatibilidad Android**: fuerza `ColliderBaker` en modo `CPU`, adapta `GPUDrivenTerrainSetterController.SetAtlas` y lightmaps `TerrainLightmapVTLoader`, stubbea llamadas HybridCLR DHE (las DLLs entran AOT en `libil2cpp.so`), y stubbea `AkInitializer.OnEnable` liberando callbacks pendientes de `AD_WwiseManager` para evitar bloqueos sin sonido.

### 2. Shell, Launcher y Auto-Updater
- **`GameInit.cs`**: inicializa `TMP_Settings` y fuente de respaldo antes de instalar `ServerPickerOverlay`, habilita `UIAnimationSettings` y elimina el `EventSystem` bootstrap duplicado al cargar la escena del juego.
- **`UpdateScreen.cs` + `UpdateService.java`**: descarga incremental por chunks FastCDC/Zstandard con verificación SHA-256 archivo por archivo y servicio en primer plano `dataSync` para mantener descargas con pantalla apagada.

---

## Estructura del Repositorio

```text
Lro3-Android/
├── .github/workflows/
│   ├── build-apk.yml                 # CI: Unit Tests -> Libs nativas -> GameCI Unity APK/AAB -> Google Play checks
│   └── e2e-emulator.yml              # E2E automatizado en emulador Android API 29 KVM (15/15 aserciones)
├── hooks/                            # Ro3Android.Hooks.dll (Auth, Bundles, Logs, OverlayUi, Paths,
│   │                                 #   ServerEndpoints, ServerPickerOverlay, Servers, Textures)
├── native/
│   ├── fsni/                         # libfsni.so (POSIX VFS)
│   └── tex/                          # libro3_tex.so (etcpak + bcdec + crn_decomp -> ETC2)
├── xlua/                             # build-xlua-linux.sh / build-xlua.ps1 + ro3_chunk.c (libxlua.so)
├── tools/
│   ├── AndroidPatch.cs               # Parches Mono.Cecil de DLLs del cliente PC
│   ├── package-game-assemblies.ps1   # Empaqueta DLLs parcheadas + XLuaScripts para CI
│   ├── start-emulator.ps1            # Arranca emulador local preservando los 22 GB del VFS en reinstalaciones debug
│   └── serverlist-tests/             # Suite xUnit (35 tests)
├── CONTEXT_MEMORY.md                 # Memoria de contexto técnica del port Android
└── unity-template/
    ├── Assets/Editor/BuildAndroid.cs # Build CLI (-ro3Release, -ro3Gles) + BootConfigPostProcessor (big.LITTLE)
    ├── Assets/Plugins/Android/       # Libs nativas y Ro3Updater.androidlib (UpdateService + Manifest targetSdk 36)
    ├── Assets/Shell/                 # GameInit, ShaderFixer, Updater/, Resources/Ro3Servers.json
    └── ProjectSettings/TagManager.asset
```

---

## Uso y Pruebas Locales

### 1. Compilar hooks y ejecutar pruebas unitarias
```powershell
dotnet build hooks/Ro3Android.Hooks.csproj --no-incremental
dotnet test tools/serverlist-tests/Ro3Android.ServerList.Tests.csproj
```

### 2. Empaquetar ensamblados del cliente PC (para `Lro3-Android-Assets`)
```powershell
pwsh tools/package-game-assemblies.ps1
```

### 3. Probar en emulador local (preservando VFS de 22 GB)
```powershell
# Genera un APK GLES3 desde GitHub Actions (workflow_dispatch con gles_emulator=true) o local, y ejecuta:
pwsh tools/start-emulator.ps1
```
El script `start-emulator.ps1` instala el APK debug sin borrar `/sdcard/Android/data/com.ro3emu.client/files/StreamingAssets`, evitando re-copiar los 22 GB del VFS en cada iteración.

### 4. Instalación en dispositivo físico
1. Descarga el APK desde [GitHub Releases](https://github.com/k3ldon/Lro3-Android/releases).
2. Instálalo en tu dispositivo Android ARM64 (`adb install -r ...` o instalación directa).
3. Al abrir la app, elige tu servidor (**Lro3** por defecto) y deja que el actualizador descargue los datos o copia `StreamingAssets` desde tu cliente PC a `/sdcard/Android/data/com.ro3emu.client/files/StreamingAssets`.

---

## Próximos Pasos

1. Validación completa en dispositivo Android físico (login 2FA → selección de personaje → Prontera).
2. Integrar `libAkUnitySoundEngine.so` oficial de Android para audio Wwise nativo y portar los subtítulos `.srt` EN/ES desde `Lro3`.
3. Refrescar `v1-assemblies` en `k3ldon/Lro3-Android-Assets` con cada actualización mayor de DLLs del cliente PC (`official-140105`).

---

## Ecosistema Lro3

- 📦 **Servidor Autoritativo**: [k3ldon/Lro3](https://github.com/k3ldon/Lro3) (`official-140105`)
- 💻 **Cliente PC y Launcher**: [k3ldon/Lro3-Cliente](https://github.com/k3ldon/Lro3-Cliente) (`RO3Launcher.exe` v1.2.30)
- 📱 **Cliente iOS (ARM64 / Metal)**: [k3ldon/Lro3-iOS](https://github.com/k3ldon/Lro3-iOS) (`v1.0.94`, 100% VFS World Shaders + Wwise nativo)
- 📊 **Panel de Control**: [cp.lagnarok.online](https://cp.lagnarok.online)
