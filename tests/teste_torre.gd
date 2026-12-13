extends Node
## Testa o CHEFE 2 (a Torre do Vento, medo de altura):
## 1) a subida: de cada plataforma o herói consegue pular e escalar até a próxima (sem pulo duplo);
## 2) a rajada de vento empurra menos quando ele está agachado;
## 3) a luta: acende cada farol, acerta a Vertigem enquanto ela está tonta, sobe e acende a luz da antena.
## Rodar:  godot --headless --fixed-fps 30 res://tests/teste_torre.tscn

var main: Node3D
var T: Node3D
var phase := "boot"
var wait := 0
var fails := 0
var i := 0
var t := 0.0
var start := Vector3.ZERO
var push := [0.0, 0.0]
var bi := 0
var tries := 0


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.perf_off = true


func _ok(c: bool, msg: String) -> void:
	print("[torre] %s  %s" % ["OK    " if c else "FALHOU", msg])
	if not c:
		fails += 1


func _dt() -> float:
	return minf(get_process_delta_time(), 0.05)


func _fast_talk() -> void:
	if main.d_cur != null:
		main.d_t = minf(main.d_t, 0.02)


func _place(p: Vector3) -> void:
	var pl = main.player
	pl.reset_moves()
	pl.velocity = Vector3.ZERO
	pl.on_ground = false
	pl.invuln = 9.0
	pl.global_position = p + Vector3(0, 0.03, 0)
	if T != null:
		T.best_i = -1
		T.checkpoint = p + Vector3(0, 0.03, 0)


