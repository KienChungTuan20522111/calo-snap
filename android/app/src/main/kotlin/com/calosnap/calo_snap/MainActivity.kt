package com.calosnap.calo_snap

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var pendingWidgetAction: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        captureWidgetIntent(intent, notifyFlutter = false)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        captureWidgetIntent(intent, notifyFlutter = true)
    }

    private fun captureWidgetIntent(intent: Intent?, notifyFlutter: Boolean) {
        val action = when (intent?.action) {
            CaloSnapWidgetProvider.ACTION_QUICK_SNAP -> "quick_snap"
            CaloSnapWidgetProvider.ACTION_QUICK_DESCRIBE -> "quick_describe"
            CaloSnapWidgetProvider.ACTION_OPEN_TODAY -> "open_today"
            else -> null
        } ?: return

        // Clear the action so configuration changes / camera activity returns never re-fire it.
        intent?.action = Intent.ACTION_MAIN
        if (notifyFlutter && channel != null) {
            channel?.invokeMethod("onWidgetAction", action)
        } else {
            pendingWidgetAction = action
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.calosnap/app_info")
        channel = ch
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "getSigningInfo" -> {
                    result.success(
                        mapOf(
                            "packageName" to applicationContext.packageName,
                            "sha1" to readSha1(),
                        )
                    )
                }

                "consumeWidgetAction" -> {
                    val act = pendingWidgetAction
                    pendingWidgetAction = null
                    result.success(act)
                }

                "updateWidget" -> {
                    val args = call.arguments as? Map<*, *>
                    if (args != null) {
                        val prefs = applicationContext.getSharedPreferences(
                            CaloSnapWidgetProvider.PREFS_NAME,
                            Context.MODE_PRIVATE
                        )
                        prefs.edit()
                            .putString("date", args["date"]?.toString() ?: "")
                            .putString("lang", args["lang"]?.toString() ?: "vi")
                            .putInt("eaten", (args["eaten"] as? Number)?.toInt() ?: 0)
                            .putInt("goal", (args["goal"] as? Number)?.toInt() ?: 2000)
                            .putInt("protein", (args["protein"] as? Number)?.toInt() ?: 0)
                            .putInt("carbs", (args["carbs"] as? Number)?.toInt() ?: 0)
                            .putInt("fat", (args["fat"] as? Number)?.toInt() ?: 0)
                            .apply()
                        CaloSnapWidgetProvider.refreshAll(applicationContext)
                    }
                    result.success(true)
                }

                "pinWidget" -> {
                    val pinned = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        val mgr = AppWidgetManager.getInstance(applicationContext)
                        if (mgr.isRequestPinAppWidgetSupported) {
                            val provider = ComponentName(
                                applicationContext,
                                CaloSnapWidgetProvider::class.java
                            )
                            mgr.requestPinAppWidget(provider, null, null)
                        } else {
                            false
                        }
                    } else {
                        false
                    }
                    result.success(pinned)
                }

                else -> result.notImplemented()
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun readSha1(): String {
        return try {
            val bytes: ByteArray? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                val info = packageManager.getPackageInfo(
                    packageName,
                    PackageManager.GET_SIGNING_CERTIFICATES
                )
                val signingInfo = info.signingInfo
                val sigs = if (signingInfo?.hasMultipleSigners() == true) {
                    signingInfo.apkContentsSigners
                } else {
                    signingInfo?.signingCertificateHistory
                }
                sigs?.firstOrNull()?.toByteArray()
            } else {
                val info = packageManager.getPackageInfo(
                    packageName,
                    PackageManager.GET_SIGNATURES
                )
                info.signatures?.firstOrNull()?.toByteArray()
            }
            if (bytes == null) return ""
            val digest = MessageDigest.getInstance("SHA-1").digest(bytes)
            digest.joinToString(":") { "%02X".format(it) }
        } catch (_: Exception) {
            ""
        }
    }
}
