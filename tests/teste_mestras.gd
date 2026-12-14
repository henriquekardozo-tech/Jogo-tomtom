extends Node
## Testa as CARTAS DAS MESTRAS: cada carta fica num lugar livre e alcançável, abre a pergunta,
## a resposta errada não libera nada, a certa libera o poder especial, e cada poder funciona.
## Rodar:  godot --headless --fixed-fps 30 res://tests/teste_mestras.tscn

var main: Node3D
var M: Node3D
var phase := "boot"
var wait := 0
var fails := 0
var ids: Array = []
var k := 0
var t := 0.0
var y0 := 0.0
var ymax := 0.0
var vmin := 0.0


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.perf_off = true
	main.talk_auto = true     # teste: as falas passam sozinhas


func _ok(c: bool, msg: String) -> void:
	print("[mestras] %s  %s" % ["OK    " if c else "FALHOU", msg])
	if not c:
		fails += 1


func _go_area(a: String) -> void:
	match a:
		"quarto":
			main.set_area("quarto")
			G.phase = "explore"
		"casa":
			main.casa.enter()
			main.clear_talk()
			G.phase = "casa"
		"lab":
			if main.lab == null:
				main.start_bonus()
			main.set_area("lab")
			main.clear_talk()
			G.phase = "bonus"
		"torre":
			if main.torre == null:
				main.start_torre()
			main.set_area("torre")
			main.clear_talk()
			G.phase = "torre"


func _process(dt: float) -> void:
	if main.d_cur != null:
		main.d_t = minf(main.d_t, 0.02)
	match phase:
		"boot":
			wait += 1
			if wait > 20:
				main.ui.name_edit.text = "Teste"
				main.start_game()
				G.has_arm = true
				G.up = {"arm2": 1, "jump2": 1, "hook": 1, "grab": 1}
				main.apply_upgrades()
				main.clear_talk()
				M = main.mestras
				ids = M.CARDS.keys()
				phase = "card"
		"card":
			if k >= ids.size():
				phase = "powers"
				return
			var id: String = ids[k]
			var c: Dictionary = M.CARDS[id]
			_go_area(c.area)
			var p: Vector3 = M.pos_of(id)
			var gy: float = G.ground_at(p.x, p.z, 0.3, p.y + 0.5)
			_ok(absf(gy - p.y) < 0.15, "%s: a carta está apoiada no chão/móvel (altura %.2f, chão %.2f)" % [id, p.y, gy])
			main.player.reset_moves()
			var spot := p + Vector3(0.9, 0.03, 0)
			for off in [Vector3(0.9, 0, 0), Vector3(-0.9, 0, 0), Vector3(0, 0, 0.9), Vector3(0, 0, -0.9), Vector3(0.6, 0, 0.6)]:
				if main.player.fits_at(p + off + Vector3(0, 0.05, 0)):
					spot = p + off + Vector3(0, 0.03, 0)
					break
			_ok(main.player.fits_at(spot + Vector3(0, 0.02, 0)), "%s: tem espaço para o herói do lado da carta" % id)
			main.player.global_position = spot
			t = 0.0
			phase = "read"
		"read":
			t += dt
			if t < 0.3:
				return
			var id: String = ids[k]
			var c: Dictionary = M.CARDS[id]
			var it = main.nearest_inter()
			_ok(it != null and it.label == "Ler a Carta da Mestra", "%s: aparece 'Ler a Carta da Mestra' (aparece: %s)" % [id, it.label if it != null else "nada"])
			main.interact()
			_ok(G.phase == "quiz" and main.ui.modals.quiz.wrap.visible, "%s: abriu a pergunta" % id)
			main.quiz_answer(1)
			_ok(G.phase == "quiz" and not G.bonus_on(id), "%s: resposta errada não libera o poder" % id)
			var mh: int = G.max_hearts
			var lv: int = G.hero_lv
			main.quiz_answer(0)
			_ok(G.bonus_on(id) and G.phase == "power", "%s: resposta certa libera '%s'" % [id, c.power])
			if id == "jaqueline":
				var extra := 0
				for l in range(lv + 1, G.hero_lv + 1):
					if l in [3, 5, 7]:
						extra += 1
				_ok(G.max_hearts - mh - extra == 1 and G.hearts == G.max_hearts, "Jaqueline: +1 coração e vida cheia (máximo %d)" % G.max_hearts)
			main.power_ok()
			_ok(G.phase != "quiz" and G.phase != "power", "%s: volta para o jogo (fase %s)" % [id, G.phase])
			k += 1
			phase = "card"
		"powers":
			_ok(M.drone != null, "Ada: o robozinho voador apareceu")
			_ok(G.cards.size() == M.CARDS.size(), "todas as %d cartas lidas" % M.CARDS.size())
			# Valentina: pulo duplo mais alto
			_go_area("torre")
			main.player.reset_moves()
			main.player.global_position = Vector3(main.torre.TX + 6.0, 0.03, 9.0)
			main.test_jump_hold = false
			y0 = main.player.global_position.y
			ymax = y0
			t = 0.0
			main.player.jump_press()
			phase = "jump2"
		"jump2":
			G.phase = "torre"
			t += minf(dt, 0.05)
			if t > 0.36 and t - minf(dt, 0.05) <= 0.36:
				main.player.jump_press()
			ymax = maxf(ymax, main.player.global_position.y)
			if t > 1.6:
				_ok(ymax - y0 > 3.0, "Valentina: pulo duplo bem alto (subiu %.2f)" % (ymax - y0))
				main.player.reset_moves()
				main.player.global_position = Vector3(main.torre.TX + 6.0, 0.03, 9.0)
				main.test_jump_hold = true
				main.player.jump_press()
				vmin = 0.0
				t = 0.0
				phase = "glide"
		"glide":
			G.phase = "torre"
			t += minf(dt, 0.05)
			if t > 0.9 and not main.player.on_ground:
				vmin = minf(vmin, main.player.vy)
			if t > 1.6 or (t > 0.9 and main.player.on_ground):
				main.test_jump_hold = false
				_ok(vmin > -2.5, "Amelia: segurando o pulo, cai devagar planando (velocidade %.2f)" % vmin)
				print("[mestras] RESULTADO: %s" % ("TUDO CERTO" if fails == 0 else "%d FALHAS" % fails))
				get_tree().quit(0 if fails == 0 else 1)
