@tool
extends EditorPlugin
## Puts the native update library into Gradle exports. tools/build_release.sh builds the
## library from android/. The plain APK has no Gradle build, so it ships without it.

var _export: UpdateExport


func _enter_tree() -> void:
	_export = UpdateExport.new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null


class UpdateExport:
	extends EditorExportPlugin

	func _get_name() -> String:
		return "AppUpdate"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return ["app_update/bin/app-update.aar"] if _gradle() else []

	# Keep in step with android/build.gradle.
	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return ["com.google.android.play:app-update:2.1.0"] if _gradle() else []

	func _gradle() -> bool:
		return bool(get_option("gradle_build/use_gradle_build"))
