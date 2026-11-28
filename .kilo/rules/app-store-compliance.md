# Google Play & App Store Compliance Rules for Lro3-Android

All contributors, engineers, and AI coding agents working on Lro3-Android must strictly adhere to the **Google Play Developer Program Policies** using the `app-store-compliance` skill.

## 1. Zero Tolerance Pre-Submission Checklist

Before any APK/AAB is built or submitted to the Google Play Console:

- **Target API Level**:
  - Must target Android 14 (API level 34) or higher (Android 15 / API level 35 for 2026+ deadlines).
- **Data Safety Form & Privacy**:
  - Privacy Policy must be hosted publicly on a functioning HTTPS URL.
  - Every SDK (Firebase, Tencent, Unity Analytics) must be declared in the Google Play Data Safety section.
  - Must declare collection of Device IDs, IP addresses, and diagnostic crash data.
- **Permission Restrictions**:
  - Prohibited: `QUERY_ALL_PACKAGES`, `REQUEST_INSTALL_PACKAGES`, `MANAGE_EXTERNAL_STORAGE` without explicit Google Play policy declaration and approval.
  - Media permissions must follow Android 13+ granular permissions (`READ_MEDIA_IMAGES`) instead of broad `READ_EXTERNAL_STORAGE`.
- **Foreground Services (Android 14+)**:
  - Any foreground service (e.g. background audio or downloader) must declare a valid `android:foregroundServiceType` in `AndroidManifest.xml` (e.g. `dataSync` or `mediaPlayback`).
- **Account Deletion Requirement**:
  - In-app account deletion mechanism AND a public web deletion request URL must be provided.
- **Google Play Billing**:
  - In-app purchases of virtual goods, currencies, and passes must integrate Google Play Billing Library v7+. No external payment links or sideloaded checkout bypasses.
- **Families Policy & Age Rating**:
  - If target audience includes children or general audience, must comply with Families Policy Requirements (no non-neutral age screen, COPPA compliance).

## 2. Compliance Audit Command

Run the compliance audit at any time using:
```bash
/app-store-audit
```
Or execute the compliance guard directly:
```bash
bash ~/.config/kilo/hooks/app-store-compliance-guard.sh .
```
Any Critical or High risk finding is a **Release Blocker**.
