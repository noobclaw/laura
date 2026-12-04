@tool
extends EditorPlugin

# taptap.io Android build only. CI copies this folder to res://addons/lantern_tapio and enables it;
# the iOS and web exports never see it.
var export_plugin: EditorExportPlugin

func _enter_tree() -> void:
	export_plugin = preload("export_plugin.gd").new()
	add_export_plugin(export_plugin)

func _exit_tree() -> void:
	remove_export_plugin(export_plugin)
	export_plugin = null
