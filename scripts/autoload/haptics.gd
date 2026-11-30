extends Node
## Thin wrapper over Input.vibrate_handheld(). No-ops on desktop or when
## disabled in Settings. iOS maps short vibrations to the Taptic Engine.

var enabled := true
var _supported := false


func _ready() -> void:
	_supported = OS.has_feature("ios") or OS.has_feature("android")


func _buzz(ms: int, amplitude: float) -> void:
	if not enabled or not _supported:
		return
	Input.vibrate_handheld(ms, amplitude)


func light() -> void:
	_buzz(10, 0.25)


func medium() -> void:
	_buzz(18, 0.5)


func heavy() -> void:
	_buzz(35, 0.9)


func success() -> void:
	_buzz(25, 0.6)
	get_tree().create_timer(0.09).timeout.connect(func() -> void: _buzz(25, 0.8))


func error() -> void:
	_buzz(45, 1.0)
