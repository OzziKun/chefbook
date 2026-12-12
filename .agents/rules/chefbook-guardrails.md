---
trigger: always_on
---
# ChefBook Project Guardrails

1. **No unapproved client edits:** Never modify Flutter client code (`lib/`, `android/`, `ios/`, `web/`) without the user's explicit approval. First collect issues, inspect/diagnose, discuss solutions, and wait for approval before editing.
2. **Token & context efficiency:**
   - At the start of a new conversation, activate `chefbook-handoff` and read `docs/HANDOFF.md` first instead of scanning the repository.
   - For releases, use `chefbook-release` directly instead of re-discovering SDK paths, Drive IDs, or workflow commands.
   - For major new UI concepts, consider prototyping first with `generative_ui` before writing Flutter code.
3. **Security & privacy:**
   - Never commit or print `android/key.properties`, `android/app/chefbook-release.jks`, API keys, OAuth Client Secrets, or tester emails.
   - Never upload private recipe collections (e.g. Fuji) to the public Drive release folder (`1u3rXcg1AJzakplvBuhr5j613ItZSTlIE`).
4. **Release hygiene:** Every release must update `version.json`, `web/start/index.html`, `web/start/app.js` (including `?v=` cache-busters), and `docs/HANDOFF.md`.
5. **Skill evolution:** If you spot a way to improve any custom skill or rule during work, proactively tell the user and update it only with their approval.
6. **Communication:** Reply in concise, friendly Russian with clickable `file://` links for local files and symbols.
