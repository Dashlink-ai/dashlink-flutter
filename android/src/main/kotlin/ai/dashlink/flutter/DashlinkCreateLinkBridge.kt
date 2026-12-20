package ai.dashlink.flutter

import android.content.Context
import android.os.Handler
import android.os.Looper
import ai.dashlink.sdk.Dashlink
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.lang.reflect.InvocationHandler
import java.lang.reflect.InvocationTargetException
import java.lang.reflect.Proxy

/**
 * G4 in-app link creation bridge (createLink, setApiBaseUrl).
 *
 * The plugin compiles against the published native dashlink-android 1.1.0,
 * which does not declare the G4 createLink API yet. Every G4 member is
 * therefore reached by reflection, the same pattern
 * [DashlinkDiagnosticsBridge] uses for G3. When the loaded native SDK has no
 * G4 API (capability check fails) or a [LinkageError] is thrown, the call
 * fails cleanly with [DashlinkPlugin.ERROR_NATIVE_TOO_OLD]; nothing throws
 * NoSuchMethodError or NoClassDefFoundError.
 *
 * Expected native G4 shape (spec v3.1 section 6, Android):
 * `Dashlink.createLink(options: CreateLinkOptions): DashlinkTask<CreatedLink>`
 * and `Dashlink.setApiBaseUrl(url: String)`, with failures delivered as a
 * DashlinkException carrying `code` (and `retryAfterSeconds` for
 * rate_limited).
 */
