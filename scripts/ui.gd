extends CanvasLayer
## Toda a interface: criação do herói, HUD, falas, janelas (carta, oficina...) e botões de toque.

signal start_pressed
signal look_changed

const PINK := Color("#ff5d8f")
const YEL := Color("#ffd23f")
const CYAN := Color("#3ee6e0")
const INK := Color("#1d1442")
const PANEL := Color("#2a1f5c")

var OPT := {
	"gender": ["Menino", "Menina"],
	"skin": G.SKIN_COLORS,
	"style": G.HAIR_MAP.keys(),
	"hair": G.HAIR_COLORS,
	"outfit": G.OUTFIT_MAP.keys(),
}

var font: FontVariation
var font_b: FontVariation
var root: Control
var hud_box: Control
var hearts_c: Control
var coin_l: Label
var lv_l: Label
var xp_bar: ProgressBar
var pilhas_box: HBoxContainer
var obj_l: Label
var boss_box: Control
var boss_bar: ProgressBar
var toast_l: Label
var banner_box: VBoxContainer
var ban_small: Label
var ban_big: Label
var prompt_l: Label
var dlg: PanelContainer
var dlg_who: Label
var dlg_text: Label
var dlg_more: Label          # "toque para continuar", aparece quando a frase terminou de ser escrita
var jump_btn: Control        # botão Pular do celular (segurar = gancho)
var flash_r: ColorRect
var alarm_r: TextureRect
var vign: TextureRect
var modals := {}
var menu: Control
var name_edit: LineEdit
var menu_panel: PanelContainer
var menu_scroll: ScrollContainer
var touch_box: Control
var joy: Control
var sneak_btn: Control
var pw_box: HBoxContainer
var pw_name: Label
var pw_bar: ProgressBar
var pw_btn: Control
var pw_swap: Control
var shop_list: VBoxContainer
var shop_coins: Label
var top_r: HBoxContainer
var snd_btn: Button
var qual_btn: Button
var help_l: Label
var legend: PanelContainer   # faixa de baixo: qual botão do controle escolhe, confirma e volta
var legend_key := ""
var quiz_btns: Array[Button] = []
var pause_list: GridContainer
var pause_snd: Button
var pause_qual: Button
var nav_root: Control        # janela (ou menu) que o controle está navegando agora
var nav_t := 0.0             # há quanto tempo ela abriu
var nav_pad := false
var toast_t := 0.0
var ban_t := 0.0
var touch_br: Control        # botões de toque do canto direito
var view := Vector2(1280, 720)   # tamanho lógico da tela (o que os textos e botões "enxergam")
var portrait := false
var dlg_layout := ""         # para refazer a caixa de fala só quando muda (celular com botões na tela ou não)


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS     # a janela de pausa funciona com o jogo parado
	font = FontVariation.new()
	font.base_font = load("res://assets/fonts/Baloo2.ttf")
	font.variation_opentype = {"wght": 600}
	font_b = FontVariation.new()
	font_b.base_font = font.base_font
	font_b.variation_opentype = {"wght": 800}
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _theme()
	add_child(root)
	_overlays()
	_hud()
	_messages()
	_touch()
	_menu()
	_modals()
	legend = PanelContainer.new()
	legend.add_theme_stylebox_override("panel", _sb(Color(INK, 0.92), 18, 2, Color("#7b5cff"), 16))
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend.visible = false
	root.add_child(legend)
	Input.joy_connection_changed.connect(func(_d: int, on: bool):
		if not on and G.pad and can_pause():
			open_pause())      # a pilha do controle acabou: o jogo espera
	get_tree().root.size_changed.connect(_on_resize)
	_on_resize()


## Ajusta a tela ao aparelho. Celular em pé (retrato): tela base estreita.
## Celular deitado: tela base menor (520 a 720 de altura, pelo tamanho de verdade da tela),
## então letras, caixas e botões ficam maiores; os botões de toque continuam do mesmo tamanho para o dedo.
func _on_resize() -> void:
	var win := Vector2(get_tree().root.size)
	if win.x <= 0.0 or win.y <= 0.0:
		return
	portrait = win.y > win.x
	var css := G.screen_css()
	var short := minf(css.x, css.y)
	G.phone = G.touch and short < 600.0
	var base_h := 720
	if G.phone and not portrait:
		base_h = int(clampf(short * 1.35, 520.0, 720.0))
	var want := Vector2i(720, 1280) if portrait else Vector2i(int(round(base_h * 16.0 / 9.0)), base_h)
	if get_tree().root.content_scale_size != want:
		get_tree().root.content_scale_size = want
	var k := minf(win.x / want.x, win.y / want.y)
	view = win / k
	# botões de toque: o mesmo tamanho de verdade que tinham antes (senão cobrem meia tela)
	var ts := base_h / 720.0
	if touch_br:
		touch_br.scale = Vector2(ts, ts)
		joy.pivot_offset = Vector2(0, 220)
		joy.scale = Vector2(ts, ts)
	dlg_layout = ""
	_layout_dialog()
	place(top_r, 1.0, 0.0, -460, 14 + (100 if portrait else 0), 445, 50)
	if G.phone and not portrait:
		# celular deitado: o objetivo fica numa faixa ao lado do coração/moedas, abaixo dos botões de cima,
		# e a barra do chefe, o letreiro e os avisos descem um pouco para nada ficar em cima de nada
		top_r.pivot_offset = Vector2(445, 0)
		top_r.scale = Vector2(0.82, 0.82)
		var x0 := 300.0
		var ow := view.x - x0 - 20.0
		place(obj_l, 0.0, 0.0, x0, 58, ow, 40)
		place(boss_box, 0.0, 0.0, x0 + ow / 2.0 - 220.0, 122, 440, 50)
		place(banner_box, 0.5, 0.5, -400, -90, 800, 140)
		place(toast_l, 0.5, 0.5, -400, -10, 800, 40)
		place(prompt_l, 0.5, 1.0, -330, -222, 660, 44)
	else:
		top_r.scale = Vector2.ONE
		place(obj_l, 0.5, 0.0, -330, 70 + (110 if portrait else 0), 660, 40)
		place(boss_box, 0.5, 0.0, -220, 110 + (120 if portrait else 0), 440, 50)
		place(banner_box, 0.5, 0.5, -400, -190, 800, 140)
		place(toast_l, 0.5, 0.5, -400, 60, 800, 40)
		place(prompt_l, 0.5, 1.0, -330, -262 - (120 if portrait else 0), 660, 44)
	if menu_panel:
		menu_panel.position = Vector2(30, 560) if portrait else Vector2(24, 16)
		menu_scroll.custom_minimum_size = Vector2(600, 640) if portrait else Vector2(500, minf(640.0, view.y - 80.0))
		menu_panel.size = Vector2.ZERO


