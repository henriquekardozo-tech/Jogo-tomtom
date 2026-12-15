extends Node
## Sons e músicas feitos por código (sintetizador simples). Nenhum arquivo de áudio externo.
## Melodias originais, as mesmas do protótipo.

const RATE := 22050
const MRATE := 16000
var on := true
var _cache := {}
var _players: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _song := ""
var _songs_cache := {}
var _radio: Array[AudioStreamWAV] = []     # "sílabas" da voz da Mestra no rádio (sem palavras de verdade)
var _static_p: AudioStreamPlayer           # chiado do rádio enquanto ela fala

const SONGS := {
	"calm": {"bpm": 78, "type": "tri", "vol": 0.05,
		"lead": [69,0,72,0,76,0,74,72,71,0,72,0,69,0,0,0,67,0,71,0,74,0,72,71,69,0,0,0,64,0,0,0],
		"bass": [45,0,0,0,52,0,0,0,43,0,0,0,50,0,0,0,41,0,0,0,48,0,0,0,40,0,0,0,47,0,0,0]},
	"sneak": {"bpm": 100, "type": "tri", "vol": 0.04,
		"lead": [57,0,0,60,0,0,57,0,56,0,0,59,0,0,56,0,57,0,0,60,0,0,64,0,63,0,62,0,0,0,0,0],
		"bass": [33,0,33,0,33,0,33,0,32,0,32,0,32,0,32,0,33,0,33,0,33,0,33,0,31,0,31,0,30,0,30,0]},
	"boss": {"bpm": 138, "type": "sq", "vol": 0.03,
		"lead": [69,0,71,72,0,71,69,0,76,0,74,72,71,0,0,0,69,0,71,72,0,74,76,0,77,0,76,74,72,0,71,0],
		"bass": [45,45,57,45,45,57,45,57,43,43,55,43,43,55,43,55,41,41,53,41,41,53,41,53,40,40,52,40,44,44,47,44]},
	"happy": {"bpm": 110, "type": "tri", "vol": 0.05,
		"lead": [72,0,76,0,79,0,76,0,77,0,81,0,79,0,0,0,76,0,79,0,84,0,83,81,79,0,0,0,0,0,0,0],
		"bass": [48,0,55,0,48,0,55,0,53,0,60,0,53,0,60,0,48,0,55,0,52,0,55,0,43,0,50,0,48,0,0,0]},
}

