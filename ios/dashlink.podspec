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
  # The Dashlink iOS SDK is bundled from Classes/DashlinkSDK (currently 1.0.3);
  # a separate Dashlink pod cannot sit next to this plugin pod. The bundled
  # sources are re-copied from dashlink-ios 1.1.0 at release. Until then the
  # methods added in 1.1.0 reject with "native_version_too_old".
  s.dependency 'Flutter'
  s.platform         = :ios, '13.0'
  s.swift_version    = '5.9'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
end