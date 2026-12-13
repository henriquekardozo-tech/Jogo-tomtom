extends Node
## Teste rápido só da fase bônus (laboratório da Mestra). O teste completo é teste_automatico.tscn.
## Rodar:  godot --headless res://tests/teste_lab.tscn

var main: Node3D
var step := 0
var t := 0.0
var log_lines: Array[String] = []
var ok := true


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.perf_off = true      # teste: não muda os gráficos sozinho
	main.talk_auto = true     # teste: as falas passam sozinhas


func say(s: String) -> void:
	print("[teste] ", s)


func check(cond: bool, what: String) -> void:
	if cond:
		say("OK  " + what)
	else:
		say("FALHOU  " + what)
		ok = false


func wait_phase(ph: String, max_t: float) -> bool:
	return G.phase == ph or t > max_t


var total := 0.0


func _process(dt: float) -> void:
	t += dt
	total += dt
	if total > 600.0:
		say("FALHOU  o teste demorou demais (parou no passo %d, fase '%s')" % [step, G.phase])
		get_tree().quit(1)
		return
	# acelera as falas
	if main.d_cur != null:
		main.d_t = minf(main.d_t, 0.05)
	if step >= 23 and step <= 29 and main.lab == null:
		say("FALHOU  sem laboratório")
		get_tree().quit(1)
		return
	match step:
		0:
			if t > 0.5:
				main.ui.name_edit.text = "Teste"
				main.start_game()
				G.has_arm = true
				G.up = {"arm2": 1, "hook": 1, "grab": 1}
				main.player.backpack.visible = true
				main.apply_upgrades()
				main.clear_talk()
				main.start_bonus()
				step = 23
				t = 0.0
		23:
			if G.phase == "power" or t > 60.0:
				check(G.phase == "power", "Mestra ensina o primeiro poder")
				main.power_ok()
				check(main.lab.stage == "dash" and "dash" in G.powers, "aprendeu o Impulso")
				_next()
		24:
			var L = main.lab
			if t > 0.5 and t < 0.6:
				# cair no fosso volta para a beirada
				main.player.global_position = Vector3(L.X(-3.0), 0.6, 3.0)
			if t > 1.2 and not fell_ok:
				fell_ok = true
				check(main.player.global_position.y > L.FY - 0.2, "caiu no fosso de espuma e voltou para a beirada")
				main.player.global_position = Vector3(L.X(8.3), L.FY, 0.0)
				main.player.yaw = PI / 2
				main.player.body.rotation.y = PI / 2
			if t > 1.6 and not dashed:
				dashed = true
				main.player.use_power()
			if L.wall_broken or t > 6.0:
				check(L.wall_broken, "o Impulso derrubou a parede de caixas")
				_next()
		25:
			if G.phase == "power" or t > 30.0:
				check(G.phase == "power", "Mestra ensina a Lanterna")
				main.power_ok()
				check(main.lab.stage == "luz" and G.power == "luz", "aprendeu a Lanterna")
				_next()
		26:
			var L = main.lab
			var si := -1
			for i in L.sensors.size():
				if not L.sensors[i].done:
					si = i
					break
			if si >= 0:
				var sp: Vector3 = L.sensors[si].pos
				var stand := sp + (Vector3(0, 0, 5.0) if sp.z < -5.0 else Vector3(-5.0, 0, 0))
				main.player.global_position = Vector3(stand.x, L.FY, stand.z)
				var yw := atan2(sp.x - stand.x, sp.z - stand.z)
				main.player.yaw = yw
				main.player.body.rotation.y = yw
				if main.player.light_t <= 0.0:
					main.player.pw_cd.luz = 0.0
					main.player.use_power()
			if L.stage != "luz" or t > 40.0:
				check(L.stage == "luz_ok", "acendeu os 3 sensores com a Lanterna")
				_next()
		27:
			if G.phase == "power" or t > 30.0:
				check(G.phase == "power", "Mestra ensina o Escudo")
				main.power_ok()
				check(main.lab.stage == "escudo" and G.power == "escudo", "aprendeu o Escudo")
				_next()
		28:
			var L = main.lab
			main.player.global_position = Vector3(L.X(33.0), L.FY, 0.0)
			if main.player.shield_t <= 0.2:
				main.player.pw_cd.escudo = 0.0
				main.player.use_power()
			if L.stage != "escudo" or t > 60.0:
				check(L.stage == "escudo_ok", "devolveu as bolinhas e desligou os 2 canhões")
				_next()
		29:
			var L = main.lab
			if L.stage == "robo":
				var r: Dictionary = L.robot
				var pp: Vector3 = main.player.global_position
				if pp.x < L.X(42.0):
					main.player.global_position = Vector3(L.X(46.0), L.FY, 0.0)
				if r.state == "dark":
					G.power = "luz"
					var rp: Vector3 = r.pos
					var yw := atan2(rp.x - pp.x, rp.z - pp.z)
					main.player.yaw = yw
					main.player.body.rotation.y = yw
					if main.player.light_t <= 0.0:
						main.player.pw_cd.luz = 0.0
						main.player.use_power()
				elif r.state == "stun":
					main.player.global_position = r.pos + Vector3(-1.9, 0, 0)
					main.attack()
				else:
					G.power = "escudo"
					if main.player.shield_t <= 0.2:
						main.player.pw_cd.escudo = 0.0
						main.player.use_power()
			if G.phase == "torre" or G.phase == "end" or t > 120.0:
				check(L.stage == "fim", "venceu o Robô R-0")
				check(L.done, "conversa final com a Mestra")
				check(main.torre != null and G.phase == "torre", "depois do laboratório vai para o chefe 2 (Torre do Vento)")
				say("moedas %d, nível %d, xp %d, poderes %s" % [G.coins, G.hero_lv, G.xp, str(G.powers)])
				say("RESULTADO: " + ("TUDO CERTO" if ok else "TEM PROBLEMA"))
				get_tree().quit(0 if ok else 1)


var maxy := 0.0
var mom_far := false
var fell_ok := false
var dashed := false
var pressed := false


func _next() -> void:
	if step == 12:
		step = 50
		t = 0.0
		return
	step += 1
	t = 0.0
