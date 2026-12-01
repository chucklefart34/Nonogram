extends Node
## Data registry. Loads all content from res://data/*.json at startup so
## relics, upgrades, modifiers, bosses, classes, events and unlocks are fully
## data-driven. See docs/MODDING.md.

const RARITIES := ["common", "uncommon", "rare", "legendary"]
const RARITY_COLORS := {
	"common": Color("#8a8172"),
	"uncommon": Color("#4c8a37"),
	"rare": Color("#2f6fb0"),
	"legendary": Color("#c2412d"),
	"signature": Color("#7a3d8f"),
	"masterwork": Color("#b8860b"),
}
const RELIC_PRICES := {"common": 32, "uncommon": 48, "rare": 70, "legendary": 110}
const UPGRADE_PRICES := {"common": 22, "uncommon": 32, "rare": 48, "legendary": 60}

const BOARD_THEMES := {
	"classic": {"name": "Field Journal", "paper": "#fbf6e6", "paper_alt": "#f3ead2", "line": "#d6c7a3", "bold": "#5e5240",
		"fill": "#2d3a4f", "fill_hi": "#4f74a3", "mark": "#8a7d66", "clue_bg": "#efe4c8", "clue_text": "#2b2722",
		"clue_done": "#bdb093", "highlight": "#d3e4ef", "error": "#c2412d", "frame": "#3a342c"},
	"midnight": {"name": "Midnight", "paper": "#1f2638", "paper_alt": "#242c42", "line": "#34405e", "bold": "#5a6a96",
		"fill": "#7fb2ff", "fill_hi": "#c4dcff", "mark": "#5d6b8f", "clue_bg": "#182030", "clue_text": "#dfe8ff",
		"clue_done": "#4c5878", "highlight": "#34497c", "error": "#ff6b7a", "frame": "#4f86e8"},
	"sakura": {"name": "Sakura", "paper": "#fbeef0", "paper_alt": "#f6e2e6", "line": "#e3bcc5", "bold": "#b77d8c",
		"fill": "#8e2f5c", "fill_hi": "#c4588a", "mark": "#b896a0", "clue_bg": "#f3dce2", "clue_text": "#4a1f33",
		"clue_done": "#c9a9b2", "highlight": "#f2c2d4", "error": "#d64a5a", "frame": "#d97aa0"},
	"verdant": {"name": "Verdant", "paper": "#e9efd9", "paper_alt": "#e0e8cc", "line": "#bccaa0", "bold": "#7d8f5c",
		"fill": "#2f5a34", "fill_hi": "#4f9157", "mark": "#8f9b7a", "clue_bg": "#dde6c8", "clue_text": "#1f3320",
		"clue_done": "#a9b590", "highlight": "#cfe3b0", "error": "#c8504a", "frame": "#6fae5f"},
	"ember": {"name": "Ember", "paper": "#2a2422", "paper_alt": "#312a27", "line": "#4a3f3a", "bold": "#7a6555",
		"fill": "#f0a83a", "fill_hi": "#ffd98a", "mark": "#7d6a5f", "clue_bg": "#211c1a", "clue_text": "#f6e2c4",
		"clue_done": "#5a4d45", "highlight": "#5a3d22", "error": "#ff5a4a", "frame": "#f0a83a"},
	"autumn": {"name": "Autumn Lane", "paper": "#f8efdc", "paper_alt": "#f1e2c4", "line": "#dcc39a", "bold": "#8a5a2b",
		"fill": "#7a3318", "fill_hi": "#c0602a", "mark": "#a8896a", "clue_bg": "#efdcb8", "clue_text": "#3d2412",
		"clue_done": "#c7ad8a", "highlight": "#f3d3a0", "error": "#b8322a", "frame": "#b8642a"},
	"frost": {"name": "First Frost", "paper": "#f4f8fb", "paper_alt": "#e8f0f6", "line": "#c5d5e3", "bold": "#6a85a0",
		"fill": "#21476b", "fill_hi": "#4f86b8", "mark": "#9aaabb", "clue_bg": "#e2ecf4", "clue_text": "#1b2c3d",
		"clue_done": "#b3c2d0", "highlight": "#d4e6f6", "error": "#c2412d", "frame": "#6f9cc4"},
	"aurora": {"name": "Aurora", "paper": "#18202b", "paper_alt": "#1d2733", "line": "#2d3b4b", "bold": "#4f7a7a",
		"fill": "#6fe0b0", "fill_hi": "#c4ffe4", "mark": "#566b7a", "clue_bg": "#121922", "clue_text": "#d8fff0",
		"clue_done": "#3d5058", "highlight": "#2a4f4a", "error": "#ff6b8a", "frame": "#8a6fe0"},
}

