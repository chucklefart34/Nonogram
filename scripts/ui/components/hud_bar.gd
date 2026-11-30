class_name HudBar
extends HFlowContainer
## Run resources at a glance: hearts, coins, hints and score multiplier.

var hearts: StatChip
var coins: StatChip
var hints: StatChip
var mult: StatChip


static func make(fs: int = UIKit.FS_BODY) -> HudBar:
	var h := HudBar.new()
	h.add_theme_constant_override("h_separation", 10)
	h.add_theme_constant_override("v_separation", 8)
	h.hearts = StatChip.make("heart", "", fs, "Hearts: lose them all and the run ends")
	h.coins = StatChip.make("coin", "", fs, "Coins: spend them in shops")
	h.hints = StatChip.make("hint", "", fs, "Hints (H): reveal a logical next step")
	h.mult = StatChip.make("streak", "", fs, "Score multiplier: grows with perfect streaks")
	for c in [h.hearts, h.coins, h.hints, h.mult]:
		h.add_child(c)
	return h


func refresh(run: RunState) -> void:
	if run == null:
		return
	var low := run.hearts <= 1
	hearts.set_value("%d/%d" % [run.hearts, run.max_hearts()], UIKit.RED if low else UIKit.TEXT)
	coins.set_value(str(run.coins))
	hints.set_value(str(run.hints))
	mult.set_value("x%.1f" % run.score_multiplier(), UIKit.GOLD if run.streak >= 2 else UIKit.TEXT)
