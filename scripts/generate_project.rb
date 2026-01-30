#!/usr/bin/env ruby
# frozen_string_literal: true

require "xcodeproj"
require "fileutils"

project_name = "CodexUsageWidget"
project_path = "#{project_name}.xcodeproj"

FileUtils.rm_rf(project_path)

project = Xcodeproj::Project.new(project_path)

main_group = project.main_group
app_group = main_group.new_group(project_name, project_name)
widget_group = main_group.new_group("CodexUsageWidgetExtension", "CodexUsageWidgetExtension")
shared_group = main_group.new_group("Shared", "Shared")

app_sources = %w[
  CodexUsageWidgetApp.swift
  ContentView.swift
  UsageViewModel.swift
  CodexUsageFetcher.swift
]

shared_sources = %w[
  CodexUsageModels.swift
  CodexUsageStore.swift
  CodexUsageFormatting.swift
  CodexUsageLogAccess.swift
  CodexUsageLogReader.swift
  CodexUsagePricing.swift
]

widget_sources = %w[
  CodexUsageWidgetBundle.swift
  CodexUsageWidget.swift
]

app_refs = app_sources.map { |file| app_group.new_file(file) }
shared_refs = shared_sources.map { |file| shared_group.new_file(file) }
widget_refs = widget_sources.map { |file| widget_group.new_file(file) }

app_group.new_file("Info.plist")
app_group.new_file("CodexUsageWidget.entitlements")
widget_group.new_file("Info.plist")
widget_group.new_file("CodexUsageWidgetExtension.entitlements")

app_assets = app_group.new_file("Assets.xcassets")
widget_assets = widget_group.new_file("Assets.xcassets")

app_target = project.new_target(:application, project_name, :osx, "14.0", nil, :swift)
widget_target = project.new_target(:app_extension, "CodexUsageWidgetExtension", :osx, "14.0", nil, :swift)

app_target.add_file_references(app_refs + shared_refs)
widget_target.add_file_references(widget_refs + shared_refs)

app_target.add_resources([app_assets]) if app_assets
widget_target.add_resources([widget_assets]) if widget_assets

app_target.add_dependency(widget_target)

embed_phase = app_target.new_copy_files_build_phase("Embed App Extensions")
embed_phase.symbol_dst_subfolder_spec = :plug_ins
build_file = embed_phase.add_file_reference(widget_target.product_reference)
build_file.settings = { "ATTRIBUTES" => ["CodeSignOnCopy"] }

app_target.build_configurations.each do |config|
  config.build_settings["MACOSX_DEPLOYMENT_TARGET"] = "14.0"
  config.build_settings["SWIFT_VERSION"] = "6.0"
  config.build_settings["PRODUCT_BUNDLE_IDENTIFIER"] = "com.example.codexusage"
  config.build_settings["INFOPLIST_FILE"] = "CodexUsageWidget/Info.plist"
  config.build_settings["CODE_SIGN_ENTITLEMENTS"] = "CodexUsageWidget/CodexUsageWidget.entitlements"
  config.build_settings["CODE_SIGN_STYLE"] = "Automatic"
  config.build_settings["ASSETCATALOG_COMPILER_APPICON_NAME"] = ""
  config.build_settings["CURRENT_PROJECT_VERSION"] = "1"
  config.build_settings["MARKETING_VERSION"] = "1.0"
  config.build_settings["LD_RUNPATH_SEARCH_PATHS"] = "$(inherited) @executable_path/../Frameworks"
end

widget_target.build_configurations.each do |config|
  config.build_settings["MACOSX_DEPLOYMENT_TARGET"] = "14.0"
  config.build_settings["SWIFT_VERSION"] = "6.0"
  config.build_settings["PRODUCT_BUNDLE_IDENTIFIER"] = "com.example.codexusage.widget"
  config.build_settings["INFOPLIST_FILE"] = "CodexUsageWidgetExtension/Info.plist"
  config.build_settings["CODE_SIGN_ENTITLEMENTS"] = "CodexUsageWidgetExtension/CodexUsageWidgetExtension.entitlements"
  config.build_settings["CODE_SIGN_STYLE"] = "Automatic"
  config.build_settings["CURRENT_PROJECT_VERSION"] = "1"
  config.build_settings["MARKETING_VERSION"] = "1.0"
  config.build_settings["LD_RUNPATH_SEARCH_PATHS"] = "$(inherited) @executable_path/../Frameworks @executable_path/../../Frameworks"
  config.build_settings["SKIP_INSTALL"] = "YES"
end

project.save
