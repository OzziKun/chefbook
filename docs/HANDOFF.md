# ChefBook — Project Handoff

> Compact source of truth for starting a fresh chat with minimal token usage. Keep under 120 lines. Never store secrets here.

## Current Release
- **Version:** `v1.4.0` (build `9`), branch `main` at `f07b784` (PR #1 merged)
- **Android APK (signed arm64):** `ChefBook-v1.4.0-arm64.apk` (`23.0 MB` / `22 982 699` bytes)
  - Drive File ID: `1aEb1ZttxsdKrpCTIZUunjdR1h4Lf6807`
  - Signing SHA-1: `bca36ac16d99b84e087afd3e20ee0aa197f576d8`
- **Web PWA & `/start/`:** Deployed via `deploy-web.yml` (run `48879985214`, success) -> `https://ozzikun.github.io/chefbook/start/`
- **iOS `.ipa`:** Built via `ios-build.yml` (run `48880014117`, success)
- **Tests:** `flutter analyze` (0 issues), `flutter test` (90/90 passing), Fuji 148-recipe benchmark (~3–152 ms)

## Stable IDs & Constants
- **GitHub:** `OzziKun/chefbook` (push via feature branch + PR; direct push to `main` is blocked by proxy)
- **Public Drive Release Folder (APK + `version.json` ONLY):** `1u3rXcg1AJzakplvBuhr5j613ItZSTlIE`
- **Drive `version.json` File ID:** `1iqD9yt1YIdxGAKb3y0F36xBXM_F3HT6f`
- **Tester Feedback Sheet (`ChefBook — Тестировщики`, read `Feedback` tab ONLY, never `Лист1`):** `1xhveK-k06kIXmbkQNBHxRAUIy6sY3Y_aq0Ot619QlbE`
- **Private Drive Data Folder (Fuji packs, etc.):** `14_rpj8pxK5KxdQskmqMGEvPCGfNVnx7Y`
  - `ChefBook_FUJI_RU.chefbook`: `1LBiHwUKzHRkA2StsAIXGNJqVYQ8guJvb`
  - `ChefBook_FUJI_EN.chefbook`: `13t_nBS2-vlZU18JLn04I-g1VVpNCoRuj`
- **Public Google OAuth Web Client ID (for Web/iPhone sync in v1.4.1):**
  `185835726894-ufnm2i1459vl8jkg00u8ogf9nvcscrfn.apps.googleusercontent.com`
  *(Requires Google Cloud Console: JS origin `https://ozzikun.github.io`, redirect URI `https://ozzikun.github.io/chefbook/`)*

## Pending Patch Queue (`v1.4.1`, build `10` — NOT started, awaiting user approval)
1. **Chef Label Cover Picker (`recipe_editor_screen.dart` + `recipe_cover.dart`):**
   - Fix bottom sheet cut-off (`isScrollControlled: true` + `SingleChildScrollView`) so **Apply / Применить** button is always visible.
   - Remove text labels from small style icons; expand icon variety to ~12 icons arranged in 2 compact rows.
2. **Mobile `.chefcard` / `.chefbook` Share Filename (`file_export_helper_stub.dart`):**
   - Write real temp file with exact recipe name + pass `fileNameOverrides` and `mimeType: 'application/octet-stream'` so Android/WhatsApp/Telegram stop renaming it to `<uuid>.json`.
3. **Web & iPhone PWA Google Drive Sync (`google_drive_sync_service.dart`):**
   - Embed the public Web Client ID above as default (no manual Settings paste).
   - Switch Web/PWA auth to direct OAuth 2.0 Redirect flow + `oauth2/v3/userinfo` (avoids iOS Safari/PWA popup blocking and `Google People API` 403).
4. **English-First Defaults (`app_settings.dart`, `web/index.html`, `web/start/index.html`, `manifest.json`):**
   - Supported OS languages (`ru`, and future languages) auto-selected; all other languages + link previews / fallback default to **English (`en`)** with 1-tap switcher.
5. **In-App Bug Report / Feedback Link (`chef_drawer.dart`):**
   - Add a clean `🐞 Report a bug / Idea` item in the side Drawer opening `https://ozzikun.github.io/chefbook/start/#feedback?v=<version>&p=<platform>` (the `/start/#feedback` form is already live).

## Long-Term Roadmap (Future Versions & ChefBook Pro)
- **Desktop / Web "Chef Expert" Mode:** Left resizable tree (`Books` -> `Dishes` & `Preps`), right dense TTK table (`Gross / Loss % / Net`) + bottom tabs (`Steps`, `Photo/Notes`, `TTK Print`), toggleable with card view on wide screens.
- **TTK Print / PDF Export:** Clean A4 kitchen station sheet.
- **Costing / Foodcost via Receipt & Invoice Photo:** Snap photo of supplier invoice or store receipt -> AI parses items, units, prices -> auto-updates ingredient prices and recalculates prep/dish cost.
- **ChefBook Pro Cloud AI Photos:** AI dish photo generation & restaurant-style photo enhancement (Before/After) via server proxy.
- **Google Play Store Prep:** Add `/privacy/` page on GitHub Pages, Play-Store build flag disabling in-app APK updater, build `.aab`, add Play App Signing SHA-1 to Google Cloud, move OAuth from `Testing` to `Production`, run 14-day closed test (12+ testers).

## Working Agreements
- **Never edit client code without explicit user approval.** Collect issues -> discuss -> wait for go-ahead.
- Proactively propose improvements to `chefbook-handoff` / `chefbook-release` skills and apply only with approval.
