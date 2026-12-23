#!/bin/bash
set -euo pipefail
mkdir -p build
xcrun simctl list devices available -j > build/devices.json
python3 - "${1:-all}" <<'PY' > build/phones
import json,sys
phones = [d for k,v in json.load(open("build/devices.json"))["devices"].items()
          if "iOS-26" in k for d in v if d["name"].startswith("iPhone")]
for large in [False,True]:
    if sys.argv[1] in ("all", "max" if large else "regular"):
        phone = next(d for d in phones if ("Max" in d["name"]) == large)
        print(phone["name"], file=sys.stderr)
        print(phone["udid"])
PY
while read -r id; do
  xcrun simctl bootstatus "$id" -b
  xcodebuild build-for-testing -scheme Liquid -destination "platform=iOS Simulator,id=$id" \
    -derivedDataPath build/simulator
  xcrun simctl install "$id" build/simulator/Build/Products/Debug-iphonesimulator/Liquid.app
  xcrun simctl launch "$id" art.liminal.liquid -keepControls
  sleep 15
  xcrun simctl io "$id" screenshot "build/$id.png"
  xcrun simctl terminate "$id" art.liminal.liquid || true
  rc=0
  xcodebuild test-without-building -scheme Liquid -destination "platform=iOS Simulator,id=$id" \
    -derivedDataPath build/simulator -parallel-testing-enabled NO -resultBundlePath "build/$id.xcresult" || rc=$?
  xcrun xcresulttool export attachments --path "build/$id.xcresult" --output-path "build/attachments-$id" || true
  xcrun simctl shutdown "$id" || true
  if [[ "$rc" != 0 ]]; then exit "$rc"; fi
done < build/phones