# Cada efeito é uma lista de notas: [tipo, f1, f2, duração, onda, volume, atraso]
# tipo "t" = tom, "n" = ruído (f1 = frequência do filtro)
const FX := {
	"coin": [["t",988,988,.07,"sq",.045,0],["t",1319,1319,.18,"sq",.045,.07]],
	"whoosh": [["t",250,900,.15,"tri",.08,0],["n",2500,0,.12,"",.04,0]],
	"hit": [["t",260,60,.25,"saw",.1,0],["t",800,200,.1,"sq",.05,0]],
	"block": [["t",150,130,.12,"sq",.08,0],["t",1800,1700,.05,"tri",.05,0]],
	"hurt": [["t",420,110,.35,"saw",.1,0]],
	"thump": [["t",110,38,.4,"sin",.35,0],["n",300,0,.2,"",.12,0]],
	"magic": [["t",523,523,.25,"tri",.07,0],["t",659,659,.25,"tri",.07,.08],["t",784,784,.25,"tri",.07,.16],["t",1047,1047,.25,"tri",.07,.24],["t",1319,1319,.25,"tri",.07,.32]],
	"giggle": [["t",190,150,.12,"sin",.22,0],["t",178,138,.12,"sin",.22,.14],["t",166,126,.12,"sin",.22,.28],["t",154,114,.12,"sin",.22,.42],["t",142,102,.12,"sin",.22,.56]],
	"light": [["t",600,1400,.25,"tri",.08,0]],
	"win": [["t",523,523,.3,"sq",.05,0],["t",659,659,.3,"sq",.05,.14],["t",784,784,.3,"sq",.05,.28],["t",659,659,.3,"sq",.05,.42],["t",784,784,.3,"sq",.05,.56],["t",1047,1047,.3,"sq",.05,.7]],
	"smash": [["t",320,80,.25,"sq",.07,0],["n",900,0,.25,"",.12,0]],
	"pop": [["t",500,1200,.1,"sin",.08,0]],
	"paper": [["n",3500,0,.18,"",.06,0]],
	"boing": [["t",180,520,.18,"sin",.16,0],["t",520,260,.2,"sin",.08,.15]],
	"step": [["n",500,0,.05,"",.035,0]],
	"door": [["t",200,140,.4,"saw",.03,0],["n",700,0,.35,"",.05,0]],
	"zap": [["n",4000,0,.45,"",.25,0],["t",1400,90,.35,"saw",.08,0]],
	"huh": [["t",420,620,.22,"sin",.12,0]],
	"alarm": [["t",880,880,.1,"sq",.06,0],["t",660,660,.1,"sq",.06,.09],["t",880,880,.1,"sq",.06,.18],["t",660,660,.1,"sq",.06,.27],["t",880,880,.1,"sq",.06,.36],["t",660,660,.1,"sq",.06,.45]],
	"chomp": [["t",300,120,.12,"sq",.06,0],["n",1200,0,.1,"",.06,0]],
	"levelup": [["t",392,396,.22,"tri",.08,0],["t",523,528,.22,"tri",.08,.07],["t",659,665,.22,"tri",.08,.14],["t",784,792,.22,"tri",.08,.21],["t",1047,1057,.22,"tri",.08,.28],["t",1319,1332,.22,"tri",.08,.35]],
	"buy": [["t",659,659,.15,"sq",.05,0],["t",880,880,.15,"sq",.05,.06],["t",1175,1175,.15,"sq",.05,.12]],
	"hook": [["t",1200,300,.12,"sq",.05,0],["t",200,700,.35,"tri",.07,.1]],
	"slam": [["t",90,30,.6,"sin",.4,0],["n",200,0,.5,"",.25,0]],
	"spider": [["n",5000,0,.03,"",.03,0],["n",5000,0,.03,"",.03,.05],["n",5000,0,.03,"",.03,.1],["n",5000,0,.03,"",.03,.15]],
	"jump": [["t",300,600,.12,"sq",.04,0]],
	"grab": [["t",900,1400,.08,"sq",.04,0]],
	"climb": [["t",500,300,.08,"tri",.05,0],["n",900,0,.12,"",.04,0]],
	"noise": [["n",2500,0,1.2,"",.08,0]],
	# falas: um "plim" quando a caixa abre e um bipe curtinho a cada sílaba (a voz muda de altura por personagem)
	"fala": [["t",660,880,.07,"tri",.05,0],["t",990,990,.09,"tri",.04,.06]],
	"blip": [["t",440,470,.045,"tri",.05,0]],
	"next": [["t",700,520,.05,"sin",.05,0]],
	"quiz_ok": [["t",523,523,.14,"tri",.07,0],["t",784,784,.14,"tri",.07,.1],["t",1047,1047,.3,"tri",.07,.2]],
	"quiz_no": [["t",330,250,.25,"tri",.07,0]],
	"radio_on": [["t",1650,1650,.05,"sq",.03,0],["n",2600,0,.14,"",.07,.05]],
	"radio_off": [["n",3000,0,.12,"",.07,0],["t",1250,1250,.04,"sq",.025,.11]],
	# plataforma velha da torre: rangido de ferro e o tombo
	"creak": [["t",340,260,.22,"saw",.025,0],["t",310,380,.16,"saw",.02,.14]],
	"crash": [["t",160,60,.35,"saw",.06,0],["n",1400,0,.3,"",.09,0],["n",4200,0,.12,"",.04,.12]],
	"click": [["t",2200,1800,.025,"sq",.04,0],["t",1500,1200,.03,"sq",.03,.05]],
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -3.0
	add_child(_music)
	_static_p = AudioStreamPlayer.new()
	_static_p.volume_db = -14.0
	add_child(_static_p)
	_build_radio.call_deferred()


# ---------------------------------------------------------------- rádio da Mestra
## Uma "sílaba" de rádio: voz enrolada, que não forma palavras, passando por um rádio velho.
func radio_word(pitch := 1.0) -> void:
	if _radio.is_empty():
		_build_radio()
	_play_stream(_radio[randi() % _radio.size()], pitch * randf_range(0.94, 1.06))


## Liga/desliga o chiado de fundo do rádio (pode chamar todo quadro).
func radio_static(v: bool) -> void:
	if v and not _static_p.playing:
		_static_p.stream = _static_loop()
		_static_p.play()
	elif not v and _static_p.playing:
		_static_p.stop()


func _play_stream(w: AudioStream, pitch: float) -> void:
	for p in _players:
		if not p.playing:
			p.stream = w
			p.pitch_scale = pitch
			p.play()
			return


func _static_loop() -> AudioStreamWAV:
	if _cache.has("_static"):
		return _cache["_static"]
	var n := RATE
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var hp_prev := 0.0
	var hp := 0.0
	for i in n:
		var x := randf() * 2.0 - 1.0
		lp += 0.35 * (x - lp)                 # tira o agudo demais
		hp = 0.92 * (hp + lp - hp_prev)       # tira o grave (som fino de rádio)
		hp_prev = lp
		var v := hp * 0.05 * (0.8 + 0.2 * sin(i * TAU * 3.0 / n))
		if randf() < 0.0009:
			v += randf_range(-0.12, 0.12)     # estalinhos
		buf[i] = v
	var w := _to_wav(buf, RATE, true)
	_cache["_static"] = w
	return w


## Monta as sílabas: um tom de voz com vogais (dois "formantes"), às vezes uma consoante de ruído no começo,
## e depois o "rádio": só os médios, um pouco de distorção e de chiado, e poucos bits.
func _build_radio() -> void:
	if not _radio.is_empty():
		return
	var vowels := [[800.0, 1200.0], [500.0, 1900.0], [320.0, 2300.0], [520.0, 900.0], [340.0, 800.0], [650.0, 1600.0]]
	for k in 10:
		var dur := randf_range(0.075, 0.13)
		var n := int(dur * RATE)
		var f0a := randf_range(205.0, 255.0)
		var f0b := f0a * randf_range(0.85, 1.18)
		var vw: Array = vowels[randi() % vowels.size()]
		var cons := randf() < 0.6
		var cons_n := int(randf_range(0.012, 0.03) * RATE)
		var buf := PackedFloat32Array()
		buf.resize(n + int(0.02 * RATE))
		var ph := 0.0
		var lp := 0.0
		var hp := 0.0
		var hp_prev := 0.0
		var nlp := 0.0
		for i in n:
			var t := float(i) / n
			var f0 := lerpf(f0a, f0b, t) * (1.0 + 0.012 * sin(i * TAU * 6.0 / RATE))
			ph += f0 / RATE
			var v := 0.0
			for h in range(1, 9):
				var fh := f0 * h
				var a := exp(-pow((fh - vw[0]) / 260.0, 2.0)) + 0.7 * exp(-pow((fh - vw[1]) / 380.0, 2.0)) + 0.08
				v += sin(ph * TAU * h) * a / h
			var env := minf(1.0, t * 12.0) * minf(1.0, (1.0 - t) * 6.0)
			var s := v * env * 0.55
			if cons and i < cons_n:
				var x := randf() * 2.0 - 1.0
				nlp += 0.6 * (x - nlp)
				s = s * (float(i) / cons_n) + (x - nlp) * 0.5 * (1.0 - float(i) / cons_n)
			# rádio: corta graves e agudos, distorce um pouco e diminui os bits
			lp += 0.45 * (s - lp)
			hp = 0.9 * (hp + lp - hp_prev)
			hp_prev = lp
			var r := tanh(hp * 2.4) * 0.5
			r += (randf() * 2.0 - 1.0) * 0.025
			r = roundf(r * 24.0) / 24.0
			buf[i] = r * 0.11
		_radio.append(_to_wav(buf, RATE))


func set_on(v: bool) -> void:
	on = v
	AudioServer.set_bus_mute(0, not on)


func play(id: String, pitch := 1.0) -> void:
	if not FX.has(id):
		return
	if not _cache.has(id):
		_cache[id] = _render(FX[id], RATE)
	for p in _players:
		if not p.playing:
			p.stream = _cache[id]
			p.pitch_scale = pitch
			p.play()
			return
	_players[0].stream = _cache[id]
	_players[0].play()


## Toca uma nota solta (usada em pequenos efeitos).
func tone(f1: float, f2: float, dur: float, wave := "sq", vol := 0.05) -> void:
	var key := "tone_%d_%d_%d_%s_%d" % [f1, f2, int(dur * 100), wave, int(vol * 1000)]
	if not _cache.has(key):
		_cache[key] = _render([["t", f1, f2, dur, wave, vol, 0]], RATE)
	for p in _players:
		if not p.playing:
			p.stream = _cache[key]
			p.pitch_scale = 1.0
			p.play()
			return


func music(name: String) -> void:
	if name == _song:
		return
	_song = name
	if name == "" or not SONGS.has(name):
		_music.stop()
		return
	if not _songs_cache.has(name):
		_songs_cache[name] = _render_song(SONGS[name])
	_music.stream = _songs_cache[name]
	_music.play()


# ---------------------------------------------------------------- síntese
static func _mf(n: float) -> float:
	return 440.0 * pow(2.0, (n - 69.0) / 12.0)


static func _wave(kind: String, ph: float) -> float:
	var f := ph - floorf(ph)
	match kind:
		"sq":
			return 1.0 if f < 0.5 else -1.0
		"saw":
			return f * 2.0 - 1.0
		"tri":
			return 1.0 - 4.0 * absf(f - 0.5)
		_:
			return sin(ph * TAU)


static func _add_note(buf: PackedFloat32Array, rate: int, n: Array) -> void:
	var kind: String = n[0]
	var f1: float = n[1]
	var f2: float = n[2]
	var dur: float = n[3]
	var wave: String = n[4]
	var vol: float = n[5]
	var start := int(float(n[6]) * rate)
	var count := int(dur * rate)
	var lp := 0.0
	var bp := 0.0
	var ph := 0.0
	var fc := 2.0 * sin(PI * minf(f1, rate * 0.45) / rate)
	for i in count:
		var idx := start + i
		if idx >= buf.size():
			break
		var t := float(i) / count
		var env := vol * pow(0.0001 / maxf(vol, 0.0002), t) if vol > 0.0001 else 0.0
		env *= minf(1.0, i / 40.0)
		var s := 0.0
		if kind == "t":
			var f := f1 * pow(maxf(f2, 20.0) / f1, t)
			ph += f / rate
			s = _wave(wave, ph)
		else:
			# ruído passando por um filtro passa-banda simples
			var x := randf() * 2.0 - 1.0
			var hp := x - lp - bp * 0.7
			bp += fc * hp
			lp += fc * bp
			s = bp * 1.6
		buf[idx] += s * env


static func _to_wav(buf: PackedFloat32Array, rate: int, loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		bytes.encode_s16(i * 2, int(clampf(buf[i] * 2.2, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = buf.size()
	return w


static func _render(notes: Array, rate: int) -> AudioStreamWAV:
	var total := 0.0
	for n in notes:
		total = maxf(total, float(n[6]) + float(n[3]))
	var buf := PackedFloat32Array()
	buf.resize(int((total + 0.05) * rate))
	for n in notes:
		_add_note(buf, rate, n)
	return _to_wav(buf, rate)


static func _render_song(s: Dictionary) -> AudioStreamWAV:
	var sp: float = 60.0 / float(s.bpm) / 2.0
	var lead: Array = s.lead
	var bass: Array = s.bass
	var vol: float = s.vol
	var kind: String = s.type
	var buf := PackedFloat32Array()
	buf.resize(int(sp * lead.size() * MRATE))
	for i in lead.size():
		var t0 := i * sp
		if lead[i] > 0:
			var f := _mf(lead[i])
			_add_note(buf, MRATE, ["t", f, f, sp * 1.8, kind, vol, t0])
			_add_note(buf, MRATE, ["t", f * 2.0, f * 2.0, sp * 0.8, "sin", vol * 0.35, t0])
		if bass[i] > 0:
			var fb := _mf(bass[i])
			_add_note(buf, MRATE, ["t", fb, fb * 0.99, sp * 1.6, "sin", vol * 2.2, t0])
	return _to_wav(buf, MRATE, true)
