# ChefBook — Project Handoff

> Compact source of truth for starting a fresh chat with minimal token usage. Keep under 120 lines. Never store secrets here.

## Current Release
- **Version:** `v1.4.1` (build `10`), branch `main`
- **Android APK (signed arm64):** `ChefBook-v1.4.1-arm64.apk` (`23.0 MB` / `22 982 923` bytes)
  - Drive File ID: `1jpiCYFJo6P4FwvVuY8sH3dqVhtKA07vZ`
  - Signing SHA-1: `bca36ac16d99b84e087afd3e20ee0aa197f576d8`
- **Web PWA & `/start/`:** Deployed on GitHub Pages (`https://ozzikun.github.io/chefbook/start/`, EN/RU/TR + `#feedback` form)
- **Tests:** `flutter analyze` (0 issues), `flutter test` (90/90 passing)
- **Shipped in `v1.4.1`:**
  - Chef Label cover picker fixed (`isScrollControlled` + 12 icon-only tiles in 2 compact rows + Apply button).
  - Mobile `.chefcard` / `.chefbook` share preserves exact filename & extension (temp file + `fileNameOverrides` + `application/octet-stream`).
  - Web & iPhone PWA Google Drive sync: built-in Web Client ID + direct OAuth 2.0 Redirect flow + `oauth2/v3/userinfo` (no popups, no People API).
  - English-first defaults (`AppSettings`, `web/index.html`, `web/manifest.json`, `/start/` OG meta) with OS auto-detection (`ru` -> RU, `tr` -> TR on `/start/`, others -> EN).
  - Side Drawer `Report a bug / Idea` item opening `/start/?v=v1.4.1&p=<platform>#feedback`.

## Stable IDs & Constants
- **GitHub:** `OzziKun/chefbook` (push via feature branch + PR; direct push to `main` is blocked by proxy)
- **Public Drive Release Folder (APK + `version.json` ONLY):** `1u3rXcg1AJzakplvBuhr5j613ItZSTlIE`
- **Drive `version.json` File ID:** `1iqD9yt1YIdxGAKb3y0F36xBXM_F3HT6f`
- **Tester Feedback Sheet (`ChefBook — Тестировщики`, read `Feedback` tab ONLY, never `Лист1`):** `1xhveK-k06kIXmbkQNBHxRAUIy6sY3Y_aq0Ot619QlbE`
- **Private Drive Data Folder (Fuji packs, etc.):** `14_rpj8pxK5KxdQskmqMGEvPCGfNVnx7Y`
  - `ChefBook_FUJI_RU.chefbook`: `1LBiHwUKzHRkA2StsAIXGNJqVYQ8guJvb`
  - `ChefBook_FUJI_EN.chefbook`: `13t_nBS2-vlZU18JLn04I-g1VVpNCoRuj`
- **Public Google OAuth Web Client ID (embedded in `GoogleDriveSyncService.defaultWebClientId`):**
  `185835726894-ufnm2i1459vl8jkg00u8ogf9nvcscrfn.apps.googleusercontent.com`
  *(Google Cloud Console: JS origin `https://ozzikun.github.io`, redirect URI `https://ozzikun.github.io/chefbook/`)*

## Next Patch Queue
- *(Empty — collect feedback from testers and `Feedback` sheet tab before starting next release.)*

## Long-Term Roadmap (Future Versions & ChefBook Pro)
- **ChefBook Pro Paywall Split (v2.0+):** Move **ALL AI features** into the paid **ChefBook Pro** tier — including AI Voice Recognition & Smart Structuring (keeping device STT + local parsing Free), AI URL/text import fallback, AI auto-translation, AI nutrition estimation, AI receipt/invoice OCR, and AI dish photos. Keep open for APK BYOK testing in `v1.4.2` until `v2.0`.
- **Desktop / Web "Chef Expert" Mode:** Left resizable tree (`Books` -> `Dishes` & `Preps`), right dense TTK table (`Gross / Loss % / Net`) + bottom tabs (`Steps`, `Photo/Notes`, `TTK Print`), toggleable with card view on wide screens.
- **TTK Print / PDF Export:** Clean A4 kitchen station sheet.
- **Costing / Foodcost via Receipt & Invoice Photo:** Snap photo of supplier invoice or store receipt -> AI parses items, units, prices -> auto-updates ingredient prices and recalculates prep/dish cost.
- **ChefBook Pro Cloud AI Photos:** AI dish photo generation & restaurant-style photo enhancement (Before/After) via server proxy.
- **Google Play Store Prep:** Add `/privacy/` page on GitHub Pages, Play-Store build flag disabling in-app APK updater, build `.aab`, add Play App Signing SHA-1 to Google Cloud, move OAuth from `Testing` to `Production`, run 14-day closed test (12+ testers).

## Working Agreements
- **Never edit client code without explicit user approval.** Collect issues -> discuss -> wait for go-ahead.
- Proactively propose improvements to `chefbook-handoff` / `chefbook-release` skills and apply only with approval.
