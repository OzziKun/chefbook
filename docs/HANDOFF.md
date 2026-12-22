# ChefBook — Project Handoff

> Compact source of truth for starting a fresh chat with minimal token usage. Keep under 120 lines. Never store secrets here.

## Current Release
- **Version:** `v2.0.2` (build `14`), branch `main`
- **Android APK (signed arm64, CI run `50930820920`):** `ChefBook-v2.0.2-arm64.apk` (`23.7 MB` / `23 705 279` bytes)
  - Drive File ID: `1-vAKi90RFRIYP9ws154qjtLm3Fmu5iYq`
  - Signing SHA-1: `bca36ac16d99b84e087afd3e20ee0aa197f576d8` (v2 signing block verified)
- **iOS IPA (macOS Cloud):** CI run `50930825984` (triggered on `main`)
- **Web PWA, `/start/` & `/r/`:** Deployed on GitHub Pages (`https://ozzikun.github.io/chefbook/start/`, EN/RU/TR + `#feedback` form, serverless viral cards at `https://ozzikun.github.io/chefbook/r/#r=...`)
- **Tests:** `node --check proxy/cloudflare-worker/worker.js` OK, `flutter analyze` (0 issues), `flutter test` (135/135 passing)
- **Shipped in `v2.0.2`:**
  - **Free AI Food Photo Studio (FLUX.2 Klein 4B via Cloudflare Workers AI):** Added `POST /ai/photo-studio` in `proxy/cloudflare-worker/worker.js` (`multipart/form-data`, `<= 512x512` reference input), 3 real AI scenes (`restaurant`, `white_ttk`, `dark_instagram`), 4 output aspect ratios (`1:1`, `4:5`, `9:16`, `16:9`, auto `1:1` for TTK), rebuilt `FoodPhotoStudioSheet` (zero overflow on 360px phones, removed empty local color filters, Before/After slider after AI generation, honest error banner), and fixed compact `AiCreditsBadge` overflow.
  - **Hands-Free Cook Mode echo & barge-in fixes:** Unique TTS `utteranceId` tracking in `MainActivity.kt` (`onTtsState(false)` on `stopSpeaking`), `cancelSpeech()` during TTS, `_onTranscript` `_isSpeakingPause` echo guard, 450ms acoustic echo tail, 45s safety timer, prominent 1-tap barge-in button (`hands_free_interrupt_btn`), center Stop button while speaking, and concise AI error details in `HandsFreeCookService`.
  - **Cloudflare Worker Gemini fallback:** Automatic `503`/`429` retry from `gemini-3.5-flash-lite` to `gemini-3.1-flash-lite` (`X-ChefBook-Model-Used`).
- **Previously shipped in `v2.0.1`:** Built-in trial AI proxy (`POST /ai/gemini`, 5 free credits + Reset button), TikTok/Shorts/Reels import fixes, Hands-Free 600ms SpeechRecognizer loop fix & wake word acknowledgement.
- **Previously shipped in `v2.0.0`:** Consumer-first `Home` default, sync fixes (`seedEpoch`, `_localMutationEpoch`), compact `RecipeEditorScreen`, hybrid online photo search, native TTS + Hands-Free AI Cook Mode, «ИЗИ, лови!» viral sharing.

## Stable IDs & Constants
- **GitHub:** `OzziKun/chefbook` (push via feature branch + PR; direct push to `main` is blocked by proxy)
- **Android signing secrets:** stored in GitHub Actions secrets (`ANDROID_KEYSTORE_*`), built via `android-build.yml`
- **Public Drive Release Folder (APK + `version.json` ONLY):** `1u3rXcg1AJzakplvBuhr5j613ItZSTlIE`
- **Drive `version.json` File ID:** `1iqD9yt1YIdxGAKb3y0F36xBXM_F3HT6f`
- **Worker URL:** `https://chefbook-search-proxy.ozzi181.workers.dev` (Gemini Secret `GEMINI_API_KEY` already live)
- **Tester Feedback Sheet (`ChefBook — Тестировщики`, read `Feedback` tab ONLY, never `Лист1`):** `1xhveK-k06kIXmbkQNBHxRAUIy6sY3Y_aq0Ot619QlbE`
- **Private Drive Data Folder (Fuji packs, etc.):** `14_rpj8pxK5KxdQskmqMGEvPCGfNVnx7Y`
  - `ChefBook_FUJI_RU.chefbook`: `1LBiHwUKzHRkA2StsAIXGNJqVYQ8guJvb`
  - `ChefBook_FUJI_EN.chefbook`: `13t_nBS2-vlZU18JLn04I-g1VVpNCoRuj`
- **Public Google OAuth Web Client ID (embedded in `GoogleDriveSyncService.defaultWebClientId`):**
  `185835726894-ufnm2i1459vl8jkg00u8ogf9nvcscrfn.apps.googleusercontent.com`

## Pending Next Steps
- **Testing status:** `v2.0.2` + FLUX Photo Studio is live (user verified FLUX on a sample photo and is running a ~2-day field test). Note: ensure `GEMINI_API_KEY` secret is present on `chefbook-search-proxy` so `/health` shows both `"aiProxyConfigured": true` and `"fluxStudioConfigured": true`.
- **v2.1.0 Backlog:**
  - **AI Photo Studio — support attached `photoUrl` covers:** When `photoBase64` is absent, load remote `photoUrl` images into memory (via Worker `/fetch?url=...` on Web to bypass CORS) inside `FoodPhotoStudioSheet` and `recipe_editor_screen.dart`; optionally add a quick-access "Enhance photo" button directly on the recipe cover.
  - **White-label AI UX & error copy:** Never expose underlying AI model/provider names (`Gemini`, `FLUX`, `Workers AI`) in user-facing limit/error messages — use neutral ChefBook AI copy (e.g., fix messages that currently mention Gemini not configured / FLUX limits).
  - **Shopping List "My Purchases" + Receipt Photo Scanner:** auto-price per kg/l/pcs + auto-create missing products with AI macros in product DB → auto recipe foodcost.
- **Commercial / Monetization Cleanup:** Remove fine-grained BYOK / API-key / AI provider settings in production so users cannot bypass limits for free — clean Free (limited) vs Paid Pro (full ChefBook AI bonuses) model.
- **v2.5+ Chef OS Pro & B2B Teams (see `docs/roadmap/CHEFBOOK_MASTER_VISION.md`).**
- **Google Play Store Prep:** `/privacy/` page, Play build flag disabling in-app APK updater, `.aab` build, Play App Signing SHA-1, OAuth Production verification, 14-day closed test.

## Working Agreements
- **Never edit client code without explicit user approval.** Collect issues -> discuss -> wait for go-ahead.
- Proactively propose improvements to `chefbook-handoff` / `chefbook-release` skills and apply only with approval.
