# ChefBook — Project Handoff

> Compact source of truth for starting a fresh chat with minimal token usage. Keep under 120 lines. Never store secrets here.

## Current Release
- **Version:** `v2.0.0` (build `12`), branch `main`
- **Android APK (signed arm64):** `ChefBook-v2.0.0-arm64.apk` (`23.6 MB` / `23 639 527` bytes)
  - Drive File ID: `1HCgosmXbyYq11kujyPjdEmKsu4FUcrwi`
  - Signing SHA-1: `bca36ac16d99b84e087afd3e20ee0aa197f576d8`
- **Web PWA, `/start/` & `/r/`:** Deployed on GitHub Pages (`https://ozzikun.github.io/chefbook/start/`, EN/RU/TR + `#feedback` form, serverless viral cards at `https://ozzikun.github.io/chefbook/r/#r=...`)
- **Tests:** `flutter analyze` (0 issues), `flutter test` (120/120 passing), `flutter build web --release --base-href /chefbook/` succeeded (Wasm dry-run green)
- **Shipped in `v2.0.0`:**
  - Consumer-first **`Home` default** (`cookingModeHome` in `AppSettings`) + **5 free AI trial credits** (`freeAiCreditsRemaining`, `isChefBookPro`, `hasProAiAccess`, `consumeFreeAiCreditIfNeeded()`).
  - **Sync fixes (`v1.4.3` #1 & #2):** fixed `seedEpoch` (`2024-01-01`) + `isUntouchedSeedPayload()` replacing untouched demos on fresh-install cloud sync (`lastSyncAt == null`), and `_localMutationEpoch` re-merge guard preventing mid-sync deletion resurrection.
  - **Compact `RecipeEditorScreen` (`v1.4.3` #3):** single `Change cover` button + cover options sheet (online search, AI Studio, gallery, camera, chef label, URL, gradients), 1-row horizontal Book chips, collapsible `Categories & tags` bottom sheet with live search, inline `+ Category` / `+ Tag`, and book-scoped grouping.
  - **Hybrid Online Photo Search (`v1.4.3` #4):** Cloudflare Worker `/photos` (`1000.menu` + optional `PEXELS_API_KEY` / `UNSPLASH_ACCESS_KEY`) + `Wikimedia Commons` + `TheMealDB` in `RecipeSearchService.searchDishPhotos` & `OnlinePhotoSearchSheet`.
  - **Social Video Import & Photo Scanner:** `/social` Worker endpoint + `TikTok` oEmbed, `YouTube Shorts` oEmbed/`shortDescription`, `Instagram Reels` OG extraction; `ImportSearchScreen` expanded to 4 tabs (`Tab 3: Photo scan`, 1–3 photos via `AiService.extractRecipeFromImages`).
  - **Native TTS & Hands-Free AI Cook Mode:** `speak`/`stopSpeaking` on `VoicePlatformAdapter` (Android `TextToSpeech`, iOS `AVSpeechSynthesizer`, Web `speechSynthesis`), `HandsFreeCommandParser` (RU/EN instant commands `$0`), `HandsFreeCookService` (offline scaled Q&A + AI Chef), and `HandsFreeCookScreen` (WakeLock, 68px nav buttons, Finish Dish card).
  - **AI Food Photo Studio (Before/After):** `StudioFoodFilterEngine` (4 presets + PNG export via `dart:ui`), `AiService.enhanceDishPhotoStudio` (`gemini-2.5-flash-image` + Vision grading fallback), `FoodPhotoStudioSheet` with drag Before/After slider.
  - **«ИЗИ, лови!» Viral Sharing:** `ViralShareCodec` (`#r=<base64url>`), serverless interactive web card (`web/r/index.html`, `styles.css`, `app.js`), `ViralRecipeShareSheet` (9:16 Stories / 4:5 Post PNG + live link + copy), `exportBinaryImageOrShare`, and `HomeShell` web/share viral link auto-import.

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

## Pending Next Steps
- **Optional Cloudflare Worker redeploy:** deploy updated `proxy/cloudflare-worker/worker.js` (`wrangler deploy`) to activate `/photos` (with optional `PEXELS_API_KEY` / `UNSPLASH_ACCESS_KEY`) and `/social` proxy endpoints on Web PWA.
- **v2.5+ Chef OS Pro & B2B Teams (see `docs/roadmap/CHEFBOOK_MASTER_VISION.md`):** Invoice OCR + auto-foodcost, TTK PDF print, prepaid Restaurant Balance (`~$19–25/mo` base with 3 Chef seats + `$3/cook/mo` via web portal `chefbook.app/team`), station-scoped access, disabled sharing + `FLAG_SECURE` + dynamic watermark, cross-station black-box `П/Ф`, 24h encrypted offline cache separated from personal Google Drive, and Station Tablet Kiosk mode.
- **Google Play Store Prep:** `/privacy/` page, Play build flag disabling in-app APK updater, `.aab` build, Play App Signing SHA-1, OAuth Production verification, 14-day closed test.

## Working Agreements
- **Never edit client code without explicit user approval.** Collect issues -> discuss -> wait for go-ahead.
- Proactively propose improvements to `chefbook-handoff` / `chefbook-release` skills and apply only with approval.
