status=0
set -eo pipefail
id=$(xcrun simctl list devices available -j | python3 -c 'import sys,json; print(next(d["udid"] for k,a in json.load(sys.stdin)["devices"].items() if "iOS-26" in k for d in a if "iPhone" in d["name"]))')
xcrun simctl bootstatus "$id" -b
xcodebuild -jobs 3 -scheme Audit -destination "id=$id" -derivedDataPath DD -parallel-testing-enabled NO -resultBundlePath Result.xcresult CODE_SIGNING_ALLOWED=NO test 2>&1 | tee journey.log | grep -E 'AUDIT\||error:|Test Case' || status=$?
xcrun xcresulttool export attachments --path Result.xcresult --output-path captures || true
exit "$status"
