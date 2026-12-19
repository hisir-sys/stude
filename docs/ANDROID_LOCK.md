# Android focus lock

`app/tool/setup_android.sh` does all of this for you (CI uses it). By hand: after `flutter create --platforms=android .` inside `app/`, replace
`android/app/src/main/kotlin/<your/package>/MainActivity.kt` with:

```kotlin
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
```

Screen pinning shows a one-time system prompt, and Android always lets the user
exit with the pin gesture. That is by design; the app also blocks back and
counts time away as a distraction.
