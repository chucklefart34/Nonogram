class_name ClassMode
extends RefCounted
## Base for class game modes that change how fights play (classes.json "mode").
## The session calls these hooks; each mode overrides what it needs.
## Run-wide state (kept between fights) lives in run.mode_state[id];
## per-fight state is saved with the session via to_save()/load_save().

var s: PuzzleSession
var id := ""


static func create(mode_id: String, session: PuzzleSession) -> ClassMode:
	var m: ClassMode = null
	match mode_id:
		"sapper":
			m = SapperMode.new()
		"tinkerer":
			m = TinkererMode.new()
		"survivor":
			m = SurvivorMode.new()
	if m != null:
		m.s = session
		m.id = mode_id
		m.setup()
	return m


func cfg() -> Dictionary:
	return DB.modes.get(id, {})


func num(key: String, default: float) -> float:
	return float(cfg().get(key, default))


## Run-wide state for this mode.
func state() -> Dictionary:
	if not s.run.mode_state.has(id):
		s.run.mode_state[id] = {}
	return s.run.mode_state[id]


# --- Hooks ---------------------------------------------------------------------

func setup() -> void:
	pass


## Called at the start of every attack (after the board and enemy exist).
func begin_attack() -> void:
	pass


## Return a PuzzleSession.Result to take over an action, or -1 to let the
## session handle it normally.
func act(_i: int, _action: String) -> int:
	return -1


func tick(_delta: float) -> void:
	pass


## Flat damage bonuses at submit: [{label, amount}].
func extras() -> Array:
	return []


func damage_mult() -> float:
	return 1.0


func hp_mult() -> float:
	return 1.0


func after_submit(_res: Dictionary) -> void:
	pass


## Draw a cell instead of the board (return true when handled).
func draw_cell(_bv: Control, _i: int, _r: Rect2, _state: int) -> bool:
	return false


## Draw on top of the grid (mobs, effects...).
func draw_overlay(_bv: Control) -> void:
	pass


## True while the board needs redrawing every frame.
func animating() -> bool:
	return false


func mark_label() -> String:
	return "Mark X"


func to_save() -> Dictionary:
	return {}


func load_save(_d: Dictionary) -> void:
	pass
