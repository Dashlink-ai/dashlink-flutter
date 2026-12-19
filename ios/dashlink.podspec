Pod::Spec.new do |s|
  s.name             = 'dashlink'
  s.version          = '1.0.4'
  s.summary          = 'Flutter wrapper for the Dashlink iOS SDK.'
  s.homepage         = 'https://github.com/Dashlink-ai/dashlink-flutter'
  s.license          = { :type => 'Apache-2.0' }
  s.author           = { 'Dashlink' => 'hello@dashlink.ai' }
  s.source           = { :git => 'https://github.com/Dashlink-ai/dashlink-flutter.git', :tag => s.version.to_s }
  s.source_files     = 'Classes/**/*.swift'
  s.frameworks       = 'Foundation', 'UIKit'
  # The Dashlink iOS SDK is bundled from Classes/DashlinkSDK, so there is no
  # separate Dashlink pod to pin (its name collides with this plugin pod).
  # Bundled sources: dashlink-ios Phase 1 (G1/G2, stored links), which always
  # ships together with this plugin, so no native version skew is possible.
  s.dependency 'Flutter'
  s.platform         = :ios, '13.0'
  s.swift_version    = '5.9'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
end