## Caixa de fala: larga para ler bem. No celular, enquanto o herói anda (fala que passa sozinha),
## ela fica entre o controle e os botões para não ficar embaixo deles.
func _layout_dialog() -> void:
	var with_btns := G.phone and touch_box != null and touch_box.visible and not portrait
	var key := "%s_%d_%d" % [with_btns, int(view.x), int(portrait)]
	if key == dlg_layout:
		return
	dlg_layout = key
	var w := 680.0 if portrait else minf(1000.0, view.x - 40.0)
	if with_btns:
		var ts := touch_br.scale.x
		w = minf(w, view.x - 2.0 * 330.0 * ts)
	place(dlg, 0.5, 1.0, -w / 2, -24 - (120 if portrait else 0), w, 10)
	dlg_text.custom_minimum_size = Vector2(w - 48, 0)


## Janela maior que a tela (celular): encolhe só o necessário, sempre centralizada.
func _fit(p: Control) -> void:
	if p.size.x <= 0.0 or p.size.y <= 0.0:
		return
	var avail := view - Vector2(24, 132 if legend.visible else 24)     # deixa livre a faixa dos botões do controle
	var k := minf(1.0, minf(avail.x / p.size.x, avail.y / p.size.y))
	p.pivot_offset = p.size / 2.0
	p.scale = Vector2(k, k)


# ---------------------------------------------------------------- tema
func _sb(c: Color, radius := 18, border := 0, bc := Color.WHITE, pad := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border)
	s.border_color = bc
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.6
	s.content_margin_bottom = pad * 0.6
	return s


func _theme() -> Theme:
	var t := Theme.new()
	t.default_font = font
	t.default_font_size = 22
	var bn := _sb(PINK, 16, 0, Color.WHITE, 16)
	bn.shadow_color = Color("#a8285a")
	bn.shadow_offset = Vector2(0, 5)
	bn.shadow_size = 0
	var bh := bn.duplicate() as StyleBoxFlat
	bh.bg_color = PINK.lightened(0.15)
	var bp := bn.duplicate() as StyleBoxFlat
	bp.bg_color = PINK.darkened(0.1)
	bp.shadow_offset = Vector2(0, 1)
	var bd := bn.duplicate() as StyleBoxFlat
	bd.bg_color = Color("#5a4f80")
	bd.shadow_color = Color("#3a3060")
	t.set_stylebox("normal", "Button", bn)
	t.set_stylebox("hover", "Button", bh)
	t.set_stylebox("pressed", "Button", bp)
	t.set_stylebox("disabled", "Button", bd)
	# escolhido com o controle de videogame: moldura branca em volta do botão
	var bf := _sb(Color(1, 1, 1, 0.12), 20, 5, Color.WHITE, 0)
	bf.set_expand_margin_all(6)
	t.set_stylebox("focus", "Button", bf)
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_font("font", "Button", font_b)
	t.set_font_size("font_size", "Button", 22)
	t.set_color("font_color", "Button", Color.WHITE)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.5))
	t.set_stylebox("panel", "PanelContainer", _sb(Color(PANEL, 0.96), 26, 4, Color("#7b5cff"), 26))
	t.set_stylebox("panel", "Panel", _sb(Color(PANEL, 0.96), 26, 4, Color("#7b5cff"), 26))
	t.set_stylebox("normal", "LineEdit", _sb(Color.WHITE, 14, 3, YEL, 14))
	t.set_stylebox("focus", "LineEdit", _sb(Color.WHITE, 14, 3, PINK, 14))
	t.set_color("font_color", "LineEdit", INK)
	t.set_font("font", "LineEdit", font_b)
	t.set_font_size("font_size", "LineEdit", 26)
	t.set_color("font_color", "Label", Color.WHITE)
	t.set_color("font_outline_color", "Label", INK)
	t.set_constant("outline_size", "Label", 0)
	var pbg := _sb(Color(0, 0, 0, 0.45), 8, 2, Color.WHITE, 0)
	var pfill := _sb(CYAN, 8, 0, Color.WHITE, 0)
	t.set_stylebox("background", "ProgressBar", pbg)
	t.set_stylebox("fill", "ProgressBar", pfill)
	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("separation", "HBoxContainer", 10)
	return t


func L(txt: String, size := 22, col := Color.WHITE, bold := false, outline := 0) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if bold:
		l.add_theme_font_override("font", font_b)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", INK)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func B(txt: String, cb: Callable, col := PINK) -> Button:
	var b := Button.new()
	b.text = txt
	if col != PINK:
		for st in ["normal", "hover", "pressed"]:
			var s := (root.theme.get_stylebox(st, "Button") as StyleBoxFlat).duplicate() as StyleBoxFlat
			s.bg_color = col if st == "normal" else (col.lightened(0.15) if st == "hover" else col.darkened(0.1))
			s.shadow_color = col.darkened(0.45)
			b.add_theme_stylebox_override(st, s)
		if col.get_luminance() > 0.6:
			b.add_theme_color_override("font_color", INK)
			b.add_theme_color_override("font_hover_color", INK)
			b.add_theme_color_override("font_focus_color", INK)
			b.add_theme_color_override("font_pressed_color", INK)
	b.pressed.connect(func(): Sfx.play("pop"); cb.call())
	b.focus_mode = Control.FOCUS_NONE
	return b


## Posiciona um controle preso a um ponto da tela (ax, ay de 0 a 1), com deslocamento e tamanho.
func place(c: Control, ax: float, ay: float, x: float, y: float, w: float, h: float) -> void:
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	c.offset_left = x
	c.offset_top = y
	c.offset_right = x + w
	c.offset_bottom = y + h


