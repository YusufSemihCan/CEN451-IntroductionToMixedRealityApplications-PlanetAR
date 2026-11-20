@tool
extends EditorPlugin
## Registers the export plugin that ships the people segmentation AAR with Android builds.

const ExportPlugin := preload("res://addons/people_segmenter/export_plugin.gd")
var exporter: EditorExportPlugin


func _enter_tree() -> void:
	exporter = ExportPlugin.new()
	add_export_plugin(exporter)


func _exit_tree() -> void:
	remove_export_plugin(exporter)
	exporter = null
