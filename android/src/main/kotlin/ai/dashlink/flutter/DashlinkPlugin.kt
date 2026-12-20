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
import java.lang.reflect.InvocationTargetException

/**
 * Forwards to [ai.dashlink.sdk.Dashlink]. Add the native Android SDK as a
 * dependency of the host app (Maven ai.dashlink:dashlink-android).
 *
 * Methods added in 1.1.0 (getFirstLink, getLatestLink, clearStoredLinks,
 * setProbabilisticMatchingEnabled, isProbabilisticMatchingEnabled) and the
 * new payload fields are reached by reflection, so an app that still resolves
 * native 1.0.x never hits [NoSuchMethodError]: the new methods reject with
 * [ERROR_NATIVE_TOO_OLD], and the existing methods return the new fields as
 * null / false / empty.
 */
class DashlinkPlugin : FlutterPlugin, MethodChannel.MethodCallHandler, ActivityAware {
    private lateinit var channel: MethodChannel
    private var activity: Activity? = null
    private var appContext: android.content.Context? = null
    private var hosts: List<String> = emptyList()
    private var diagnostics: DashlinkDiagnosticsBridge? = null
    private var createLink: DashlinkCreateLinkBridge? = null

    override fun onAttachedToEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, "ai.dashlink/sdk")
        channel.setMethodCallHandler(this)
        appContext = binding.applicationContext
        diagnostics = DashlinkDiagnosticsBridge(
            channel = channel,
            contextProvider = { appContext ?: activity },
            applyHosts = { ctx -> applyHosts(ctx) },
        )
        createLink = DashlinkCreateLinkBridge(
            contextProvider = { appContext ?: activity },
            applyHosts = { ctx -> applyHosts(ctx) },
        )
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
        if (diagnostics?.handles(call.method) == true) {
            diagnostics?.handle(call, result)
            return
        }
        if (createLink?.handles(call.method) == true) {
            createLink?.handle(call, result)
            return
        }
        if (call.method == "setDynamicLinkHosts") {
            val raw = call.argument<List<String>>("hosts")
            hosts = raw ?: emptyList()
            applyHosts()
            result.success(null)
            return
        }
        if (call.method in NEW_METHODS) {
            handleNewMethod(call, result)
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

    /**
     * New 1.1.0 methods do not need an Activity: stored links and the opt-out
     * live in the native SDK's application-level storage.
     */
    private fun handleNewMethod(call: MethodCall, result: MethodChannel.Result) {
        val ctx = appContext ?: activity
        if (ctx == null) {
            result.error("no_context", "Dashlink needs an application context", null)
            return
        }
        val methodName = call.method
        try {
            when (methodName) {
                "setProbabilisticMatchingEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled")
                    if (enabled == null) {
                        result.error("invalid_argument", "enabled (bool) required", null)
                        return
                    }
                    // Static (context, enabled) overload persists immediately,
                    // even before configure.
                    val ctxClass = android.content.Context::class.java
                    val boolClass = Boolean::class.javaPrimitiveType!!
                    if (!NativeBridge.hasStaticMethod("setProbabilisticMatchingEnabled", ctxClass, boolClass)) {
                        result.error(ERROR_NATIVE_TOO_OLD, tooOldMessage(methodName), NativeBridge.nativeVersion())
                        return
                    }
                    NativeBridge.callStatic("setProbabilisticMatchingEnabled", arrayOf(ctxClass, boolClass), ctx.applicationContext, enabled)
                    result.success(null)
                }
                else -> {
                    applyHosts(ctx)
                    val sdk = Dashlink.getInstance(ctx)
                    if (!NativeBridge.hasInstanceMethod(sdk, methodName)) {
                        result.error(ERROR_NATIVE_TOO_OLD, tooOldMessage(methodName), NativeBridge.nativeVersion())
                        return
                    }
                    when (methodName) {
                        "getFirstLink", "getLatestLink" -> {
                            val pending = NativeBridge.callInstance(sdk, methodName) as? PendingDynamicLink
                            result.success(pending.toMap())
                        }
                        "clearStoredLinks" -> {
                            NativeBridge.callInstance(sdk, methodName)
                            result.success(null)
                        }
                        "isProbabilisticMatchingEnabled" -> {
                            result.success(NativeBridge.callInstance(sdk, methodName) as? Boolean ?: false)
                        }
                        else -> result.notImplemented()
                    }
                }
            }
        } catch (e: InvocationTargetException) {
            val cause = e.targetException ?: e
            result.error(errorCodeFor(methodName), cause.message, null)
        } catch (e: LinkageError) {
            result.error(ERROR_NATIVE_TOO_OLD, tooOldMessage(methodName), NativeBridge.nativeVersion())
        } catch (e: Exception) {
            result.error(errorCodeFor(methodName), e.message, null)
        }
    }

    private fun errorCodeFor(methodName: String): String =
        if (methodName.endsWith("ProbabilisticMatchingEnabled")) "probabilistic_matching" else "stored_links"

    private fun tooOldMessage(methodName: String): String =
        "Dashlink.$methodName needs native dashlink-android 1.1.0 or newer (found " + (NativeBridge.nativeVersion() ?: "unknown") + ")"

    override fun onDetachedFromEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        diagnostics = null
        createLink = null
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

    companion object {
        internal const val ERROR_NATIVE_TOO_OLD = "native_version_too_old"
        private val NEW_METHODS = setOf(
            "getFirstLink",
            "getLatestLink",
            "clearStoredLinks",
            "setProbabilisticMatchingEnabled",
            "isProbabilisticMatchingEnabled",
        )
    }
}

