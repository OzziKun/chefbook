# ChefBook Search & CORS Proxy (Cloudflare Worker)

Бесплатный легковесный прокси-поисковик для **ChefBook** (до **100 000 запросов в день** бесплатно на тарифе Cloudflare Workers Free).

Что он даёт на **iPhone Web PWA (Safari)** и в любом браузере:
- **Живой поиск по всему русскоязычному каталогу рецептов (`1000.menu`)** — находит любые блюда и словоформы («голубцы», «голубцов», «сырники», «солянка», «том ям» и т.д.) с фото, калорийностью и временем готовки.
- **Стабильный предпросмотр и импорт рецептов по любой ссылке** без блокировок CORS.

---

## Быстрый запуск за 2 минуты (прямо в браузере, без установки программ)

1. Откройте [dash.cloudflare.com](https://dash.cloudflare.com) и войдите (или создайте бесплатный аккаунт).
2. В левом меню перейдите в **Compute (Workers) → Workers & Pages → Create → Create Worker**.
3. Назовите воркер, например **`chefbook-search-proxy`**, и нажмите **Deploy**.
4. Нажмите **Edit code**, замените стандартный код на содержимое файла [`worker.js`](worker.js) и нажмите **Deploy**.
5. Скопируйте адрес вашего воркера (вида `https://chefbook-search-proxy.<ваш-субдомен>.workers.dev`).
6. Откройте **ChefBook → Настройки → Прокси-поисковик рецептов**, вставьте URL и нажмите **«Проверить»** → **«Сохранить»**.

## Альтернатива: деплой одной командой через CLI

```bash
cd proxy/cloudflare-worker
npx wrangler login
npx wrangler deploy
```

## Проверка работы

- `GET /health` → `{"ok":true,"service":"chefbook-search-proxy","version":"1.2.1"}`
- `GET /search?q=голубцы` → JSON со списком рецептов (название, фото, ссылка, описание, время).
- `GET /fetch?url=https://1000.menu/...` → HTML страницы рецепта с `Access-Control-Allow-Origin: *`.
