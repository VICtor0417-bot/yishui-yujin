extends Node
## Autoload "Audio": music with crossfades, ambience loops and a pooled SFX
## player. Every lookup is by id; missing files are ignored (warned once), so
## gameplay code may reference sounds before the asset exists.
##
##   Audio.play_music("battle")          # crossfade to res://assets/audio/music/battle.ogg
##   Audio.play_ambience("amb_rain")     # res://assets/audio/amb/amb_rain.ogg
##   Audio.sfx("clash", -3.0, 1.0, 0.08) # res://assets/audio/sfx/clash.wav (or .ogg)

const MUSIC_DIR := "res://assets/audio/music/"
const SFX_DIR := "res://assets/audio/sfx/"
const AMB_DIR := "res://assets/audio/amb/"
const EXTENSIONS := [".ogg", ".wav", ".mp3"]
## Music ids that should play once instead of looping.
const ONE_SHOT := ["farewell_song", "tension", "lament", "ending"]
## Legacy sounds from the prototype, used when a new id is missing.
const LEGACY := {
	"clash": "res://assets/clash.wav", "swing_light": "res://assets/swing.wav",
	"swing_heavy": "res://assets/swing.wav", "hit_wood": "res://assets/wood_hit.wav",
}
const SFX_VOICES := 20

var current_music := ""
var current_ambience := ""
var music_ducked := 0.0

var _music: Array[AudioStreamPlayer] = []
var _music_active := 0
var _amb: Array[AudioStreamPlayer] = []
var _amb_active := 0
var _sfx: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _cache := {}
var _missing := {}
var _fades: Array[Dictionary] = []  # {player, from, to, t, dur, stop}
var _last_usec := 0
var _sfx_cooldown := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Music", "SFX", "Ambience"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus)
			AudioServer.set_bus_send(idx, "Master")
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = "Music"
		m.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(m)
		_music.append(m)
		var a := AudioStreamPlayer.new()
		a.bus = "Ambience"
		a.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(a)
		_amb.append(a)
	for i in SFX_VOICES:
		var s := AudioStreamPlayer.new()
		s.bus = "SFX"
		s.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(s)
		_sfx.append(s)
	apply_volumes()


func apply_volumes() -> void:
	var game := get_node_or_null("/root/Game")
	if game == null:
		return
	var s: Dictionary = game.settings
	_set_bus("Music", float(s.music), music_ducked)
	_set_bus("SFX", float(s.sfx), 0.0)
	_set_bus("Ambience", float(s.ambience), 0.0)


func _set_bus(bus: String, linear: float, offset_db: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.001)) + offset_db)


func _resolve(dir: String, id: String) -> AudioStream:
	var key := dir + id
	if _cache.has(key):
		return _cache[key]
	var stream: AudioStream = null
	for ext in EXTENSIONS:
		var path: String = dir + id + ext
		if ResourceLoader.exists(path):
			stream = load(path)
			break
	if stream == null and dir == SFX_DIR and LEGACY.has(id) and ResourceLoader.exists(LEGACY[id]):
		stream = load(LEGACY[id])
	if stream == null and not _missing.has(key):
		_missing[key] = true
		print_verbose("Audio: missing ", key)
	_cache[key] = stream
	return stream


func has_sound(kind: String, id: String) -> bool:
	var dir: String = {"music": MUSIC_DIR, "sfx": SFX_DIR, "amb": AMB_DIR}.get(kind, SFX_DIR)
	return _resolve(dir, id) != null


func _set_loop(stream: AudioStream, loop: bool) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = loop
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = loop
	elif stream is AudioStreamWAV:
		var w := stream as AudioStreamWAV
		if loop:
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = int(w.get_length() * w.mix_rate)
		else:
			w.loop_mode = AudioStreamWAV.LOOP_DISABLED


# ---------------------------------------------------------------- music