func _process(_d: float) -> void:
	_fast_talk()
	match phase:
		"boot":
			wait += 1
			if wait > 20:
				main.ui.name_edit.text = "Teste"
				main.start_game()
				G.has_arm = true
				G.up = {"arm2": 1, "hook": 1, "grab": 1}
				main.apply_upgrades()
				main.clear_talk()
				main.start_torre()
				T = main.torre
				phase = "intro"
		"intro":
			# espera a conversa do começo acabar
			if G.phase == "torre":
				_ok(T.V.state == "voa", "a Vertigem aparece e a luta começa")
				i = -1
				phase = "climb_start"
		"climb_start":
			if i >= T.plats.size() - 1:
				phase = "gust_start"
				return
			var from: Vector3 = T.ENTRY if i < 0 else T.plats[i].pos
			var to: Vector3 = T.plats[i + 1].pos
			if i < 0:
				from = to + (Vector3(to.x, 0, to.z) - Vector3(T.TX, 0, 0)).normalized() * 2.6
				from.y = 0.0
			_place(from)
			start = from
			t = 0.0
			tries += 1
			T.gust = {}
			T.gust_cd = 99.0
			phase = "climb"
		"climb":
			G.phase = "torre"
			G.hearts = G.max_hearts
			T.gust_cd = 99.0
			var to: Vector3 = T.plats[i + 1].pos
			var pp: Vector3 = main.player.global_position
			var d := Vector2(to.x - pp.x, to.z - pp.z)
			# anda na direção da próxima plataforma (câmera com yaw 0: frente = -z)
			main.cam_yaw = 0.0
			main.player.cam_yaw = 0.0
			var dn := d.normalized() if d.length() > 0.3 else Vector2.ZERO
			main.test_move = Vector2(dn.x, -dn.y)
			var dt := _dt()
			if t > 0.15 and t - dt <= 0.15:
				main.player.jump_press()
			if t > 1.3 and t - dt <= 1.3 and main.player.on_ground and pp.y < to.y - 0.5:
				main.player.jump_press()      # segunda tentativa, como uma criança faria
			t += dt
			var c: Dictionary = T.plats[i + 1].c
			var on: bool = main.player.on_ground and absf(pp.y - c.top) < 0.1 and pp.x > c.x0 - 0.2 and pp.x < c.x1 + 0.2 and pp.z > c.z0 - 0.2 and pp.z < c.z1 + 0.2
			if on or t > 3.2:
				main.test_move = Vector2.ZERO
				_ok(on, "subir da plataforma %d para a %d (terminou em %s)" % [i, i + 1, str(pp)])
				i += 1
				phase = "climb_start"
		"gust_start":
			# rajada em pé e agachado, no meio da plataforma 4
			bi = 0
			phase = "gust_one"
		"gust_one":
			if bi >= 2:
				_ok(push[1] < push[0] * 0.4, "agachado o vento empurra bem menos (em pé %.2f, agachado %.2f)" % [push[0], push[1]])
				bi = 0
				phase = "fight_go"
				return
			var p: Vector3 = T.plats[4].pos
			_place(p)
			start = p
			main.sneak_toggle = bi == 1
			T.V.state = "voa"
			T.gust = {}
			T.gust_cd = 0.0
			t = 0.0
			phase = "gust_run"
		"gust_run":
			G.phase = "torre"
			main.test_move = Vector2.ZERO
			t += _dt()
			if OS.get_environment("DEBUG") != "" and int(t * 30) % 10 == 0:
				print("   vento %d t=%.2f agachado=%s rajada=%s knock=%s" % [bi, t, G.sneaking, str(T.gust.get("phase", "-")), str(main.player.knock)])
			var pp: Vector3 = main.player.global_position
			if t > 2.6 or pp.y < start.y - 0.5:
				push[bi] = Vector2(pp.x - start.x, pp.z - start.z).length() + (3.0 if pp.y < start.y - 0.5 else 0.0)
				main.sneak_toggle = false
				bi += 1
				phase = "gust_one"
		"fight_go":
			if bi >= T.beacons.size():
				_ok(T.V.state in ["fim", "off"] and T.stage == "topo", "Vertigem derrotada com os 3 faróis")
				phase = "top_go"
				return
			var b: Dictionary = T.beacons[bi]
			var p: Vector3 = T.plats[b.plat].pos
			_place(p.lerp(Vector3(b.pos.x, p.y, b.pos.z), 0.6))
			t = 0.0
			phase = "fight_light"
		"fight_light":
			G.phase = "torre"
			G.hearts = G.max_hearts
			t += _dt()
			if t > 0.3:
				if OS.get_environment("DEBUG") != "":
					var it = main.nearest_inter()
					print("   farol %d: perto=%s usado=%s etapa=%s vertigem=%s pos=%s farol=%s" % [bi, it.label if it != null else "-", T.beacons[bi].used, T.stage, T.V.state, str(main.player.global_position), str(T.beacons[bi].pos)])
				main.interact()
				_ok(T.beacons[bi].used and T.V.state == "tonta", "farol %d acende e deixa a Vertigem tonta" % (bi + 1))
				t = 0.0
				phase = "fight_hit"
		"fight_hit":
			G.phase = "torre"
			G.hearts = G.max_hearts
			t += _dt()
			var vp: Vector3 = T.V.pos
			var pp: Vector3 = main.player.global_position
			main.player.yaw = atan2(vp.x - pp.x, vp.z - pp.z)
			if fmod(t, 0.45) < _dt():
				main.attack()
			if T.V.state != "tonta" or t > 7.0:
				_ok(T.V.hp <= T.HP - (bi + 1) * 2, "acertou a Vertigem tonta (vida %d)" % T.V.hp)
				bi += 1
				phase = "fight_go"
		"top_go":
			var top: Dictionary = T.plats[T.plats.size() - 1]
			_place(top.pos + Vector3(0, 0, 1.6))
			t = 0.0
			phase = "top_use"
		"top_use":
			if t < 0.5:
				G.phase = "torre"
			t += _dt()
			if t > 0.5 and t - _dt() <= 0.5:
				main.interact()
			if G.phase == "end" or t > 40.0:
				_ok(G.phase == "end", "acendeu a luz da antena e a fase terminou")
				print("[torre] RESULTADO: %s" % ("TUDO CERTO" if fails == 0 else "%d FALHAS" % fails))
				get_tree().quit(0 if fails == 0 else 1)
