package ai.dashlink.flutter

import android.app.Activity
import android.content.Intent
import androidx.annotation.NonNull
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import ai.dashlink.sdk.Dashlink
import ai.dashlink.sdk.PendingDynamicLink

/**
 * Forwards to [ai.dashlink.sdk.Dashlink]. Add the native Android SDK as a
 * dependency of the host app (Maven `ai.dashlink:dashlink-android:1.0.0`).
 */
class DashlinkPlugin : FlutterPlugin, MethodChannel.MethodCallHandler, ActivityAware {
    private lateinit var channel: MethodChannel
    private var activity: Activity? = null
    private var appContext: android.content.Context? = null
    private var hosts: List<String> = emptyList()

    override fun onAttachedToEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, "ai.dashlink/sdk")
        channel.setMethodCallHandler(this)
        appContext = binding.applicationContext
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "configure") {
            val apiKey = call.argument<String>("apiKey")
            val ctx = appContext ?: activity
            if (ctx == null) {
                result.error("no_context", "Dashlink.configure needs an application context", null)
                return
            }
            try {
                Dashlink.configure(ctx, apiKey ?: "")
                applyHosts(ctx)
                result.success(null)
            } catch (e: Exception) {
                result.error("configure", e.message, null)
            }
            return
        }
        if (call.method == "setDynamicLinkHosts") {
            val raw = call.argument<List<String>>("hosts")
            hosts = raw ?: emptyList()
            applyHosts()
            result.success(null)
            return
        }
        val act = activity
        if (act == null) {
            result.error("no_activity", "Dashlink requires an Activity", null)
            return
        }
        applyHosts(act)
        val sdk = Dashlink.getInstance(act)
        when (call.method) {
            "getDynamicLink" -> {
                sdk.getDynamicLink(act.intent)
                    .addOnSuccessListener { pending -> result.success(pending.toMap()) }
                    .addOnFailureListener { e -> result.error("resolve", e.message, null) }
            }
            "handleUniversalLink" -> {
                val url = call.argument<String>("url")
                val intent = Intent(Intent.ACTION_VIEW).apply {
                    if (!url.isNullOrBlank()) data = android.net.Uri.parse(url)
                }
                sdk.getDynamicLink(intent)
                    .addOnSuccessListener { pending -> result.success(pending.toMap()) }
                    .addOnFailureListener { e -> result.error("resolve", e.message, null) }
            }
            else -> result.notImplemented()
        }
    }

    override fun onDetachedFromEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activity = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    override fun onDetachedFromActivity() {
        activity = null
    }

    private fun applyHosts(context: android.content.Context? = appContext ?: activity) {
        val ctx = context ?: return
        try {
            Dashlink.getInstance(ctx).setDynamicLinkHosts(hosts)
        } catch (_: Exception) {
            // configure has not run yet; the next resolve applies the stored list.
        }
    }
}

private fun PendingDynamicLink?.toMap(): Map<String, Any?>? {
    val p = this ?: return null
    return mapOf(
        "appUrl" to p.appUrl,
        "destinationUrl" to p.destinationUrl,
        "fallbackUrl" to p.fallbackUrl,
        "clickId" to p.clickId,
        "isDeferred" to p.isDeferred,
        "matchType" to p.matchType,
        "outcome" to p.outcome,
        "utmSource" to p.utmSource,
        "utmMedium" to p.utmMedium,
        "utmCampaign" to p.utmCampaign,
        "shortUrl" to p.shortUrl,
    )
}
