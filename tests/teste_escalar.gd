extends Node
## Testa a ESCALADA de verdade (com controle simulado): o herói corre até cada móvel do quarto,
## pula (e pula de novo) e tem que subir pela beirada. Também confere as 3 pilhas do nível 2.
## Rodar:  godot --headless --fixed-fps 60 res://tests/teste_escalar.tscn
##         (MODO=pulo2|pulo|usar: pulo duplo, só um pulo, ou parar na frente e apertar Usar;
##          teste também com --fixed-fps 20, que é como um computador lento roda o site)

var main: Node3D
var jobs: Array = []
var ji := 0
var f := 0
var tt := 0.0
var modo := "pulo2"
var phase := "boot"
var wait := 0
var fails := 0
var results := {}


func _ready() -> void:
	if OS.get_environment("MODO") != "":
		modo = OS.get_environment("MODO")
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.perf_off = true      # teste: não muda os gráficos sozinho
	main.talk_auto = true     # teste: as falas passam sozinhas


func _process(_dt: float) -> void:
	if main.d_cur != null:
		main.d_t = minf(main.d_t, 0.02)
	match phase:
		"boot":
			wait += 1
			if wait > 20:
				main.ui.name_edit.text = "Teste"
				main.start_game()
				G.has_arm = true
				# como no jogo de verdade: braço com gancho e pegador (o gancho não pode roubar a escalada)
				G.up = {"arm2": 1, "hook": 1, "grab": 1}
				if modo == "pulo2":
					G.up["jump2"] = 1
				main.apply_upgrades()
				main.clear_talk()
				_make_jobs()
				phase = "job"
		"job":
			if ji >= jobs.size():
				_report()
				return
			var j: Dictionary = jobs[ji]
			var pl = main.player
			pl.reset_moves()
			pl.velocity = Vector3.ZERO
			pl.on_ground = false
			pl.invuln = 9.0
			pl.global_position = j.from
			pl.yaw = atan2(j.dir.x, j.dir.y)
			f = 0
			tt = 0.0
			phase = "run"
		"run":
			var j: Dictionary = jobs[ji]
			main.clear_talk()
			G.phase = "stealth" if j.has("pilha") else "explore"
			G.hearts = G.max_hearts
			main.cam_yaw = 0.0
			main.player.cam_yaw = 0.0
			# câmera com yaw 0: frente = -z, direita = +x
			var dt := minf(get_process_delta_time(), 0.05)
			main.test_move = Vector2(j.dir.x, -j.dir.y)
			if modo == "usar":
				# anda até encostar, para e aperta Usar (como uma criança faria)
				if tt > 0.45:
					main.test_move = Vector2.ZERO
				if (tt > 0.6 and tt - dt <= 0.6) or (tt > 1.0 and tt - dt <= 1.0) or (tt > 1.4 and tt - dt <= 1.4):
					main.interact()
			else:
				if (tt > 0.06 and tt - dt <= 0.06) or (modo == "pulo2" and tt > 0.3 and tt - dt <= 0.3):
					main.player.jump_press()
			tt += dt
			f += 1
			var p: Vector3 = main.player.global_position
			if OS.get_environment("DEBUG") != "" and f % 5 == 0:
				print("   f%d %s ground=%s climb=%s" % [f, str(p), main.player.on_ground, main.player.climb != null])
			var c: Dictionary = j.box
			var on_top: bool = main.player.on_ground and p.y > c.top - 0.08 and p.x > c.x0 - 0.15 and p.x < c.x1 + 0.15 and p.z > c.z0 - 0.15 and p.z < c.z1 + 0.15
			if j.has("pilha"):
				on_top = main.pilhas[j.pilha].got
			if on_top:
				j["done"] = true
			if tt >= 2.6 or j.get("done", false):
				var ok: bool = j.get("done", false)
				var key: String = j.name
				if not results.has(key):
					results[key] = []
				results[key].append("%s:%s" % [j.side, "sim" if ok else "não"])
				if j.get("must", false) and not ok:
					fails += 1
					print("[escalar] FALHOU  %s pelo lado %s (terminou em %s)" % [key, j.side, str(p)])
				if main.player.embedded():
					fails += 1
					print("[escalar] FALHOU  %s: ficou dentro do móvel em %s" % [key, str(p)])
				main.test_move = Vector2.ZERO
				ji += 1
				phase = "job"


