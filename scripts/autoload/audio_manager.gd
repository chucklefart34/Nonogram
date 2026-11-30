extends Node
## Audio with zero required assets.
##
## All sound effects are synthesized at startup, and a gentle ambient music
## loop is synthesized on a worker thread. To use your own audio, drop files
## into res://assets/audio/:
##   music.ogg            -> replaces the generated music loop
##   sfx/<name>.wav|.ogg  -> replaces a generated effect (names below)
## Missing files are simply ignored, so the game is always playable.

const RATE := 22050
const MUSIC_RATE := 16000
const SFX_NAMES := ["click", "fill", "mark", "mistake", "line", "complete", "coin", "reward",
	"boss", "hint", "unlock", "heart", "buy", "error"]

var sfx := {}
var _players: Array = []
var _next := 0
var _music: AudioStreamPlayer
var _music_task := -1
var _music_bytes := PackedByteArray()
var _sound_on := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	for i in 12:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	_music.volume_db = -4.0
	add_child(_music)
	_build_sfx()
	_start_music()


func _setup_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


func apply_settings(s: Dictionary) -> void:
	_sound_on = bool(s.get("sound", true))
	_set_bus("Master", float(s.get("master", 0.9)))
	_set_bus("Music", float(s.get("music", 0.6)))
	_set_bus("SFX", float(s.get("sfx", 0.8)))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), not _sound_on)


func _set_bus(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))
	AudioServer.set_bus_mute(idx, linear <= 0.001)