internal class DashlinkCreateLinkBridge(
    private val contextProvider: () -> Context?,
    private val applyHosts: (Context) -> Unit,
) {
    private val main = Handler(Looper.getMainLooper())

    fun handles(method: String): Boolean = method in METHODS

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        if (!isAvailable()) {
            tooOld(call.method, result)
            return
        }
        try {
            when (call.method) {
                "createLink" -> createLink(call, result)
                "setApiBaseUrl" -> setApiBaseUrl(call, result)
                else -> result.notImplemented()
            }
        } catch (e: InvocationTargetException) {
            val cause = e.targetException ?: e
            if (cause is LinkageError) tooOld(call.method, result) else fail(result, cause)
        } catch (e: LinkageError) {
            tooOld(call.method, result)
        } catch (e: Exception) {
            fail(result, e)
        }
    }

    private fun tooOld(method: String, result: MethodChannel.Result) {
        result.error(
            DashlinkPlugin.ERROR_NATIVE_TOO_OLD,
            "Dashlink." + method + " needs a native dashlink-android build that includes the G4 createLink API " +
                "(loaded native version " + (NativeBridge.nativeVersion() ?: "unknown") + ")",
            NativeBridge.nativeVersion(),
        )
    }

    private fun setApiBaseUrl(call: MethodCall, result: MethodChannel.Result) {
        val url = call.argument<String>("url")
        if (url.isNullOrBlank()) {
            result.error("invalid_argument", "setApiBaseUrl needs an absolute http(s) URL", null)
            return
        }
        Dashlink::class.java.getMethod("setApiBaseUrl", String::class.java).invoke(null, url)
        result.success(null)
    }

    private fun createLink(call: MethodCall, result: MethodChannel.Result) {
        val ctx = contextProvider()
        if (ctx == null) {
            result.error("no_context", "Dashlink needs an application context", null)
            return
        }
        // destinationUrl is optional: an omitted or blank value is passed as ""
        // and the native SDK leaves destination_url out of the request, so the
        // template's destination applies (spec v3.1 section 6 req 3(a)).
        val destination = call.argument<String>("destinationUrl") ?: ""
        applyHosts(ctx)
        val options = buildOptions(call, destination)
        val sdk = Dashlink.getInstance(ctx)
        val task = sdk.javaClass.getMethod("createLink", optionsClass()).invoke(sdk, options)
            ?: run {
                result.error("api_error", "createLink returned no task", null)
                return
            }
        val function1 = Class.forName("kotlin.jvm.functions.Function1")
        val replied = java.util.concurrent.atomic.AtomicBoolean(false)
        val onSuccess = proxy(function1) { args ->
            if (replied.compareAndSet(false, true)) {
                val link = createdToMap(args?.getOrNull(0))
                main.post { result.success(link) }
            }
            Unit
        }
        val onFailure = proxy(function1) { args ->
            if (replied.compareAndSet(false, true)) {
                val e = args?.getOrNull(0) as? Throwable
                main.post { fail(result, e) }
            }
            Unit
        }
        task.javaClass.getMethod("addOnSuccessListener", function1).invoke(task, onSuccess)
        task.javaClass.getMethod("addOnFailureListener", function1).invoke(task, onFailure)
    }

    /**
     * Builds the native CreateLinkOptions. Uses the constructor whose
     * parameters are all non-synthetic and fills it positionally by matching
     * the Kotlin parameter names is not possible at runtime, so the spec
     * order is used: destinationUrl, templateId, deepLinkValue, params,
     * utmSource, utmMedium, utmCampaign, utmTerm, utmContent, backHalf,
     * title, dedupeKey, expiresInSeconds.
     */
    private fun buildOptions(call: MethodCall, destination: String): Any {
        val cls = optionsClass()
        val params = LinkedHashMap<String, String>()
        (call.argument<Map<*, *>>("params"))?.forEach { (k, v) ->
            if (k is String && v is String) params[k] = v
        }
        val utm = call.argument<Map<*, *>>("utm") ?: emptyMap<Any, Any>()
        fun u(key: String): String? = (utm[key] as? String)?.ifEmpty { null }
        val expires = (call.argument<Any>("expiresInSeconds") as? Number)?.toLong()
        val values = listOf<Any?>(
            destination,
            call.argument<String>("templateId"),
            call.argument<String>("deepLinkValue"),
            params,
            u("source"), u("medium"), u("campaign"), u("term"), u("content"),
            call.argument<String>("backHalf"),
            call.argument<String>("title"),
            call.argument<String>("dedupeKey"),
            expires,
        )
        val ctor = cls.declaredConstructors
            .filter { c -> c.parameterTypes.none { it.name == "kotlin.jvm.internal.DefaultConstructorMarker" } }
            .maxByOrNull { it.parameterTypes.size }
            ?: throw NoSuchMethodException("CreateLinkOptions constructor")
        ctor.isAccessible = true
        val types = ctor.parameterTypes
        val args = arrayOfNulls<Any>(types.size)
        for (i in types.indices) {
            if (i < values.size) {
                args[i] = values[i]
            } else if (types[i] == Integer.TYPE) {
                args[i] = 0
            }
        }
        // params is non-null in the native model; never pass null for a Map.
        return ctor.newInstance(*args)
    }

    private fun createdToMap(link: Any?): Map<String, Any?> {
        if (link == null) return mapOf("url" to "", "backHalf" to "", "domain" to "", "reused" to false)
        val url = NativeBridge.readProperty(link, "getUrl")
        return mapOf(
            "url" to (url?.toString() ?: ""),
            "backHalf" to (NativeBridge.readProperty(link, "getBackHalf") as? String ?: ""),
            "domain" to (NativeBridge.readProperty(link, "getDomain") as? String ?: ""),
            "reused" to (NativeBridge.readProperty(link, "getReused") as? Boolean ?: false),
        )
    }

    /** Maps a native failure to the Flutter error codes in spec v3.1 section 6. */
    private fun fail(result: MethodChannel.Result, error: Throwable?) {
        if (error is LinkageError) {
            result.error(DashlinkPlugin.ERROR_NATIVE_TOO_OLD, error.message, null)
            return
        }
        val serverCode = (error?.let { NativeBridge.readProperty(it, "getCode") } as? String)
            ?: (error?.let { NativeBridge.readProperty(it, "getErrorCode") } as? String)
        val retryAfter = error?.let {
            (NativeBridge.readProperty(it, "getRetryAfterSeconds") as? Number)?.toInt()
        }
        val status = error?.let {
            (NativeBridge.readProperty(it, "getStatusCode") as? Number)?.toInt()
                ?: (NativeBridge.readProperty(it, "getHttpStatus") as? Number)?.toInt()
        }
        val code = flutterCode(serverCode, status, error)
        val details = HashMap<String, Any?>()
        if (serverCode != null) details["serverCode"] = serverCode
        if (status != null) details["statusCode"] = status
        if (retryAfter != null && code == "rate_limited") details["retryAfterSeconds"] = retryAfter
        result.error(code, error?.message ?: "createLink failed", if (details.isEmpty()) null else details)
    }

    private fun flutterCode(serverCode: String?, status: Int?, error: Throwable?): String {
        when (serverCode) {
            "unauthorized", "scope_missing", "sdk_create_disabled", "key_owner_invalid",
            "quota_exceeded", "invalid_destination", "domain_not_allowed", "allow_list_empty",
            "template_not_found", "back_half_taken", "network", "native_version_too_old",
            -> return serverCode
            "rate_limited", "daily_cap_exceeded" -> return "rate_limited"
        }
        if (serverCode != null) return "api_error"
        when (status) {
            401 -> return "unauthorized"
            402 -> return "quota_exceeded"
            429 -> return "rate_limited"
        }
        val name = error?.javaClass?.simpleName ?: ""
        if (error is java.io.IOException || name.contains("Network", ignoreCase = true)) return "network"
        return "api_error"
    }

    private fun proxy(iface: Class<*>, block: (Array<Any?>?) -> Any?): Any =
        Proxy.newProxyInstance(iface.classLoader, arrayOf(iface), InvocationHandler { self, method, args ->
            when (method.name) {
                "invoke" -> try {
                    block(args)
                } catch (_: Throwable) {
                    Unit
                }
                "toString" -> "DashlinkFlutterProxy"
                "hashCode" -> System.identityHashCode(self)
                "equals" -> self === args?.getOrNull(0)
                else -> null
            }
        })

    companion object {
        private val METHODS = setOf("createLink", "setApiBaseUrl")

        private fun optionsClass(): Class<*> = Class.forName("ai.dashlink.sdk.CreateLinkOptions")

        fun isAvailable(): Boolean = try {
            val options = optionsClass()
            Class.forName("ai.dashlink.sdk.CreatedLink")
            Dashlink::class.java.getMethod("createLink", options)
            Dashlink::class.java.getMethod("setApiBaseUrl", String::class.java)
            true
        } catch (_: Throwable) {
            false
        }
    }
}
