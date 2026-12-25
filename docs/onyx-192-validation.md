# Onyx 192 review checklist

Build 191 remains the comparison baseline. This is a candidate, not a tested release.
- Measure 10 cold and warm launches and 10 Continue Watching starts on iPhone 13 Pro.
- Compare median and worst startup times to 191; reject any material regressions.
- Verify 437pt portrait hero, artwork crop and Continue Watching badge/menu placement unchanged.
- Test ordinary playback, failed initial source, mid-stream engine error and same-position recovery with autoplay fallback enabled. Verify manual and live TV sources are untouched.
- Test Wi-Fi/cellular, rapid poster scroll, memory warning, and background/foreground.
- Verify Advanced → Onyx Performance shows real local session counters; no URL or title telemetry.
- Verify opening each widget uses exact active-profile progress; stale links do not auto-play.
- Verify Open Onyx shortcut, profile/PIN gate, and default/reduced-motion behavior.
- Verify build version/unsigned IPA, source.json and immutable release; do not publish a candidate until iOS tests pass.

Deferred: real-device frame pacing and RSS instrumentation, persistent provider history, a full HomeScreen decomposition and Spotlight indexing (requires privacy/opt-in design).