func play(sound: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if not _sound_on or not sfx.has(sound):
		return
	var p: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = sfx[sound]
	p.pitch_scale = clampf(pitch, 0.25, 4.0)
	p.volume_db = volume_db
	p.play()


## Lowers the music pitch for tense moments (boss fights).
func set_mood(mood: String) -> void:
	var target := 0.84 if mood == "boss" else 1.0
	var tw := create_tween()
	tw.tween_property(_music, "pitch_scale", target, 1.2)


# --- Synthesis ---------------------------------------------------------------
# "Field journal" palette: wood, brush and paper sounds, kalimba / marimba
# notes on a pentatonic scale, a temple bell (rin) for big moments, wind
# chimes for hints and taiko for bosses.

const KALIMBA := [[1.0, 1.0, 1.0], [5.93, 0.22, 4.0], [13.0, 0.06, 7.0]]
const MARIMBA := [[1.0, 1.0, 1.0], [3.93, 0.32, 3.0], [9.2, 0.08, 6.0]]
const RIN := [[1.0, 1.0, 1.0], [2.76, 0.55, 1.4], [5.4, 0.32, 2.0], [8.93, 0.16, 2.8]]
const WOOD := [[1.0, 1.0, 1.0], [2.31, 0.45, 1.8], [4.1, 0.15, 3.0]]


func _build_sfx() -> void:
	var b: PackedFloat32Array
	# UI tap: small wood block.
	b = _buf(0.08)
	b = _tone(b, 0.0, 1050.0, 0.08, 0.32, 70.0, WOOD)
	b = _noise(b, 0.0, 0.008, 0.08, 400.0, 0.9, true)
	sfx["click"] = _to_wav(b, RATE, false)
	# Fill: brush dab + soft marimba (board pitches it up along a stroke).
	b = _buf(0.3)
	b = _noise(b, 0.0, 0.07, 0.16, 45.0, 0.3, false)
	b = _tone(b, 0.004, 587.33, 0.28, 0.34, 16.0, MARIMBA)
	sfx["fill"] = _to_wav(b, RATE, false)
	# X mark: pencil tick.
	b = _buf(0.06)
	b = _noise(b, 0.0, 0.05, 0.22, 90.0, 0.6, true)
	b = _tone(b, 0.0, 2200.0, 0.03, 0.05, 140.0, WOOD)
	sfx["mark"] = _to_wav(b, RATE, false)
	# Mistake: dull wooden thunk.
	b = _buf(0.35)
	b = _tone(b, 0.0, 170.0, 0.35, 0.45, 13.0, [[1.0, 1.0, 1.0], [1.52, 0.35, 1.6], [2.7, 0.12, 2.5]], -40.0)
	b = _noise(b, 0.0, 0.05, 0.12, 60.0, 0.15, false)
	sfx["mistake"] = _to_wav(b, RATE, false)
	sfx["error"] = _wood_pair(240.0)
	# Kalimba figures.
	sfx["line"] = _kal([659.25, 880.0], 0.07, 0.6, 0.32)
	sfx["reward"] = _kal([783.99, 880.0, 1046.5, 1174.66, 1318.51], 0.065, 0.9, 0.28)
	sfx["heart"] = _kal([440.0, 349.23, 293.66], 0.11, 0.7, 0.3)
	# Victory: rin bell over a rising pentatonic run.
	b = _buf(2.6)
	b = _tone(b, 0.0, 784.0, 2.6, 0.3, 1.6, RIN)
	var run := [523.25, 587.33, 659.25, 783.99, 880.0, 1046.5]
	for k in run.size():
		b = _tone(b, 0.08 + k * 0.075, run[k], 0.8, 0.22, 5.0, KALIMBA)
	sfx["complete"] = _to_wav(b, RATE, false)
	b = _buf(2.2)
	b = _tone(b, 0.0, 659.25, 2.2, 0.28, 1.8, RIN)
	for k in 4:
		b = _tone(b, 0.1 + k * 0.09, [392.0, 523.25, 659.25, 1046.5][k], 0.8, 0.2, 5.0, KALIMBA)
	sfx["unlock"] = _to_wav(b, RATE, false)
	# Coins / purchases: small chimes.
	b = _buf(0.6)
	b = _tone(b, 0.0, 2093.0, 0.6, 0.16, 7.0, RIN)
	b = _tone(b, 0.05, 2637.0, 0.5, 0.12, 8.0, RIN)
	sfx["coin"] = _to_wav(b, RATE, false)
	b = _buf(0.7)
	for k in 3:
		b = _tone(b, k * 0.05, [1567.98, 2093.0, 2637.0][k], 0.6, 0.14, 7.0, RIN)
	sfx["buy"] = _to_wav(b, RATE, false)
	# Hint: wind chimes.
	b = _buf(1.4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var chimes := [1567.98, 1760.0, 2093.0, 2349.3, 2637.0]
	var t0 := 0.0
	for k in 6:
		b = _tone(b, t0, chimes[rng.randi_range(0, chimes.size() - 1)], 1.0, 0.1, 4.0, RIN)
		t0 += rng.randf_range(0.04, 0.12)
	sfx["hint"] = _to_wav(b, RATE, false)
	# Boss: taiko hits over a low drone.
	b = _buf(1.6)
	for h in [[0.0, 0.55], [0.3, 0.4], [0.75, 0.6]]:
		b = _tone(b, h[0], 82.0, 0.6, h[1], 9.0, [[1.0, 1.0, 1.0], [1.6, 0.3, 1.5]], -45.0)
		b = _noise(b, h[0], 0.08, float(h[1]) * 0.35, 35.0, 0.08, false)
	b = _tone(b, 0.0, 110.0, 1.6, 0.12, 1.4, [[1.0, 1.0, 1.0], [1.5, 0.6, 1.0]])
	sfx["boss"] = _to_wav(b, RATE, false)
	for nm in SFX_NAMES:
		for ext in ["wav", "ogg"]:
			var path := "res://assets/audio/sfx/%s.%s" % [nm, ext]
			if ResourceLoader.exists(path):
				var res: Resource = load(path)
				if res is AudioStream:
					sfx[nm] = res


func _buf(dur: float, rate: int = RATE) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(dur * rate))
	b.fill(0.0)
	return b


## Adds a struck tone. partials: [[ratio, amp, decay_mult], ...]
func _tone(b: PackedFloat32Array, start: float, f: float, dur: float, vol: float, decay: float,
		partials: Array, sweep: float = 0.0, rate: int = RATE) -> PackedFloat32Array:
	var i0 := int(start * rate)
	var n := mini(int(dur * rate), b.size() - i0)
	var norm := 0.0
	for p in partials:
		norm += float(p[1])
	for k in partials.size():
		var ratio: float = partials[k][0]
		var amp: float = float(partials[k][1]) / norm * vol
		var dm: float = partials[k][2]
		var ph := 0.0
		for i in n:
			var t := float(i) / rate
			var ff := (f + sweep * t) * ratio
			if ff >= rate * 0.5:
				break
			ph += ff / rate
			var env := exp(-t * decay * dm) * minf(1.0, t * 600.0)
			b[i0 + i] += sin(TAU * ph) * amp * env
	return b


## Adds filtered noise. lp: one-pole low-pass coefficient (0..1); hp = high-pass.
func _noise(b: PackedFloat32Array, start: float, dur: float, vol: float, decay: float, lp: float, hp: bool, rate: int = RATE) -> PackedFloat32Array:
	var i0 := int(start * rate)
	var n := mini(int(dur * rate), b.size() - i0)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(start * 1000.0) + int(dur * 977.0) + 3
	var y := 0.0
	for i in n:
		var t := float(i) / rate
		var x := rng.randf_range(-1.0, 1.0)
		y += lp * (x - y)
		var v := (x - y) if hp else y
		b[i0 + i] += v * vol * exp(-t * decay) * minf(1.0, t * 2000.0)
	return b


func _kal(notes: Array, step: float, dur: float, vol: float) -> AudioStreamWAV:
	var b := _buf(dur + step * notes.size())
	for k in notes.size():
		b = _tone(b, step * k, notes[k], dur, vol, 5.5, KALIMBA)
	return _to_wav(b, RATE, false)


func _wood_pair(f: float) -> AudioStreamWAV:
	var b := _buf(0.2)
	b = _tone(b, 0.0, f, 0.12, 0.3, 30.0, WOOD)
	b = _tone(b, 0.07, f * 0.84, 0.12, 0.26, 30.0, WOOD)
	return _to_wav(b, RATE, false)


static func _to_wav(buf: PackedFloat32Array, rate: int, loop: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in buf.size():
		data.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = buf.size()
	return w


func _start_music() -> void:
	var custom := "res://assets/audio/music.ogg"
	if ResourceLoader.exists(custom):
		var res: Resource = load(custom)
		if res is AudioStreamOggVorbis:
			(res as AudioStreamOggVorbis).loop = true
			_music.stream = res
			_music.play()
			return
	_music_task = WorkerThreadPool.add_task(_generate_music)


func _process(_delta: float) -> void:
	if _music_task >= 0 and WorkerThreadPool.is_task_completed(_music_task):
		WorkerThreadPool.wait_for_task_completion(_music_task)
		_music_task = -1
		var w := AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate = MUSIC_RATE
		w.stereo = false
		w.data = _music_bytes
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = _music_bytes.size() / 2
		_music.stream = w
		_music.play()


## A 24-second summer-field loop: a warm chord pad, a sparse kalimba melody on
## a pentatonic scale and a faint breeze. Pad envelopes return to zero at each
## chord boundary and no melody note rings across the loop point, so it loops
## seamlessly.
func _generate_music() -> void:
	var chords := [
		[174.61, 220.0, 261.63, 329.63],   # Fmaj7
		[196.0, 246.94, 293.66, 329.63],   # G6
		[164.81, 196.0, 246.94, 293.66],   # Em7
		[220.0, 261.63, 329.63, 392.0],    # Am7
		[174.61, 220.0, 261.63, 329.63],   # Fmaj7
		[196.0, 261.63, 293.66, 392.0],    # Gsus4
	]
	var chord_len := 4.0
	var total := chord_len * chords.size()
	var n := int(total * MUSIC_RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	for i in n:
		var t := float(i) / MUSIC_RATE
		var ci := int(t / chord_len) % chords.size()
		var lt := fmod(t, chord_len)
		var env := pow(sin(PI * lt / chord_len), 1.6)
		var s := 0.0
		for f in chords[ci]:
			var ff: float = f
			s += sin(TAU * ff * 0.5 * t) * 0.35 + sin(TAU * ff * t * 1.002) * 0.18
		b[i] = s * env * 0.07
	# Kalimba melody: pentatonic, mostly chord tones, sparse.
	var penta := [523.25, 587.33, 659.25, 783.99, 880.0, 1046.5, 1174.66]
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var slot := 0.5
	var mt := 0.25
	while mt < total - 1.2:
		if rng.randf() < 0.5:
			var note: float = penta[rng.randi_range(0, penta.size() - 1)]
			b = _tone(b, mt, note, 1.0, 0.11 * rng.randf_range(0.7, 1.0), 4.0, KALIMBA, 0.0, MUSIC_RATE)
			if rng.randf() < 0.2:
				b = _tone(b, mt + 0.25, note * 0.75, 0.9, 0.07, 4.5, KALIMBA, 0.0, MUSIC_RATE)
		mt += slot
	# Breeze: low-passed noise swelling once per loop.
	var y := 0.0
	var nr := RandomNumberGenerator.new()
	nr.seed = 9
	for i in n:
		var tt := float(i) / MUSIC_RATE
		y += 0.02 * (nr.randf_range(-1.0, 1.0) - y)
		b[i] += y * 0.35 * (0.5 - 0.5 * cos(TAU * tt / total))
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(b[i], -1.0, 1.0) * 30000.0))
	_music_bytes = bytes
