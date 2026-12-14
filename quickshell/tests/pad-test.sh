#!/bin/sh
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/tablet" "$tmp/tests"
cp ../tablet/WorkspacePad.qml "$tmp/tablet/"
cp tst_WorkspacePad.qml "$tmp/tests/"
# qmltestrunner doesn't have Quickshell's directory singleton resolver.
echo 'singleton Theme 1.0 Theme.qml' > "$tmp/qmldir"
cat > "$tmp/Theme.qml" <<'QML'
pragma Singleton
import QtQuick
QtObject {
    property color raised: "black"
    property color inkDim: "white"
    property color primary: "blue"
    property color sand: "tan"
    property color edgeStrong: "gray"
    property color hairline: "gray"
    property int fast: 110
    property int base: 170
}
QML
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software /usr/lib/qt6/bin/qmltestrunner -input "$tmp/tests"
