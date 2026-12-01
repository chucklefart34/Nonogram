"""One-off data builder for the playstyle systems (tags, synergies, feats,
signatures, masterworks, new classes). Kept for reference; data files are the
source of truth after it runs."""
import json

def load(p): return json.load(open(p))
def save(p, d): open(p, 'w').write(json.dumps(d, indent=2, ensure_ascii=False) + "\n")

TAGS = {
 'vitality':'guardian','mend':'guardian','steady_hand':'guardian','coin_pouch':'fortune','prospector':'fortune',
 'study':'deliberate','scholarship':'deliberate','focus':'precise','sharp_ink':'precise','keen_eye':'picture',
 'swiftness':'swift','perfectionism':'precise','bargain':'fortune','momentum':'swift','satchel':'fortune',
 'second_wind':'guardian','clear_sight':'picture','ink_momentum':'streak','hot_streak':'streak','avalanche':'streak',
 'chain_ink':'streak','quick_study':'streak','sure_footing':'streak','head_start':'picture','line_reader':'picture',
 'column_scout':'picture','overlap_sense':'deliberate','big_brush':'picture','cornerstone':'picture','empty_eye':'deliberate',
 'proofreader':'precise','sharp_nib':'precise','heavy_ink':'deliberate','line_breaker':'precise','perfect_strike':'precise',
 'gilded_cells':'streak','combo_strike':'streak','steady_pace':'deliberate','adrenaline':'swift','patience':'deliberate',
 'piercing_nib':'precise','calm_presence':'deliberate','steady_nerves':'guardian','drumbeat':'deliberate'}

NEW = [
 {"id":"flash_ink","name":"Flash Ink","rarity":"uncommon","max":2,"tags":["swift"],"icon":"bolt","color":"#f0c64a","desc":"When your speed is x2 or better, +20% damage.","stats":{"swift_burst":0.2}},
 {"id":"blitz","name":"Blitz","rarity":"rare","max":1,"tags":["swift"],"icon":"dragonfly","color":"#3f7fb8","desc":"The first 4 seconds of each attack don't count against your speed.","stats":{"grace_seconds":4}},
 {"id":"rapid_fire","name":"Rapid Fire","rarity":"common","max":3,"tags":["swift"],"icon":"arrows","color":"#d9822b","desc":"Maximum speed multiplier +0.25.","stats":{"speed_cap_bonus":0.25}},
 {"id":"deep_focus","name":"Deep Focus","rarity":"uncommon","max":3,"tags":["deliberate"],"icon":"teacup","color":"#4c8a37","desc":"+1% damage for every second you spend on an attack (up to +60%).","stats":{"calm_damage":0.01}},
 {"id":"tea_ceremony","name":"Tea Ceremony","rarity":"rare","max":1,"tags":["deliberate"],"icon":"teacup","color":"#8a5a2b","desc":"Enemies have +1 patience and your speed multiplier never drops below x1.","stats":{"patience_bonus":1,"speed_floor":1.0}},
 {"id":"golden_nib","name":"Golden Nib","rarity":"uncommon","max":2,"tags":["fortune"],"icon":"quill","color":"#e3a92b","desc":"+1 damage for every 10 coins you hold.","stats":{"coin_damage":1}},
 {"id":"lucky_find","name":"Lucky Find","rarity":"common","max":2,"tags":["fortune"],"icon":"clover","color":"#4c8a37","desc":"+1 Gold Leaf cell every attack.","stats":{"extra_gold":1}},
 {"id":"keen_seal","name":"Keen Seal","rarity":"uncommon","max":2,"tags":["precise"],"icon":"seal","color":"#c2412d","desc":"+1 Vermilion Seal cell every attack.","stats":{"extra_seal":1}},
 {"id":"curator","name":"Curator","rarity":"common","max":3,"tags":["picture"],"icon":"frame","color":"#a8701a","desc":"Every blessing you claim also gives 3 coins.","stats":{"blessing_coins":3}},
 {"id":"keen_collector","name":"Keen Collector","rarity":"rare","max":1,"tags":["picture"],"icon":"magnifier","color":"#7a3d8f","desc":"Claim blessings even with 1 missed cell, as long as nothing is wrong.","stats":{"near_blessing":1}},
 {"id":"bulwark","name":"Bulwark","rarity":"uncommon","max":2,"tags":["guardian"],"icon":"shield","color":"#2f5d8a","desc":"Mistakes your shield blocks deal 3 damage to the enemy.","stats":{"thorns":3}},
 {"id":"field_medic","name":"Field Medic","rarity":"rare","max":1,"tags":["guardian"],"icon":"teacup","color":"#c2412d","desc":"Heal 1 heart after every enemy you defeat.","stats":{"heal_per_fight":1}},
]

