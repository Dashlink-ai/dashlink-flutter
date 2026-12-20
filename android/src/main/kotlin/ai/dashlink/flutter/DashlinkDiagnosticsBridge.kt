package ai.dashlink.flutter

import android.content.Context
import android.os.Handler
import android.os.Looper
import ai.dashlink.sdk.Dashlink
import io.flutter.plugin.common.MethodChannel
import java.lang.reflect.InvocationHandler
import java.lang.reflect.InvocationTargetException
import java.lang.reflect.Proxy

/**
 * G3 diagnostics bridge (enableLogging, log forwarding, validateIntegration).
 *
 * The plugin compiles against the published native dashlink-android 1.1.0,
 * which does not declare the G3 diagnostics API yet. Every G3 member is
 * therefore reached by reflection, the same pattern Phase 1 uses for the
 * 1.1.0 stored-link methods. When the loaded native SDK has no G3 API the
 * call fails cleanly with [ERROR_UNAVAILABLE]; nothing throws
 * NoSuchMethodError or NoClassDefFoundError.
 */
internal class DashlinkDiagnosticsBridge(
    private val channel: MethodChannel,
    private val contextProvider: () -> Context?,
    private val applyHosts: (Context) -> Unit,
) {
    private val main = Handler(Looper.getMainLooper())

    fun handles(method: String): Boolean = method in METHODS

    fun handle(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        if (!isAvailable()) {
            result.error(
                ERROR_UNAVAILABLE,
                "Dashlink.${call.method} needs a native dashlink-android build that includes the G3 diagnostics API " +
                    "(loaded native version " + (NativeBridge.nativeVersion() ?: "unknown") + ")",
                NativeBridge.nativeVersion(),
            )
            return
        }
        try {
            when (call.method) {
                "enableLogging" -> {
                    val level = (call.argument<String>("level") ?: "debug").uppercase()
                    val enumClass = logLevelClass()
                    val constant = try {
                        java.lang.Enum.valueOf(enumClass.asSubclass(Enum::class.java), level)
                    } catch (_: IllegalArgumentException) {
                        java.lang.Enum.valueOf(enumClass.asSubclass(Enum::class.java), "DEBUG")
                    }
                    Dashlink::class.java.getMethod("enableLogging", enumClass).invoke(null, constant)
                    installLogForwarder()
                    result.success(null)
                }
                "validateIntegration" -> validate(result)
                else -> result.notImplemented()
            }
        } catch (e: InvocationTargetException) {
            val cause = e.targetException ?: e
            result.error("diagnostics", cause.message, null)
        } catch (e: LinkageError) {
            result.error(ERROR_UNAVAILABLE, e.message, null)
        } catch (e: Exception) {
            result.error("diagnostics", e.message, null)
        }
    }

    private fun validate(result: MethodChannel.Result) {
        val ctx = contextProvider()
        if (ctx == null) {
            result.error("no_context", "Dashlink needs an application context", null)
            return
        }
        applyHosts(ctx)
        val sdk = Dashlink.getInstance(ctx)
        val task = sdk.javaClass.getMethod("validateIntegration").invoke(sdk)
            ?: run {
                result.error("diagnostics", "validateIntegration returned no task", null)
                return
            }
        val function1 = Class.forName("kotlin.jvm.functions.Function1")
        val replied = java.util.concurrent.atomic.AtomicBoolean(false)
        val onSuccess = proxy(function1) { args ->
            if (replied.compareAndSet(false, true)) {
                val report = reportToMap(args?.getOrNull(0))
                main.post { result.success(report) }
            }
            Unit
        }
        val onFailure = proxy(function1) { args ->
            if (replied.compareAndSet(false, true)) {
                val e = args?.getOrNull(0) as? Throwable
                main.post { result.error("validate", e?.message ?: "validation failed", null) }
            }
            Unit
        }
        task.javaClass.getMethod("addOnSuccessListener", function1).invoke(task, onSuccess)
        task.javaClass.getMethod("addOnFailureListener", function1).invoke(task, onFailure)
    }

    private fun reportToMap(report: Any?): Map<String, Any?> {
        if (report == null) return mapOf("passed" to false, "checks" to emptyList<Any>())
        val checksRaw = NativeBridge.readProperty(report, "getChecks") as? List<*> ?: emptyList<Any>()
        val checks = checksRaw.mapNotNull { c ->
            c ?: return@mapNotNull null
            mapOf(
                "id" to (NativeBridge.readProperty(c, "getId") as? String ?: ""),
                "status" to (NativeBridge.readProperty(c, "getStatus")?.toString() ?: "INFO"),
                "message" to (NativeBridge.readProperty(c, "getMessage") as? String ?: ""),
                "fix" to (NativeBridge.readProperty(c, "getFix") as? String),
            )
        }
        val passed = (NativeBridge.readProperty(report, "getPassed") as? Boolean)
            ?: checks.none { it["status"] == "FAIL" }
        return mapOf("passed" to passed, "checks" to checks)
    }

    /** Forwards native log lines to Dart as `onLog`. Native already masks keys. */
    private fun installLogForwarder() {
        if (forwarderInstalled) return
        val function2 = Class.forName("kotlin.jvm.functions.Function2")
        val handler = proxy(function2) { args ->
            val level = args?.getOrNull(0)?.toString()?.lowercase() ?: "debug"
            val message = args?.getOrNull(1)?.toString() ?: ""
            main.post {
                try {
                    channel.invokeMethod("onLog", mapOf("level" to level, "message" to message))
                } catch (_: Throwable) {
                    // Engine detached; never affect the SDK.
                }
            }
            Unit
        }
        Dashlink::class.java.getMethod("setLogHandler", function2).invoke(null, handler)
        forwarderInstalled = true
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
        const val ERROR_UNAVAILABLE = "diagnostics_unavailable"
        private val METHODS = setOf("enableLogging", "validateIntegration")

        @Volatile
        private var forwarderInstalled = false

        private fun logLevelClass(): Class<*> = Class.forName("ai.dashlink.sdk.LogLevel")

        fun isAvailable(): Boolean = try {
            val level = logLevelClass()
            Dashlink::class.java.getMethod("enableLogging", level)
            Dashlink::class.java.getMethod("validateIntegration")
            true
        } catch (_: Throwable) {
            false
        }
    }
}
