set -u
clt=/Library/Developer/CommandLineTools
export DEVELOPER_DIR=$clt
sw_vers; ls -l $clt/SDKs; pkgutil --pkg-info=com.apple.pkg.CLTools_Executables; swift --version
find $clt/usr -name '*Macros*' | head
h=Sources/BetterSystemSettings/Helpers
case $1 in
  clt-state) printf 'import SwiftUI\n\ntypealias State = SwiftUI.State\n' > $h/State.swift ;;
  clt-viewstate) grep -rl '@State' Sources | xargs sed -i '' 's/@State /@ViewState /'
    printf 'import SwiftUI\n\ntypealias ViewState = SwiftUI.State\n' > $h/ViewState.swift ;;
  clt-sdk26) export SDKROOT=$(ls -d $clt/SDKs/MacOSX26*.sdk | tail -1); echo "SDKROOT=$SDKROOT" ;;
  xcode273) export DEVELOPER_DIR=/Applications/Xcode_27.3.app/Contents/Developer ;;
esac
time ./scripts/build-app.sh > build.log 2>&1; r=$?
grep -E 'error|warning' build.log | sort | uniq -c | sort -rn | head -15; tail -5 build.log
[ $r = 0 ] || exit $r
open build/BetterSystemSettings.app; sleep 10; pgrep -l BetterSystem || exit 1
screencapture -x shot.png
