# Audenic Genius lyrics proxy

The Flutter app must **never** contain a Genius access token. Deploy this small
Node service separately and set `AUDENIC_LYRICS_PROXY_URL` to its public base
URL when building Audenic Music. Without that setting, public providers still
work and Genius is skipped.

```sh
export GENIUS_ACCESS_TOKEN='your-server-side-token'
cd server
npm test
npm start
```

`POST` is not required; the proxy accepts `GET /api/lyrics?artist=...&title=...`.
The server asks Genius for search results and lyrics, then returns only lyric
text, public metadata, and attribution. It has a seven-second upstream timeout,
a 30-requests-per-minute per-client limit, and no persistent storage.

For production, put it behind HTTPS and add the deployment's normal authentication,
rate limiting, logs, and monitoring. Do not put the token in Flutter source,
GitHub Actions, public environment variables, or client-side code.
