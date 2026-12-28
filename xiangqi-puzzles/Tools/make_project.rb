# Regenerates XiangqiPuzzles.xcodeproj. Needed only after adding, moving or removing files:
#   gem install xcodeproj && ruby Tools/make_project.rb
require 'xcodeproj'

Dir.chdir(File.expand_path('..', __dir__))
path = 'XiangqiPuzzles.xcodeproj'
FileUtils.rm_rf(path)
project = Xcodeproj::Project.new(path)

app = project.new_target(:application, 'XiangqiPuzzles', :ios, '17.0')
tests = project.new_target(:ui_test_bundle, 'XiangqiPuzzlesUITests', :ios, '17.0')
tests.add_dependency(app)

package = project.new(Xcodeproj::Project::Object::XCLocalSwiftPackageReference)
package.relative_path = 'XiangqiKit'
project.root_object.package_references << package
[app, tests].each do |target|
  product = project.new(Xcodeproj::Project::Object::XCSwiftPackageProductDependency)
  product.product_name = 'XiangqiKit'
  product.package = package
  target.package_product_dependencies << product
  build_file = project.new(Xcodeproj::Project::Object::PBXBuildFile)
  build_file.product_ref = product
  target.frameworks_build_phase.files << build_file
end

def add(group, dir, target)
  Dir.children(dir).sort.each do |name|
    full = File.join(dir, name)
    if name.end_with?('.xcassets', '.xcprivacy')
      file = group.new_file(name)
      file.last_known_file_type = 'text.xml' if name.end_with?('.xcprivacy')
      target.resources_build_phase.add_file_reference(file)
    elsif File.directory?(full)
      add(group.new_group(name, name), full, target)
    elsif name.end_with?('.swift')
      target.source_build_phase.add_file_reference(group.new_file(name))
    end
  end
end
add(project.main_group.new_group('App', 'App'), 'App', app)
add(project.main_group.new_group('UITests', 'UITests'), 'UITests', tests)

shared = {
  'SWIFT_VERSION' => '5.0',
  'TARGETED_DEVICE_FAMILY' => '1',
  'IPHONEOS_DEPLOYMENT_TARGET' => '17.0',
  'GENERATE_INFOPLIST_FILE' => 'YES',
  'CODE_SIGN_STYLE' => 'Automatic',
  'CURRENT_PROJECT_VERSION' => '1',
  'MARKETING_VERSION' => '1.0',
}
app.build_configurations.each do |config|
  config.build_settings.merge!(shared,
    'PRODUCT_BUNDLE_IDENTIFIER' => 'com.tomdiethe.xiangqi-puzzles',
    'PRODUCT_NAME' => '$(TARGET_NAME)',
    'ASSETCATALOG_COMPILER_APPICON_NAME' => 'AppIcon',
    'ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME' => '',
    'INFOPLIST_KEY_CFBundleDisplayName' => 'Xiangqi Puzzles',
    'INFOPLIST_KEY_LSApplicationCategoryType' => 'public.app-category.board-games',
    'INFOPLIST_KEY_UIApplicationSceneManifest_Generation' => 'YES',
    'INFOPLIST_KEY_UILaunchScreen_Generation' => 'YES',
    'INFOPLIST_KEY_UISupportedInterfaceOrientations' => 'UIInterfaceOrientationPortrait',
    'INFOPLIST_KEY_ITSAppUsesNonExemptEncryption' => 'NO',
    'LD_RUNPATH_SEARCH_PATHS' => ['$(inherited)', '@executable_path/Frameworks'])
end
tests.build_configurations.each do |config|
  config.build_settings.merge!(shared,
    'PRODUCT_BUNDLE_IDENTIFIER' => 'com.tomdiethe.xiangqi-puzzles.uitests',
    'PRODUCT_NAME' => '$(TARGET_NAME)',
    'TEST_TARGET_NAME' => 'XiangqiPuzzles')
end
project.predictabilize_uuids
project.save

scheme = Xcodeproj::XCScheme.new
scheme.configure_with_targets(app, tests)
scheme.save_as(path, 'XiangqiPuzzles', true)