# ---------------------------------------------------------------- camadas de efeito
func _overlays() -> void:
	vign = TextureRect.new()
	vign.texture = _radial(Color(0.03, 0.01, 0.08, 0.0), Color(0.03, 0.01, 0.08, 0.7))
	vign.set_anchors_preset(Control.PRESET_FULL_RECT)
	vign.stretch_mode = TextureRect.STRETCH_SCALE
	vign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(vign)
	alarm_r = TextureRect.new()
	alarm_r.texture = _radial(Color(1, 0.1, 0.3, 0.0), Color(1, 0.1, 0.3, 0.75))
	alarm_r.set_anchors_preset(Control.PRESET_FULL_RECT)
	alarm_r.stretch_mode = TextureRect.STRETCH_SCALE
	alarm_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	alarm_r.modulate.a = 0.0
	root.add_child(alarm_r)
	flash_r = ColorRect.new()
	flash_r.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_r.color = Color(1, 1, 1, 0)
	root.add_child(flash_r)


func _radial(inner: Color, outer: Color) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, inner)
	g.set_color(1, outer)
	g.add_point(0.55, inner)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.05, 1.05)
	t.width = 256
	t.height = 256
	return t


func flash(c: Color, a := 0.6) -> void:
	flash_r.color = Color(c, a)
	var tw := create_tween()
	tw.tween_property(flash_r, "color:a", 0.0, 0.5)


# ---------------------------------------------------------------- HUD
class Hearts:
	extends Control
	var n := 5
	var full := 5

	func _draw() -> void:
		for i in n:
			var c := Vector2(20 + i * 40, 20)
			var col := Color("#ff4d6d") if i < full else Color("#3a2c5a")
			var pts := PackedVector2Array()
			for k in 40:
				var t := k / 40.0 * TAU
				var x := 16.0 * pow(sin(t), 3)
				var y := -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))
				pts.append(c + Vector2(x, y) * 1.05)
			draw_colored_polygon(pts, col)
			pts.append(pts[0])
			draw_polyline(pts, Color.WHITE, 2.5, true)

	func set_hearts(f: int, m: int) -> void:
		full = f
		n = m
		custom_minimum_size = Vector2(n * 40, 40)
		queue_redraw()


func _hud() -> void:
	hud_box = Control.new()
	hud_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_box.visible = false
	root.add_child(hud_box)
	var tl := VBoxContainer.new()
	tl.position = Vector2(18, 14)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_box.add_child(tl)
	hearts_c = Hearts.new()
	hearts_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_child(hearts_c)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_child(row)
	var coin := Control.new()
	coin.custom_minimum_size = Vector2(30, 30)
	coin.draw.connect(func():
		coin.draw_circle(Vector2(15, 17), 13, Color("#d99a00"))
		coin.draw_circle(Vector2(15, 15), 13, YEL)
		coin.draw_circle(Vector2(15, 15), 7, Color("#ffe58a")))
	row.add_child(coin)
	coin_l = L("0", 28, YEL, true, 8)
	row.add_child(coin_l)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(14, 0)
	row.add_child(sp)
	lv_l = L("Nv 1", 24, CYAN, true, 8)
	row.add_child(lv_l)
	xp_bar = ProgressBar.new()
	xp_bar.custom_minimum_size = Vector2(110, 14)
	xp_bar.show_percentage = false
	xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(xp_bar)
	# poder escolhido (aparece depois do laboratório da Mestra)
	pw_box = HBoxContainer.new()
	pw_box.visible = false
	pw_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_child(pw_box)
	pw_name = L("", 22, CYAN, true, 8)
	pw_box.add_child(pw_name)
	pw_bar = ProgressBar.new()
	pw_bar.custom_minimum_size = Vector2(90, 12)
	pw_bar.show_percentage = false
	pw_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pw_bar.add_theme_stylebox_override("fill", _sb(CYAN, 6, 0, Color.WHITE, 0))
	pw_box.add_child(pw_bar)
	pilhas_box = HBoxContainer.new()
	pilhas_box.visible = false
	tl.add_child(pilhas_box)
	pilhas_box.add_child(L("Pilhas:", 20, Color("#5dff7a"), true, 6))
	for i in 3:
		var p := Panel.new()
		p.custom_minimum_size = Vector2(18, 30)
		p.add_theme_stylebox_override("panel", _sb(Color(0.2, 0.2, 0.3), 5, 2, Color.WHITE, 0))
		pilhas_box.add_child(p)
	obj_l = L("", 22, Color.WHITE, true, 8)
	place(obj_l, 0.5, 0.0, -330, 70, 660, 40)
	obj_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	obj_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud_box.add_child(obj_l)
	top_r = HBoxContainer.new()
	place(top_r, 1.0, 0.0, -460, 14, 445, 50)
	top_r.alignment = BoxContainer.ALIGNMENT_END
	hud_box.add_child(top_r)
	top_r.add_child(B("Oficina", func(): G.main.open_shop(), Color("#7b5cff")))
	snd_btn = B("Som", func(): _toggle_sound(), Color("#3a2c7a"))
	top_r.add_child(snd_btn)
	qual_btn = B("Alto", func(): G.main.cycle_quality(), Color("#3a2c7a"))
	top_r.add_child(qual_btn)
	boss_box = VBoxContainer.new()
	place(boss_box, 0.5, 0.0, -220, 110, 440, 50)
	boss_box.visible = false
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_box.add_child(boss_box)
	var bl := L("A SOMBRA", 22, Color("#cbb2ff"), true, 8)
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_box.add_child(bl)
	boss_bar = ProgressBar.new()
	boss_bar.custom_minimum_size = Vector2(440, 18)
	boss_bar.show_percentage = false
	boss_bar.add_theme_stylebox_override("fill", _sb(Color("#8a4dff"), 8, 0, Color.WHITE, 0))
	boss_box.add_child(boss_bar)


func _toggle_sound() -> void:
	Sfx.set_on(not Sfx.on)
	snd_btn.text = "Som" if Sfx.on else "Mudo"


func set_quality_label(q: String) -> void:
	qual_btn.text = {"alto": "Gráficos: Alto", "medio": "Gráficos: Médio", "leve": "Gráficos: Leve"}[q]
	qual_btn.tooltip_text = "Mude se o jogo estiver lento (tecla G)"


func hud() -> void:
	(hearts_c as Hearts).set_hearts(G.hearts, G.max_hearts)
	coin_l.text = str(G.coins)
	lv_l.text = "Nv %d" % G.hero_lv
	var a: int = G.LVXP[G.hero_lv]
	var b := G.xp_next()
	xp_bar.value = clampf(float(G.xp - a) / float(b - a) * 100.0, 0, 100)


