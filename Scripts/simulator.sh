#!/bin/bash
set -euo pipefail
mkdir -p build
xcrun simctl list devices available -j > build/devices.json
python3 - <<'PY' > build/phones
import json
phones = [d for k,v in json.load(open("build/devices.json"))["devices"].items()
          if "iOS-26" in k for d in v if d["name"].startswith("iPhone")]
for large in [False,True]:
    print(next(d["udid"] for d in phones if ("Max" in d["name"]) == large))
PY
while read -r id; do
  xcodebuild test -scheme Liquid -destination "platform=iOS Simulator,id=$id" \
    -derivedDataPath build/simulator -parallel-testing-enabled NO -resultBundlePath "build/$id.xcresult"
  xcrun simctl bootstatus "$id" -b
  xcrun simctl launch "$id" art.liminal.liquid
  sleep 2
  xcrun simctl io "$id" screenshot "build/$id.png"
  xcrun simctl shutdown "$id"
done < build/phones
