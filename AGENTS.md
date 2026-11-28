# Working on Lro3-Android

Rules for anyone changing this repository, engineers and AI coding agents alike.

## 1. Compliance Rule (Google Play Developer Program Policies)

This project must strictly adhere to the `app-store-compliance` skill and Google Play Developer Program Policies. See [.kilo/rules/app-store-compliance.md](.kilo/rules/app-store-compliance.md) for full details.

- **Target API Level**: Target API 34+ (Android 14+) required.
- **Permission Hygiene**: No broad or dangerous permissions without Google Play approval.
- **Data Safety**: All SDK telemetry and networking must match Data Safety declarations.
- **Foreground Services**: Explicit `foregroundServiceType` required on Android 14+.
- **Account Deletion**: In-app deletion + web deletion URL mandatory.
- **Audit Requirement**: Before building release APKs/AABs or tagging releases, run `/app-store-audit` or verify that `app-store-compliance-guard` passes with 0 Critical findings.

## 2. Android Native Architecture

- **Engine**: Unity 2022.3.62f3 · IL2CPP ARM64 (`arm64-v8a`) · Vulkan / GLES3 · Android 10+ (API 29+).
- **Native Bridges**: `libfsni.so` (POSIX VFS), `libxlua.so` (Lua 5.4 + ro3_chunk).
- **Shaders**: Translated D3D11 DXBC to Vulkan SPIR-V / GLES3.
- **Data Layout**: FastCDC/zstd delta downloads into `Android/data/com.ro3emu.client/files/`.
