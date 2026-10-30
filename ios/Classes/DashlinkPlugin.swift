import Flutter
import UIKit
import Dashlink

public class DashlinkPlugin: NSObject, FlutterPlugin {
    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "ai.dashlink/sdk", binaryMessenger: registrar.messenger())
        registrar.addMethodCallDelegate(DashlinkPlugin(), channel: channel)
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
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private static func map(_ link: PendingDynamicLink?) -> [String: Any?]? {
        guard let link else { return nil }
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
        ]
    }
}