## Background scenery for each style: sky wash, hill colours and the little
## creatures/particles drifting across.
const SCENERY := {
	"classic": {"sky": "#bcd6e0", "night": 0.0, "hills": ["#a9c4a0", "#86ad6a", "#63924a"], "critter": "dragonfly", "cloud": 1.0},
	"midnight": {"sky": "#24345e", "night": 0.82, "hills": ["#3a4a6e", "#2e3c5c", "#222e48"], "critter": "firefly", "cloud": 0.25, "stars": true},
	"sakura": {"sky": "#f3c6d3", "night": 0.0, "hills": ["#e2b6c2", "#cf93a6", "#b07088"], "critter": "petal", "cloud": 0.9},
	"verdant": {"sky": "#bfe0b8", "night": 0.0, "hills": ["#8fbf7a", "#5f9a4f", "#3f7a36"], "critter": "butterfly", "cloud": 0.8},
	"ember": {"sky": "#e98a4f", "night": 0.55, "hills": ["#7a4b3a", "#5e3a2e", "#432a22"], "critter": "ember", "cloud": 0.35},
	"autumn": {"sky": "#f2c98e", "night": 0.0, "hills": ["#d39a5a", "#b8733a", "#8a4f26"], "critter": "leaf", "cloud": 0.85},
	"frost": {"sky": "#cfe1ee", "night": 0.0, "hills": ["#e6eef5", "#c8d8e6", "#a7bed2"], "critter": "snow", "cloud": 1.0},
	"aurora": {"sky": "#1a3040", "night": 0.85, "hills": ["#22384a", "#1a2c3c", "#12202c"], "critter": "firefly", "cloud": 0.15, "stars": true, "aurora": true},
}

var relics := {}
var relic_order: Array = []
var upgrades := {}
var upgrade_order: Array = []
var consumables := {}
var consumable_order: Array = []
var modifiers := {}
var modifier_order: Array = []
var bosses := {}
var classes := {}
var class_order: Array = []
var events := {}
var event_order: Array = []
var rest_event := {}
var unlocks := {}
var unlock_order: Array = []
var heat_levels: Array = []
var combat := {}
var class_tracks := {}   # class id -> Array of track defs
var glyphs := {}         # "size" -> Array of {id, rows}
var blessings := {}
var modes := {}
var synergies := {}
var feats: Array = []
var achievements: Array = []
var achievement_tiers := {}
var class_levels := {}


func _ready() -> void:
	reload()


func reload() -> void:
	_index(_load("res://data/relics.json").get("relics", []), relics, relic_order)
	_index(_load("res://data/upgrades.json").get("upgrades", []), upgrades, upgrade_order)
	_index(_load("res://data/consumables.json").get("consumables", []), consumables, consumable_order)
	_index(_load("res://data/modifiers.json").get("modifiers", []), modifiers, modifier_order)
	_index(_load("res://data/bosses.json").get("bosses", []), bosses, [])
	_index(_load("res://data/classes.json").get("classes", []), classes, class_order)
	var ev := _load("res://data/events.json")
	_index(ev.get("events", []), events, event_order)
	rest_event = ev.get("rest", {})
	var ul := _load("res://data/unlocks.json")
	_index(ul.get("unlocks", []), unlocks, unlock_order)
	heat_levels = ul.get("heat_levels", [])
	combat = _load("res://data/combat.json")
	class_tracks = _load("res://data/class_upgrades.json").get("tracks", {})
	var gl := _load("res://data/glyphs.json")
	glyphs = gl.get("sizes", {})
	blessings = gl.get("blessings", {})
	modes = _load("res://data/modes.json")
	synergies = _load("res://data/synergies.json")
	var fd := _load("res://data/feats.json")
	feats = fd.get("feats", [])
	class_levels = fd.get("class_levels", {})
	var ad := _load("res://data/achievements.json")
	achievements = ad.get("achievements", [])
	achievement_tiers = ad.get("tiers", {})


