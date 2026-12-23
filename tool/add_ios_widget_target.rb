#!/usr/bin/env ruby
# Thêm WidgetKit extension target vào Runner.xcodeproj đã sinh bởi `flutter create`.
require 'xcodeproj'
require 'fileutils'

root = File.expand_path('..', __dir__)
project_path = File.join(root, 'ios', 'Runner.xcodeproj')
unless File.exist?(project_path)
  warn 'Không tìm thấy ios/Runner.xcodeproj'
  exit 0
end

project = Xcodeproj::Project.open(project_path)
runner_target = project.targets.find { |target| target.name == 'Runner' }
abort 'Không tìm thấy target Runner' unless runner_target

widget_name = 'LichVietWidgetExtension'
widget_target = project.targets.find { |target| target.name == widget_name }
unless widget_target
  widget_target = project.new_target(:app_extension, widget_name, :ios, '15.0')
end

widget_target.build_configurations.each do |config|
  settings = config.build_settings
  settings['PRODUCT_BUNDLE_IDENTIFIER'] =
    'vn.lichviet.vietnameseCalendarPremium.widget'
  settings['INFOPLIST_FILE'] = 'WidgetExtension/Info.plist'
  settings['CODE_SIGN_ENTITLEMENTS'] =
    'WidgetExtension/WidgetExtension.entitlements'
  settings['IPHONEOS_DEPLOYMENT_TARGET'] = '15.0'
  settings['SWIFT_VERSION'] = '5.0'
  settings['PRODUCT_NAME'] = '$(TARGET_NAME)'
  settings['TARGETED_DEVICE_FAMILY'] = '1,2'
  settings['APPLICATION_EXTENSION_API_ONLY'] = 'YES'
  settings['GENERATE_INFOPLIST_FILE'] = 'NO'
  settings['SKIP_INSTALL'] = 'YES'
  settings['LD_RUNPATH_SEARCH_PATHS'] =
    '$(inherited) @executable_path/Frameworks @executable_path/../../Frameworks'
end

runner_target.build_configurations.each do |config|
  config.build_settings['CODE_SIGN_ENTITLEMENTS'] = 'Runner/Runner.entitlements'
end

widget_group = project.main_group.children.find { |group| group.display_name == 'WidgetExtension' }
unless widget_group
  widget_group = project.main_group.new_group('WidgetExtension', 'WidgetExtension')
end

Dir.glob(File.join(root, 'ios', 'WidgetExtension', '*.swift')).sort.each do |path|
  basename = File.basename(path)
  next if widget_group.files.any? { |file| file.path == basename || file.display_name == basename }

  file_ref = widget_group.new_reference(basename)
  widget_target.add_file_references([file_ref])
end

# Chia sẻ định nghĩa App Intent cho cả ứng dụng chính (đọc cấu hình widget)
# và widget extension (dùng AppIntentConfiguration).
intent_ref = widget_group.files.find do |file|
  file.path == 'WidgetProfileIntent.swift' || file.display_name == 'WidgetProfileIntent.swift'
end
if intent_ref && !runner_target.source_build_phase.files.any? { |file| file.file_ref == intent_ref }
  runner_target.add_file_references([intent_ref])
end

unless widget_target.frameworks_build_phase.files_references.any? { |file| file.display_name == 'WidgetKit.framework' }
  widget_target.add_system_framework('WidgetKit')
end
unless widget_target.frameworks_build_phase.files_references.any? { |file| file.display_name == 'SwiftUI.framework' }
  widget_target.add_system_framework('SwiftUI')
end

unless runner_target.dependencies.any? { |dependency| dependency.target == widget_target }
  runner_target.add_dependency(widget_target)
end

embed_phase = runner_target.copy_files_build_phases.find do |phase|
  phase.name == 'Embed App Extensions'
end
unless embed_phase
  embed_phase = runner_target.new_copy_files_build_phase('Embed App Extensions')
end
embed_phase.dst_subfolder_spec = '13'
unless embed_phase.files_references.any? { |file| file == widget_target.product_reference }
  build_file = embed_phase.add_file_reference(widget_target.product_reference)
  build_file.settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }
end

# Flutter dùng script phase "Thin Binary"; Xcode tạo vòng phụ thuộc nếu phase
# nhúng app extension nằm sau Thin Binary. Đưa Embed App Extensions lên trước.
thin_phase = runner_target.build_phases.find do |phase|
  phase.respond_to?(:name) && phase.name == 'Thin Binary'
end
if thin_phase
  phases = runner_target.build_phases
  phases.delete(embed_phase)
  thin_index = phases.index(thin_phase) || phases.count
  phases.insert(thin_index, embed_phase)
end

project.save
puts "Đã thêm #{widget_name} vào Runner.xcodeproj"
