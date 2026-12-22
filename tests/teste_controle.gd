extends Node
## Testa o CONTROLE DE VIDEOGAME: joga o nível 1 inteiro e passa por todas as janelas só com botões,
## analógico e gatilhos do controle (sem mouse e sem teclado), e confere os nomes dos botões nas dicas.
## Rodar:  godot --headless --fixed-fps 60 res://tests/teste_controle.tscn

var main: Node3D
var fails := 0


func _ok(c: bool, msg: String) -> void:
	print("[controle] %s  %s" % ["OK    " if c else "FALHOU", msg])
	if not c:
		fails += 1


func _send(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _btn(b: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		_send(e)
		await _frames(3)


func _axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	_send(e)


## O gatilho desce aos poucos, como num controle de verdade.
func _trigger(a: JoyAxis) -> void:
	for v in [0.1, 0.45, 0.7, 1.0, 1.0, 0.6, 0.2, 0.0]:
		_axis(a, v)
		await _frames(1)


func _open(id: String) -> bool:
	return main.ui.modals[id].wrap.visible


func _focus() -> Button:
	return get_viewport().gui_get_focus_owner() as Button


## Passa as falas com o X até acabar (ou até a fase mudar).
func _talk(max_n := 60) -> void:
	for i in max_n:
		if main.d_cur == null and main.dq.is_empty():
			return
		await _frames(12)
		if main.d_cur != null:
			await _btn(JOY_BUTTON_A)


func _wait(cond: Callable, sec: float) -> bool:
	for i in int(sec * 60.0):
		if cond.call():
			return true
		if main.reading():
			await _btn(JOY_BUTTON_A)
		await _frames(1)
	return cond.call()


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.perf_off = true
	await _frames(5)

	# --- menu
	await _btn(JOY_BUTTON_DPAD_DOWN)
	_ok(G.pad and _focus() != null, "menu: o controle escolhe um botão")
	await _btn(JOY_BUTTON_DPAD_RIGHT)
	for i in 14:
		if _focus() != null and _focus().text == "Começar!":
			break
		await _btn(JOY_BUTTON_DPAD_DOWN)
	_ok(_focus() != null and _focus().text == "Começar!", "menu: o direcional desce até Começar")
	await _btn(JOY_BUTTON_A)
	_ok(G.phase == "explore", "menu: X começa o jogo")

	# --- nível 1
	await _talk()
	_ok(main.d_cur == null, "X passa as falas")
	var p0: Vector3 = main.player.global_position
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	await _frames(30)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	await _frames(2)
	_ok(main.player.global_position.distance_to(p0) > 1.0, "analógico esquerdo anda")
	var yaw0: float = main.cam_yaw
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	await _frames(20)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_ok(absf(main.cam_yaw - yaw0) > 0.3, "analógico direito gira a câmera")
	main.player.global_position = Vector3(6.9, 0, 0.5)
	main.player.reset_moves()
	await _frames(10)
	_ok(main.ui.prompt_l.text.begins_with("[Triângulo]"), "a dica mostra o botão do PS5: " + main.ui.prompt_l.text)
	await _btn(JOY_BUTTON_Y)
	_ok(_open("letter"), "Triângulo lê a carta")
	await _frames(40)
	await _btn(JOY_BUTTON_A)
	_ok(not _open("letter"), "X guarda a carta")
	await _wait(func(): return main.pkg_s.landed and main.d_cur == null and main.dq.is_empty(), 20.0)
	main.player.global_position = main.pkg_s.pos + Vector3(0.9, 0, 0.9)
	main.player.reset_moves()
	await _frames(5)
	await _btn(JOY_BUTTON_Y)
	_ok(await _wait(func(): return _open("power"), 20.0), "Triângulo abre o pacote")
	_ok(main.ui.pow_text.text.contains("Quadrado"), "a janela do braço ensina o Quadrado")
	await _frames(40)
	await _btn(JOY_BUTTON_A)
	_ok(G.phase == "training", "X fecha a janela do braço")
	await _talk()
	for tw in main.towers:
		for i in 6:
			if G.phase != "training" or not tw.alive:
				break
			main.player.global_position = tw.pos + Vector3(0, 0, 1.6)
			main.player.reset_moves()
			main.player.yaw = PI
			await _frames(4)
			await _btn(JOY_BUTTON_X)
			await _frames(40)
	_ok(await _wait(func(): return _open("lvlcard"), 15.0), "Quadrado derruba as torres e o nível 1 termina")

	# --- fim de nível e Oficina
	G.coins = 60
	await _btn(JOY_BUTTON_A)
	_ok(_open("lvlcard"), "X apertado sem querer na hora não fecha a janela")
	await _frames(40)
	_ok(_focus() != null and _focus().text == "Próximo nível", "fim de nível: Próximo nível já escolhido")
	await _btn(JOY_BUTTON_DPAD_LEFT)
	await _btn(JOY_BUTTON_A)
	_ok(_open("shop"), "fim de nível: abre a Oficina")
	await _frames(40)
	await _btn(JOY_BUTTON_A)
	_ok(G.owned("jump2") == 1, "Oficina: X compra o Braço Mola")
	await _frames(5)
	await _btn(JOY_BUTTON_A)
	_ok(G.owned("arm2") == 1, "Oficina: continua escolhendo depois da compra")
	await _btn(JOY_BUTTON_B)
	_ok(not _open("shop") and G.level == 2 and not main.sneak_toggle, "Oficina: Bola volta e o nível 2 começa")
	await _wait(func(): return G.phase == "stealth", 30.0)
	_ok(G.phase == "stealth", "nível 2 começou")
	main.clear_talk()
	await _btn(JOY_BUTTON_BACK)
	_ok(_open("shop"), "Create abre a Oficina no jogo")
	await _btn(JOY_BUTTON_B)
	_ok(G.phase == "stealth", "Bola fecha a Oficina no jogo")

	# --- perdeu
	G.hearts = 1
	main.player.invuln = 0.0
	main.hurt_player(main.player.global_position + Vector3(1, 0, 0))
	_ok(_open("lose"), "perdeu: a janela abriu")
	await _frames(40)
	await _btn(JOY_BUTTON_A)
	_ok(not _open("lose") and G.phase == "stealth", "perdeu: X tenta de novo")

	# --- pergunta das Cartas das Mestras
	main.clear_talk()
	main.mestras.open("marta")
	await _frames(40)
	_ok(main.ui.legend.visible, "a faixa de baixo mostra os botões")
	var right := 0
	for i in 3:
		if main.ui.quiz_btns[i].get_meta("txt") == "Futebol":
			right = i
	var keys := [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_B]
	await _btn(keys[(right + 1) % 3])
	_ok(_open("quiz") and main.ui.quiz_msg.text != "", "pergunta: resposta errada pelo botão dela")
	await _btn(keys[right])
	_ok(not _open("quiz") and G.bonus_on("marta"), "pergunta: Quadrado, Triângulo ou Bola respondem direto")
	await _frames(40)
	await _btn(JOY_BUTTON_A)
	main.mestras.open("ada")
	await _frames(40)
	for i in 3:
		if not _open("quiz"):
			break
		await _btn(JOY_BUTTON_A)
		if _open("quiz"):
			await _btn(JOY_BUTTON_DPAD_DOWN)
	_ok(not _open("quiz") and G.bonus_on("ada"), "pergunta: escolhe e responde com o controle")
	await _frames(40)
	await _btn(JOY_BUTTON_A)
	_ok(not _open("power") and G.phase == "stealth", "pergunta: X fecha o poder ganho")

	# --- gatilhos
	G.powers = ["dash", "luz", "escudo"]
	G.power = "dash"
	await _trigger(JOY_AXIS_TRIGGER_LEFT)
	_ok(G.power == "luz", "L2 troca o poder uma vez só (%s)" % G.power)
	await _trigger(JOY_AXIS_TRIGGER_RIGHT)
	_ok(main.player.light_t > 0.0, "R2 usa o poder")

	# --- pausa
	await _btn(JOY_BUTTON_START)
	_ok(_open("pause") and get_tree().paused, "Options pausa o jogo")
	await _frames(40)
	_ok(_focus() != null and _focus().text == "Continuar", "pausa: Continuar já escolhido")
	var q0: String = G.quality
	await _btn(JOY_BUTTON_DPAD_DOWN)
	await _btn(JOY_BUTTON_A)
	_ok(not Sfx.on, "pausa: desliga o som")
	await _btn(JOY_BUTTON_A)
	await _btn(JOY_BUTTON_DPAD_DOWN)
	for i in 3:
		await _btn(JOY_BUTTON_A)
	_ok(Sfx.on and G.quality == q0, "pausa: troca os gráficos")
	await _btn(JOY_BUTTON_B)
	_ok(not _open("pause") and not get_tree().paused and G.phase == "stealth", "Bola volta para o jogo")

	# --- fim da fase, nomes dos botões e volta para o teclado
	G.phase = "end"
	main.ui.show_modal("end")
	await _frames(40)
	_ok(_focus() != null and _focus().text == "Jogar de novo", "fim da fase: Jogar de novo já escolhido")
	G.pad_xbox = true
	_ok(G.tx("{pular} {usar} {poder}") == "A Y RT", "controle Xbox mostra A, Y e RT")
	var k := InputEventKey.new()
	k.physical_keycode = KEY_W
	k.pressed = true
	_send(k)
	await _frames(3)
	_ok(not G.pad and _focus() == null and G.btn("usar") == "F", "no teclado as dicas e janelas voltam ao normal")
	print("[controle] RESULTADO: ", "TUDO CERTO" if fails == 0 else "%d FALHAS" % fails)
	get_tree().quit(1 if fails > 0 else 0)
