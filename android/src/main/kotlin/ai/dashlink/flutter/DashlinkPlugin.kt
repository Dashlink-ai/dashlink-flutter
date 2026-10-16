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

    override fun onAttachedToEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, "ai.dashlink/sdk")
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val act = activity
        if (act == null) {
            result.error("no_activity", "Dashlink requires an Activity", null)
            return
        }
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
