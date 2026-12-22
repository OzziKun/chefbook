/**
 * ChefBook Recipe Search & CORS Proxy (Cloudflare Worker)
 *
 * Endpoints:
 *   GET  /health             -> { ok: true, service: "chefbook-search-proxy", version: "2.0.2" }
 *   GET  /search?q=...&limit= -> Live Russian recipe search (1000.menu) as clean JSON
 *   GET  /photos?q=...&limit= -> Hybrid dish photo search
 *   GET  /social?url=...     -> TikTok / YouTube Shorts / Instagram Reels metadata extraction
 *   GET  /fetch?url=...      -> Safe CORS HTML fetch proxy for ChefBook RecipeImporterService
 *   POST /ai/gemini          -> Built-in trial AI proxy (forwards using env.GEMINI_API_KEY, 503/429 fallback)
 *   POST /ai/photo-studio    -> Free AI Food Photo Studio via Cloudflare Workers AI (FLUX.2 Klein 4B)
 */

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Accept, X-ChefBook-Client, X-ChefBook-App-Version',
};

const BROWSER_HEADERS = {
  'User-Agent':
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1',
  Accept: 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
  'Accept-Language': 'ru-RU,ru;q=0.9,en-US;q=0.8,en;q=0.7',
};

const DESKTOP_BROWSER_HEADERS = {
  'User-Agent':
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36',
  Accept: 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
  'Accept-Language': 'ru-RU,ru;q=0.9,en-US;q=0.8,en;q=0.7',
};

const MAX_AI_BODY_BYTES = 8 * 1024 * 1024;
const ALLOWED_GEMINI_MODELS = new Set([
  'gemini-3.5-flash-lite',
  'gemini-3.1-flash-lite',
  'gemini-2.5-flash-lite',
  'gemini-2.5-flash-image',
  'gemini-3.1-flash-lite-image',
]);

function jsonResponse(payload, status = 200, extraHeaders = {}) {
  return new Response(JSON.stringify(payload), {
    status,
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      ...CORS_HEADERS,
      ...extraHeaders,
    },
  });
}

function decodeHtmlEntities(str) {
  if (!str) return '';
  return str
    .replace(/&quot;/g, '"')
    .replace(/&#34;/g, '"')
    .replace(/&apos;/g, "'")
    .replace(/&#39;/g, "'")
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&nbsp;/g, ' ')
    .replace(/&laquo;/g, '«')
    .replace(/&raquo;/g, '»')
    .replace(/&mdash;/g, '—')
    .replace(/&ndash;/g, '–')
    .replace(/&#(\d+);/g, (_, code) => {
      const n = parseInt(code, 10);
      return Number.isFinite(n) ? String.fromCharCode(n) : '';
    })
    .replace(/\s+/g, ' ')
    .trim();
}

function stripTags(html) {
  return decodeHtmlEntities((html || '').replace(/<[^>]*>/g, ' '));
}

function parseDurationMinutesRu(text) {
  if (!text) return null;
  const lower = text.toLowerCase();
  let total = 0;
  const d = lower.match(/(\d+)\s*(?:д|дн|сут)/);
  const h = lower.match(/(\d+)\s*(?:ч|час)/);
  const m = lower.match(/(\d+)\s*(?:м|мин)/);
  if (d) total += parseInt(d[1], 10) * 1440;
  if (h) total += parseInt(h[1], 10) * 60;
  if (m) total += parseInt(m[1], 10);
  return total > 0 ? total : null;
}

