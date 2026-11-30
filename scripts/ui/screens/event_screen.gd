extends BaseScreen
## Map events and the pre-boss campfire.

var hud: HudBar
var _first: Control


func build() -> void:
	var run: RunState = Game.run
	if run == null:
		Game.goto("menu")
		return
	Game.main.set_bg_tint(UIKit.BLUE)
	var ev: Dictionary = DB.event_def(str(run.pending.get("event", "")))
	var v := page(860.0, 16)
	hud = HudBar.make()
	hud.refresh(run)
	v.add_child(hud)
	v.add_child(UIKit.spacer(true, 10))
	v.add_child(UIKit.title(str(ev.get("name", "Event")), UIKit.FS_TITLE))
	var p := UIKit.panel(UIKit.PANEL, 22, 24)
	p.add_child(UIKit.label(str(ev.get("text", "")), UIKit.FS_BODY + 2, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER, true))
	v.add_child(p)
	_first = null
	if bool(run.pending.get("resolved", false)):
		var res := UIKit.label(str(run.pending.get("result", "")), UIKit.FS_LARGE, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, true)
		v.add_child(res)
		var cont := UIKit.button("Continue", func() -> void: Game.advance(), "PrimaryButton", 96)
		v.add_child(cont)
		_first = cont
	else:
		var choices: Array = ev.get("choices", [])
		for i in choices.size():
			var c: Dictionary = choices[i]
			var label := str(c.get("label", ""))
			var cost := EventLogic.cost_text(c)
			if not cost.is_empty() and not label.contains("("):
				label += "  (%s)" % cost
			var b := UIKit.button(label, func() -> void: _choose(i), "Button", 96)
			b.disabled = not EventLogic.can_afford(run, c)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(b)
			if _first == null and not b.disabled:
				_first = b
	v.add_child(UIKit.spacer(true))


func _choose(i: int) -> void:
	AudioManager.play("reward")
	var res: Dictionary = Game.event_choice(i)
	if Game.run == null:
		return
	if Game.run.phase == "event":
		for rid in Game.run.relics:
			Game.profile.discovered_relics[rid] = true
		rebuild()
		var txt := str(res.get("text", ""))
		if not txt.is_empty():
			toast(txt, "gold")


func default_focus() -> Control:
	return _first


func on_back() -> void:
	Dialogs.pause()
