import Flutter
import UIKit

public class DashlinkPlugin: NSObject, FlutterPlugin {
    static let errorNativeTooOld = "native_version_too_old"

    static let newMethods: Set<String> = [
        "getFirstLink",
        "getLatestLink",
        "clearStoredLinks",
        "setProbabilisticMatchingEnabled",
        "isProbabilisticMatchingEnabled",
    ]

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "ai.dashlink/sdk", binaryMessenger: registrar.messenger())
        registrar.addMethodCallDelegate(DashlinkPlugin(), channel: channel)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        if Self.newMethods.contains(call.method) {
            handleNewMethod(call, result: result)
            return
        }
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

    /// Methods added in 1.1.0. The bundled iOS SDK is checked through its
    /// public version constant; a bundled SDK older than 1.1.0 does not have
    /// these APIs, so the call rejects with native_version_too_old instead of
    /// failing to link.
    private func handleNewMethod(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard Self.bundledSdkSupportsPhase1 else {
            result(FlutterError(
                code: Self.errorNativeTooOld,
                message: "Dashlink.\(call.method) needs the bundled Dashlink iOS SDK 1.1.0 or newer (found \(DynamicLinks.sdkVersion))",
                details: DynamicLinks.sdkVersion
            ))
            return
        }
        let sdk = DynamicLinks.shared as AnyObject
        switch call.method {
        case "getFirstLink":
            result(Self.map(Self.storedLink(sdk, getter: "firstLink")))
        case "getLatestLink":
            result(Self.map(Self.storedLink(sdk, getter: "latestLink")))
        case "clearStoredLinks":
            let selector = NSSelectorFromString("clearStoredLinks")
            guard sdk.responds(to: selector) else {
                result(Self.missingApiError(call.method))
                return
            }
            _ = sdk.perform(selector)
            result(nil)
        case "setProbabilisticMatchingEnabled":
            // No-op on iOS when the bundled SDK has no probabilistic matching
            // (spec 7.8, D4 = A/C).
            let selector = NSSelectorFromString("setProbabilisticMatchingEnabled:")
            if sdk.responds(to: selector) {
                let args = call.arguments as? [String: Any]
                guard let enabled = args?["enabled"] as? Bool else {
                    result(FlutterError(code: "invalid_argument", message: "enabled (bool) required", details: nil))
                    return
                }
                _ = sdk.perform(selector, with: NSNumber(value: enabled))
            }
            result(nil)
        case "isProbabilisticMatchingEnabled":
            let selector = NSSelectorFromString("isProbabilisticMatchingEnabled")
            if sdk.responds(to: selector), let value = sdk.perform(selector)?.takeUnretainedValue() as? NSNumber {
                result(value.boolValue)
            } else {
                result(false)
            }
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private static func missingApiError(_ method: String) -> FlutterError {
        FlutterError(
            code: errorNativeTooOld,
            message: "Dashlink.\(method) is not available in the bundled Dashlink iOS SDK \(DynamicLinks.sdkVersion)",
            details: DynamicLinks.sdkVersion
        )
    }

    /// Reads DynamicLinks.firstLink / .latestLink when the bundled SDK exposes
    /// them as Objective-C visible properties.
    private static func storedLink(_ sdk: AnyObject, getter: String) -> PendingDynamicLink? {
        let selector = NSSelectorFromString(getter)
        guard sdk.responds(to: selector) else { return nil }
        return sdk.perform(selector)?.takeUnretainedValue() as? PendingDynamicLink
    }

    /// True when the bundled Dashlink iOS SDK reports version 1.1.0 or newer.
    static var bundledSdkSupportsPhase1: Bool {
        isVersion(DynamicLinks.sdkVersion, atLeast: [1, 1, 0])
    }

    static func isVersion(_ version: String, atLeast minimum: [Int]) -> Bool {
        let core = version.split(separator: "-", maxSplits: 1).first.map(String.init) ?? version
        let parts = core.split(separator: ".").map { Int($0) ?? 0 }
        for index in 0..<minimum.count {
            let value = index < parts.count ? parts[index] : 0
            if value != minimum[index] { return value > minimum[index] }
        }
        return true
    }

    /// Maps a resolved link. The 1.1.0 fields are read by property name through
    /// reflection, so this file also compiles against the bundled 1.0.x iOS
    /// sources, where they are returned as null / false / empty.
    private static func map(_ link: PendingDynamicLink?) -> [String: Any?]? {
        guard let link else { return nil }
        var properties: [String: Any] = [:]
        for child in Mirror(reflecting: link).children {
            if let label = child.label {
                properties[label] = unwrapOptional(child.value)
            }
        }
        func string(_ key: String) -> String? {
            guard let value = properties[key] as? String, !value.isEmpty else { return nil }
            return value
        }
        var params: [String: String] = [:]
        if let raw = properties["params"] as? [String: String] {
            params = raw
        } else if let raw = properties["params"] as? [AnyHashable: Any] {
            for (key, value) in raw {
                if let k = key as? String, let v = value as? String { params[k] = v }
            }
        }
        var confidence: Double?
        if let number = properties["matchConfidence"] as? NSNumber {
            confidence = number.doubleValue
        } else if let value = properties["matchConfidence"] as? Double {
            confidence = value
        } else if let value = properties["matchConfidence"] as? Float {
            confidence = Double(value)
        }
        if let c = confidence, c.isNaN || c.isInfinite { confidence = nil }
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
            "utmTerm": string("utmTerm"),
            "utmContent": string("utmContent"),
            "utmId": string("utmId"),
            "isFirstOpen": (properties["isFirstOpen"] as? Bool) ?? false,
            "deepLinkValue": string("deepLinkValue"),
            "params": params,
            "matchConfidence": confidence,
        ]
    }

    private static func unwrapOptional(_ value: Any) -> Any {
        let mirror = Mirror(reflecting: value)
        guard mirror.displayStyle == .optional else { return value }
        if let child = mirror.children.first { return child.value }
        return NSNull()
    }
}
