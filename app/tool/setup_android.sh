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

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "stude/lock")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "lock" -> startLockTask()
                        "unlock" -> stopLockTask()
                        "canInstall" -> {
                            val ok = Build.VERSION.SDK_INT < 26 || packageManager.canRequestPackageInstalls()
                            result.success(ok); return@setMethodCallHandler
                        }
                        "installSettings" -> {
                            startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:" + packageName)))
                        }
                        "install" -> {
                            val f = File(call.argument<String>("path")!!)
                            val uri = FileProvider.getUriForFile(this, packageName + ".fileprovider", f)
                            val i = Intent(Intent.ACTION_VIEW)
                            i.setDataAndType(uri, "application/vnd.android.package-archive")
                            i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(i)
                        }
                        else -> { result.notImplemented(); return@setMethodCallHandler }
                    }
                    result.success(null)
                } catch (e: Exception) { result.error("fail", e.toString(), null) }
            }
    }
}
KT
mkdir -p android/app/src/main/res/xml
cat > android/app/src/main/res/xml/file_paths.xml <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<paths>
    <cache-path name="updates" path="." />
</paths>
XML
if ! grep -q "REQUEST_INSTALL_PACKAGES" "$MANIFEST"; then
  sed -i 's|<application|<uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES"/>\n    <application|' "$MANIFEST"
fi
if ! grep -q "androidx.core.content.FileProvider" "$MANIFEST"; then
  sed -i 's|</application>|<provider android:name="androidx.core.content.FileProvider" android:authorities="${applicationId}.fileprovider" android:exported="false" android:grantUriPermissions="true"><meta-data android:name="android.support.FILE_PROVIDER_PATHS" android:resource="@xml/file_paths"/></provider>\n    </application>|' "$MANIFEST"
fi
grep -q "androidx.core.content.FileProvider" "$MANIFEST" || { echo "provider patch failed"; exit 1; }
# ML Kit text recognition references optional language modules we do not ship;
# tell R8 to ignore them so release builds succeed.
cat > android/app/proguard-rules.pro <<'PR'
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
-keep class com.google.mlkit.** { *; }
-keep class com.google_mlkit_commons.** { *; }
-keep class com.google_mlkit_text_recognition.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_text_common.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_text_latin.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_common.** { *; }
-keep class com.google.android.gms.internal.mlkit_common.** { *; }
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
