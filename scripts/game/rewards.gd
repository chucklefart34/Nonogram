class_name Rewards
extends RefCounted
## Turns a finished PuzzleSession into coins, score and streak changes.
## Called exactly once per encounter; the result is stored in the run so the
## reward screen can be shown again after a reload without paying twice.


static func settle(run: RunState, s: PuzzleSession) -> Dictionary:
	var lines := []
	var type := s.node_type()
	var stage := run.stage
	var cells := s.total_cells

	var base := 4 + 2 * mini(stage, 6) + int(cells / 12)
	if type == "elite" or type == "challenge":
		base = int(round(base * 1.5))
	if s.parts > 1 and type != "boss":
		base *= s.parts
	lines.append({"label": "Puzzle solved", "coins": base})
	if type == "boss":
		lines.append({"label": "%s defeated" % str(s.boss.get("name", "Boss")), "coins": int(s.boss.get("coins", 20)) + 6 * stage})

	var perfect := s.is_perfect()
	if perfect:
		var pb := int(round(5.0 * (1.0 + Effects.stat(run, "perfect_bonus_mult"))))
		lines.append({"label": "Perfect!", "coins": pb})

	var par := s.par_time()
	var fast := s.elapsed <= par
	if fast:
		var sb := float(3 + mini(stage, 6)) * (1.0 + Effects.stat(run, "speed_bonus_mult"))
		var label := "Speed bonus"
		if s.elapsed <= par * 0.5:
			sb *= 1.5
			label = "Lightning fast"
		lines.append({"label": label, "coins": int(round(sb))})

	var new_streak := run.streak + 1 if perfect else (run.streak / 2 if Effects.stat(run, "streak_keep") > 0.0 else 0)
	if new_streak >= 2:
		lines.append({"label": "Perfect streak x%d" % new_streak, "coins": mini(new_streak, 10)})

	for m in s.mods:
		var md: Dictionary = DB.modifier(str(m))
		if int(md.get("coins", 0)) > 0:
			lines.append({"label": str(md.get("name", m)), "coins": int(md.get("coins", 0))})
	if s.has_mod("perfect_run") and s.penalized == 0:
		lines.append({"label": "Perfect Run", "coins": int(DB.modifier("perfect_run").get("params", {}).get("bonus", 15))})
	if s.hints_used == 0:
		lines.append({"label": "Unaided", "coins": 3})

	# Relic and class triggers (coins deferred so multipliers apply).
	var ctx := {"perfect": perfect, "fast": fast, "type": type, "cells": cells, "defer_coins": true, "notes": []}
	for l in Effects.fire(run, "puzzle_complete", ctx):
		lines.append(l)

	var subtotal := 0
	for l in lines:
		subtotal += int(l["coins"])

	var mult := 1.0 + Effects.stat(run, "coin_mult")
	if type == "elite" or type == "boss" or type == "challenge":
		mult += Effects.stat(run, "elite_boss_coin_mult")
	if s.time_limit > 0.0:
		mult += Effects.stat(run, "timed_coin_mult")
	if Effects.stat(run, "coins_from_mult") > 0.0:
		mult *= run.score_multiplier(new_streak)
	var gamble := 1.0
	if Effects.stat(run, "coin_variance") > 0.0:
		gamble = snappedf(0.5 + run.roll() * 1.5, 0.05)
		mult *= gamble
	var total := maxi(1, int(round(subtotal * mult)))

	var score_mult := run.score_multiplier(new_streak)
	var score_gain := int(round(float(s.score_gained + 100 + cells * 4) * score_mult))

	# Apply.
	run.coins += total
	run.score += score_gain
	run.streak = new_streak
	run.add_stat("coins_earned", total)
	if perfect:
		run.add_stat("perfect_puzzles", 1)
	if type == "boss":
		run.add_stat("bosses_defeated", 1)
		run.heal(2)
	run.stats["best_streak"] = maxi(int(run.stats.get("best_streak", 0)), new_streak)

	return {
		"lines": lines, "subtotal": subtotal, "mult": mult, "gamble": gamble, "coins": total,
		"score": score_gain, "score_mult": score_mult, "perfect": perfect, "fast": fast,
		"streak": new_streak, "time": s.elapsed, "par": par, "mistakes": s.mistakes,
		"type": type, "notes": ctx.get("notes", []), "boss_heal": type == "boss",
	}
