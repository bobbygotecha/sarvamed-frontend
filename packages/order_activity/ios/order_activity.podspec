Pod::Spec.new do |s|
  s.name             = 'order_activity'
  s.version          = '0.1.0'
  s.summary          = 'SarvaMed order Live Activity.'
  s.description      = 'Starts, updates and ends the order Live Activity from Flutter.'
  s.homepage         = 'https://github.com/bobbygotecha/sarvamed-frontend'
  s.license          = { :type => 'Proprietary' }
  s.author           = { 'SarvaMed' => 'dev@sarvamed.example' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*.swift'
  s.dependency 'Flutter'
  s.platform         = :ios, '15.6'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version    = '5.9'
end
