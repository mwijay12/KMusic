# Audenic Music

Audenic Music is a premium Android music player for the music files you keep on your phone — plus free live radio from around the world. Scan folders or import tracks, then browse your collection by song, album, artist, or playlist. Quick Play and Recently Added give you a place to start listening.

**Made by MWIJAY DAVIE** · [0620641695](tel:0620641695) · [altra.tanzaniareach.com](https://altra.tanzaniareach.com/)

- Play FLAC, WAV, MP3, and more. Turn on audio specs to see the file format, sample rate, and bitrate when available.
- Find synced lyrics and animated album artwork when available. You can also import or paste lyrics and choose your own artwork.
- Use Rewind to see your listening time and top songs, artists, albums, and genres by month, year, or all time.
- Immersive Now Playing blends tall animated artwork into the player when available, and frames static covers cleanly over a color gradient otherwise.
- Choose which folders to scan, arrange your library in a custom order, and swipe a song to add it to the queue.
- Edit track and album details, set a release type, or let Audenic detect it. Find more releases by the same artist on the album page.

## Library Shorts

The Library **Shorts** tab is a vertical, Reels-style feed for videos already on your device. Use **Scan videos** to index Downloads, Movies, Videos, and camera folders, or **Import videos** to choose MP4, M4V, MOV, WebM, and MKV files. Landscape and square videos are excluded. Playback starts muted, uses one video controller at a time, pauses when you leave the tab or background the app, and never replaces your audio library or radio behavior. In-app video downloads are not part of this feature.

## Explore Online — Free Live Radio

The Explore tab streams free internet radio powered by the open [Radio Browser](https://www.radio-browser.info/) directory — no account, no ads.

- Browse Featured and Trending stations, or search by name, genre, and country.
- Save favorites and see recently played stations for instant access.
- Tune in to live streams with a dedicated radio player, complete with station artwork, live status, and stream quality details.

## Screenshots

<p align="center">
  <img src="docs/screenshots/home.jpg" alt="Home with Quick Play and Recently Added" width="29%">
  <img src="docs/screenshots/audio-formats.jpg" alt="Now Playing with FLAC audio specs" width="29%">
  <img src="docs/screenshots/artwork-and-lyrics.jpg" alt="Animated artwork and synced lyrics" width="29%">
</p>

<p align="center">
  <img src="docs/screenshots/rewind.jpg" alt="Rewind listening stats and story" width="29%">
  <img src="docs/screenshots/customize.jpg" alt="Track editing and album artwork options" width="29%">
</p>


## Install on Android

[Download the latest Audenic Music APK](https://github.com/mwijay12/KMusic/releases/latest). If Android shows **App scan recommended**, tap **Scan app** and wait for the result.

## Build from source

Install Flutter with Dart 3.13.2 or later and set up the Android SDK. From the repository root, run the following with an Android device or emulator connected.

```sh
flutter pub get
flutter run
```

Run the test suite with `flutter test`.

### Optional Genius lyrics backend

Public lyrics providers work without configuration. To enable Genius, deploy
[`server/lyrics_proxy.mjs`](server/lyrics_proxy.mjs) separately, set its
`GENIUS_ACCESS_TOKEN` on the server, and build the app with the public HTTPS
proxy URL (never the token):

```sh
flutter build apk --debug --dart-define=AUDENIC_LYRICS_PROXY_URL=https://your-proxy.example.com
```

The backend keeps the credential server-side and returns lyrics only. Without
`AUDENIC_LYRICS_PROXY_URL`, Genius is skipped and the other providers still run.

## License

Audenic Music is available under the [MIT License](LICENSE).
