#!/usr/bin/env python3
"""Update the AltStore/SideStore/Feather source.json with a newly published IPA release."""
import json
import sys
from pathlib import Path

version, build, date, url, size, tag = sys.argv[1:7]
path = Path("source.json")
data = json.loads(path.read_text()) if path.exists() else {"name": "Nuvio Enhanced Fast", "apps": []}
apps = data.setdefault("apps", [])
if not apps:
    apps.append({"name": "Nuvio Enhanced Fast", "bundleIdentifier": "com.nuvio.media", "versions": []})
app = apps[0]
app["bundleIdentifier"] = "com.nuvio.media"
entry = {
    "version": version,
    "buildVersion": str(build),
    "date": date,
    "localizedDescription": f"{tag}: Netflix iOS-style UI fixes.",
    "downloadURL": url,
    "size": int(size),
    "minOSVersion": "16.0",
}
app["versions"] = [entry] + [v for v in app.get("versions", []) if v.get("downloadURL") != url]
app["version"] = version
app["versionDate"] = date
app["downloadURL"] = url
app["size"] = int(size)
path.write_text(json.dumps(data, indent=2) + "\n")
