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
gradle = (r / "androidApp/build.gradle.kts").read_text()
assert 'if (onyxTvBuild) "com.onyx.tv" else "com.nuvio.media"' in gradle
assert 'if (onyxTvBuild) "com.onyx.tv" else "com.nuviodebug.com"' in gradle
source = r / "composeApp/src/commonMain/kotlin/com/nuvio/app"
tabs = (source / "OnyxTvTabs.kt").read_text()
assert all(f"AppScreenTab.{t}" in tabs for t in ["Home","Search","Library","LiveTv","Settings"])
assert "AppTabHost(" in tabs
assert "LocalOnyxTv.current" in (source / "MainTabsDestination.kt").read_text()
assert "DetailsStreamPrewarmer" in (source / "features/details/DetailsStreamPrewarmer.kt").read_text()
print("10 source guardrails passed; no runtime or playback claim.")