func _index(list: Array, into: Dictionary, order: Array) -> void:
	into.clear()
	order.clear()
	for d in list:
		if d is Dictionary and d.has("id"):
			into[str(d["id"])] = d
			order.append(str(d["id"]))


func _load(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("Missing data file: %s" % path)
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null or not (parsed is Dictionary):
		push_error("Invalid JSON in %s" % path)
		return {}
	return normalize(parsed)


## JSON numbers arrive as floats; convert whole numbers to int recursively.
static func normalize(v: Variant) -> Variant:
	match typeof(v):
		TYPE_DICTIONARY:
			var out := {}
			for k in v:
				out[k] = normalize(v[k])
			return out
		TYPE_ARRAY:
			var arr := []
			for e in v:
				arr.append(normalize(e))
			return arr
		TYPE_FLOAT:
			var f: float = v
			if f == floorf(f) and absf(f) < 9.0e15:
				return int(f)
			return f
	return v


func relic(id: String) -> Dictionary:
	return relics.get(id, {})


func upgrade(id: String) -> Dictionary:
	return upgrades.get(id, {})


func consumable(id: String) -> Dictionary:
	return consumables.get(id, {})


func modifier(id: String) -> Dictionary:
	return modifiers.get(id, {})


## Combat tuning value from data/combat.json.
func combat_num(key: String, default: float) -> float:
	return float(combat.get(key, default))


func synergy(tag: String) -> Dictionary:
	return synergies.get("sets", {}).get(tag, {})


func synergy_order() -> Array:
	return synergies.get("order", [])


func feat(id: String) -> Dictionary:
	for f in feats:
		if str(f.get("id", "")) == id:
			return f
	return {}


func tracks_for(class_id: String) -> Array:
	return class_tracks.get(class_id, [])


func track(track_id: String) -> Dictionary:
	for cid in class_tracks:
		for t in class_tracks[cid]:
			if str(t.get("id", "")) == track_id:
				return t
	return {}


func difficulty(id: String) -> Dictionary:
	var all: Dictionary = combat.get("difficulties", {})
	return all.get(id, {})


func difficulty_order() -> Array:
	return combat.get("difficulty_order", [])


func combat_for(key: String, type: String, default: Variant) -> Variant:
	var d: Variant = combat.get(key, {})
	if d is Dictionary:
		return (d as Dictionary).get(type, (d as Dictionary).get("puzzle", default))
	return default


func boss(id: String) -> Dictionary:
	return bosses.get(id, {})


func class_def(id: String) -> Dictionary:
	return classes.get(id, classes.get("apprentice", {}))


func event_def(id: String) -> Dictionary:
	if id == str(rest_event.get("id", "")):
		return rest_event
	return events.get(id, {})


func unlock(id: String) -> Dictionary:
	return unlocks.get(id, {})


const STYLE_ORDER := ["classic", "verdant", "sakura", "autumn", "frost", "midnight", "ember", "aurora"]


func scenery(id: String) -> Dictionary:
	return SCENERY.get(id, SCENERY["classic"])


func board_theme(id: String) -> Dictionary:
	var t: Dictionary = BOARD_THEMES.get(id, BOARD_THEMES["classic"])
	var out := {}
	for k in t:
		out[k] = Color(t[k]) if k != "name" else t[k]
	return out


func rarity_color(r: String) -> Color:
	return RARITY_COLORS.get(r, Color.WHITE)
