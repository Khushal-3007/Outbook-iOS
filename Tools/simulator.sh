set -exo pipefail
id=$(xcrun simctl list devices available -j | python3 -c 'import sys,json; print(next(d["udid"] for k,a in json.load(sys.stdin)["devices"].items() if "iOS-26" in k for d in a if "iPhone" in d["name"]))')

xcodebuild -jobs 3 -quiet -scheme Outbook -configuration Release -destination "id=$id" -derivedDataPath DD CODE_SIGNING_ALLOWED=NO build 2>&1 | tee sim.log
xcrun simctl bootstatus "$id" -b
xcrun simctl ui "$id" appearance dark
xcrun simctl install "$id" DD/Build/Products/Release-iphonesimulator/Outbook.app
xcrun simctl launch "$id" com.khushal.outbook -verify -appearance 2
sleep 12
xcrun simctl io "$id" screenshot preview.png
dir=$(xcrun simctl get_app_container "$id" com.khushal.outbook data)
cp "$dir/Documents/report.log" .
cat report.log
grep -q "gambit true grades true openui true branch true coach true pgn true courses 8 diagnostics true bestmove" report.log && ! grep -q missing report.log



for tab in 1 2 3 4; do
  SIMCTL_CHILD_OUTBOOK_TAB="$tab" xcrun simctl launch --terminate-running-process "$id" com.khushal.outbook -verify
  sleep 12
  xcrun simctl io "$id" screenshot "tab$tab.png"
done
xcrun simctl launch --terminate-running-process "$id" com.khushal.outbook -verify -deskPreview
sleep 14
xcrun simctl io "$id" screenshot desk.png
xcrun simctl launch --terminate-running-process "$id" com.khushal.outbook
sleep 12
xcrun simctl io "$id" screenshot welcome.png

for screen in practice editor; do
 xcrun simctl launch --terminate-running-process "$id" com.khushal.outbook "-${screen}Preview"
 sleep 12
 xcrun simctl io "$id" screenshot "$screen.png"
done
xcrun simctl ui "$id" content_size accessibility-medium
SIMCTL_CHILD_OUTBOOK_TAB=3 xcrun simctl launch --terminate-running-process "$id" com.khushal.outbook -verify
sleep 12
xcrun simctl io "$id" screenshot large.png
xcrun simctl ui "$id" content_size large
xcrun simctl launch --terminate-running-process "$id" com.khushal.outbook -verify -deskPreview -variation
sleep 14
xcrun simctl io "$id" screenshot variation.png


for f in *.png; do sips -Z 760 "$f" --out "small-$f" >/dev/null; done
