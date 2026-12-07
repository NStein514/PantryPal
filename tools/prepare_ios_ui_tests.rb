# Attach the native smoke tests to the existing Flutter scheme for CI/local validation.
require 'xcodeproj'
project = Xcodeproj::Project.open('ios/Runner.xcodeproj')
name = 'RunnerUITests'
abort 'RunnerUITests already exists' if project.targets.any? { |t| t.name == name }
runner = project.targets.find { |t| t.name == 'Runner' }
target = project.new_target(:ui_test_bundle, name, :ios, '15.5')
target.add_dependency(runner)
group = project.main_group.new_group(name, name)
target.source_build_phase.add_file_reference(group.new_file('PantrySmokeTests.swift'))
target.build_configurations.each do |config|
  config.build_settings.merge!({
    'PRODUCT_NAME' => '$(TARGET_NAME)',
    'SWIFT_OPTIMIZATION_LEVEL' => '-Onone',
    'PRODUCT_BUNDLE_IDENTIFIER' => '$(PANTRYPAL_BUNDLE_ID).RunnerUITests',
    'GENERATE_INFOPLIST_FILE' => 'YES', 'SWIFT_VERSION' => '5.0',
    'TEST_TARGET_NAME' => 'Runner', 'CODE_SIGNING_ALLOWED' => 'NO'
  })
end
project.root_object.attributes['TargetAttributes'] ||= {}
project.root_object.attributes['TargetAttributes'][target.uuid] = { 'TestTargetID' => runner.uuid }
project.save
path = 'ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme'
scheme = Xcodeproj::XCScheme.new(path)
scheme.add_test_target(target)
scheme.save_as('ios/Runner.xcodeproj', 'Runner')
