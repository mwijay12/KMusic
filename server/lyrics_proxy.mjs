import http from 'node:http';
import { pathToFileURL } from 'node:url';

const DEFAULT_GENIUS_BASE_URL = 'https://api.genius.com';
const DEFAULT_PORT = 8787;

function sendJson(res, status, body) {
  const payload = JSON.stringify(body);
  res.writeHead(status, {
    'content-type': 'application/json; charset=utf-8',
    'content-length': Buffer.byteLength(payload),
    'cache-control': 'no-store',
    'access-control-allow-origin': '*',
    'access-control-allow-methods': 'GET, OPTIONS',
    'access-control-allow-headers': 'content-type',
  });
  res.end(payload);
}

function normalize(value) {
  return String(value ?? '')
    .toLowerCase()
    .replace(/[^\p{L}\p{N}]+/gu, ' ')
    .trim();
}

function scoreSong(song, artist, title, duration) {
  const songTitle = normalize(song.title);
  const songArtist = normalize(song.primary_artist?.name);
  const wantedTitle = normalize(title);
  const wantedArtist = normalize(artist);
  let score = 0;
  if (songTitle === wantedTitle) score += 100;
  else if (songTitle.includes(wantedTitle) || wantedTitle.includes(songTitle)) score += 35;
  if (songArtist === wantedArtist) score += 80;
  else if (songArtist.includes(wantedArtist) || wantedArtist.includes(songArtist)) score += 25;
  if (duration && Number(song.duration) > 0) {
    const difference = Math.abs(Number(song.duration) - duration);
    score += difference <= 3 ? 40 : difference <= 8 ? 15 : -difference;
  }
  return score;
}

async function fetchJson(url, options, fetchImpl) {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 7000);
  try {
    const response = await fetchImpl(url, { ...options, signal: controller.signal });
    if (!response.ok) return { status: response.status, body: null };
    return { status: response.status, body: await response.json() };
  } catch {
    return { status: 0, body: null };
  } finally {
    clearTimeout(timeout);
  }
}

/**
 * Creates a small Genius-only proxy. The access token remains on this server;
 * callers receive lyrics and attribution, never the credential.
 */
export function createLyricsProxy({
  fetchImpl = globalThis.fetch,
  geniusToken = process.env.GENIUS_ACCESS_TOKEN,
  geniusBaseUrl = process.env.GENIUS_API_BASE_URL || DEFAULT_GENIUS_BASE_URL,
  rateLimit = 30,
} = {}) {
  const requests = new Map();

  return async function lyricsProxy(req, res) {
    if (req.method === 'OPTIONS') {
      sendJson(res, 204, {});
      return;
    }
    const url = new URL(req.url || '/', 'http://localhost');
    if (url.pathname === '/health') {
      sendJson(res, 200, { ok: true });
      return;
    }
    if (url.pathname !== '/api/lyrics' || req.method !== 'GET') {
      sendJson(res, 404, { error: 'Not found' });
      return;
    }

    const now = Date.now();
    const key = req.socket.remoteAddress || 'unknown';
    const windowStart = now - 60_000;
    const recent = (requests.get(key) || []).filter((time) => time > windowStart);
    if (recent.length >= rateLimit) {
      sendJson(res, 429, { error: 'Too many requests' });
      return;
    }
    recent.push(now);
    requests.set(key, recent);
    if (requests.size > 1000) {
      for (const [address, times] of requests) {
        if (!times.some((time) => time > windowStart)) requests.delete(address);
      }
    }

    const artist = (url.searchParams.get('artist') || '').trim();
    const title = (url.searchParams.get('title') || '').trim();
    const durationValue = Number(url.searchParams.get('duration') || 0);
    const duration = Number.isFinite(durationValue) && durationValue > 0
      ? Math.round(durationValue)
      : null;
    if (!artist || !title || artist.length > 200 || title.length > 200) {
      sendJson(res, 400, { error: 'artist and title are required' });
      return;
    }
    if (!geniusToken) {
      sendJson(res, 503, { error: 'Genius is not configured' });
      return;
    }

    const headers = {
      authorization: `Bearer ${geniusToken}`,
      accept: 'application/json',
      'user-agent': 'Audenic-Music-Lyrics-Proxy/1.0',
    };
    const base = geniusBaseUrl.replace(/\/$/, '');
    const searchUrl = new URL(`${base}/search`);
    searchUrl.searchParams.set('q', `${title} ${artist}`);
    const search = await fetchJson(searchUrl, { headers }, fetchImpl);
    if (search.status === 0 || search.status >= 500) {
      sendJson(res, 502, { error: 'Genius search unavailable' });
      return;
    }
    if (search.status === 404 || !Array.isArray(search.body?.response?.hits)) {
      sendJson(res, 404, { error: 'No Genius match' });
      return;
    }

    const candidates = search.body.response.hits
      .map((hit) => hit?.result)
      .filter((song) => song && song.id != null)
      .sort((a, b) => scoreSong(b, artist, title, duration) - scoreSong(a, artist, title, duration));
    const song = candidates[0];
    if (!song) {
      sendJson(res, 404, { error: 'No Genius match' });
      return;
    }

    const songResult = await fetchJson(
      new URL(`${base}/songs/${encodeURIComponent(song.id)}`),
      { headers },
      fetchImpl,
    );
    if (songResult.status === 0 || songResult.status >= 500) {
      sendJson(res, 502, { error: 'Genius lyrics unavailable' });
      return;
    }
    const lyrics = songResult.body?.response?.song?.lyrics;
    if (typeof lyrics !== 'string' || !lyrics.trim()) {
      sendJson(res, 404, { error: 'No Genius lyrics' });
      return;
    }
    sendJson(res, 200, {
      lyrics: lyrics.trim(),
      source: 'Genius',
      title: song.title,
      artist: song.primary_artist?.name,
      url: song.url || null,
    });
  };
}

export function createLyricsProxyServer(options = {}) {
  return http.createServer(createLyricsProxy(options));
}

const isMain = process.argv[1] &&
  import.meta.url === pathToFileURL(process.argv[1]).href;
if (isMain) {
  const port = Number(process.env.PORT || DEFAULT_PORT);
  const host = process.env.HOST || '0.0.0.0';
  const server = createLyricsProxyServer();
  server.listen(port, host, () => {
    console.log(`Audenic lyrics proxy listening on ${host}:${port}`);
  });
}
