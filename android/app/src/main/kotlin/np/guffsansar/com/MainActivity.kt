package np.guffsansar.com

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "np.guffsansar.com/deeplink"
    private var channel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        channel?.setMethodCallHandler { call, result ->
            when (call.method) {
                // Raw intent data for the current/launch intent, if any.
                "getInitialLink" -> result.success(intent?.dataString)
                else -> result.notImplemented()
            }
        }
    }

    // singleTop + onNewIntent: deep links delivered while running.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val url = intent.dataString
        if (url != null) {
            channel?.invokeMethod("onNewIntent", url)
        }
    }
}