func set_pilhas(got: Array) -> void:
	for i in 3:
		var p: Panel = pilhas_box.get_child(i + 1)
		p.add_theme_stylebox_override("panel", _sb(Color("#5dff7a") if got[i] else Color(0.2, 0.2, 0.3), 5, 2, Color.WHITE, 0))


func set_boss(v: float) -> void:
	boss_bar.value = v * 100.0


func set_obj(t: String) -> void:
	obj_l.text = G.tx(t)


# ---------------------------------------------------------------- mensagens
func _messages() -> void:
	toast_l = L("", 26, YEL, true, 10)
	place(toast_l, 0.5, 0.5, -400, 60, 800, 40)
	toast_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_l.modulate.a = 0.0
	root.add_child(toast_l)
	banner_box = VBoxContainer.new()
	place(banner_box, 0.5, 0.5, -400, -190, 800, 140)
	banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_box.modulate.a = 0.0
	root.add_child(banner_box)
	ban_small = L("", 30, CYAN, true, 10)
	ban_small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_box.add_child(ban_small)
	ban_big = L("", 64, YEL, true, 16)
	ban_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_box.add_child(ban_big)
	prompt_l = L("", 26, Color.WHITE, true, 8)
	place(prompt_l, 0.5, 1.0, -330, -262, 660, 44)
	prompt_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(prompt_l)
	# caixa de fala: letra grande (para ler com calma) e só passa com um toque/clique
	dlg = PanelContainer.new()
	place(dlg, 0.5, 1.0, -500, -24, 1000, 10)
	dlg.grow_vertical = Control.GROW_DIRECTION_BEGIN
	dlg.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.05, 0.2, 0.92), 20, 3, CYAN, 20))
	dlg.visible = false
	root.add_child(dlg)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	dlg.add_child(v)
	dlg_who = L("", 30, YEL, true)
	v.add_child(dlg_who)
	dlg_text = L("", 34, Color.WHITE)
	dlg_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dlg_text.custom_minimum_size = Vector2(952, 0)
	# as letras aparecem uma a uma sem as palavras pularem de linha
	dlg_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	v.add_child(dlg_text)
	dlg_more = L("", 22, CYAN, true)
	dlg_more.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(dlg_more)
	dlg.mouse_filter = Control.MOUSE_FILTER_STOP
	dlg.gui_input.connect(func(e: InputEvent):
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
			G.main.advance_talk()
			dlg.accept_event())


func toast(t: String, dur := 1.8) -> void:
	toast_l.text = t
	toast_l.modulate.a = 1.0
	toast_t = dur


func banner(sm: String, big: String, dur := 2.6) -> void:
	ban_small.text = sm
	ban_big.text = big
	banner_box.modulate.a = 1.0
	ban_t = dur


func show_dialog(who: String, text: String, typing := true) -> void:
	dlg_who.text = who
	dlg_text.text = text
	dlg_text.visible_characters = 0 if typing else -1
	dlg_more.text = ""
	dlg.visible = true


## Mostra (ou esconde) o aviso de "continuar" no canto da caixa de fala.
func show_more(on: bool) -> void:
	if not on:
		dlg_more.text = ""
		return
	dlg_more.text = (G.tx("Aperte {pular} para continuar  »") if G.pad else "Toque para continuar  »" if G.touch else "Clique ou aperte Espaço para continuar  »")


func hide_dialog() -> void:
	dlg.visible = false


func set_prompt(t: String, hint := false) -> void:
	if t == "" or dlg.visible:
		prompt_l.text = ""
	elif hint:
		prompt_l.text = G.tx(t)
	else:
		prompt_l.text = ("Usar: " if G.touch and not G.pad else "[%s] " % G.btn("usar")) + t


func set_alarm(a: float) -> void:
	alarm_r.modulate.a = a


func _process(dt: float) -> void:
	# celular: enquanto uma fala espera o toque, os botões somem (o toque em qualquer lugar passa a fala)
	if hud_box.visible and G.touch:
		touch_box.visible = not G.reading
	_layout_dialog()
	_nav_update(dt)
	for k in modals:
		if modals[k].wrap.visible:
			_fit(modals[k].panel)
	if dlg_more.text != "":
		dlg_more.modulate.a = 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.006)
	if toast_t > 0.0:
		toast_t -= dt
		if toast_t <= 0.0:
			create_tween().tween_property(toast_l, "modulate:a", 0.0, 0.3)
	if ban_t > 0.0:
		ban_t -= dt
		if ban_t <= 0.0:
			create_tween().tween_property(banner_box, "modulate:a", 0.0, 0.5)


# ---------------------------------------------------------------- controle de videogame nas janelas
const HELP_KB := "WASD ou setas: andar · Espaço: pular (segure perto de um gancho para agarrar)\nF: usar e pegar · Clique ou J: braço mecânico\nShift ou C: agachar · Q: poder · Tab: trocar poder · O: oficina · P: pausa · G: gráficos\nArraste o mouse ou Z/X: girar a câmera · Enter ou clique: passar as falas · Controle de videogame também funciona\nNo celular aparecem botões na tela."
const HELP_PAD := "Direcional: escolher · {pular}: confirmar · {comecar}: começar o jogo\nAnalógico esquerdo: andar · Analógico direito: girar a câmera\n{pular}: pular (segure perto de um gancho para agarrar) · {usar}: usar e pegar\n{braco}: braço mecânico · {agachar}: agachar · {poder}: poder · {trocar}: trocar poder · {oficina}: oficina · {pausa}: pausa\nO nome do herói é digitado no teclado."


## Botões que o controle pode escolher dentro da janela (também os apagados da Oficina, para a lista rolar).
func _nav_buttons(n: Node, out: Array[Button]) -> void:
	for c in n.get_children():
		if c.is_queued_for_deletion():
			continue
		if c is Button and c.is_visible_in_tree():
			out.append(c)
		_nav_buttons(c, out)


