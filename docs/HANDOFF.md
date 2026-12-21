# ChefBook — Project Handoff

> Compact source of truth for starting a fresh chat with minimal token usage. Keep under 120 lines. Never store secrets here.

## Current Release
- **Version:** `v2.0.1` (build `13`), branch `main`
- **Android APK (signed arm64, CI run `50903983804`):** `ChefBook-v2.0.1-arm64.apk` (`23.7 MB` / `23 705 143` bytes)
  - Drive File ID: `1m3o6YfQ8CJoPeJfSeLXdflMtw1oSbZHs`
  - Signing SHA-1: `bca36ac16d99b84e087afd3e20ee0aa197f576d8` (v2 signing block verified)
- **iOS IPA (macOS Cloud):** CI run `50903988282` (success)
- **Web PWA, `/start/` & `/r/`:** Deployed on GitHub Pages (`https://ozzikun.github.io/chefbook/start/`, EN/RU/TR + `#feedback` form, serverless viral cards at `https://ozzikun.github.io/chefbook/r/#r=...`)
- **Tests:** `node --check proxy/cloudflare-worker/worker.js` OK, `flutter analyze` (0 issues), `flutter test` (130/130 passing)
- **Shipped in `v2.0.1`:**
  - **Built-in Trial AI Proxy (`POST /ai/gemini`):** Cloudflare Worker forwards Gemini requests using `env.GEMINI_API_KEY` (optional revocable `env.CHEFBOOK_CLIENT_KEY` / `X-ChefBook-Client: chefbook-v2-beta`). Users without a personal key get 5 free AI credits with live `AiCreditsBadge` across Photo Scan, AI Studio, Voice Dictation, Hands-Free Cook, and Nutrition lookup, plus a **Reset** button (`reset_ai_credits_btn`) in Settings for testing.
  - **TikTok / YouTube Shorts / Instagram Reels import fixes:** TikTok parses `__UNIVERSAL_DATA_FOR_REHYDRATION__` (`contents[].desc`, `imagePost`, cover, `SIGI_STATE` fallback, desktop Chrome UA on native); YouTube Shorts filters platform slogan placeholders and refuses empty-caption imports; Instagram adds `instagram.com/share/` + `/embed/captioned/` fallback; `IngredientParser` supports `-300 мл` (no space) and `чл`/`стл` without dots; URL extraction from share text and trailing `#hashtag` stripping.
  - **Hands-Free Cook Mode fixes:** Eliminated the 600ms self-killing `SpeechRecognizer` loop (`notifyStopped = false` in `MainActivity.kt` + cancel `_restartMicTimer` on `listening == true`), added `EXTRA_CALLING_PACKAGE`, `UtteranceProgressListener` (`speakingStateStream`), visible STT error feedback, bare wake-word acknowledgement (`«Шеф»` → `«Слушаю»`), and wake-prefixed local commands (`«Шеф, дальше»`, `«Шеф, таймер 5 минут»`).
- **Previously shipped in `v2.0.0`:** Consumer-first `Home` default, sync fixes (`seedEpoch`, `_localMutationEpoch`), compact `RecipeEditorScreen`, hybrid online photo search, native TTS + Hands-Free AI Cook Mode, AI Food Photo Studio (Before/After), «ИЗИ, лови!» viral sharing.

## Stable IDs & Constants
- **GitHub:** `OzziKun/chefbook` (push via feature branch + PR; direct push to `main` is blocked by proxy)
- **Android signing secrets:** stored in GitHub Actions secrets (`ANDROID_KEYSTORE_*`), built via `android-build.yml`
- **Public Drive Release Folder (APK + `version.json` ONLY):** `1u3rXcg1AJzakplvBuhr5j613ItZSTlIE`
- **Drive `version.json` File ID:** `1iqD9yt1YIdxGAKb3y0F36xBXM_F3HT6f`
- **Tester Feedback Sheet (`ChefBook — Тестировщики`, read `Feedback` tab ONLY, never `Лист1`):** `1xhveK-k06kIXmbkQNBHxRAUIy6sY3Y_aq0Ot619QlbE`
- **Private Drive Data Folder (Fuji packs, etc.):** `14_rpj8pxK5KxdQskmqMGEvPCGfNVnx7Y`
  - `ChefBook_FUJI_RU.chefbook`: `1LBiHwUKzHRkA2StsAIXGNJqVYQ8guJvb`
  - `ChefBook_FUJI_EN.chefbook`: `13t_nBS2-vlZU18JLn04I-g1VVpNCoRuj`
- **Public Google OAuth Web Client ID (embedded in `GoogleDriveSyncService.defaultWebClientId`):**
  `185835726894-ufnm2i1459vl8jkg00u8ogf9nvcscrfn.apps.googleusercontent.com`

## Pending Next Steps
- **Cloudflare Worker deploy:** user needs to paste updated `proxy/cloudflare-worker/worker.js` into `chefbook-search-proxy`, add Secret `GEMINI_API_KEY` (and optionally `CHEFBOOK_CLIENT_KEY = chefbook-v2-beta`), and verify `/health` shows `"version": "2.0.1"` and `"aiProxyConfigured": true`.
- **v2.1.0 Ideas collected:** Shopping List **"My Purchases" + Receipt Photo Scanner** (auto-price per kg/l/pcs + auto-create missing products with AI macros in product DB → auto recipe foodcost) and optional **DeepSeek / Qwen / Custom OpenAI-compatible** providers in Settings.
- **v2.5+ Chef OS Pro & B2B Teams (see `docs/roadmap/CHEFBOOK_MASTER_VISION.md`).**
- **Google Play Store Prep:** `/privacy/` page, Play build flag disabling in-app APK updater, `.aab` build, Play App Signing SHA-1, OAuth Production verification, 14-day closed test.

## Working Agreements
- **Never edit client code without explicit user approval.** Collect issues -> discuss -> wait for go-ahead.
- Proactively propose improvements to `chefbook-handoff` / `chefbook-release` skills and apply only with approval.
