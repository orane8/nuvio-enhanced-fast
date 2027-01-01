# Onyx TV candidate (development branch)

Built from the stable Onyx 193 code, not the 194 candidate. Uses the existing catalog,
profiles, library, authorized provider configuration, watch progress, stream ranking,
Instant Play prewarming, and Android playback engines. The new UI is a TV-only
Compose shell with a D-pad sidebar, visible focus indication, wide home artwork,
and remote playback handling. This is an initial port, not a verified finished release.

Build: `./gradlew :androidApp:assembleFullDebug -Ponyx.tv=true -Pnuvio.android.distribution=full`.
The TV application ID is `com.onyx.tv`. No HOME intent is declared. Its updater is
disabled pending a dedicated TV release channel; the iPhone build and feed are untouched.
Install alongside CineLive, not in place of it, until verified.

Acceptance checks:
- Launch from Android/Google TV app row and navigate Home, Search, Library, Settings.
- D-pad select/Back, posters, details, profiles, setup and player menus; no mouse required.
- Configure authorized providers through existing settings. Verify Instant Play with
  Onyx's existing prewarming (including unmetered Wi-Fi or Ethernet), measure actual
  cold/warm startup time. Verify fallback if no stream is prepared, and resumed progress.
- Play/pause, seek, select subtitles/audio/source, back out and reopen. Test offline and
  disconnect handling, 1080p/4K streams where supported by device and supplied sources.
- Run on ONN 4K Plus and confirm navigation and animation performance. Retain CineLive
  and the phone build until all key acceptance checks pass.
