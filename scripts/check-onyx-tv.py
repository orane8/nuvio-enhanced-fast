"""Source-level guardrails. APK and device testing are separate required checks."""
import pathlib
import xml.etree.ElementTree as ET
r = pathlib.Path(__file__).resolve().parents[1]
ns = "{http://schemas.android.com/apk/res/android}"
manifest = ET.parse(r / "androidApp/src/tv/AndroidManifest.xml").getroot()
assert any(f.get(ns+"name") == "android.hardware.touchscreen" and f.get(ns+"required") == "false" for f in manifest.findall("uses-feature"))
assert any(c.get(ns+"name") == "android.intent.category.LEANBACK_LAUNCHER" for c in manifest.findall("./application/activity/intent-filter/category"))
assert not any(c.get(ns+"name") == "android.intent.category.HOME" for c in manifest.findall("./application/activity/intent-filter/category"))
assert (r / "androidApp/src/tv/res/drawable-xhdpi/onyx_tv_banner.png").exists()
app = manifest.find("application")
assert app.get(ns+"label") == "@string/onyx_tv_app_name"
assert app.get(ns+"icon") == "@drawable/onyx_tv_icon"
icon = r / "androidApp/src/tv/res/drawable-nodpi/onyx_tv_icon.png"
assert icon.read_bytes() == (r / "iosApp/iosApp/Assets.xcassets/AppIcon.appiconset/app-icon-1024.png").read_bytes()
assert len(manifest.findall("./application/activity/intent-filter")) == 2
assert all(a.get("{http://schemas.android.com/tools}node") == "remove" for a in manifest.findall("./application/activity") if "AppIcon" in a.get(ns+"name", ""))
assert len([a for a in manifest.findall("./application/activity") if "AppIcon" in a.get(ns+"name", "")]) == 7
icon_platform = (r / "composeApp/src/androidMain/kotlin/com/nuvio/app/features/settings/AppIconPlatform.android.kt").read_text()
assert 'if (!isTv(appContext)) restoreDefaultIfNeeded(appContext)' in icon_platform
assert 'if (isTv(appContext)) return name == null' in icon_platform
assert 'if (isTv(context)) return ComponentName(context.packageName, TV_ACTIVITY)' in icon_platform
gradle = (r / "androidApp/build.gradle.kts").read_text()
assert 'if (onyxTvBuild) "com.onyx.tv" else "com.nuvio.media"' in gradle
assert 'if (onyxTvBuild) "com.onyx.tv" else "com.nuviodebug.com"' in gradle
source = r / "composeApp/src/commonMain/kotlin/com/nuvio/app"
tabs = (source / "OnyxTvTabs.kt").read_text()
assert all(f"AppScreenTab.{t}" in tabs for t in ["Home","Search","Library","LiveTv","Settings"])
assert "AppTabHost(" in tabs
assert "LocalOnyxTv.current" in (source / "MainTabsDestination.kt").read_text()
assert "DetailsStreamPrewarmer" in (source / "features/details/DetailsStreamPrewarmer.kt").read_text()
startup = (r / "composeApp/src/androidMain/kotlin/com/nuvio/app/MainActivity.kt").read_text()
tv = startup.split('if (packageName == "com.onyx.tv") {', 1)[1].split("initializeEarlyStorage()\n        SentryInitializer", 1)[0]
assert tv.index("setContentView(loading)") < tv.index("initializePlatformStorage()")
assert "loading.requestFocus()" in tv and "Dispatchers.IO" in tv
assert "setKeepOnScreenCondition" not in tv
assert "awaitReadyForTv()" in tv
preload = (source / "core/startup/StartupPreloader.kt").read_text()
assert "withTimeoutOrNull(2_000L)" in preload
assert "isIos || isTv" in (source / "AppGate.kt").read_text()
print("TV branding, navigation and startup guardrails passed; runtime testing is separate.")

focus = (source / "core/ui/OnyxTvFocus.kt").read_text()
assert "OnyxTvIndication : IndicationNodeFactory" in focus and "drawContent()" in focus
assert "focusedAlpha = .55f" in (source / "core/ui/Theme.kt").read_text()
auth = (source / "features/auth/AuthScreen.kt").read_text()
assert "fieldFocusRequester.requestFocus()" in auth and "OnyxTvFocusColor else AuthFieldBorder" in auth
assert auth.count(".onyxTvFocusRing(16.dp)") == 2
print("Global TV focus and login field guards passed.")
