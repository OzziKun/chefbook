/**
 * ChefBook Recipe Search & CORS Proxy (Cloudflare Worker)
 *
 * Endpoints:
 *   GET /health              -> { ok: true, service: "chefbook-search-proxy", version: "1.2.1" }
 *   GET /search?q=...&limit= -> Live Russian recipe search (1000.menu) as clean JSON
 *   GET /fetch?url=...       -> Safe CORS HTML fetch proxy for ChefBook RecipeImporterService
 */

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Accept',
};

const BROWSER_HEADERS = {
  'User-Agent':
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1',
  Accept: 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
  'Accept-Language': 'ru-RU,ru;q=0.9,en-US;q=0.8,en;q=0.7',
};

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
    try {
      const resp = await fetch(
        `https://www.tiktok.com/oembed?url=${encodeURIComponent(targetStr)}`,
        { headers: BROWSER_HEADERS }
      );
      if (resp.ok) {
        const data = await resp.json();
        title = (data.title || '').trim();
        caption = title;
        authorName = (data.author_name || '').trim();
        thumbnailUrl = (data.thumbnail_url || '').trim();
      }
    } catch {}
  } else if (host.includes('youtube.com') || host.includes('youtu.be')) {
    platform = 'youtube';
    try {
      const resp = await fetch(
        `https://www.youtube.com/oembed?url=${encodeURIComponent(targetStr)}&format=json`,
        { headers: BROWSER_HEADERS }
      );
      if (resp.ok) {
        const data = await resp.json();
        title = (data.title || '').trim();
        authorName = (data.author_name || '').trim();
        thumbnailUrl = (data.thumbnail_url || '').trim();
      }
    } catch {}
    try {
      const pageResp = await fetch(targetStr, {
        headers: BROWSER_HEADERS,
        redirect: 'follow',
      });
      if (pageResp.ok) {
        const html = await pageResp.text();
        const sdMatch = html.match(/"shortDescription":"((?:\\.|[^"\\])*)"/);
        if (sdMatch) {
          try {
            caption = JSON.parse(`"${sdMatch[1]}"`).trim();
          } catch {}
        }
        if (!caption) {
          caption =
            extractMetaContent(html, 'og:description') ||
            extractMetaContent(html, 'description');
        }
        if (!thumbnailUrl) {
          thumbnailUrl = extractMetaContent(html, 'og:image');
        }
        if (!title) {
          title = extractMetaContent(html, 'og:title');
        }
      }
    } catch {}
  } else {
    if (host.includes('instagram.com')) platform = 'instagram';
    else if (host.includes('pinterest') || host.includes('pin.it')) {
      platform = 'pinterest';
    }
    try {
      const pageResp = await fetch(targetStr, {
        headers: BROWSER_HEADERS,
        redirect: 'follow',
      });
      if (pageResp.ok) {
        const html = await pageResp.text();
        title = extractMetaContent(html, 'og:title');
        caption =
          extractMetaContent(html, 'og:description') ||
          extractMetaContent(html, 'description');
        thumbnailUrl = extractMetaContent(html, 'og:image');
        if (platform === 'instagram' && caption) {
          caption = caption.replace(
            /^[\d.,KMB]+\s+likes?,\s*[\d.,KMB]+\s+comments?\s*-\s*[^:]+:\s*["«]?/i,
            ''
          ).replace(/["»]\s*$/, '');
        }
      }
    } catch {}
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

export default {
  async fetch(request, env) {
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }
    if (request.method !== 'GET') {
      return jsonResponse({ error: 'Method not allowed' }, 405);
    }

    const url = new URL(request.url);
    try {
      if (url.pathname === '/' || url.pathname === '/health') {
        return jsonResponse({
          ok: true,
          service: 'chefbook-search-proxy',
          version: '2.0.0',
          endpoints: [
            '/health',
            '/search?q=голубцы',
            '/photos?q=pasta',
            '/social?url=...',
            '/fetch?url=...',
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
