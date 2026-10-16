Pod::Spec.new do |s|
  s.name             = 'dashlink'
  s.version          = '1.0.0'
  s.summary          = 'Flutter wrapper for the Dashlink iOS SDK.'
  s.homepage         = 'https://github.com/dashlink/dashlink-flutter'
  s.license          = { :type => 'Apache-2.0' }
  s.author           = { 'Dashlink' => 'hello@dashlink.ai' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*.swift'
  s.dependency 'Flutter'
  s.dependency 'Dashlink', '~> 1.0.0'
  s.platform         = :ios, '13.0'
  s.swift_version    = '5.9'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
end
