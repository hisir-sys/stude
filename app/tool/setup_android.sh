#!/usr/bin/env bash
# Creates the Android project around the Dart code and applies Stude's Android
# settings: internet permission (release builds need it) and the focus-lock
# channel (screen pinning). Run from the app/ folder: bash tool/setup_android.sh
set -e
PKG_ORG=com.hisir
flutter create --platforms=android --project-name stude --org "$PKG_ORG" .
rm -f test/widget_test.dart
# Dumpy launcher icon, replacing the default Flutter one.
for d in tool/icons/mipmap-*; do
  cp "$d/ic_launcher.png" "android/app/src/main/res/$(basename "$d")/ic_launcher.png"
done
MANIFEST=android/app/src/main/AndroidManifest.xml
if ! grep -q "android.permission.INTERNET" "$MANIFEST"; then
  sed -i 's|<application|<uses-permission android:name="android.permission.INTERNET"/>\n    <application|' "$MANIFEST"
fi
sed -i 's|android:label="[^"]*"|android:label="Stude"|' "$MANIFEST"
DIR=android/app/src/main/kotlin/${PKG_ORG//./\/}/stude
mkdir -p "$DIR"
cat > "$DIR/MainActivity.kt" <<KT
package $PKG_ORG.stude

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "stude/lock")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "lock" -> startLockTask()
                        "unlock" -> stopLockTask()
                        else -> { result.notImplemented(); return@setMethodCallHandler }
                    }
                    result.success(null)
                } catch (e: Exception) { result.success(null) }
            }
    }
}
KT
# ML Kit text recognition references optional language modules we do not ship;
# tell R8 to ignore them so release builds succeed.
cat > android/app/proguard-rules.pro <<'PR'
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
PR
GRADLE=$(ls android/app/build.gradle.kts android/app/build.gradle 2>/dev/null | head -1)
if ! grep -q proguard-rules.pro "$GRADLE"; then
  if [[ "$GRADLE" == *.kts ]]; then
    sed -i 's|signingConfig = signingConfigs.getByName("debug")|signingConfig = signingConfigs.getByName("debug")\n            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")|' "$GRADLE"
  else
    sed -i 's|signingConfig signingConfigs.debug|signingConfig signingConfigs.debug\n            proguardFiles getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro"|' "$GRADLE"
  fi
  grep -q proguard-rules.pro "$GRADLE" || { echo "could not patch $GRADLE"; exit 1; }
fi
# Lint inside some plugins crashes on release builds (a lint bug, not ours).
# Lint is not needed to build the app, so turn the release lint tasks off.
if [ -f android/build.gradle.kts ]; then
  cat >> android/build.gradle.kts <<'KT'

subprojects {
    tasks.matching { it.name.startsWith("lintVital") || it.name.startsWith("lintAnalyze") }
        .configureEach { enabled = false }
}
KT
else
  cat >> android/build.gradle <<'GR'

subprojects {
    tasks.matching { it.name.startsWith("lintVital") || it.name.startsWith("lintAnalyze") }
        .configureEach { enabled = false }
}
GR
fi
# Release signing (uses android/key.properties when present, else the debug key).
python3 "$(dirname "$0")/patch_signing.py"

echo "Android project ready."
