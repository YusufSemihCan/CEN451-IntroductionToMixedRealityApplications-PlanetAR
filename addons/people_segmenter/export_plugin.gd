@tool
extends EditorExportPlugin
## Android exports: add the PlanetsARSegmenter plugin (bin/people_segmenter-release.aar, built from
## android_plugins/people_segmenter) and the MediaPipe library it runs the model with.
## Keep MEDIAPIPE in sync with android_plugins/people_segmenter/build.gradle.

const AAR: String = "res://addons/people_segmenter/bin/people_segmenter-release.aar"
const MEDIAPIPE: String = "com.google.mediapipe:tasks-vision:0.10.21"


func _get_name() -> String:
	return "PeopleSegmenter"


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformAndroid


func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	if not FileAccess.file_exists(AAR):
		push_warning("People segmentation AAR missing; build android_plugins/people_segmenter first.")
		return PackedStringArray()
	return PackedStringArray([AAR])


func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	return PackedStringArray([MEDIAPIPE])
