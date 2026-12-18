# ChefBook — Project Handoff

> Compact source of truth for starting a fresh chat with minimal token usage. Keep under 120 lines. Never store secrets here.

## Current Release
- **Version:** `v1.4.2` (build `11`), branch `main`
- **Android APK (signed arm64):** `ChefBook-v1.4.2-arm64.apk` (`23.4 MB` / `23 441 223` bytes)
  - Drive File ID: `1M-gcuFdGCh5Cp5k2TLZRseFYvFxNjIZi`
  - Signing SHA-1: `bca36ac16d99b84e087afd3e20ee0aa197f576d8`
- **Web PWA & `/start/`:** Deployed on GitHub Pages (`https://ozzikun.github.io/chefbook/start/`, EN/RU/TR + `#feedback` form)
- **Tests:** `flutter analyze` (0 issues), `flutter test` (108/108 passing)
- **Shipped in `v1.4.2`:**
  - Dual-mode voice dictation for recipes & notes: `Free` on-device STT + RU/EN culinary normalizer (default) and `AI Pro` audio-to-recipe (Gemini `inlineData` / OpenAI Whisper).
  - Settings Voice card: Free/AI Pro toggle, inline AI provider/key/model controls synchronized with BYOK, and **Test Pro mode** button (`testVoiceProConnection`).
  - Multi-section recipes (`section` on `Ingredient` & `RecipeStep`) across import, editor, viewer, shopping list & sharing, plus 1-tap **Extract to Prep**.
  - Fixed Android/iOS URL import isolate hang, upgraded article-style HTML parsing (`ysia.ru`), and prioritized `EXTRA_TEXT` URLs in `ACTION_SEND`.
  - Auto-translate on import defaults OFF (preserves source language & units) with bilingual RU ↔ EN toggle.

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
