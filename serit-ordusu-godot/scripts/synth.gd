extends Node
## Sound made on the fly: short tones and noise bursts are drawn once into small sample buffers,
## then played from a pool of players. A key with a gap keeps rapid sounds (gunfire, hits) from piling up.

const RATE := 22050
var muted := false
var sounds := {}
var notes := {}
var pool: Array[AudioStreamPlayer] = []
var nxt := 0
var last := {}
var clock := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in range(12):
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	seed(1234)
	sounds["gun_s"] = noise(0.07, 0.30, 2600.0)
	sounds["gun_b"] = noise(0.13, 0.42, 2000.0)
	sounds["hit"] = tone(150.0, 90.0, 0.05, "square", 0.10)
	sounds["thit"] = tone(110.0, 70.0, 0.05, "square", 0.11)
	sounds["gate"] = tone(600.0, 900.0, 0.07, "triangle", 0.22)
	sounds["edie"] = tone(240.0, 120.0, 0.08, "square", 0.12)
	sounds["brk"] = noise(0.35, 0.55, 2600.0)
	sounds["mine"] = noise(0.45, 0.75, 900.0)
	sounds["big"] = noise(0.6, 0.9, 900.0)
	sounds["shell"] = noise(0.45, 0.8, 900.0)
	sounds["tf"] = noise(0.3, 0.45, 900.0)
	sounds["rk"] = noise(0.3, 0.4, 900.0)
	sounds["wire"] = tone(900.0, 600.0, 0.05, "square", 0.10)
	sounds["spin"] = tone(700.0, 300.0, 0.06, "square", 0.12)
	sounds["ui"] = tone(700.0, 1050.0, 0.12, "triangle", 0.28)
	sounds["coin"] = tone(880.0, 1320.0, 0.15, "triangle", 0.28)
	sounds["down"] = tone(260.0, 130.0, 0.25, "saw", 0.22)
	sounds["horn"] = tone(196.0, 98.0, 0.5, "saw", 0.22)


func _process(delta: float) -> void:
	clock += delta


func _stream(data: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in range(data.size()):
		bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = bytes
	return s


func tone(f0: float, f1: float, dur: float, wave: String, vol: float) -> AudioStreamWAV:
	var n := int(dur * RATE) + 64
	var d := PackedFloat32Array()
	d.resize(n)
	var ph := 0.0
	for i in range(n):
		var t := float(i) / RATE
		var k := minf(1.0, t / dur)
		var f := f0 * pow(f1 / f0, k)
		ph = fmod(ph + f / RATE, 1.0)
		var w := 0.0
		if wave == "square":
			w = 1.0 if ph < 0.5 else -1.0
		elif wave == "saw":
			w = ph * 2.0 - 1.0
		elif wave == "triangle":
			w = 4.0 * absf(ph - 0.5) - 1.0
		else:
			w = sin(ph * TAU)
		var g := vol * pow(0.0001 / vol, k) if k < 1.0 else 0.0
		if i < 40:
			g *= float(i) / 40.0
		d[i] = w * g
	return _stream(d)


func noise(dur: float, vol: float, cut: float) -> AudioStreamWAV:
	var n := int(dur * RATE) + 64
	var d := PackedFloat32Array()
	d.resize(n)
	var y := 0.0
	for i in range(n):
		var k := minf(1.0, float(i) / RATE / dur)
		var fc := cut * pow(120.0 / cut, k)
		var a := clampf(TAU * fc / RATE, 0.0, 1.0)
		y += (randf() * 2.0 - 1.0 - y) * a
		var g := vol * pow(0.0001 / vol, k) if k < 1.0 else 0.0
		d[i] = y * g * 1.6
	return _stream(d)


func play(key: String, gap: float = 0.0, pitch: float = 1.0) -> void:
	if muted or not sounds.has(key):
		return
	if gap > 0.0:
		if last.has(key) and clock - float(last[key]) < gap:
			return
		last[key] = clock
	_go(sounds[key], pitch)


func _go(s: AudioStream, pitch: float) -> void:
	var p := pool[nxt]
	nxt = (nxt + 1) % pool.size()
	p.stream = s
	p.pitch_scale = pitch
	p.play()


## a short tune: one note after another, 0.11 s apart
func tune(freqs: Array, wave: String) -> void:
	if muted:
		return
	var i := 0
	for f in freqs:
		var key := wave + str(int(f))
		if not notes.has(key):
			notes[key] = tone(float(f), float(f) * 1.01, 0.18, wave, 0.22)
		var s: AudioStream = notes[key]
		get_tree().create_timer(i * 0.11, true).timeout.connect(_go.bind(s, 1.0))
		i += 1