SIGNATURE = [
 ("apprentice","well_rounded","Well-Rounded","star","Every different style you own adds +5% damage.",{"rounded_damage":0.05},[]),
 ("purist","logic_engine","Logic Engine","grid","Perfect attacks deal +60% damage and exact lines +2.",{"perfect_damage_mult":0.6,"line_damage":2},["precise"]),
 ("scholar","encyclopedia","Encyclopedia","book","+2 hints every stage, and +4% damage per hint you're holding.",{"hints_per_stage":2,"hint_damage":0.04},["deliberate"]),
 ("gambler","loaded_deck","Loaded Deck","dice","+2 Gold Leaf and +1 Vermilion Seal cells every attack.",{"extra_gold":2,"extra_seal":1},["fortune"]),
 ("perfectionist","flawless_form","Flawless Form","target","Perfect attacks deal +100% damage.",{"perfect_damage_mult":1.0},["precise"]),
 ("speedrunner","sprint","Sprint","dragonfly","Maximum speed multiplier +0.75.",{"speed_cap_bonus":0.75},["swift"]),
 ("sapper","seismic_charge","Seismic Charge","flame","Safe digs deal +0.5 damage each.",{"sapper_dig_damage":0.5},[]),
 ("tinkerer","overdrive","Overdrive","gear","Ledgers drain twice as fast.",{"tink_ledger":1.0},[]),
 ("survivor","swarm_bane","Swarm Bane","moth","Turret damage +50%.",{"surv_damage":0.5},[]),
 ("calligrapher","ink_meditation","Ink Meditation","brush","Your time-based damage bonus can reach 40% higher.",{"calm_cap":0.4},["deliberate"]),
 ("alchemist","philosophers_ink","Philosopher's Ink","bottle","Every blessing you claim triggers twice.",{"double_blessing":1},["picture"]),
]

MASTER = [
 ("first_victory","golden_brush","Golden Brush","brush","+25% damage.",{"damage_mult":0.25},[]),
 ("win_hard","compass_rose","Compass Rose","compass","Enemies have +2 patience.",{"patience_bonus":2},["deliberate"]),
 ("win_hardest","crown_of_ink","Crown of Ink","crown","Every style set counts 1 extra piece.",{"set_bonus_all":1},[]),
 ("versatile","spirit_lantern","Spirit Lantern","lantern","+2 max hearts.",{"max_hearts":2},["guardian"]),
 ("speed_demon","lightning_script","Lightning Script","bolt","Speed cap +1 and +25% damage at x2 speed or better.",{"speed_cap_bonus":1.0,"swift_burst":0.25},["swift"]),
 ("deep_thinker","hourglass_of_ages","Hourglass of Ages","hourglass","+1% damage per second spent on an attack, and that bonus can reach 40% higher.",{"calm_damage":0.01,"calm_cap":0.4},["deliberate"]),
 ("flawless","perfect_circle","Perfect Circle","target","Perfect attacks +100% damage, exact lines +2.",{"perfect_damage_mult":1.0,"line_damage":2},["precise"]),
 ("streak_master","endless_ink","Endless Ink","drop","Streaks trigger 2 fills sooner and free cells chain.",{"streak_reduce":2,"streak_chain":1},["streak"]),
 ("collector","gallery","The Gallery","frame","Every blessing triggers twice.",{"double_blessing":1},["picture"]),
 ("tycoon","midas_seal","Midas Seal","coin","+1 damage per 10 coins held and +2 Gold Leaf cells.",{"coin_damage":1,"extra_gold":2},["fortune"]),
 ("untouchable","aegis","Aegis","shield","+2 free mistakes per attack; blocked mistakes deal 4 damage.",{"mistake_tolerance":2,"thorns":4},["guardian"]),
 ("set_master","prism","Prism","gem","Blessings with 1 missed cell still count, and give 5 coins.",{"near_blessing":1,"blessing_coins":5},["picture"]),
]