/**
 * Reflection access to native SDK members added in 1.1.0. Lookups are cached.
 * A missing member means the loaded native SDK predates 1.1.0.
 */
internal object NativeBridge {
    private val instanceMethods = HashMap<String, java.lang.reflect.Method?>()

    fun nativeVersion(): String? = try {
        Dashlink.SDK_VERSION
    } catch (_: Throwable) {
        null
    }

    @Synchronized
    private fun instanceMethod(target: Any, name: String): java.lang.reflect.Method? {
        if (instanceMethods.containsKey(name)) return instanceMethods[name]
        val m = try {
            target.javaClass.getMethod(name).apply { isAccessible = true }
        } catch (_: NoSuchMethodException) {
            null
        }
        instanceMethods[name] = m
        return m
    }

    fun hasInstanceMethod(target: Any, name: String): Boolean = instanceMethod(target, name) != null

    fun callInstance(target: Any, name: String): Any? {
        val m = instanceMethod(target, name) ?: throw NoSuchMethodException(name)
        return m.invoke(target)
    }

    fun hasStaticMethod(name: String, vararg params: Class<*>): Boolean = try {
        Dashlink::class.java.getMethod(name, *params)
        true
    } catch (_: NoSuchMethodException) {
        false
    }

    fun callStatic(name: String, params: Array<Class<*>>, vararg args: Any?): Any? =
        Dashlink::class.java.getMethod(name, *params).invoke(null, *args)

    /** Reads a Kotlin property getter reflectively; null when the getter does not exist. */
    fun readProperty(target: Any, getter: String): Any? = try {
        target.javaClass.getMethod(getter).invoke(target)
    } catch (_: NoSuchMethodException) {
        null
    } catch (_: LinkageError) {
        null
    } catch (_: InvocationTargetException) {
        null
    }
}

private fun nonEmpty(v: Any?): String? = (v as? String)?.ifEmpty { null }

private fun PendingDynamicLink?.toMap(): Map<String, Any?>? {
    val p = this ?: return null
    val params = LinkedHashMap<String, String>()
    (NativeBridge.readProperty(p, "getParams") as? Map<*, *>)?.forEach { (k, v) ->
        if (k is String && v is String) params[k] = v
    }
    val confidence = (NativeBridge.readProperty(p, "getMatchConfidence") as? Number)?.toDouble()
        ?.takeIf { !it.isNaN() && !it.isInfinite() }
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
        "utmTerm" to nonEmpty(NativeBridge.readProperty(p, "getUtmTerm")),
        "utmContent" to nonEmpty(NativeBridge.readProperty(p, "getUtmContent")),
        "utmId" to nonEmpty(NativeBridge.readProperty(p, "getUtmId")),
        "isFirstOpen" to (NativeBridge.readProperty(p, "isFirstOpen") as? Boolean ?: false),
        "deepLinkValue" to nonEmpty(NativeBridge.readProperty(p, "getDeepLinkValue")),
        "params" to params,
        "matchConfidence" to confidence,
    )
}
