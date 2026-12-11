@tool
extends EditorPlugin

var android_export := AndroidExport.new()


func _enter_tree() -> void:
	add_export_plugin(android_export)


func _exit_tree() -> void:
	remove_export_plugin(android_export)


class AndroidExport extends EditorExportPlugin:
	func _get_name() -> String:
		return "WtfcBleHost"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(["res://android-plugins/wtfc-ble-host/build/outputs/aar/wtfc-ble-host-release.aar"])