FEATS = [
 {"id":"first_victory","name":"First Victory","desc":"Win a run.","type":"win"},
 {"id":"win_hard","name":"Seasoned Scribe","desc":"Win a run on Hard.","type":"win_difficulty","value":"hard"},
 {"id":"win_hardest","name":"Master Scribe","desc":"Win a run on Hardest.","type":"win_difficulty","value":"hardest"},
 {"id":"versatile","name":"Versatile","desc":"Win runs with 3 different characters.","type":"class_wins","value":3},
 {"id":"speed_demon","name":"Speed Demon","desc":"Land 12 attacks at your maximum speed in one run.","type":"run_stat","stat":"max_speed_attacks","value":12},
 {"id":"deep_thinker","name":"Deep Thinker","desc":"Make 10 perfect attacks that took longer than par in one run.","type":"run_stat","stat":"patient_perfects","value":10},
 {"id":"flawless","name":"Flawless","desc":"Make 15 perfect attacks in one run.","type":"run_stat","stat":"perfect_attacks","value":15},
 {"id":"streak_master","name":"Streak Master","desc":"Trigger 25 streak upgrades in one run.","type":"run_stat","stat":"streak_triggers","value":25},
 {"id":"collector","name":"Collector","desc":"Claim 12 blessings in one run.","type":"run_stat","stat":"blessings","value":12},
 {"id":"tycoon","name":"Tycoon","desc":"Hold 150 coins at once.","type":"run_stat","stat":"max_coins","value":150},
 {"id":"untouchable","name":"Untouchable","desc":"Win a run without losing a heart.","type":"no_damage_win"},
 {"id":"set_master","name":"Set Master","desc":"Complete a 6-piece style set.","type":"run_stat","stat":"max_set","value":6},
]