func play_music(id: String, fade: float = 1.5, volume_db: float = 0.0, from_position: float = 0.0) -> void:
	if id == "":
		stop_music(fade)
		return
	if id == current_music and _music[_music_active].playing:
		return
	var stream := _resolve(MUSIC_DIR, id)
	current_music = id
	var old := _music[_music_active]
	if old.playing:
		_fade(old, old.volume_db, -60.0, fade, true)
	if stream == null:
		return
	_set_loop(stream, not ONE_SHOT.has(id))
	_music_active = 1 - _music_active
	var p := _music[_music_active]
	_cancel_fades(p)
	p.stream = stream
	p.volume_db = -60.0 if fade > 0.0 else volume_db
	p.play(from_position)
	if fade > 0.0:
		_fade(p, -60.0, volume_db, fade, false)


func stop_music(fade: float = 1.5) -> void:
	current_music = ""
	for p in _music:
		if p.playing:
			_fade(p, p.volume_db, -60.0, fade, true)


func music_position() -> float:
	var p := _music[_music_active]
	return p.get_playback_position() if p.playing else 0.0


## Lower the music bus while e.g. a dramatic line plays. duck(0) restores.
func duck(amount_db: float = -8.0) -> void:
	music_ducked = amount_db
	apply_volumes()


# ---------------------------------------------------------------- ambience

func play_ambience(id: String, fade: float = 2.0, volume_db: float = 0.0) -> void:
	if id == "":
		stop_ambience(fade)
		return
	if id == current_ambience and _amb[_amb_active].playing:
		return
	var stream := _resolve(AMB_DIR, id)
	current_ambience = id
	var old := _amb[_amb_active]
	if old.playing:
		_fade(old, old.volume_db, -60.0, fade, true)
	if stream == null:
		return
	_set_loop(stream, true)
	_amb_active = 1 - _amb_active
	var p := _amb[_amb_active]
	_cancel_fades(p)
	p.stream = stream
	p.volume_db = -60.0
	p.play()
	_fade(p, -60.0, volume_db, fade, false)


func stop_ambience(fade: float = 2.0) -> void:
	current_ambience = ""
	for p in _amb:
		if p.playing:
			_fade(p, p.volume_db, -60.0, fade, true)


# ---------------------------------------------------------------- sfx

## Fire-and-forget sound effect. Rapid repeats of the same id within 25 ms are
## merged so multi-hit attacks do not clip.
func sfx(id: String, volume_db: float = 0.0, pitch: float = 1.0, jitter: float = 0.0) -> AudioStreamPlayer:
	var stream := _resolve(SFX_DIR, id)
	if stream == null:
		return null
	var now := Time.get_ticks_msec()
	if _sfx_cooldown.get(id, -1000) > now - 25:
		return null
	_sfx_cooldown[id] = now
	var p := _sfx[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx.size()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = maxf(0.05, pitch + randf_range(-jitter, jitter))
	p.play()
	return p


func stop_all_sfx() -> void:
	for p in _sfx:
		p.stop()


# ---------------------------------------------------------------- fades

func _fade(p: AudioStreamPlayer, from: float, to: float, dur: float, stop_after: bool) -> void:
	_cancel_fades(p)
	if dur <= 0.0:
		p.volume_db = to
		if stop_after:
			p.stop()
		return
	_fades.append({"p": p, "from": from, "to": to, "t": 0.0, "dur": dur, "stop": stop_after})


func _cancel_fades(p: AudioStreamPlayer) -> void:
	for i in range(_fades.size() - 1, -1, -1):
		if _fades[i].p == p:
			_fades.remove_at(i)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := 0.0 if _last_usec == 0 else clampf(float(now - _last_usec) / 1000000.0, 0.0, 0.1)
	_last_usec = now
	for i in range(_fades.size() - 1, -1, -1):
		var f: Dictionary = _fades[i]
		f.t += dt
		var k := clampf(f.t / f.dur, 0.0, 1.0)
		# Fade in perceptually (ease out), fade out linearly in dB.
		var p: AudioStreamPlayer = f.p
		p.volume_db = lerpf(f.from, f.to, k if f.to < f.from else 1.0 - pow(1.0 - k, 2.0))
		if k >= 1.0:
			if f.stop:
				p.stop()
			_fades.remove_at(i)