## Com o controle em uso, a janela aberta sempre tem um botão escolhido (moldura branca):
## o direcional troca e o botão de pular confirma. Com mouse, teclado ou toque nada muda.
func _nav_update(dt: float) -> void:
	var now: Control = menu if menu.visible else null
	for k in modals:
		if modals[k].wrap.visible:
			now = modals[k].wrap
	nav_t += dt
	if now != nav_root:
		nav_root = now
		nav_t = 0.0
	if G.pad != nav_pad:
		nav_pad = G.pad
		help_l.text = G.tx(HELP_PAD) if G.pad else HELP_KB
		if dlg_more.text != "":
			show_more(true)
		_quiz_labels()
		if _is_open("pause"):
			_fill_pause()
	_legend_update()
	var own := get_viewport().gui_get_focus_owner()
	if not G.pad:
		if own is Button:
			own.release_focus()
			for b in _nav_list(nav_root):
				b.focus_mode = Control.FOCUS_NONE
		return
	if nav_root == null:
		return
	if own is Button and nav_root.is_ancestor_of(own) and not own.is_queued_for_deletion():
		return
	# espera um pouquinho: quem está apertando pular ou atacar não fecha a janela sem querer
	if nav_root != menu and nav_t < 0.5:
		return
	var list := _nav_list(nav_root)
	if list.is_empty():
		return
	var pick := list[0]
	for b in list:
		b.focus_mode = Control.FOCUS_ALL
	_nav_links(list)
	if nav_root != menu:
		for b in list:
			if not b.disabled:
				pick = b
				break
		if nav_root == modals.lvlcard.wrap:
			pick = list[-1]      # "Próximo nível"
	pick.grab_focus()


## Liga os botões por fileiras (cima/baixo vai para o mais perto da outra fileira). O Godot sozinho
## não chega nos botões que estão escondidos na parte da lista que ainda não rolou.
func _nav_links(list: Array[Button]) -> void:
	var rows: Array = []
	var order := list.duplicate()
	order.sort_custom(func(a, b): return a.global_position.y < b.global_position.y)
	for b in order:
		if rows.is_empty() or absf(b.global_position.y - rows[-1][0].global_position.y) > 14.0:
			rows.append([])
		rows[-1].append(b)
	for r in rows.size():
		rows[r].sort_custom(func(a, b): return a.global_position.x < b.global_position.x)
	for r in rows.size():
		for i in rows[r].size():
			var b: Button = rows[r][i]
			b.focus_neighbor_left = rows[r][maxi(i - 1, 0)].get_path()
			b.focus_neighbor_right = rows[r][mini(i + 1, rows[r].size() - 1)].get_path()
			b.focus_neighbor_top = _nav_near(b, rows[maxi(r - 1, 0)]).get_path()
			b.focus_neighbor_bottom = _nav_near(b, rows[mini(r + 1, rows.size() - 1)]).get_path()


func _nav_near(b: Button, row: Array) -> Button:
	if b in row:
		return b
	var x := b.get_global_rect().get_center().x
	var best: Button = row[0]
	for o in row:
		if absf(o.get_global_rect().get_center().x - x) < absf(best.get_global_rect().get_center().x - x):
			best = o
	return best


# desenhos dos botões do PlayStation (feitos por código: a fonte do jogo não tem esses símbolos)
const ICONS := {
	"x": '<path d="M20 20L44 44M44 20L20 44" stroke="#8fb4ff"/>',
	"quadrado": '<rect x="19" y="19" width="26" height="26" stroke="#ff9fd6"/>',
	"triangulo": '<path d="M32 16L47 42L17 42Z" stroke="#5df0c0"/>',
	"bola": '<circle cx="32" cy="32" r="14" stroke="#ff8a8a"/>',
	"direcional": '<path d="M25 12H39V25H52V39H39V52H25V39H12V25H25Z" stroke="#ffffff"/>',
}
var icon_tex := {}


func icon(k: String) -> Texture2D:
	if not icon_tex.has(k):
		var img := Image.new()
		img.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><circle cx="32" cy="32" r="30" fill="#1d1442"/><g fill="none" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">%s</g></svg>' % ICONS[k])
		icon_tex[k] = ImageTexture.create_from_image(img)
	return icon_tex[k]


func _is_open(id: String) -> bool:
	return modals[id].wrap.visible


## Faixa de baixo com os botões que valem na janela aberta.
func _legend_update() -> void:
	var on := G.pad and nav_root != null
	legend.visible = on
	if not on:
		return
	var back := _is_open("shop") or _is_open("pause")
	var key := "%s %s %s %s" % [G.pad_xbox, back, _is_open("quiz"), menu.visible]
	if key != legend_key:
		legend_key = key
		for c in legend.get_children():
			legend.remove_child(c)
			c.queue_free()
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		legend.add_child(h)
		_legend_item(h, "direcional", "", "Escolher")
		_legend_item(h, "x", G.btn("pular"), "Confirmar")
		if back:
			_legend_item(h, "bola", G.btn("voltar"), "Voltar")
		if menu.visible:
			_legend_item(h, "", G.btn("comecar"), "Começar o jogo")
		legend.reset_size()
	var sz := legend.get_combined_minimum_size()
	legend.size = sz
	legend.position = Vector2((view.x - sz.x) / 2.0 + (260.0 if menu.visible and not portrait else 0.0), view.y - sz.y - 10.0)


func _legend_item(h: HBoxContainer, ic: String, name_txt: String, txt: String) -> void:
	if ic == "direcional" or (ic != "" and not G.pad_xbox):
		var r := TextureRect.new()
		r.texture = icon(ic)
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.custom_minimum_size = Vector2(36, 36)
		h.add_child(r)
	else:
		h.add_child(L(name_txt + ":", 22, YEL, true))
	h.add_child(L(txt + "   ", 22, Color.WHITE, true))


## Pergunta das Mestras: cada resposta tem o seu botão (Quadrado, Triângulo e Bola); X confirma a que está com a moldura.
func _quiz_labels() -> void:
	var ps := ["quadrado", "triangulo", "bola"]
	var xb := ["X", "Y", "B"]
	for i in quiz_btns.size():
		var b := quiz_btns[i]
		if not is_instance_valid(b) or i >= ps.size():
			continue
		b.icon = icon(ps[i]) if G.pad and not G.pad_xbox else null
		b.add_theme_constant_override("icon_max_width", 40)
		b.text = ("%s:  " % xb[i] if G.pad and G.pad_xbox else "") + String(b.get_meta("txt"))


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventJoypadButton or e is InputEventKey) or not e.pressed or e.is_echo():
		return
	if _is_open("pause"):
		var back := false
		if e is InputEventJoypadButton:
			back = e.button_index in [JOY_BUTTON_B, JOY_BUTTON_START]
		else:
			back = e.physical_keycode in [KEY_P, KEY_ESCAPE]
		if back:
			close_pause()
		get_viewport().set_input_as_handled()
	elif _is_open("quiz") and e is InputEventJoypadButton and nav_t > 0.5:
		var i: int = [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_B].find(e.button_index)
		if i >= 0 and i < quiz_btns.size():
			get_viewport().set_input_as_handled()
			quiz_btns[i].grab_focus()
			quiz_btns[i].pressed.emit()


