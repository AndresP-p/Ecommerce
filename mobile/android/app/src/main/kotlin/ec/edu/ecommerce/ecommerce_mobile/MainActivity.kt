package ec.edu.ecommerce.ecommerce_mobile

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ec.edu.ecommerce/releases")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "versionCode" -> {
                        @Suppress("DEPRECATION")
                        val info = packageManager.getPackageInfo(packageName, 0)
                        @Suppress("DEPRECATION")
                        result.success(if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong())
                    }
                    "openDownload" -> {
                        val uri = (call.arguments as? String)?.let(Uri::parse)
                        if (uri?.scheme != "https" || uri.encodedAuthority != "github.com") {
                            result.error("invalid_download", "Invalid download URL", null)
                        } else {
                            try {
                                startActivity(Intent(Intent.ACTION_VIEW, uri))
                                result.success(null)
                            } catch (_: ActivityNotFoundException) {
                                result.error("browser_missing", "No browser available", null)
                            }
                        }
                    }
                    "openPayment" -> {
                        val uri = (call.arguments as? String)?.let(Uri::parse)
                        if (uri?.scheme != "https" || uri.encodedAuthority != "checkout.stripe.com") {
                            result.error("invalid_payment", "Invalid payment URL", null)
                        } else {
                            try {
                                startActivity(Intent(Intent.ACTION_VIEW, uri))
                                result.success(null)
                            } catch (_: ActivityNotFoundException) {
                                result.error("browser_missing", "No browser available", null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
