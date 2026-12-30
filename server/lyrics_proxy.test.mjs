import assert from 'node:assert/strict';
import test from 'node:test';

import { createLyricsProxyServer } from './lyrics_proxy.mjs';

async function listen(server) {
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const address = server.address();
  assert.equal(typeof address, 'object');
  return `http://127.0.0.1:${address.port}`;
}

test('Genius proxy returns lyrics without exposing the access token', async (t) => {
  const calls = [];
  const server = createLyricsProxyServer({
    geniusToken: 'test-only-token',
    fetchImpl: async (url, options) => {
      calls.push({ url: String(url), options });
      if (String(url).includes('/search?')) {
        return new Response(JSON.stringify({
          response: {
            hits: [{
              result: {
                id: 42,
                title: 'Test Song',
                primary_artist: { name: 'Test Artist' },
                url: 'https://genius.com/test-song',
              },
            }],
          },
        }), { status: 200, headers: { 'content-type': 'application/json' } });
      }
      return new Response(JSON.stringify({
        response: { song: { lyrics: 'First line\nSecond line' } },
      }), { status: 200, headers: { 'content-type': 'application/json' } });
    },
  });
  t.after(() => new Promise((resolve) => server.close(resolve)));
  const base = await listen(server);
  const response = await fetch(`${base}/api/lyrics?artist=Test%20Artist&title=Test%20Song&duration=200`);
  const body = await response.json();
  assert.equal(response.status, 200);
  assert.equal(body.lyrics, 'First line\nSecond line');
  assert.equal(body.source, 'Genius');
  assert.equal(calls.length, 2);
  assert.equal(calls[0].options.headers.authorization, 'Bearer test-only-token');
  assert.equal(JSON.stringify(body).includes('test-only-token'), false);
});

test('proxy validates input and reports missing configuration', async (t) => {
  const server = createLyricsProxyServer({ geniusToken: '' });
  t.after(() => new Promise((resolve) => server.close(resolve)));
  const base = await listen(server);
  const invalid = await fetch(`${base}/api/lyrics?artist=OnlyArtist`);
  assert.equal(invalid.status, 400);
  const unconfigured = await fetch(`${base}/api/lyrics?artist=Artist&title=Title`);
  assert.equal(unconfigured.status, 503);
});
