#!/usr/bin/env bash
# Creates the Android project around the Dart code and applies Stude's Android
# settings: internet permission (release builds need it) and the focus-lock
# channel (screen pinning). Run from the app/ folder: bash tool/setup_android.sh
set -e
PKG_ORG=com.hisir
flutter create --platforms=android --project-name stude --org "$PKG_ORG" .
rm -f test/widget_test.dart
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
echo "Android project ready."
