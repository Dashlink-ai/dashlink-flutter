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
        // In-app link creation (G4).
        case "createLink":
            let args = (call.arguments as? [String: Any]) ?? [:]
            // destinationUrl is optional: when omitted or blank, nil is passed so
            // destination_url is left out of the request and the template's
            // destination applies. A non-blank value that is not a URL is rejected.
            let destination = ((args["destinationUrl"] as? String) ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            var destinationUrl: URL? = nil
            if !destination.isEmpty {
                guard let parsed = URL(string: destination) else {
                    result(FlutterError(
                        code: "invalid_destination",
                        message: "destinationUrl is not a valid URL",
                        details: ["serverCode": "invalid_destination"]
                    ))
                    return
                }
                destinationUrl = parsed
            }
            var params: [String: String] = [:]
            if let rawParams = args["params"] as? [String: Any] {
                for (key, value) in rawParams {
                    if let s = value as? String { params[key] = s }
                }
            }
            let utm = (args["utm"] as? [String: Any]) ?? [:]
            func str(_ key: String, in dict: [String: Any]) -> String? {
                guard let s = dict[key] as? String, !s.isEmpty else { return nil }
                return s
            }
            let options = CreateLinkOptions(
                destinationUrl: destinationUrl,
                templateId: str("templateId", in: args),
                deepLinkValue: str("deepLinkValue", in: args),
                params: params,
                utmSource: str("source", in: utm),
                utmMedium: str("medium", in: utm),
                utmCampaign: str("campaign", in: utm),
                utmTerm: str("term", in: utm),
                utmContent: str("content", in: utm),
                backHalf: str("backHalf", in: args),
                title: str("title", in: args),
                dedupeKey: str("dedupeKey", in: args),
                expiresInSeconds: (args["expiresInSeconds"] as? NSNumber)?.intValue
            )
            DynamicLinks.shared.createLink(options) { outcome in
                switch outcome {
                case .success(let link):
                    let payload: [String: Any] = [
                        "url": link.url.absoluteString,
                        "backHalf": link.backHalf,
                        "domain": link.domain,
                        "reused": link.reused,
                    ]
                    DispatchQueue.main.async { result(payload) }
                case .failure(let error):
                    let mapped = Self.createLinkError(error)
                    DispatchQueue.main.async { result(mapped) }
                }
            }
        case "setApiBaseUrl":
            let args = call.arguments as? [String: Any]
            guard let raw = args?["url"] as? String,
                  let url = URL(string: raw),
                  let scheme = url.scheme?.lowercased(),
                  scheme == "https" || scheme == "http",
                  url.host != nil
            else {
                result(FlutterError(
                    code: "invalid_argument",
                    message: "setApiBaseUrl needs an absolute http(s) URL",
                    details: nil
                ))
                return
            }
            DynamicLinks.setApiBaseUrl(url)
            result(nil)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    /// Maps a G4 `DashlinkError` to the Flutter error codes in spec v3.1 §6.
    /// Details carry `statusCode`, `serverCode` and, for `rate_limited`,
    /// `retryAfterSeconds` (from `Retry-After`).
    private static func createLinkError(_ error: DashlinkError) -> FlutterError {
        var code = "api_error"
        var details: [String: Any] = [:]
        switch error {
        case .unauthorized, .notConfigured, .invalidAPIKey:
            code = "unauthorized"
            details["statusCode"] = 401
        case .scopeMissing:
            code = "scope_missing"
            details["serverCode"] = "scope_missing"
        case .createDisabled:
            code = "sdk_create_disabled"
            details["serverCode"] = "sdk_create_disabled"
        case .keyOwnerInvalid:
            code = "key_owner_invalid"
            details["serverCode"] = "key_owner_invalid"
        case .quotaExceeded:
            code = "quota_exceeded"
            details["serverCode"] = "quota_exceeded"
            details["statusCode"] = 402
        case .rateLimited(let retryAfter):
            code = "rate_limited"
            details["statusCode"] = 429
            if let retryAfter { details["retryAfterSeconds"] = Int(retryAfter) }
        case .invalidDestination:
            code = "invalid_destination"
            details["serverCode"] = "invalid_destination"
        case .domainNotAllowed:
            code = "domain_not_allowed"
            details["serverCode"] = "domain_not_allowed"
        case .allowListEmpty:
            code = "allow_list_empty"
            details["serverCode"] = "allow_list_empty"
        case .templateNotFound:
            code = "template_not_found"
            details["serverCode"] = "template_not_found"
        case .backHalfTaken:
            code = "back_half_taken"
            details["serverCode"] = "back_half_taken"
        case .network:
            code = "network"
        case .apiError(let status, let serverCode, _):
            code = "api_error"
            details["statusCode"] = status
            details["serverCode"] = serverCode
        case .invalidURL:
            code = "invalid_argument"
        default:
            code = "api_error"
            details["serverCode"] = String(describing: error)
        }
        return FlutterError(code: code, message: error.localizedDescription, details: details.isEmpty ? nil : details)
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