func _make_jobs() -> void:
	var must := {"armario": ["frente", "leste", "oeste"], "prateleira_quadro": ["frente"], "mesa": ["frente"], "comoda": ["frente"], "livros": ["frente"]}
	if modo == "pulo":
		# sem pulo duplo: a prateleira fica em cima da cômoda (duas etapas) e na frente da mesa estão os livros
		must = {"armario": ["frente", "leste", "oeste"], "comoda": ["frente"], "mesa": ["fundo"]}
	elif modo == "usar":
		# botão Usar só escala móvel alto (o resto é com pulo)
		must = {"armario": ["frente", "leste", "oeste"]}
	for c in G.boxes:
		if c.x1 < -9.5 or c.x0 > 9.5 or c.has("bouncy") or c.get("noclimb", false):
			continue
		var h: float = c.top - c.bot
		if c.top < 0.5 or c.top > 4.2 or c.x1 - c.x0 < 0.5 or c.z1 - c.z0 < 0.5 or c.x1 - c.x0 > 6.0:
			continue
		var nm: String = str(c.get("name", ""))
		if nm == "":
			nm = "caixa(%.1f,%.1f,%.1f)" % [(c.x0 + c.x1) / 2.0, c.top, (c.z0 + c.z1) / 2.0]
		if absf(c.top - 2.64) < 0.01 and c.x0 < -7.0:
			nm = "prateleira_quadro"
		if absf(c.top - 1.3) < 0.01 and c.x0 > 2.5 and c.x0 < 2.7:
			nm = "comoda"
		for sd in [["frente", Vector2(0, 1)], ["fundo", Vector2(0, -1)], ["leste", Vector2(1, 0)], ["oeste", Vector2(-1, 0)]]:
			var n: Vector2 = sd[1]
			var fx: float = (c.x0 + c.x1) / 2.0 + n.x * ((c.x1 - c.x0) / 2.0 + 1.1)
			var fz: float = (c.z0 + c.z1) / 2.0 + n.y * ((c.z1 - c.z0) / 2.0 + 1.1)
			if absf(fx) > 8.7 or absf(fz) > 6.7:
				continue
			var gy: float = G.ground_at(fx, fz, 0.4, c.top - 0.3)
			var from := Vector3(fx, gy + 0.03, fz)
			if not main.player.fits_at(from):
				continue
			var j := {"box": c, "name": nm, "side": sd[0], "from": from, "dir": -n}
			if must.has(nm) and sd[0] in must[nm]:
				j["must"] = true
			jobs.append(j)
	# as 3 pilhas (no modo furtivo, sem Olhudos olhando)
	var arm: Dictionary = {}
	for c in G.boxes:
		if str(c.get("name", "")) == "armario":
			arm = c
	for o in main.olhudos:
		o.alive = false
	for pl in main.pilhas:
		pl.g.visible = true
	# pilhas: sai do chão perto de cada uma, corre e pula
	var pj := [["pilha_armario", 0, Vector3(-0.1, 0, -4.4), Vector2(0, -1)], ["pilha_quadro", 1, Vector3(-6.0, 1.0, -5.4), Vector2(0, -1)], ["pilha_tv", 2, Vector3(6.9, 0, -4.9), Vector2(1, 0)]]
	for q in pj:
		if modo == "usar" and q[0] != "pilha_armario":
			continue
		jobs.append({"box": {"top": 99.0, "x0": 0, "x1": 0, "z0": 0, "z1": 0}, "name": q[0], "side": "pegou", "from": q[2] + Vector3(0, 0.03, 0), "dir": q[3], "pilha": q[1], "must": true})
	var only := OS.get_environment("JOB")
	if only != "":
		jobs = jobs.filter(func(j): return only in j.name)
	print("[escalar] %d tentativas" % jobs.size())


func _report() -> void:
	var keys := results.keys()
	keys.sort()
	for k in keys:
		print("[escalar] %-22s %s" % [k, " ".join(results[k])])
	print("[escalar] modo %s" % modo)
	print("[escalar] RESULTADO: %s" % ("TUDO CERTO" if fails == 0 else "%d FALHAS" % fails))
	get_tree().quit(0 if fails == 0 else 1)
