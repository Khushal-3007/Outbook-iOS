set -eo pipefail
id=$(xcrun simctl list devices available -j | python3 -c 'import sys,json; print(next(d["udid"] for k,a in json.load(sys.stdin)["devices"].items() if "iOS-26" in k for d in a if "iPhone" in d["name"]))')
xcrun simctl boot "$id" || true
xcodebuild -quiet -scheme Outbook -configuration Release -destination "id=$id" -derivedDataPath DD CODE_SIGNING_ALLOWED=NO build 2>&1 | tee sim.log
app=DD/Build/Products/Release-iphonesimulator/Outbook.app
test -s "$app/Gallery.mp4"
xcrun simctl install "$id" "$app"
xcrun simctl launch "$id" com.khushal.outbook -verify -deskPreview
sleep 16
xcrun simctl launch --terminate-running-process "$id" com.khushal.outbook -verify
sleep 10
xcrun simctl io "$id" screenshot today.png
xcrun simctl io "$id" recordVideo --codec=h264 TodayPreview.mp4 &
pid=$!
sleep 34
kill -INT "$pid"
wait "$pid" || true
test -s TodayPreview.mp4
