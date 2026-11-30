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
	_music.volume_db = -6.0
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

func _build_sfx() -> void:
	sfx["click"] = _synth([[880.0, 0.0]], 0.05, "square", 0.25, 60.0)
	sfx["fill"] = _synth([[523.25, 0.0], [1046.5, 0.0]], 0.11, "sine", 0.45, 28.0)
	sfx["mark"] = _synth([[330.0, 0.0]], 0.06, "triangle", 0.35, 45.0)
	sfx["mistake"] = _synth([[155.0, -60.0], [164.0, -60.0]], 0.28, "square", 0.3, 9.0)
	sfx["line"] = _arp([659.25, 987.77], 0.07, 0.28, 0.35)
	sfx["complete"] = _arp([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.09, 0.7, 0.35)
	sfx["coin"] = _arp([1318.5, 1760.0], 0.05, 0.14, 0.25)
	sfx["reward"] = _arp([783.99, 987.77, 1174.66, 1567.98], 0.06, 0.45, 0.28)
	sfx["boss"] = _synth([[73.42, 0.0], [77.78, 0.0], [110.0, 0.0]], 1.4, "saw", 0.28, 2.2)
	sfx["hint"] = _synth([[600.0, 900.0]], 0.3, "sine", 0.35, 8.0)
	sfx["unlock"] = _arp([392.0, 523.25, 659.25, 783.99, 1046.5], 0.08, 0.6, 0.3)
	sfx["heart"] = _arp([440.0, 349.23, 261.63], 0.09, 0.35, 0.3)
	sfx["buy"] = _arp([987.77, 1318.5, 1975.5], 0.045, 0.2, 0.25)
	sfx["error"] = _synth([[220.0, 0.0]], 0.12, "square", 0.2, 25.0)
	for s in SFX_NAMES:
		for ext in ["wav", "ogg"]:
			var path := "res://assets/audio/sfx/%s.%s" % [s, ext]
			if ResourceLoader.exists(path):
				var res: Resource = load(path)
				if res is AudioStream:
					sfx[s] = res


## voices: [[start_freq, freq_sweep_per_sec], ...]
func _synth(voices: Array, dur: float, wave: String, vol: float, decay: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phases := []
	for v in voices:
		phases.append(0.0)
	for i in n:
		var t := float(i) / RATE
		var env := exp(-t * decay) * minf(1.0, t * 400.0)
		var s := 0.0
		for k in voices.size():
			var f: float = float(voices[k][0]) + float(voices[k][1]) * t
			phases[k] = fmod(float(phases[k]) + f / RATE, 1.0)
			s += _wave(wave, float(phases[k]))
		buf[i] = s / float(voices.size()) * env * vol
	return _to_wav(buf, RATE, false)


func _arp(notes: Array, step: float, dur: float, vol: float) -> AudioStreamWAV:
	var n := int((dur + step * notes.size()) * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	buf.fill(0.0)
	for k in notes.size():
		var start := int(step * k * RATE)
		var f: float = notes[k]
		var ph := 0.0
		for i in range(start, n):
			var t := float(i - start) / RATE
			ph = fmod(ph + f / RATE, 1.0)
			var env := exp(-t * 7.0) * minf(1.0, t * 300.0)
			buf[i] += (sin(TAU * ph) + 0.3 * sin(TAU * ph * 2.0)) * env * vol * 0.6
	return _to_wav(buf, RATE, false)


static func _wave(kind: String, ph: float) -> float:
	match kind:
		"square":
			return 1.0 if ph < 0.5 else -1.0
		"triangle":
			return 4.0 * absf(ph - 0.5) - 1.0
		"saw":
			return 2.0 * ph - 1.0
	return sin(TAU * ph)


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


## A 16-second ambient loop: Am - F - C - G pads with a soft plucked arpeggio.
## Every chord's envelope returns to zero at its boundary, so the loop is seamless.
func _generate_music() -> void:
	var chords := [
		[220.0, 261.63, 329.63], [174.61, 220.0, 261.63],
		[130.81, 196.0, 261.63], [196.0, 246.94, 293.66],
	]
	var chord_len := 4.0
	var n := int(chord_len * chords.size() * MUSIC_RATE)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var arp_step := 0.5
	for i in n:
		var t := float(i) / MUSIC_RATE
		var ci := int(t / chord_len) % chords.size()
		var lt := fmod(t, chord_len)
		var env := pow(sin(PI * lt / chord_len), 1.4)
		var chord: Array = chords[ci]
		var s := 0.0
		for f in chord:
			var ff: float = f
			s += sin(TAU * ff * 0.5 * t) * 0.5 + sin(TAU * ff * t * 1.003) * 0.25
		s *= env * 0.11
		# Arpeggio pluck
		var ai := int(lt / arp_step)
		var at := lt - float(ai) * arp_step
		var note: float = chord[ai % 3] * 2.0
		var pluck := sin(TAU * note * at) * exp(-at * 6.0) * minf(1.0, at * 200.0)
		s += pluck * 0.05 * env
		bytes.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 30000.0))
	_music_bytes = bytes
