@tool
extends EditorPlugin

var _exporter := BodyExporter.new()


func _enter_tree() -> void:
	add_export_plugin(_exporter)


func _exit_tree() -> void:
	remove_export_plugin(_exporter)


## Adds every .person file of the packs that ship inside the game.
class BodyExporter extends EditorExportPlugin:
	const PACKS := "res://packs"

	func _get_name() -> String:
		return "PackExport"

	func _export_begin(_features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
		_add_bodies(PACKS)

	func _add_bodies(folder: String) -> void:
		for name in DirAccess.get_directories_at(folder):
			_add_bodies(folder.path_join(name))
		for name in DirAccess.get_files_at(folder):
			if name.get_extension() == "person":
				var path := folder.path_join(name)
				add_file(path, FileAccess.get_file_as_bytes(path), false)
