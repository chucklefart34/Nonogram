extends Node
## Versioned persistence for profile (meta progression + stats), settings
## and the in-progress run. All payloads are JSON wrapped in an envelope:
##   {"schema": N, "saved_at": unix_time, "platform": "...", "data": {...}}
## so old saves can be migrated and a future cloud backend can compare
## timestamps to resolve conflicts.

signal saved(key: String)

const SCHEMA_VERSION := 1

var backend: SaveBackend


func _ready() -> void:
	backend = LocalFileBackend.new()


func set_backend(b: SaveBackend) -> void:
	backend = b


func write_slot(key: String, data: Dictionary) -> bool:
	var envelope := {
		"schema": SCHEMA_VERSION,
		"saved_at": int(Time.get_unix_time_from_system()),
		"platform": OS.get_name(),
		"data": data,
	}
	var ok := backend.write(key, JSON.stringify(envelope, "", false))
	if ok:
		saved.emit(key)
	return ok


func read_slot(key: String) -> Dictionary:
	var text := backend.read(key)
	if text.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return {}
	var env: Dictionary = DB.normalize(parsed)
	env = _migrate(key, env)
	return env.get("data", {})


func has_slot(key: String) -> bool:
	return backend.has(key)


func delete_slot(key: String) -> void:
	backend.remove(key)


## Upgrade older envelopes in place. Add a branch per schema bump.
func _migrate(_key: String, env: Dictionary) -> Dictionary:
	var schema := int(env.get("schema", 1))
	# Example for the future:
	# if schema < 2:
	#     env["data"]["new_field"] = default
	#     schema = 2
	env["schema"] = schema
	return env


# --- Convenience wrappers -------------------------------------------------

func load_profile() -> Dictionary:
	return read_slot("profile")


func save_profile(d: Dictionary) -> void:
	write_slot("profile", d)


func load_settings() -> Dictionary:
	return read_slot("settings")


func save_settings(d: Dictionary) -> void:
	write_slot("settings", d)


func has_run() -> bool:
	return has_slot("run")


func load_run() -> Dictionary:
	return read_slot("run")


func save_run(d: Dictionary) -> void:
	write_slot("run", d)


func clear_run() -> void:
	delete_slot("run")


func save_location() -> String:
	return backend.describe()
