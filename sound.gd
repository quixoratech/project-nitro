extends Node
const RATE := 22050
var p := {}
var silent := false

func shot(key: String) -> void:
	if not silent: p[key].play()

func wav(sec: float, fn: Callable, loop: bool) -> AudioStreamWAV:
	var n := int(RATE * sec)
	var d := PackedByteArray()
	d.resize(n * 2)
	for i in n: d.encode_s16(i * 2, int(clampf(fn.call(float(i) / RATE), -1.0, 1.0) * 32000))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = d
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = n
	return s

func _ready() -> void:
	if silent: return
	for b in ["SFX", "Music"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	add("engine", wav(1.0, func(t): return 0.3 * sin(TAU * 55 * t) + 0.18 * sin(TAU * 110 * t) + 0.12 * fmod(t * 83.0, 1.0), true))
	add("tyre", wav(1.0, func(t): return randf_range(-0.25, 0.25) + 0.15 * sin(TAU * 900 * t), true))
	add("rain", wav(2.0, func(_t): return randf_range(-0.18, 0.18), true))
	add("hit", wav(0.3, func(t): return randf_range(-0.8, 0.8) * exp(-14.0 * t), false))
	add("nitro", wav(0.8, func(t): return randf_range(-0.5, 0.5) * sin(PI * t / 0.8), false))
	add("beep", wav(0.2, func(t): return 0.4 * sin(TAU * 520 * t), false))
	add("coin", wav(0.25, func(t): return 0.4 * sin(TAU * (880 if t < 0.1 else 1320) * t) * exp(-6.0 * t), false))
	var notes := [110, 110, 165, 147, 131, 131, 196, 165]
	add("music", wav(4.0, func(t):
		var beat := fmod(t, 0.25)
		return 0.25 * sin(TAU * notes[int(t * 2.0) % 8] * (2 if int(t * 4.0) % 2 else 1) * beat) * exp(-8.0 * beat), true), "Music")

func add(key: String, s: AudioStreamWAV, bus := "SFX") -> void:
	var a := AudioStreamPlayer.new()
	a.stream = s
	a.bus = bus
	add_child(a)
	p[key] = a

func loop(key: String, on: bool, pitch := 1.0) -> void:
	if silent: return
	p[key].pitch_scale = pitch
	if on != p[key].playing:
		if on: p[key].play()
		else: p[key].stop()

func volumes(sfx: float, music: float) -> void:
	if silent: return
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(sfx))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(music))