# ---------------------------------------------------------------- pausa
func can_pause() -> bool:
	return hud_box.visible and not menu.visible and not modal_open() and not get_tree().paused


func open_pause() -> void:
	get_tree().paused = true
	Sfx.play("pop")
	_fill_pause()
	show_modal("pause")


func close_pause() -> void:
	show_modal("pause", false)
	get_tree().paused = false
	G.main.trig_on = {"poder": false, "trocar_poder": false}


func _fill_pause() -> void:
	pause_snd.text = "Som: ligado" if Sfx.on else "Som: desligado"
	pause_qual.text = qual_btn.text
	for c in pause_list.get_children():
		pause_list.remove_child(c)
		c.queue_free()
	for it in [["andar", "Andar"], ["camera", "Girar a câmera"], ["pular", "Pular (segure: gancho)"], ["braco", "Braço mecânico"],
			["usar", "Usar, pegar, escalar"], ["agachar", "Agachar"], ["poder", "Usar o poder"], ["trocar", "Trocar de poder"],
			["oficina", "Oficina"], ["pausa", "Pausa"]]:
		pause_list.add_child(L(G.btn(it[0]), 21, YEL, true))
		pause_list.add_child(L(it[1] + "     ", 21))


func _nav_list(n: Control) -> Array[Button]:
	var out: Array[Button] = []
	if n != null:
		_nav_buttons(n, out)
	return out


# ---------------------------------------------------------------- toque (celular/tablet)
class Joy:
	extends Control
	var idx := -1
	var v := Vector2.ZERO
	var center := Vector2(110, 110)

	func _ready() -> void:
		custom_minimum_size = Vector2(220, 220)
		size = Vector2(220, 220)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventScreenTouch:
			if e.pressed and idx == -1:
				idx = e.index
				_move(e.position)
			elif not e.pressed and e.index == idx:
				idx = -1
				v = Vector2.ZERO
				queue_redraw()
			accept_event()
		elif e is InputEventScreenDrag and e.index == idx:
			_move(e.position)
			accept_event()

	func _move(p: Vector2) -> void:
		var d := p - center
		if d.length() > 90.0:
			d = d.normalized() * 90.0
		v = d / 90.0
		queue_redraw()

	func _draw() -> void:
		draw_circle(center, 100, Color(1, 1, 1, 0.12))
		draw_arc(center, 100, 0, TAU, 48, Color(1, 1, 1, 0.5), 4, true)
		draw_circle(center + v * 90.0, 42, Color(1, 1, 1, 0.55))


