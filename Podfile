platform :ios, '17.0'

source 'https://github.com/CocoaPods/Specs.git'

project 'Cultivation.xcodeproj'

target 'Cultivation' do
  use_frameworks!

  pod 'MediatomiOS', '2.8.8.1.5'
  pod 'MediatomiOS/SFAdCsjAdapter'
  pod 'MediatomiOS/SFAdGdtAdapter'
  pod 'MediatomiOS/SFAdKsAdapter'
  pod 'MediatomiOS/SFAdBaiduAdapter'

  pod 'GDTMobSDK', '4.15.60'
  pod 'Ads-CN/BUAdSDK', '7.1.0.9'
  pod 'Ads-CN/CSJMediation', '7.1.0.9'
  pod 'KSAdSDK', '4.9.20.1'
  pod 'BaiduMobAdSDK', '10.02'
  pod 'WechatOpenSDK', '~> 2.0'
end

post_install do |installer|
  installer.aggregate_targets.each do |target|
    target.xcconfigs.each do |variant, xcconfig|
      xcconfig_path = target.client_root + target.xcconfig_relative_path(variant)
      IO.write(xcconfig_path, IO.read(xcconfig_path).gsub('DT_TOOLCHAIN_DIR', 'TOOLCHAIN_DIR'))
    end
  end
  installer.pods_project.targets.each do |target|
    target.build_configurations.each do |config|
      if config.base_configuration_reference.is_a? Xcodeproj::Project::Object::PBXFileReference
        xcconfig_path = config.base_configuration_reference.real_path
        IO.write(xcconfig_path, IO.read(xcconfig_path).gsub('DT_TOOLCHAIN_DIR', 'TOOLCHAIN_DIR'))
      end
    end
  end
end
