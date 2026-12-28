# Onyx 194 candidate validation

Baseline: Onyx 193 (ac92c8bfb002507b6d13db1e11e1b846a8fbbc05). Candidate only; do not update source.json or publish before validation.

- Build unsigned iOS IPA using the candidate workflow; real-device performance is still unverified.
- Run existing common test suites plus updater selection/filename and playback resume regression tests.
- Measure 10 cold/warm launches, time to first picture for 10 Continue Watching starts, scrolling and memory on iPhone 13 Pro against build 193.
- Verify pending resume survives a source failure before initialization and switching engines does not alter the timeline position; verify next episode fallback when preferred source is slow or unavailable.
- Verify live TV, subtitles and subtitle timeline alignment, zoom reset, profile PIN sheet, and stream badge coexistence.
- Confirm the updater only offers Onyx-branded IPA assets from this repo and shares to the signer rather than attempting unsigned installation.
- Preserve existing hero, navigation, Continue Watching compact dimensions and prewarm logic.
- Deferred: full beta.12 merge, major player renderer changes (MPV/Metal), full auto-sync overhaul, iOS plugin thread rewrite, cloud/library and sports features, adaptive 120Hz changes and persistent source history. Those require additional targeted validation. The existing iOS plugin runtime already uses a dedicated larger native stack with a configured QuickJS limit.