SYNERGIES = {
 "_doc":"Style sets. Every upgrade has a tag; owning 2/4/6 upgrades (copies count) of a tag activates that tier's stats. 'set_bonus_all' adds pieces to every set.",
 "order":["swift","deliberate","precise","streak","picture","fortune","guardian"],
 "sets":{
  "swift":{"name":"Swift","icon":"bolt","color":"#d9822b","blurb":"Fast attacks, high speed multipliers.","tiers":{"2":{"desc":"Speed cap +0.25","stats":{"speed_cap_bonus":0.25}},"4":{"desc":"+15% damage at x2 speed; first 2 seconds are free","stats":{"swift_burst":0.15,"grace_seconds":2}},"6":{"desc":"Speed cap +0.5, +25% damage at x2 speed","stats":{"speed_cap_bonus":0.5,"swift_burst":0.25}}}},
  "deliberate":{"name":"Deliberate","icon":"teacup","color":"#4c8a37","blurb":"Take your time; damage grows the longer you think.","tiers":{"2":{"desc":"Enemies +1 patience","stats":{"patience_bonus":1}},"4":{"desc":"+1% damage per second on an attack (up to +60%)","stats":{"calm_damage":0.01}},"6":{"desc":"Time bonus cap +40%; speed never below x1.25","stats":{"calm_cap":0.4,"speed_floor":1.25}}}},
  "precise":{"name":"Precise","icon":"target","color":"#c2412d","blurb":"Perfect boards and exact lines.","tiers":{"2":{"desc":"+1 damage per exact line","stats":{"line_damage":1}},"4":{"desc":"Perfect attacks +50%","stats":{"perfect_damage_mult":0.5}},"6":{"desc":"+1 Vermilion Seal; perfect attacks +50% more","stats":{"extra_seal":1,"perfect_damage_mult":0.5}}}},
  "streak":{"name":"Streak","icon":"flame","color":"#f08a3a","blurb":"Chains of correct fills that place free cells.","tiers":{"2":{"desc":"Streaks trigger 1 fill sooner","stats":{"streak_reduce":1}},"4":{"desc":"Free cells deal +2 damage","stats":{"free_cell_damage":2}},"6":{"desc":"Free cells chain; +4 damage per streak","stats":{"streak_chain":1,"streak_damage":4}}}},
  "picture":{"name":"Picture","icon":"frame","color":"#7a3d8f","blurb":"Hunt the hidden pictures and their blessings.","tiers":{"2":{"desc":"Blessings also give 3 coins","stats":{"blessing_coins":3}},"4":{"desc":"Claim blessings with 1 missed cell","stats":{"near_blessing":1}},"6":{"desc":"Blessings trigger twice","stats":{"double_blessing":1}}}},
  "fortune":{"name":"Fortune","icon":"coin","color":"#a8701a","blurb":"Coins, gold leaf and turning wealth into power.","tiers":{"2":{"desc":"+25% coins","stats":{"coin_mult":0.25}},"4":{"desc":"+1 damage per 10 coins held","stats":{"coin_damage":1}},"6":{"desc":"+2 Gold Leaf; +1 more damage per 10 coins","stats":{"extra_gold":2,"coin_damage":1}}}},
  "guardian":{"name":"Guardian","icon":"shield","color":"#2f5d8a","blurb":"Forgiving shields that strike back.","tiers":{"2":{"desc":"+1 free mistake per attack","stats":{"mistake_tolerance":1}},"4":{"desc":"Blocked mistakes deal 3 damage","stats":{"thorns":3}},"6":{"desc":"Heal 1 after each win; +1 max heart","stats":{"heal_per_fight":1,"max_hearts":1}}}}
 }
}

u = load('data/upgrades.json')
for x in u['upgrades']:
    x['tags'] = [TAGS[x['id']]]
ids = {x['id'] for x in u['upgrades']}
for n in NEW:
    assert n['id'] not in ids
    u['upgrades'].append(n)
for cls, uid, name, icon, desc, stats, tags in SIGNATURE:
    u['upgrades'].append({"id": uid, "name": name, "rarity": "signature", "max": 1, "class": cls, "tags": tags,
                          "icon": icon, "desc": "Signature (%s, level 3): %s" % (cls.capitalize(), desc), "stats": stats})
for feat, uid, name, icon, desc, stats, tags in MASTER:
    u['upgrades'].append({"id": uid, "name": name, "rarity": "masterwork", "max": 1, "feat": feat, "tags": tags,
                          "icon": icon, "desc": "Masterwork: " + desc, "stats": stats})
save('data/upgrades.json', u)
save('data/synergies.json', SYNERGIES)
save('data/feats.json', {"_doc": "Feats unlock Masterwork upgrades (upgrades.json 'feat').", "feats": FEATS,
                         "class_levels": {"max": 10, "base_xp": 80, "growth": 1.4, "damage_per_level": 0.03, "signature_level": 3}})

