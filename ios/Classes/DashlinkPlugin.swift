import Flutter
import UIKit

public class DashlinkPlugin: NSObject, FlutterPlugin {
    private var channel: FlutterMethodChannel?

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "ai.dashlink/sdk", binaryMessenger: registrar.messenger())
        let instance = DashlinkPlugin()
        instance.channel = channel
        registrar.addMethodCallDelegate(instance, channel: channel)
        // G3: forward SDK log lines to Dart (`onLog`). The bundled SDK delivers
        // logHandler callbacks on its own background serial queue, so a slow
        // Dart side never stalls resolve; the channel call hops to main.
        DynamicLinks.logHandler = { [weak instance] level, line in
            DispatchQueue.main.async {
                instance?.channel?.invokeMethod(
                    "onLog",
                    arguments: ["level": String(describing: level), "message": line]
                )
            }
        }
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "configure":
            let args = call.arguments as? [String: Any]
            guard let apiKey = args?["apiKey"] as? String, !apiKey.isEmpty else {
                result(FlutterError(code: "configure", message: "apiKey required", details: nil))
                return
            }
            DynamicLinks.configure(apiKey: apiKey)
            result(nil)
        case "setDynamicLinkHosts":
            let args = call.arguments as? [String: Any]
            let hosts = (args?["hosts"] as? [String]) ?? []
            DynamicLinks.shared.dynamicLinkHosts = Set(hosts.map { $0.lowercased() })
            result(nil)
        case "getDynamicLink":
            DynamicLinks.shared.performDeferredCheckIfNeeded { link, error in
                if let error {
                    result(FlutterError(code: "resolve", message: error.localizedDescription, details: nil))
                    return
                }
                result(Self.map(link))
            }
        case "handleUniversalLink":
            let args = call.arguments as? [String: Any]
            guard let raw = args?["url"] as? String, let url = URL(string: raw) else {
                result(FlutterError(code: "invalid_url", message: "url required", details: nil))
                return
            }
            DynamicLinks.shared.handleUniversalLink(url) { link, error in
                if let error {
                    result(FlutterError(code: "resolve", message: error.localizedDescription, details: nil))
                    return
                }
                result(Self.map(link))
            }
        // Diagnostics (G3).
        case "enableLogging":
            let args = call.arguments as? [String: Any]
            let name = (args?["level"] as? String) ?? "debug"
            let level: LogLevel
            switch name {
            case "none": level = .none
            case "error": level = .error
            case "info": level = .info
            default: level = .debug
            }
            DynamicLinks.enableLogging(level)
            result(nil)
        case "validateIntegration":
            DynamicLinks.shared.validateIntegration { report in
                let checks: [[String: Any?]] = report.checks.map { check in
                    [
                        "id": check.id,
                        "status": check.status.rawValue,
                        "message": check.message,
                        "fix": check.fix,
                    ]
                }
                let payload: [String: Any] = ["passed": report.passed, "checks": checks]
                DispatchQueue.main.async { result(payload) }
            }
        // Stored links (G2). The iOS SDK exposes them as the properties
        // firstLink / latestLink and the method clearStoredLinks().
        case "getFirstLink":
            result(Self.map(DynamicLinks.shared.firstLink))
        case "getLatestLink":
            result(Self.map(DynamicLinks.shared.latestLink))
        case "clearStoredLinks":
            DynamicLinks.shared.clearStoredLinks()
            result(nil)
        // Probabilistic matching opt-out. Under D4 = C the iOS SDK has no
        // probabilistic matching, so setting is a no-op and reading is false
        // (spec 7.8).
        case "setProbabilisticMatchingEnabled":
            result(nil)
        case "isProbabilisticMatchingEnabled":
            result(false)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private static func map(_ link: PendingDynamicLink?) -> [String: Any?]? {
        guard let link else { return nil }
        func nonEmpty(_ value: String?) -> String? {
            guard let value, !value.isEmpty else { return nil }
            return value
        }
        var confidence = link.matchConfidence
        if let c = confidence, !c.isFinite { confidence = nil }
        return [
            "appUrl": link.appUrl?.absoluteString,
            "destinationUrl": link.destinationUrl?.absoluteString,
            "fallbackUrl": link.fallbackUrl?.absoluteString,
            "clickId": link.clickId,
            "isDeferred": link.isDeferred,
            "matchType": link.matchType,
            "outcome": link.outcome,
            "utmSource": link.utmSource,
            "utmMedium": link.utmMedium,
            "utmCampaign": link.utmCampaign,
            "shortUrl": link.shortUrl?.absoluteString,
            "utmTerm": nonEmpty(link.utmTerm),
            "utmContent": nonEmpty(link.utmContent),
            "utmId": nonEmpty(link.utmId),
            "isFirstOpen": link.isFirstOpen,
            "deepLinkValue": nonEmpty(link.deepLinkValue),
            "params": link.params,
            "matchConfidence": confidence,
        ]
    }
}
