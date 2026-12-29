#!/usr/bin/env bash
# Creates the Android project around the Dart code and applies Stude's Android
# settings: internet permission (release builds need it) and the focus-lock
# channel (screen pinning). Run from the app/ folder: bash tool/setup_android.sh
set -e
PKG_ORG=com.hisir
flutter create --platforms=android --project-name stude --org "$PKG_ORG" .
rm -f test/widget_test.dart
# Dumpy launcher icon (adaptive + legacy), replacing the default Flutter one.
cp -r tool/icons/res/. android/app/src/main/res/
MANIFEST=android/app/src/main/AndroidManifest.xml
if ! grep -q "android.permission.INTERNET" "$MANIFEST"; then
  sed -i 's|<application|<uses-permission android:name="android.permission.INTERNET"/>\n    <application|' "$MANIFEST"
fi
sed -i 's|android:label="[^"]*"|android:label="Stude"|' "$MANIFEST"
DIR=android/app/src/main/kotlin/${PKG_ORG//./\/}/stude
mkdir -p "$DIR"
cat > "$DIR/MainActivity.kt" <<KT
package $PKG_ORG.stude

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.PowerManager
import android.view.WindowManager
import androidx.core.content.ContextCompat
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
                        "isInteractive" -> {
                            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                            result.success(pm.isInteractive); return@setMethodCallHandler
                        }
                        "overLock" -> {
                            val on = call.argument<Boolean>("on") ?: false
                            if (Build.VERSION.SDK_INT >= 27) {
                                setShowWhenLocked(on)
                            } else if (on) {
                                window.addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED)
                            } else {
                                window.clearFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED)
                            }
                        }
                        "dim" -> {
                            val on = call.argument<Boolean>("on") ?: false
                            val lp = window.attributes
                            lp.screenBrightness = if (on) 0.08f else WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
                            window.attributes = lp
                        }
                        "service" -> {
                            val i = Intent(this, FocusService::class.java)
                            val mode = call.argument<String>("mode") ?: "run"
                            if (mode == "stop") {
                                stopService(i)
                            } else {
                                i.putExtra("mode", mode)
                                i.putExtra("title", call.argument<String>("title") ?: "Stude")
                                i.putExtra("text", call.argument<String>("text") ?: "")
                                i.putExtra("when", (call.argument<Number>("when") ?: 0).toLong())
                                i.putExtra("down", call.argument<Boolean>("down") ?: false)
                                if (Build.VERSION.SDK_INT >= 33 &&
                                    checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                                    requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 7)
                                }
                                ContextCompat.startForegroundService(this, i)
                            }
                        }
                        "install" -> {
                            val f = File(call.argument<String>("path")!!)
                            val uri = FileProvider.getUriForFile(this, packageName + ".fileprovider", f)
                            val i = Intent(Intent.ACTION_VIEW)
                            i.setDataAndType(uri, "application/vnd.android.package-archive")
                            i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(i)
                        }
                        "guardPerms", "guardUsage", "guardOverlay", "guardApps", "guardConfig" -> {
                            result.success(Guard.handle(this, call.method, call.arguments))
                            return@setMethodCallHandler
                        }
                        else -> { result.notImplemented(); return@setMethodCallHandler }
                    }
                    result.success(null)
                } catch (e: Exception) { result.error("fail", e.toString(), null) }
            }
    }
}
KT
cat > "$DIR/FocusService.kt" <<KT
package $PKG_ORG.stude

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import androidx.core.app.NotificationCompat

/** Keeps the study timer alive with the screen off. It only shows a notification. */
class FocusService : Service() {
    companion object {
        @Volatile var running = false
    }

    private val handler = Handler(Looper.getMainLooper())
    private val quit = Runnable {
        stopForeground(true)
        stopSelf()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        running = true
        handler.removeCallbacks(quit)
        val mode = intent?.getStringExtra("mode") ?: "run"
        val channel = "stude_focus"
        if (Build.VERSION.SDK_INT >= 26) {
            val nm = getSystemService(NotificationManager::class.java)
            nm.createNotificationChannel(
                NotificationChannel(channel, "Study timer", NotificationManager.IMPORTANCE_LOW)
            )
        }
        val open = PendingIntent.getActivity(
            this, 0,
            Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val b = NotificationCompat.Builder(this, channel)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(intent?.getStringExtra("title") ?: "Stude")
            .setContentText(intent?.getStringExtra("text") ?: "")
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(open)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
        if (mode == "run") {
            val w = intent?.getLongExtra("when", 0L) ?: 0L
            if (w > 0L) {
                b.setShowWhen(true).setWhen(w).setUsesChronometer(true)
                if (intent?.getBooleanExtra("down", false) == true && Build.VERSION.SDK_INT >= 24) {
                    b.setChronometerCountDown(true)
                }
            }
        } else if (mode == "away") {
            // The student left the app: give up after two minutes.
            handler.postDelayed(quit, 120000L)
        }
        val n = b.build()
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(1, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(1, n)
        }
        try { if (!GuardService.running) Guard.sync(this) } catch (e: Exception) {}
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        running = false
        handler.removeCallbacks(quit)
        super.onDestroy()
    }
}
KT
sed "s/__PKG__/$PKG_ORG.stude/" "$(dirname "$0")/android/Guard.kt" > "$DIR/Guard.kt"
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
for perm in FOREGROUND_SERVICE FOREGROUND_SERVICE_SPECIAL_USE POST_NOTIFICATIONS PACKAGE_USAGE_STATS SYSTEM_ALERT_WINDOW; do
  if ! grep -q "android.permission.$perm\"" "$MANIFEST"; then
    sed -i "s|<application|<uses-permission android:name=\"android.permission.$perm\"/>\n    <application|" "$MANIFEST"
  fi
done
if ! grep -q "FocusService" "$MANIFEST"; then
  sed -i 's|</application>|<service android:name=".FocusService" android:exported="false" android:foregroundServiceType="specialUse"><property android:name="android.app.PROPERTY_SPECIAL_USE_FGS_SUBTYPE" android:value="study_timer"/></service>\n    </application>|' "$MANIFEST"
fi
if ! grep -q "GuardService" "$MANIFEST"; then
  sed -i 's|</application>|<service android:name=".GuardService" android:exported="false" android:foregroundServiceType="specialUse"><property android:name="android.app.PROPERTY_SPECIAL_USE_FGS_SUBTYPE" android:value="app_blocker"/></service>\n    </application>|' "$MANIFEST"
fi
# let the guard list the apps that have a launcher icon (without the broad QUERY_ALL_PACKAGES permission)
if ! grep -q 'category.LAUNCHER"/></intent>' "$MANIFEST"; then
  Q='<intent><action android:name="android.intent.action.MAIN"/><category android:name="android.intent.category.LAUNCHER"/></intent>'
  if grep -q "<queries>" "$MANIFEST"; then
    sed -i "s|<queries>|<queries>$Q|" "$MANIFEST"
  else
    sed -i "s|<application|<queries>$Q</queries>\n    <application|" "$MANIFEST"
  fi
fi
grep -q "FocusService" "$MANIFEST" || { echo "service patch failed"; exit 1; }
grep -q "GuardService" "$MANIFEST" || { echo "guard service patch failed"; exit 1; }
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
-keep class com.google_mlkit_document_scanner.** { *; }
-dontwarn com.google.mlkit.vision.documentscanner.**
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