export function parse1000MenuHtml(html, limit = 12) {
  const results = [];
  const seen = new Set();
  const blocks = html.split(/<div[^>]+class="[^"]*\bcn-item\b[^"]*"[^>]*>/i);

  for (let i = 1; i < blocks.length && results.length < limit; i++) {
    const block = blocks[i];

    const hrefMatch =
      block.match(/<a[^>]+itemprop=["']url["'][^>]+href=["'](\/cooking\/[^"']+)["']/i) ||
      block.match(/<a[^>]+href=["'](\/cooking\/[0-9]+-[^"']+)["']/i);
    if (!hrefMatch) continue;

    const sourceUrl = `https://1000.menu${hrefMatch[1]}`;
    if (seen.has(sourceUrl)) continue;
    seen.add(sourceUrl);

    const nameMatch =
      block.match(/<span[^>]+itemprop=["']name["'][^>]*>([\s\S]*?)<\/span>/i) ||
      block.match(/<img[^>]+alt=["']([^"']+)["']/i);
    const title = stripTags(nameMatch ? nameMatch[1] : '');
    if (!title) continue;

    const imgMatch =
      block.match(/<img[^>]+itemprop=["']image["'][^>]+(?:data-src|src)=["']([^"']+)["']/i) ||
      block.match(/<img[^>]+(?:data-src|src)=["']([^"']+)["']/i);
    let photoUrl = imgMatch ? imgMatch[1].trim() : null;
    if (photoUrl) {
      if (photoUrl.startsWith('//')) photoUrl = `https:${photoUrl}`;
      else if (photoUrl.startsWith('/')) photoUrl = `https://1000.menu${photoUrl}`;
      if (!photoUrl.startsWith('http')) photoUrl = null;
    }

    const descMatch = block.match(
      /<div[^>]+class="[^"]*preview-text[^"]*"[^>]*>([\s\S]*?)<\/div>/i
    );
    const desc = stripTags(descMatch ? descMatch[1] : '');

    const timeMatch = block.match(
      /<span[^>]+title="[^"]*Время[^"]*"[^>]*>([\s\S]*?)<\/span>/i
    );
    const kcalMatch = block.match(
      /<span[^>]+title="[^"]*Калорийность[^"]*"[^>]*>([\s\S]*?)<\/span>/i
    );

    const timeText = stripTags(timeMatch ? timeMatch[1] : '');
    const kcalText = stripTags(kcalMatch ? kcalMatch[1] : '');
    const estimatedMinutes = parseDurationMinutesRu(timeText);

    const subtitleParts = [];
    if (kcalText) subtitleParts.push(kcalText);
    if (desc) subtitleParts.push(desc);

    const idMatch = hrefMatch[1].match(/\/cooking\/(\d+)-/);
    results.push({
      id: idMatch ? `1000menu_${idMatch[1]}` : `1000menu_${i}`,
      title,
      subtitle:
        subtitleParts.length > 0
          ? subtitleParts.join(' · ')
          : 'Пошаговый рецепт с 1000.menu',
      photoUrl,
      sourceName: '1000.menu',
      sourceUrl,
      estimatedMinutes,
    });
  }

  return results;
}

function isBlockedHost(hostname) {
  const host = (hostname || '').toLowerCase();
  if (
    !host ||
    host === 'localhost' ||
    host.endsWith('.local') ||
    host.endsWith('.internal') ||
    host === '0.0.0.0' ||
    host === '::1'
  ) {
    return true;
  }
  if (/^127\./.test(host) || /^10\./.test(host) || /^192\.168\./.test(host)) {
    return true;
  }
  if (/^172\.(1[6-9]|2\d|3[0-1])\./.test(host)) {
    return true;
  }
  if (/^169\.254\./.test(host)) {
    return true;
  }
  return false;
}

async function handleSearch(url) {
  const q = (url.searchParams.get('q') || '').trim();
  const limitRaw = parseInt(url.searchParams.get('limit') || '12', 10);
  const limit = Number.isFinite(limitRaw)
    ? Math.max(1, Math.min(20, limitRaw))
    : 12;

  if (!q) {
    return jsonResponse({ query: '', results: [] });
  }

  const upstreamUrl = `https://1000.menu/cooking/search?ms=1&str=${encodeURIComponent(q)}`;
  const resp = await fetch(upstreamUrl, { headers: BROWSER_HEADERS });
  if (!resp.ok) {
    return jsonResponse(
      { query: q, results: [], error: `Upstream HTTP ${resp.status}` },
      502
    );
  }

  const html = await resp.text();
  const results = parse1000MenuHtml(html, limit);

  return jsonResponse(
    { query: q, count: results.length, results },
    200,
    { 'Cache-Control': 'public, max-age=600' }
  );
}

async function handleFetch(url) {
  const target = (url.searchParams.get('url') || '').trim();
  if (!target) {
    return jsonResponse({ error: 'Missing ?url= parameter' }, 400);
  }

  let parsed;
  try {
    parsed = new URL(target);
  } catch {
    return jsonResponse({ error: 'Invalid target URL' }, 400);
  }

  if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') {
    return jsonResponse({ error: 'Only http/https URLs are allowed' }, 400);
  }
  if (isBlockedHost(parsed.hostname)) {
    return jsonResponse({ error: 'Blocked target host' }, 403);
  }

  const resp = await fetch(parsed.toString(), {
    headers: BROWSER_HEADERS,
    redirect: 'follow',
  });

  const body = await resp.arrayBuffer();
  const contentType =
    resp.headers.get('content-type') || 'text/html; charset=utf-8';

  return new Response(body, {
    status: resp.status,
    headers: {
      'Content-Type': contentType,
      ...CORS_HEADERS,
      'Cache-Control': 'public, max-age=300',
    },
  });
}

async function handlePhotos(url, env) {
  const q = (url.searchParams.get('q') || '').trim();
  const limitRaw = parseInt(url.searchParams.get('limit') || '16', 10);
  const limit = Number.isFinite(limitRaw)
    ? Math.max(1, Math.min(30, limitRaw))
    : 16;

  if (!q) {
    return jsonResponse({ query: '', count: 0, results: [] });
  }

  const tasks = [
    (async () => {
      try {
        const upstreamUrl = `https://1000.menu/cooking/search?ms=1&str=${encodeURIComponent(q)}`;
        const resp = await fetch(upstreamUrl, { headers: BROWSER_HEADERS });
        if (!resp.ok) return [];
        const html = await resp.text();
        return parse1000MenuHtml(html, 12)
          .filter((r) => r.photoUrl && r.photoUrl.startsWith('http'))
          .map((r) => ({
            id: r.id,
            imageUrl: r.photoUrl,
            thumbnailUrl: r.photoUrl,
            title: r.title,
            sourceName: '1000.menu',
          }));
      } catch {
        return [];
      }
    })(),
  ];

  if (env && env.PEXELS_API_KEY) {
    tasks.push(
      (async () => {
        try {
          const pexelsUrl = `https://api.pexels.com/v1/search?query=${encodeURIComponent(q)}&per_page=8&orientation=landscape`;
          const resp = await fetch(pexelsUrl, {
            headers: { Authorization: env.PEXELS_API_KEY },
          });
          if (!resp.ok) return [];
          const data = await resp.json();
          return (data.photos || [])
            .filter((p) => p && p.src && (p.src.large || p.src.medium))
            .map((p) => ({
              id: `pexels_${p.id}`,
              imageUrl: p.src.large || p.src.medium,
              thumbnailUrl: p.src.medium || p.src.large,
              title: p.alt || q,
              sourceName: 'Pexels',
            }));
        } catch {
          return [];
        }
      })()
    );
  }

  if (env && env.UNSPLASH_ACCESS_KEY) {
    tasks.push(
      (async () => {
        try {
          const unsplashUrl = `https://api.unsplash.com/search/photos?query=${encodeURIComponent(q)}&per_page=8&orientation=landscape`;
          const resp = await fetch(unsplashUrl, {
            headers: {
              Authorization: `Client-ID ${env.UNSPLASH_ACCESS_KEY}`,
              'Accept-Version': 'v1',
            },
          });
          if (!resp.ok) return [];
          const data = await resp.json();
          return (data.results || [])
            .filter((p) => p && p.urls && (p.urls.regular || p.urls.small))
            .map((p) => ({
              id: `unsplash_${p.id}`,
              imageUrl: p.urls.regular || p.urls.small,
              thumbnailUrl: p.urls.small || p.urls.regular,
              title: p.alt_description || p.description || q,
              sourceName: 'Unsplash',
            }));
        } catch {
          return [];
        }
      })()
    );
  }

  const batches = await Promise.all(tasks);
  const seen = new Set();
  const results = [];
  for (const batch of batches) {
    for (const item of batch) {
      if (results.length >= limit) break;
      const key = item.imageUrl.toLowerCase();
      if (seen.has(key)) continue;
      seen.add(key);
      results.push(item);
    }
  }

  return jsonResponse(
    { query: q, count: results.length, results },
    200,
    { 'Cache-Control': 'public, max-age=600' }
  );
}

function extractMetaContent(html, key) {
  const re1 = new RegExp(
    `<meta[^>]+(?:property|name)=["']${key}["'][^>]+content=["']([\\s\\S]*?)["']`,
    'i'
  );
  const m1 = html.match(re1);
  if (m1) return decodeHtmlEntities(m1[1]);
  const re2 = new RegExp(
    `<meta[^>]+content=["']([\\s\\S]*?)["'][^>]+(?:property|name)=["']${key}["']`,
    'i'
  );
  const m2 = html.match(re2);
  return m2 ? decodeHtmlEntities(m2[1]) : '';
}

function isSocialPlaceholderText(text) {
  const s = (text || '').trim().toLowerCase().replace(/\s+/g, ' ');
  if (!s) return true;
  if (
    s === 'youtube' ||
    s === 'tiktok' ||
    s === 'tiktok - make your day' ||
    s === 'instagram' ||
    s === 'login • instagram' ||
    s === 'login • instagram.' ||
    s === 'войти • instagram'
  ) {
    return true;
  }
  return (
    s.includes('смотрите любимые видео') ||
    s.includes('слушайте любимые песни') ||
    s.includes('enjoy the videos and music you love') ||
    s.includes('share them all with friends') ||
    s.includes('upload original content')
  );
}

function stripTrailingHashtagLines(text) {
  const lines = (text || '').split(/\r?\n/);
  while (lines.length > 0) {
    const trimmed = lines[lines.length - 1].trim();
    if (!trimmed) {
      lines.pop();
      continue;
    }
    if (/^(?:#[\p{L}\p{N}_]+\s*)+$/u.test(trimmed)) {
      lines.pop();
      continue;
    }
    break;
  }
  return lines.join('\n').trim();
}

function extractTikTokFromHtml(html) {
  let title = '';
  let caption = '';
  let authorName = '';
  let thumbnailUrl = '';

  const applyItem = (item, shareMeta) => {
    if (!item || typeof item !== 'object') return;
    if (Array.isArray(item.contents) && item.contents.length > 0) {
      caption = item.contents
        .map((c) => (c && typeof c.desc === 'string' ? c.desc : ''))
        .join('\n')
        .trim();
    }
    if (!caption && typeof item.desc === 'string') {
      caption = item.desc.trim();
    }
    if (!caption && shareMeta && typeof shareMeta.desc === 'string') {
      caption = shareMeta.desc.trim();
    }
    const imagePostTitle =
      item.imagePost && typeof item.imagePost.title === 'string'
        ? item.imagePost.title.trim()
        : '';
    if (imagePostTitle && !caption.startsWith(imagePostTitle)) {
      title = imagePostTitle;
    }
    if (item.author && typeof item.author === 'object') {
      authorName = (item.author.nickname || item.author.uniqueId || '').trim();
    }
    thumbnailUrl = (
      (item.video && (item.video.cover || item.video.originCover)) ||
      (item.imagePost &&
        item.imagePost.cover &&
        item.imagePost.cover.imageURL &&
        Array.isArray(item.imagePost.cover.imageURL.urlList) &&
        item.imagePost.cover.imageURL.urlList[0]) ||
      ''
    ).trim();

    if (!caption && shareMeta && typeof shareMeta.title === 'string') {
      const shareTitle = shareMeta.title.trim();
      if (!isSocialPlaceholderText(shareTitle)) {
        title = title || shareTitle;
      }
    }
    caption = stripTrailingHashtagLines(caption);
    if (isSocialPlaceholderText(caption)) caption = '';
    if (isSocialPlaceholderText(title)) title = '';
  };

  const rehydMatch = html.match(
    /<script[^>]+id=["']__UNIVERSAL_DATA_FOR_REHYDRATION__["'][^>]*>([\s\S]*?)<\/script>/i
  );
  if (rehydMatch) {
    try {
      const data = JSON.parse(rehydMatch[1]);
      const vd = data?.__DEFAULT_SCOPE__?.['webapp.video-detail'];
      applyItem(vd?.itemInfo?.itemStruct, vd?.shareMeta);
    } catch {}
  }

  if (!caption && !title) {
    const sigiMatch = html.match(
      /<script[^>]+id=["']SIGI_STATE["'][^>]*>([\s\S]*?)<\/script>/i
    );
    if (sigiMatch) {
      try {
        const data = JSON.parse(sigiMatch[1]);
        const itemMod = data?.ItemModule;
        if (itemMod && typeof itemMod === 'object') {
          const firstKey = Object.keys(itemMod)[0];
          if (firstKey) applyItem(itemMod[firstKey], null);
        }
      } catch {}
    }
  }

  return { title, caption, authorName, thumbnailUrl };
}

function extractInstagramEmbedCaption(html) {
  const m = html.match(
    /<div[^>]+class=["'][^"']*\bCaption\b[^"']*["'][^>]*>([\s\S]*?)<\/div>/i
  );
  if (!m) return '';
  let raw = m[1]
    .replace(/<a[^>]+class=["'][^"']*CaptionUsername[^"']*["'][^>]*>[\s\S]*?<\/a>/i, '')
    .replace(/<div[^>]+class=["'][^"']*CaptionComments[^"']*["'][^>]*>[\s\S]*?<\/div>/i, '')
    .replace(/<br\s*\/?>/gi, '\n');
  raw = raw.replace(/<[^>]*>/g, '');
  const decoded = raw
    .split('\n')
    .map((line) => decodeHtmlEntities(line))
    .join('\n')
    .trim();
  return stripTrailingHashtagLines(decoded);
}

async function handleSocial(url) {
  const target = (url.searchParams.get('url') || '').trim();
  if (!target) {
    return jsonResponse({ error: 'Missing ?url= parameter' }, 400);
  }
  let parsed;
  try {
    parsed = new URL(target);
  } catch {
    return jsonResponse({ error: 'Invalid target URL' }, 400);
  }
  if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') {
    return jsonResponse({ error: 'Only http/https URLs are allowed' }, 400);
  }
  if (isBlockedHost(parsed.hostname)) {
    return jsonResponse({ error: 'Blocked target host' }, 403);
  }

  const host = parsed.hostname.toLowerCase();
  const targetStr = parsed.toString();

  let platform = 'social';
  let title = '';
  let caption = '';
  let authorName = '';
  let thumbnailUrl = '';

  if (host.includes('tiktok.com')) {
    platform = 'tiktok';
    // 1. Primary: parse __UNIVERSAL_DATA_FOR_REHYDRATION__ / SIGI_STATE from HTML
    let fetchedHtml = '';
    try {
      const pageResp = await fetch(targetStr, {
        headers: DESKTOP_BROWSER_HEADERS,
        redirect: 'follow',
      });
      if (pageResp.ok) {
        fetchedHtml = await pageResp.text();
        const extracted = extractTikTokFromHtml(fetchedHtml);
        title = extracted.title;
        caption = extracted.caption;
        authorName = extracted.authorName;
        thumbnailUrl = extracted.thumbnailUrl;
      }
    } catch {}

    // 2. Fallback: TikTok oEmbed API
    if (!caption && !title) {
      try {
        const resp = await fetch(
          `https://www.tiktok.com/oembed?url=${encodeURIComponent(targetStr)}`,
          { headers: DESKTOP_BROWSER_HEADERS }
        );
        if (resp.ok) {
          const data = await resp.json();
          const oTitle = (data.title || '').trim();
          if (!isSocialPlaceholderText(oTitle)) {
            title = oTitle;
            caption = stripTrailingHashtagLines(oTitle);
          }
          authorName = authorName || (data.author_name || '').trim();
          thumbnailUrl = thumbnailUrl || (data.thumbnail_url || '').trim();
        }
      } catch {}
    }

    // 3. Fallback: OG meta tags from fetched HTML
    if (!caption && !title && fetchedHtml) {
      const ogTitle = extractMetaContent(fetchedHtml, 'og:title');
      const ogDesc =
        extractMetaContent(fetchedHtml, 'og:description') ||
        extractMetaContent(fetchedHtml, 'description');
      if (!isSocialPlaceholderText(ogTitle)) title = ogTitle;
      if (!isSocialPlaceholderText(ogDesc)) {
        caption = stripTrailingHashtagLines(ogDesc);
      }
      if (!thumbnailUrl) {
        thumbnailUrl = extractMetaContent(fetchedHtml, 'og:image');
      }
    }
  } else if (host.includes('youtube.com') || host.includes('youtu.be')) {
    platform = 'youtube';
    try {
      const resp = await fetch(
        `https://www.youtube.com/oembed?url=${encodeURIComponent(targetStr)}&format=json`,
        { headers: BROWSER_HEADERS }
      );
      if (resp.ok) {
        const data = await resp.json();
        const oTitle = (data.title || '').trim();
        if (!isSocialPlaceholderText(oTitle)) title = oTitle;
        authorName = (data.author_name || '').trim();
        thumbnailUrl = (data.thumbnail_url || '').trim();
      }
    } catch {}
    try {
      const pageResp = await fetch(targetStr, {
        headers: DESKTOP_BROWSER_HEADERS,
        redirect: 'follow',
      });
      if (pageResp.ok) {
        const html = await pageResp.text();
        const sdMatch = html.match(/"shortDescription":"((?:\\.|[^"\\])*)"/);
        if (sdMatch) {
          try {
            const parsedSd = JSON.parse(`"${sdMatch[1]}"`).trim();
            if (!isSocialPlaceholderText(parsedSd)) {
              caption = stripTrailingHashtagLines(parsedSd);
            }
          } catch {}
        }
        if (!caption) {
          const fallbackDesc =
            extractMetaContent(html, 'og:description') ||
            extractMetaContent(html, 'description');
          if (!isSocialPlaceholderText(fallbackDesc)) {
            caption = stripTrailingHashtagLines(fallbackDesc);
          }
        }
        if (!thumbnailUrl) {
          thumbnailUrl = extractMetaContent(html, 'og:image');
        }
        if (!title) {
          const ogTitle = extractMetaContent(html, 'og:title');
          if (!isSocialPlaceholderText(ogTitle)) title = ogTitle;
        }
      }
    } catch {}
  } else {
    if (host.includes('instagram.com') || host.includes('instagr.am')) {
      platform = 'instagram';
    } else if (host.includes('pinterest') || host.includes('pin.it')) {
      platform = 'pinterest';
    }
    try {
      const pageResp = await fetch(targetStr, {
        headers: DESKTOP_BROWSER_HEADERS,
        redirect: 'follow',
      });
      if (pageResp.ok) {
        const html = await pageResp.text();
        const ogTitle = extractMetaContent(html, 'og:title');
        const ogDesc =
          extractMetaContent(html, 'og:description') ||
          extractMetaContent(html, 'description');
        if (!isSocialPlaceholderText(ogTitle)) title = ogTitle;
        if (!isSocialPlaceholderText(ogDesc)) caption = ogDesc;
        thumbnailUrl = extractMetaContent(html, 'og:image');
        if (platform === 'instagram' && caption) {
          caption = caption
            .replace(
              /^[\d.,KMB]+\s+likes?,\s*[\d.,KMB]+\s+comments?\s*-\s*[^:]+:\s*["«]?/i,
              ''
            )
            .replace(/["»]\s*$/, '')
            .trim();
          caption = stripTrailingHashtagLines(caption);
          if (isSocialPlaceholderText(caption)) caption = '';
        }
      }
    } catch {}

    // Instagram /embed/captioned/ fallback when OG meta is empty or login-walled
    if (platform === 'instagram' && !caption) {
      const codeMatch = parsed.pathname.match(/\/(?:reel|p|tv)\/([^/?#]+)/i);
      if (codeMatch) {
        try {
          const embedUrl = `https://www.instagram.com/p/${encodeURIComponent(codeMatch[1])}/embed/captioned/`;
          const embedResp = await fetch(embedUrl, {
            headers: DESKTOP_BROWSER_HEADERS,
            redirect: 'follow',
          });
          if (embedResp.ok) {
            const embedHtml = await embedResp.text();
            const embedCaption = extractInstagramEmbedCaption(embedHtml);
            if (embedCaption && !isSocialPlaceholderText(embedCaption)) {
              caption = embedCaption;
            }
            if (!thumbnailUrl) {
              const imgMatch = embedHtml.match(
                /<img[^>]+class=["'][^"']*EmbeddedMediaImage[^"']*["'][^>]+src=["']([^"']+)["']/i
              );
              if (imgMatch) thumbnailUrl = decodeHtmlEntities(imgMatch[1]);
            }
          }
        } catch {}
      }
    }
  }

  return jsonResponse(
    {
      platform,
      url: targetStr,
      title,
      caption,
      authorName,
      thumbnailUrl,
    },
    200,
    { 'Cache-Control': 'public, max-age=300' }
  );
}

const STUDIO_ASPECT_DIMENSIONS = {
  '1:1': { width: 1024, height: 1024 },
  '4:5': { width: 896, height: 1120 },
  '9:16': { width: 704, height: 1280 },
  '16:9': { width: 1280, height: 704 },
};

const STUDIO_STYLE_PROMPTS = {
  restaurant:
    'Professional restaurant food photography. Place the exact dish and plate from image 0 on a warm refined wooden restaurant table with subtle linen napkin, soft natural window lighting, shallow depth of field bokeh, appetizing crisp textures. Preserve the exact same food, ingredients, and plating from image 0 without replacing the dish.',
  white_ttk:
    'Clean commercial culinary catalog studio photo for a recipe technical card (TTK). Place the exact dish and plate from image 0 centered on a pure crisp solid white surface (#FFFFFF) with soft even studio lighting and a gentle natural contact shadow under the plate. Minimal pure white background with no props, preserving the exact same food and plating from image 0.',
  dark_instagram:
    'Editorial dark moody Instagram food photography. Place the exact dish and plate from image 0 on a textured dark slate and dark wood surface with dramatic directional studio lighting, appetizing highlights, rich contrast, shallow depth of field. Preserve the exact same food and plating from image 0.',
};

function checkClientGate(request, env) {
  const requiredClientKey =
    env && typeof env.CHEFBOOK_CLIENT_KEY === 'string'
      ? env.CHEFBOOK_CLIENT_KEY.trim()
      : '';
  if (!requiredClientKey) return null;
  const provided = (request.headers.get('X-ChefBook-Client') || '').trim();
  if (provided !== requiredClientKey) {
    return jsonResponse(
      { error: 'Client outdated. Please update ChefBook.' },
      403
    );
  }
  return null;
}

function uint8ToBase64(bytes) {
  const chunkSize = 0x8000;
  let binary = '';
  for (let i = 0; i < bytes.length; i += chunkSize) {
    const chunk = bytes.subarray(i, i + chunkSize);
    binary += String.fromCharCode(...chunk);
  }
  return btoa(binary);
}

function base64ToUint8(base64Str) {
  const clean = base64Str.replace(/^data:[^;]+;base64,/i, '').replace(/\s+/g, '');
  const binary = atob(clean);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

async function handleAiGemini(request, env) {
  const apiKey = env && typeof env.GEMINI_API_KEY === 'string'
    ? env.GEMINI_API_KEY.trim()
    : '';
  if (!apiKey) {
    return jsonResponse(
      { error: 'Built-in AI is not configured on proxy yet' },
      503
    );
  }

  const gateErr = checkClientGate(request, env);
  if (gateErr) return gateErr;

  const contentLength = parseInt(request.headers.get('Content-Length') || '0', 10);
  if (Number.isFinite(contentLength) && contentLength > MAX_AI_BODY_BYTES) {
    return jsonResponse({ error: 'Request payload too large (max 8 MB)' }, 413);
  }

  const rawText = await request.text();
  if (new TextEncoder().encode(rawText).byteLength > MAX_AI_BODY_BYTES) {
    return jsonResponse({ error: 'Request payload too large (max 8 MB)' }, 413);
  }

  let body;
  try {
    body = JSON.parse(rawText);
  } catch {
    return jsonResponse({ error: 'Invalid JSON body' }, 400);
  }

  const model =
    typeof body?.model === 'string' && body.model.trim()
      ? body.model.trim()
      : 'gemini-3.5-flash-lite';
  if (!ALLOWED_GEMINI_MODELS.has(model)) {
    return jsonResponse({ error: `Model not allowed: ${model}` }, 400);
  }

  const payload = body?.payload;
  if (!payload || typeof payload !== 'object' || !Array.isArray(payload.contents)) {
    return jsonResponse({ error: 'Invalid payload: contents array required' }, 400);
  }

  if (!model.includes('image')) {
    const genCfg =
      payload.generationConfig && typeof payload.generationConfig === 'object'
        ? { ...payload.generationConfig }
        : {};
    const requestedMax = Number(genCfg.maxOutputTokens);
    genCfg.maxOutputTokens =
      Number.isFinite(requestedMax) && requestedMax > 0
        ? Math.min(Math.floor(requestedMax), 4096)
        : 4096;
    payload.generationConfig = genCfg;
  }

  const payloadJson = JSON.stringify(payload);
  let usedModel = model;
  let upstreamResp = await fetch(
    `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
    {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'x-goog-api-key': apiKey,
      },
      body: payloadJson,
    }
  );

  // Automatic fallback for transient 503/429 high-demand spikes on gemini-3.5-flash-lite
  if (
    model === 'gemini-3.5-flash-lite' &&
    (upstreamResp.status === 503 || upstreamResp.status === 429)
  ) {
    usedModel = 'gemini-3.1-flash-lite';
    upstreamResp = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/${usedModel}:generateContent`,
      {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': apiKey,
        },
        body: payloadJson,
      }
    );
  }

  const respText = await upstreamResp.text();
  return new Response(respText, {
    status: upstreamResp.status,
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      'X-ChefBook-Model-Used': usedModel,
      ...CORS_HEADERS,
      'Cache-Control': 'no-store',
    },
  });
}

async function handleAiPhotoStudio(request, env) {
  const gateErr = checkClientGate(request, env);
  if (gateErr) return gateErr;

  const contentLength = parseInt(request.headers.get('Content-Length') || '0', 10);
  if (Number.isFinite(contentLength) && contentLength > MAX_AI_BODY_BYTES) {
    return jsonResponse({ error: 'Request payload too large (max 8 MB)' }, 413);
  }

  const rawText = await request.text();
  if (new TextEncoder().encode(rawText).byteLength > MAX_AI_BODY_BYTES) {
    return jsonResponse({ error: 'Request payload too large (max 8 MB)' }, 413);
  }

  let body;
  try {
    body = JSON.parse(rawText);
  } catch {
    return jsonResponse({ error: 'Invalid JSON body' }, 400);
  }

  const rawBase64 =
    typeof body?.imageBase64 === 'string' ? body.imageBase64.trim() : '';
  if (!rawBase64) {
    return jsonResponse({ error: 'Missing imageBase64' }, 400);
  }

  const styleRaw =
    typeof body?.style === 'string' ? body.style.trim() : 'restaurant';
  const style = Object.prototype.hasOwnProperty.call(STUDIO_STYLE_PROMPTS, styleRaw)
    ? styleRaw
    : 'restaurant';

  const ratioRaw =
    typeof body?.aspectRatio === 'string' ? body.aspectRatio.trim() : '4:5';
  const aspectRatio = Object.prototype.hasOwnProperty.call(
    STUDIO_ASPECT_DIMENSIONS,
    ratioRaw
  )
    ? ratioRaw
    : '4:5';
  const { width, height } = STUDIO_ASPECT_DIMENSIONS[aspectRatio];
  const prompt = STUDIO_STYLE_PROMPTS[style];

  if (!env || !env.AI) {
    return jsonResponse(
      {
        error:
          'FLUX Photo Studio is not connected yet. Add Workers AI binding named "AI" in Cloudflare Worker settings.',
        code: 'PHOTO_STUDIO_UNCONFIGURED',
      },
      503
    );
  }

  const rawMime =
    typeof body?.mimeType === 'string' ? body.mimeType.split(';')[0].trim() : '';
  const cleanMime =
    rawMime === 'image/png' || rawMime === 'image/webp' || rawMime === 'image/jpeg'
      ? rawMime
      : 'image/jpeg';
  const extName =
    cleanMime === 'image/png'
      ? 'dish.png'
      : cleanMime === 'image/webp'
        ? 'dish.webp'
        : 'dish.jpg';

  let imageBytes;
  try {
    imageBytes = base64ToUint8(rawBase64);
  } catch {
    return jsonResponse({ error: 'Invalid imageBase64 encoding' }, 400);
  }

  const form = new FormData();
  form.append('prompt', prompt);
  form.append('width', String(width));
  form.append('height', String(height));
  form.append('input_image_0', new Blob([imageBytes], { type: cleanMime }), extName);
  const formResponse = new Response(form);

  const aiResp = await env.AI.run('@cf/black-forest-labs/flux-2-klein-4b', {
    multipart: {
      body: formResponse.body,
      contentType: formResponse.headers.get('content-type'),
    },
  });

  let outBase64 = '';
  if (aiResp && typeof aiResp.image === 'string') {
    outBase64 = aiResp.image.replace(/^data:[^;]+;base64,/i, '').trim();
  } else if (aiResp instanceof Uint8Array) {
    outBase64 = uint8ToBase64(aiResp);
  } else if (aiResp instanceof ArrayBuffer) {
    outBase64 = uint8ToBase64(new Uint8Array(aiResp));
  } else if (aiResp && typeof aiResp.getReader === 'function') {
    const ab = await new Response(aiResp).arrayBuffer();
    outBase64 = uint8ToBase64(new Uint8Array(ab));
  }

  if (!outBase64) {
    return jsonResponse(
      { error: 'Workers AI returned an empty image response' },
      502
    );
  }

  return jsonResponse(
    {
      imageBase64: outBase64,
      mimeType: 'image/jpeg',
      model: 'flux-2-klein-4b',
      style,
      aspectRatio,
      width,
      height,
    },
    200,
    { 'Cache-Control': 'no-store' }
  );
}

export default {
  async fetch(request, env) {
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }

    const url = new URL(request.url);
    try {
      if (request.method === 'POST' && url.pathname === '/ai/gemini') {
        return await handleAiGemini(request, env);
      }
      if (request.method === 'POST' && url.pathname === '/ai/photo-studio') {
        return await handleAiPhotoStudio(request, env);
      }
      if (request.method !== 'GET') {
        return jsonResponse({ error: 'Method not allowed' }, 405);
      }

      if (url.pathname === '/' || url.pathname === '/health') {
        return jsonResponse({
          ok: true,
          service: 'chefbook-search-proxy',
          version: '2.0.2',
          aiProxyConfigured: Boolean(env && env.GEMINI_API_KEY),
          fluxStudioConfigured: Boolean(env && env.AI),
          endpoints: [
            '/health',
            '/search?q=голубцы',
            '/photos?q=pasta',
            '/social?url=...',
            '/fetch?url=...',
            '/ai/gemini (POST)',
            '/ai/photo-studio (POST)',
          ],
        });
      }
      if (url.pathname === '/search') {
        return await handleSearch(url);
      }
      if (url.pathname === '/photos') {
        return await handlePhotos(url, env);
      }
      if (url.pathname === '/social') {
        return await handleSocial(url);
      }
      if (url.pathname === '/fetch') {
        return await handleFetch(url);
      }
      return jsonResponse({ error: 'Not found' }, 404);
    } catch (err) {
      return jsonResponse(
        { error: 'Proxy error', detail: String(err) },
        500
      );
    }
  },
};
