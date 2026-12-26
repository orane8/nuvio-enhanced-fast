# Reusable cloud Mac build playbook

## Purpose
Build and validate iOS projects on a fresh hosted macOS machine without relying on a local laptop. Use the standard GitHub-hosted macos-26 runner for this public repository. Standard hosted runners are free for public repositories under GitHub's billing policy; private repositories can incur charges. Check allowance and get authorization before using paid/private runners. See [GitHub Actions billing](https://docs.github.com/en/actions/concepts/billing-and-usage).

## Repeatable workflow
1. Check out the exact commit. Use read-only access and don't persist checkout credentials; for this public lab, anonymous Git fetch of the commit avoids the broken legacy submodule checkout cleanup.
2. Verify OS, architecture, Xcode, SDK and JDK versions. Pin the supported toolchain and record versions in the timing artifact.
3. Restore dependency caches keyed by lockfiles, relevant build configuration and toolchain. Keep Gradle modules/wrapper and Kotlin/Native dependencies separate.
4. Prepare dependencies; compile Debug for the required target. Record elapsed seconds for the cold build and any subsequent build.
5. Package the app, independently verify the IPA's ZIP structure, Payload and executable, calculate its SHA-256, and upload the validated artifact and timing report separately. Set explicit short retention; the artifact is not a release or proof of a physical-device launch.
6. For real device use, supply actual runtime configuration securely at build time and arrange authorized signing/provisioning. An unsigned Debug IPA is not an App Store or signed Release build. Never cache or upload credentials, tokens, signing keys, provisioning secrets, or secret-bearing compiled outputs to a public repository. Avoid printing credentials in logs. Use dependency caching only when real runtime settings are embedded.

## Onyx (Kotlin Multiplatform + Xcode)
The isolated [cache lab workflow](../.github/workflows/cloud-mac-cache-lab.yml) uses dummy runtime properties, not production values, and intentionally uploads timings only. The exact-input compiled-output key includes source/build inputs and Xcode/OS/JDK identity; it excludes documentation changes. The output cache is bounded at 4 GiB, with separate dependency caches. Exact-key restoration can test reuse on an independent machine with identical code, but it does not establish incremental performance on changed source. The second run must show a hit and successful IPA validation before concluding that reuse works. Do not use this experimental placeholder cache for a configured production build.

Baseline evidence:
- [Real Debug benchmark](https://github.com/orane8/nuvio-enhanced-fast/actions/runs/51873432829): first compile 30m22s, same-job unchanged and incremental Swift compile 21s each. [Unsigned Debug artifact](https://github.com/orane8/nuvio-enhanced-fast/actions/runs/51873432829/artifacts/17884825108) expires according to GitHub's retention setting; original benchmark did not establish persistence across runners.
- [Cache lab seed](https://github.com/orane8/nuvio-enhanced-fast/actions/runs/51882344975): fresh compile 28m38s, packaging/validation 15s, exact cache initially missed and then saved successfully; 2,343,576 KiB uncompressed. [Timing report](https://github.com/orane8/nuvio-enhanced-fast/actions/runs/51882344975/artifacts/17887004351). This documentation commit triggers the separate fresh-run test.

## AirADB (native Swift)
Use a native Xcode build/test workflow instead of Kotlin/Gradle setup. Resolve Swift packages, key their cache by Package.resolved and Xcode version, run simulator tests on an available matching runtime, then build the intended device target separately. A simulator build or screenshot does not produce a device-installable IPA. Preserve the previous successful build evidence; an unsuccessful subsequent preview test does not invalidate a prior build, but must be reported separately.

## Verification checklist
- Exact source and toolchain recorded; cache restore hit or miss recorded.
- Compile succeeds on a new runner; measure restore plus compile and packaging time, not compile alone.
- Package structure and SHA-256 validated; short-lived artifact links and build logs kept for troubleshooting.
- Simulator/device behavior and release signing tested separately.
- Isolated experiments do not change the main branch, production feed, or published release.