class TouchBtn:
	extends Control
	var label := ""
	var col := Color.WHITE
	var r := 50.0
	var down := false
	var on := false
	var cb: Callable
	var cb_up: Callable
	var fnt: Font

	func _ready() -> void:
		custom_minimum_size = Vector2(r * 2, r * 2)
		size = custom_minimum_size
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventScreenTouch:
			down = e.pressed
			if e.pressed and cb.is_valid():
				cb.call()
			if not e.pressed and cb_up.is_valid():
				cb_up.call()
			queue_redraw()
			accept_event()

	func _draw() -> void:
		var c := Vector2(r, r)
		var fill := col if (down or on) else Color(col, 0.55)
		draw_circle(c, r, fill)
		draw_arc(c, r - 2, 0, TAU, 40, Color.WHITE, 4, true)
		var fs := 22 if label.length() < 6 else 18
		var w := fnt.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		draw_string(fnt, c + Vector2(-w / 2, 8), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


func _tb(label: String, col: Color, r: float, pos: Vector2, cb: Callable) -> TouchBtn:
	var b := TouchBtn.new()
	b.label = label
	b.col = col
	b.r = r
	b.cb = cb
	b.fnt = font_b
	b.position = pos
	touch_box.add_child(b)
	return b


func _touch() -> void:
	touch_box = Control.new()
	touch_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	touch_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_box.visible = false
	root.add_child(touch_box)
	joy = Joy.new()
	place(joy, 0.0, 1.0, 40, -260, 220, 220)
	touch_box.add_child(joy)
	var br := Control.new()
	place(br, 1.0, 1.0, 0, 0, 0, 0)
	br.mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_box.add_child(br)
	touch_br = br
	var tmp := touch_box
	touch_box = br
	var jb := _tb("Pular", Color("#2ecc71"), 62, Vector2(-170, -170), func(): G.main.jump_input())
	jb.cb_up = func(): pass
	jump_btn = jb
	_tb("Braço", PINK, 56, Vector2(-310, -140), func(): G.main.attack())
	_tb("Usar", Color("#7b5cff"), 48, Vector2(-150, -300), func(): G.main.interact())
	sneak_btn = _tb("Agachar", Color("#3a8bd8"), 44, Vector2(-290, -270), func(): G.main.toggle_sneak())
	pw_btn = _tb("Poder", Color("#1fb5c9"), 50, Vector2(-440, -150), func(): G.player.use_power())
	pw_swap = _tb("Trocar", Color("#3a2c7a"), 36, Vector2(-410, -270), func(): G.main.cycle_power())
	pw_btn.visible = false
	pw_swap.visible = false
	touch_box = tmp


func joy_vec() -> Vector2:
	return (joy as Joy).v


func show_powers(v: bool) -> void:
	pw_box.visible = v
	pw_btn.visible = v
	pw_swap.visible = v and G.powers.size() > 1


func update_power(pl: Node) -> void:
	if not pw_box.visible or G.power == "":
		return
	var info: Dictionary = G.POWER_INFO[G.power]
	pw_name.text = info.name + ("" if G.touch and not G.pad else "  [%s]" % G.btn("poder"))
	pw_name.add_theme_color_override("font_color", info.col)
	pw_bar.value = pl.power_frac(G.power) * 100.0
	pw_swap.visible = G.powers.size() > 1
	(pw_btn as TouchBtn).label = info.name
	pw_btn.queue_redraw()


func set_sneak_btn(on: bool) -> void:
	(sneak_btn as TouchBtn).on = on
	sneak_btn.queue_redraw()


# ---------------------------------------------------------------- criação do herói
func _menu() -> void:
	menu = Control.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(menu)
	var p := PanelContainer.new()
	p.position = Vector2(30, 24)
	menu.add_child(p)
	menu_panel = p
	var sc := ScrollContainer.new()
	menu_scroll = sc
	sc.follow_focus = true
	sc.custom_minimum_size = Vector2(500, 640)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(sc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	v.add_child(L("FASE 1", 22, CYAN, true))
	v.add_child(L("O Quarto", 48, YEL, true, 12))
	v.add_child(L("Um jogo de Tomtom e Henrique", 18, Color("#d8d0ff")))
	# versão: para saber se o site já carregou a atualização nova (o navegador às vezes guarda a antiga)
	v.add_child(L("Versão " + G.VERSAO, 13, Color("#9a92c8")))
	v.add_child(L("Nome do herói", 20, Color.WHITE, true))
	name_edit = LineEdit.new()
	name_edit.placeholder_text = "Tomtom"
	name_edit.max_length = 14
	name_edit.focus_mode = Control.FOCUS_CLICK     # o nome é digitado no teclado; o controle passa direto
	name_edit.text_submitted.connect(func(_t): start_pressed.emit())
	v.add_child(name_edit)
	_choice(v, "Gênero", "gender", true)
	_choice(v, "Pele", "skin", false)
	_choice(v, "Cabelo", "style", true)
	_choice(v, "Cor do cabelo", "hair", false)
	_choice(v, "Roupa", "outfit", true)
	var go := B("Começar!", func(): start_pressed.emit(), YEL)
	go.add_theme_font_size_override("font_size", 30)
	v.add_child(go)
	var help := L(HELP_KB, 16, Color("#d8d0ff"))
	help_l = help
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size = Vector2(460, 0)
	v.add_child(help)


func _choice(parent: VBoxContainer, title: String, key: String, is_text: bool) -> void:
	parent.add_child(L(title, 20, Color.WHITE, true))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	parent.add_child(flow)
	var btns: Array[Button] = []
	for val in OPT[key]:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		if is_text:
			b.text = val
			b.add_theme_font_size_override("font_size", 18)
		else:
			b.custom_minimum_size = Vector2(46, 46)
			var c := Color(val)
			for st in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(st, _sb(c, 23, 3, Color(1, 1, 1, 0.4), 0))
		btns.append(b)
		flow.add_child(b)
	var select := func(i: int):
		for j in btns.size():
			var b := btns[j]
			if is_text:
				var s := _sb(PINK if j == i else Color("#4a3c8a"), 14, 3 if j == i else 0, YEL, 12)
				b.add_theme_stylebox_override("normal", s)
				b.add_theme_stylebox_override("hover", s)
			else:
				var s2 := _sb(Color(OPT[key][j]), 23, 5 if j == i else 3, YEL if j == i else Color(1, 1, 1, 0.4), 0)
				b.add_theme_stylebox_override("normal", s2)
				b.add_theme_stylebox_override("hover", s2)
		var val2 = OPT[key][i]
		G.hero[key] = val2 if is_text else Color(val2)
		look_changed.emit()
	for i in btns.size():
		btns[i].pressed.connect(func(): Sfx.play("pop"); select.call(i))
	var cur = G.hero[key]
	var idx := 0
	for i in OPT[key].size():
		if (is_text and OPT[key][i] == cur) or (not is_text and Color(OPT[key][i]).is_equal_approx(cur)):
			idx = i
	select.call(idx)


func show_game_ui() -> void:
	menu.visible = false
	hud_box.visible = true
	touch_box.visible = G.touch


# ---------------------------------------------------------------- janelas
func _modal(id: String) -> VBoxContainer:
	var wrap := Control.new()
	wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	wrap.visible = false
	root.add_child(wrap)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.01, 0.1, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	wrap.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.grow_horizontal = Control.GROW_DIRECTION_BOTH     # janela maior que a tela cresce para os dois lados (continua no meio)
	cc.grow_vertical = Control.GROW_DIRECTION_BOTH
	wrap.add_child(cc)
	var p := PanelContainer.new()
	cc.add_child(p)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	modals[id] = {"wrap": wrap, "box": v, "panel": p}
	return v


func show_modal(id: String, v := true) -> void:
	modals[id].wrap.visible = v


## Abre a Carta das Mestras: nome, história, pergunta e as respostas (embaralhadas) como botões.
func show_quiz(c: Dictionary) -> void:
	quiz_icon.text = c.icon
	quiz_name.text = c.name
	quiz_bio.text = c.bio
	quiz_q.text = c.q
	quiz_msg.text = ""
	for ch in quiz_row.get_children():
		ch.queue_free()
	quiz_btns.clear()
	var order := range(c.opts.size())
	order.shuffle()
	for i in order:
		var idx: int = i
		var b := B(c.opts[i], func(): G.main.quiz_answer(idx), Color("#7b5cff"))
		b.add_theme_font_size_override("font_size", 26)
		b.set_meta("txt", c.opts[i])
		quiz_btns.append(b)
		quiz_row.add_child(b)
	_quiz_labels()
	show_modal("quiz")


func modal_open() -> bool:
	for k in modals:
		if modals[k].wrap.visible:
			return true
	return false


var letter_name: Label
var quiz_name: Label
var quiz_bio: Label
var quiz_q: Label
var quiz_row: VBoxContainer
var quiz_msg: Label
var quiz_icon: Label
var pow_title: Label
var pow_name: Label
var pow_text: Label
var pow_btn: Button
var lc_title: Label
var lc_text: Label
var lc_coins: Label
var lc_next: Label
var lose_title: Label
var lose_text: Label
var end_text: Label
var end_stats: Label


func _wrap_label(txt: String, size := 22, col := Color.WHITE, w := 560.0, bold := false) -> Label:
	var l := L(txt, size, col, bold)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(w, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _modals() -> void:
	# carta misteriosa
	var v := _modal("letter")
	var paper := PanelContainer.new()
	paper.add_theme_stylebox_override("panel", _sb(Color("#fbf3df"), 10, 0, Color.WHITE, 30))
	v.add_child(paper)
	var pv := VBoxContainer.new()
	paper.add_child(pv)
	letter_name = L("Para Tomtom,", 26, INK, true)
	pv.add_child(letter_name)
	for t in ["Eu conheço você melhor do que você imagina.",
			"Dentro do pacote está uma tecnologia que eu mesma construí. Ela vai crescer junto com você: mais braços, mais força, mais habilidades.",
			"Hoje à noite os seus medos vão aparecer. Você não vai enfrentar isso sem ajuda: eu vou falar com você pelo rádio da mochila.",
			"Coragem não é não ter medo. É sentir o medo e agir mesmo assim."]:
		var l := _wrap_label(t, 24, INK, 600)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		pv.add_child(l)
	var sig := L("Mestra M.", 22, INK, true)
	sig.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pv.add_child(sig)
	v.add_child(B("Guardar a carta", func(): G.main.letter_ok()))
	# novo poder
	v = _modal("power")
	pow_title = L("Novo poder!", 26, CYAN, true)
	pow_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(pow_title)
	pow_name = L("", 34, YEL, true, 10)
	pow_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(pow_name)
	pow_text = _wrap_label("", 27, Color.WHITE, 700)
	v.add_child(pow_text)
	pow_btn = B("Vamos testar!", func(): G.main.power_ok())
	v.add_child(pow_btn)
	# Carta das Mestras: uma mulher incrível, um pouco da história dela e uma pergunta
	v = _modal("quiz")
	var qt := L("Carta das Mestras", 24, CYAN, true)
	qt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(qt)
	quiz_icon = L("", 22, Color("#d8d0ff"), true)
	quiz_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(quiz_icon)
	quiz_name = L("", 38, YEL, true, 10)
	quiz_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(quiz_name)
	quiz_bio = _wrap_label("", 26, Color.WHITE, 780)
	v.add_child(quiz_bio)
	quiz_q = _wrap_label("", 27, CYAN, 780, true)
	v.add_child(quiz_q)
	quiz_row = VBoxContainer.new()
	quiz_row.add_theme_constant_override("separation", 8)
	v.add_child(quiz_row)
	quiz_msg = _wrap_label("", 23, Color("#ffb3c7"), 780, true)
	v.add_child(quiz_msg)
	# nível completo
	v = _modal("lvlcard")
	lc_title = L("", 40, YEL, true, 12)
	lc_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(lc_title)
	lc_text = _wrap_label("", 26, Color.WHITE, 680)
	v.add_child(lc_text)
	lc_coins = L("", 26, YEL, true)
	lc_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(lc_coins)
	lc_next = _wrap_label("", 20, Color("#d8d0ff"))
	v.add_child(lc_next)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	row.add_child(B("Abrir a Oficina", func(): G.main.lvlcard_shop(), Color("#7b5cff")))
	row.add_child(B("Próximo nível", func(): G.main.lvlcard_go(), CYAN))
	# pausa: lista de botões, som e gráficos
	v = _modal("pause")
	var pt := L("Pausa", 40, YEL, true, 12)
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(pt)
	pause_list = GridContainer.new()
	pause_list.columns = 4
	pause_list.add_theme_constant_override("h_separation", 14)
	v.add_child(pause_list)
	v.add_child(B("Continuar", func(): close_pause(), CYAN))
	pause_snd = B("", func(): _toggle_sound(); _fill_pause(), Color("#7b5cff"))
	v.add_child(pause_snd)
	pause_qual = B("", func(): G.main.cycle_quality(); _fill_pause(), Color("#7b5cff"))
	v.add_child(pause_qual)
	# oficina
	v = _modal("shop")
	var st := L("Oficina do Braço", 40, YEL, true, 12)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(st)
	v.add_child(_wrap_label("A mochila projeta uma oficina de holograma. Troque moedas por braços e habilidades!", 18, Color("#d8d0ff"), 580))
	shop_coins = L("", 24, YEL, true)
	shop_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(shop_coins)
	var ssc := ScrollContainer.new()
	ssc.follow_focus = true
	ssc.custom_minimum_size = Vector2(600, 380)
	ssc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(ssc)
	shop_list = VBoxContainer.new()
	shop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ssc.add_child(shop_list)
	v.add_child(B("Voltar para o jogo", func(): G.main.close_shop(), CYAN))
	# perdeu
	v = _modal("lose")
	lose_title = L("Ops!", 36, PINK, true, 10)
	lose_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(lose_title)
	lose_text = _wrap_label("", 22)
	v.add_child(lose_text)
	v.add_child(_wrap_label("Suas moedas e upgrades continuam guardados.", 18, Color("#d8d0ff")))
	v.add_child(B("Tentar de novo", func(): G.main.retry(), YEL))
	# fim da fase
	v = _modal("end")
	var et := L("Fase 1 completa!", 44, YEL, true, 12)
	et.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(et)
	end_text = _wrap_label("", 24)
	v.add_child(end_text)
	end_stats = _wrap_label("", 26, YEL, 560, true)
	v.add_child(end_stats)
	v.add_child(_wrap_label("Próxima fase: a cidade lá fora... e um novo medo esperando.", 20, Color("#d8d0ff")))
	v.add_child(B("Jogar de novo", func(): get_tree().reload_current_scene(), YEL))


func render_shop(items: Array) -> void:
	shop_coins.text = "Você tem %d moedas" % G.coins
	for c in shop_list.get_children():
		c.queue_free()
	for it in items:
		var own: bool = G.main.shop_owned(it)
		var lock: bool = not G.has_arm and it.id != "heart" and it.id != "magnet"
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _sb(Color("#3a2c7a") if not own else Color("#1f5a4a"), 16, 2, Color("#7b5cff"), 14))
		shop_list.add_child(card)
		var h := HBoxContainer.new()
		card.add_child(h)
		var icon := Label.new()
		icon.text = it.icon
		icon.custom_minimum_size = Vector2(64, 64)
		icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon.add_theme_font_override("font", font_b)
		icon.add_theme_font_size_override("font_size", 22)
		icon.add_theme_color_override("font_color", INK)
		var ic_bg := _sb(it.col, 32, 3, Color.WHITE, 0)
		icon.add_theme_stylebox_override("normal", ic_bg)
		h.add_child(icon)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 0)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(tv)
		tv.add_child(L(it.name, 24, YEL, true))
		var d := L(G.tx(it.desc), 18, Color("#e8e0ff"))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(300, 0)
		tv.add_child(d)
		if own:
			h.add_child(L("Já é seu!", 20, Color("#5dff7a"), true))
		else:
			var b := B("Precisa do braço" if lock else "%d moedas" % it.price, func(): G.main.buy(it.id), YEL)
			b.disabled = lock or G.coins < it.price
			b.set_meta("item", it.name)
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(b)