c = load('data/classes.json')
c['classes'].extend([
 {"id":"calligrapher","name":"The Calligrapher","color":"#2b2722","icon":"brush","unlock":"class_calligrapher",
  "desc":"Every stroke deliberate. No speed multiplier at all: damage grows the longer you spend on each attack.",
  "perks":["No speed multiplier (always x1)","+1.5% damage per second spent on an attack (up to +75%)","Enemies +1 patience"],
  "base":{"hearts":5,"hints":2,"coins":10},"stats":{"fixed_speed":1,"calm_damage":0.015,"calm_cap":0.15,"patience_bonus":1},"start_relics":[]},
 {"id":"alchemist","name":"The Alchemist","color":"#7a3d8f","icon":"bottle","unlock":"class_alchemist",
  "desc":"Transmutes pictures into power. Blessings are easier to claim, and every one you claim makes you permanently stronger this run.",
  "perks":["Claim blessings with 1 missed cell","Each blessing claimed: +5% damage for the rest of the run","Starts with Curator"],
  "base":{"hearts":5,"hints":2,"coins":10},"stats":{"near_blessing":1,"blessing_damage":0.05},"start_upgrades":["curator"],"start_relics":[]},
])
save('data/classes.json', c)
ul = load('data/unlocks.json')
idx = max(i for i, x in enumerate(ul['unlocks']) if x['category'] == 'Classes') + 1
ul['unlocks'][idx:idx] = [
 {"id":"class_calligrapher","category":"Classes","name":"The Calligrapher","cost":100,"desc":"Unlock the Calligrapher: slow, deliberate, devastating.","icon":"brush"},
 {"id":"class_alchemist","category":"Classes","name":"The Alchemist","cost":100,"desc":"Unlock the Alchemist: turn hidden pictures into power.","icon":"bottle"}]
save('data/unlocks.json', ul)
t = load('data/class_upgrades.json')
t['tracks']['calligrapher'] = [
 {"id":"cal_focus","name":"Steady Brush","icon":"brush","max":5,"base_cost":25,"growth":1.8,"per_level":{"stats":{"calm_damage":0.002}},"desc":"+0.2% damage per second per level."},
 {"id":"cal_patience","name":"Stillness","icon":"teacup","max":2,"base_cost":60,"growth":2.2,"per_level":{"stats":{"patience_bonus":1}},"desc":"Enemies +1 patience per level."},
 {"id":"cal_lines","name":"Clean Strokes","icon":"ruler","max":5,"base_cost":25,"growth":1.8,"per_level":{"stats":{"line_damage":1}},"desc":"+1 damage per exact line per level."},
 {"id":"cal_heart","name":"Calm Mind","icon":"heart","max":2,"base_cost":50,"growth":2.2,"per_level":{"base":{"hearts":1}},"desc":"+1 max heart per level."}]
t['tracks']['alchemist'] = [
 {"id":"alc_power","name":"Transmutation","icon":"bottle","max":5,"base_cost":30,"growth":1.8,"per_level":{"stats":{"blessing_damage":0.01}},"desc":"+1% damage per blessing claimed, per level."},
 {"id":"alc_coins","name":"Gilded Pictures","icon":"coin","max":5,"base_cost":20,"growth":1.7,"per_level":{"stats":{"blessing_coins":1}},"desc":"+1 coin per blessing per level."},
 {"id":"alc_hints","name":"Reagents","icon":"bulb","max":3,"base_cost":25,"growth":1.9,"per_level":{"base":{"hints":1}},"desc":"+1 starting hint per level."},
 {"id":"alc_heart","name":"Elixir","icon":"heart","max":2,"base_cost":50,"growth":2.2,"per_level":{"base":{"hearts":1}},"desc":"+1 max heart per level."}]
save('data/class_upgrades.json', t)

cb = load('data/combat.json')
cb['speed_min'] = 0.75
cb['speed_max'] = 2.0
cb['difficulties']['easy'].update({"stages": 2, "layout": "short"})
cb['difficulties']['hard'].update({"stages": 3, "layout": "medium"})
cb['difficulties']['hardest'].update({"stages": 4, "layout": "long"})
cb['calm_cap'] = 0.6
save('data/combat.json', cb)
print("ok", len(u['upgrades']))
