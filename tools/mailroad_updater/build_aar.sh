#!/usr/bin/env bash
# Rebuild the resource-free Java Android library using JDK 17 and official Godot/SDK.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
project="$(cd "$here/../.." && pwd)"
: "${JAVA_HOME:?Set JAVA_HOME to JDK 17}"
: "${ANDROID_HOME:?Set ANDROID_HOME to Android SDK root}"
: "${GODOT_AAR:?Set GODOT_AAR to official Godot 4.8 android release template AAR}"
android_jar="$ANDROID_HOME/platforms/android-36/android.jar"
test -f "$android_jar"
test -f "$GODOT_AAR"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/classes"
unzip -p "$GODOT_AAR" classes.jar > "$tmp/godot-classes.jar"
mapfile -d '' sources < <(find "$here/src/main/java" -name '*.java' -print0)
"$JAVA_HOME/bin/javac" --release 17 -encoding UTF-8 -cp "$android_jar:$tmp/godot-classes.jar" -d "$tmp/classes" "${sources[@]}"
"$JAVA_HOME/bin/jar" --create --date=2026-01-01T00:00:00Z --file "$tmp/classes.jar" -C "$tmp/classes" .
cp "$here/src/main/AndroidManifest.xml" "$tmp/AndroidManifest.xml"
cp "$here/proguard-rules.pro" "$tmp/proguard.txt"
touch "$tmp/R.txt"
mkdir -p "$project/addons/mailroad_updater"
outfile="$project/addons/mailroad_updater/MailRoadUpdater.aar"
# AAR without Android resources: manifest, classes.jar, empty resource symbols, consumer keep rules.
python3 - "$tmp" "$outfile" <<'PY'
import sys,zipfile,pathlib
root=pathlib.Path(sys.argv[1]); out=pathlib.Path(sys.argv[2])
with zipfile.ZipFile(out,"w",zipfile.ZIP_DEFLATED) as z:
    for name in ("AndroidManifest.xml","classes.jar","proguard.txt","R.txt"):
        data=(root/name).read_bytes()
        info=zipfile.ZipInfo(name,(2026,1,1,0,0,0)); info.compress_type=zipfile.ZIP_DEFLATED
        z.writestr(info,data)
PY
sha256sum "$outfile"
