class_name LocalFileBackend
extends SaveBackend
## Saves JSON files under user://saves/.
##   Windows: %APPDATA%/Inkbound/saves/
##   iOS:     <app sandbox>/Documents/saves/
## Always outside the installation directory.
##
## Writes are crash-safe: data goes to <key>.tmp first, the previous good file
## is kept as <key>.bak, then the temp file replaces the main file. Reads fall
## back to the backup if the main file is missing or unreadable.

const DIR := "user://saves"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)


func _path(key: String, ext: String = "json") -> String:
	return "%s/%s.%s" % [DIR, key, ext]


func read(key: String) -> String:
	for ext in ["json", "bak"]:
		var p := _path(key, ext)
		if FileAccess.file_exists(p):
			var text := FileAccess.get_file_as_string(p)
			if not text.is_empty() and JSON.parse_string(text) != null:
				return text
			push_warning("Save file unreadable, trying backup: %s" % p)
	return ""


func write(key: String, text: String) -> bool:
	var tmp := _path(key, "tmp")
	var main := _path(key, "json")
	var bak := _path(key, "bak")
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Cannot write save %s (error %d)" % [tmp, FileAccess.get_open_error()])
		return false
	f.store_string(text)
	f.close()
	var dir := DirAccess.open(DIR)
	if dir == null:
		return false
	if FileAccess.file_exists(main):
		if FileAccess.file_exists(bak):
			dir.remove(bak.get_file())
		dir.copy(main, bak)
		dir.remove(main.get_file())
	var err := dir.rename(tmp.get_file(), main.get_file())
	if err != OK:
		push_error("Save rename failed (%d) for %s" % [err, key])
		return false
	return true


func has(key: String) -> bool:
	return FileAccess.file_exists(_path(key, "json")) or FileAccess.file_exists(_path(key, "bak"))


func remove(key: String) -> void:
	var dir := DirAccess.open(DIR)
	if dir == null:
		return
	for ext in ["json", "bak", "tmp"]:
		var name := "%s.%s" % [key, ext]
		if dir.file_exists(name):
			dir.remove(name)


func describe() -> String:
	return ProjectSettings.globalize_path(DIR)
