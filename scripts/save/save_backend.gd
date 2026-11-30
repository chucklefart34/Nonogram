class_name SaveBackend
extends RefCounted
## Abstract storage for save slots, keyed by short names ("profile", "run", ...).
##
## The rest of the game only talks to this interface, so a cloud backend
## (iCloud, Steam Cloud, a custom server) can be added later by subclassing
## and swapping it in Saves.set_backend(), without touching game code.


func read(_key: String) -> String:
	return ""


func write(_key: String, _text: String) -> bool:
	return false


func has(_key: String) -> bool:
	return false


func remove(_key: String) -> void:
	pass


func describe() -> String:
	return "abstract"
