extends Node3D
## OLHUDO: o medo de ser observado. Um olho voador que patrulha com um cone de visão no chão.
## Se te vê, fica desconfiado (?) e depois dá o alarme (!). Pegue por trás para derrotar de surpresa.

const FANC := {"patrol": Color("#ffd23f"), "look": Color("#ffd23f"), "investigate": Color("#ffb020"), "distract": Color("#8fe9ff"), "suspicious": Color("#ff9020"), "alert": Color("#ff2a55")}
const HALF := 0.62
const RANGE := 5.0

var route: Array[Vector3] = []
var wi := 1
var pos := Vector3.ZERO
var pos0 := Vector3.ZERO
var yaw := 0.0
var look_base := 0.0
var state := "patrol"
var sus := 0.0
var t := 0.0
var wait := 0.0
var hp := 2
var alive := true
var alert_t := 0.0
var look_at_p := Vector3.ZERO
var blink := 2.0
var flash := 0.0
var col := Color.WHITE

var bod_m: StandardMaterial3D
var lid: MeshInstance3D
var iris: Node3D
var iris_m: StandardMaterial3D
var eye_sm: ShaderMaterial
var wings: Array[Node3D] = []
var bulb_m: StandardMaterial3D
var fan: MeshInstance3D
var fan_m: StandardMaterial3D
var qs: Label3D
var ex: Label3D


func setup(pts: Array, c: Color) -> void:
	col = c
	for p in pts:
		route.append(Vector3(p[0], 0, p[1]))
	pos = route[0]
	pos0 = pos
	bod_m = U.fur(c)
	bod_m.emission_enabled = true
	bod_m.emission = Color.WHITE
	bod_m.emission_energy_multiplier = 0.0
	U.add(self, U.sph(0.48, 24, 16), bod_m)
	# olho de verdade (foto de olho projetada numa esfera brilhante)
	eye_sm = ShaderMaterial.new()
	eye_sm.shader = load("res://scripts/eyeball.gdshader")
	eye_sm.set_shader_parameter("eye_tex", load("res://assets/people/tex/brownlight_eye.png"))
	var eye := MeshInstance3D.new()
	eye.mesh = U.sph(0.34, 40, 28)
	eye.material_override = eye_sm
	eye.position = Vector3(0, 0.05, 0.24)
	add_child(eye)
	iris = Node3D.new()
	add_child(iris)
	iris_m = U.mat(Color.WHITE)
	lid = U.add(self, U.half_sph(0.36), bod_m, Vector3(0, 0.05, 0.3))
	lid.scale = Vector3(1, 1, 0.75)
	var mouth := U.add(self, U.torus(0.16, 0.025), U.mat(Color("#1d1442")), Vector3(0, -0.25, 0.4))
	mouth.rotation.x = PI / 2
	mouth.scale = Vector3(1, 1, 0.4)
	for i in range(-2, 3):
		U.add(self, U.rbox(0.02, 0.06, 0.02), U.mat(Color("#fff")), Vector3(i * 0.06, -0.29, 0.43))
	for s in [-1, 1]:
		var w := Node3D.new()
		w.position = Vector3(s * 0.45, 0.1, -0.05)
		add_child(w)
		var wm := U.fabric(c.darkened(0.2))
		wm.cull_mode = BaseMaterial3D.CULL_DISABLED
		var wing := U.add(w, U.sph(0.3, 12, 8), wm, Vector3(s * 0.25, 0, 0))
		wing.scale = Vector3(1, 0.6, 0.12)
		wings.append(w)
	U.add(self, U.cyl(0.015, 0.015, 0.3, 6), U.mat(Color("#1d1442")), Vector3(0, 0.6, 0))
	bulb_m = U.glow(Color("#ffd23f"), 3.0)
	U.add(self, U.sph(0.07, 10, 8), bulb_m, Vector3(0, 0.77, 0))
	U.outline_tree(self, 0.02)
	# cone de visão no chão
	fan = MeshInstance3D.new()
	fan.mesh = _fan_mesh()
	fan_m = U.unshaded(Color("#ffd23f"), 0.3)
	fan_m.vertex_color_use_as_albedo = true
	fan_m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fan_m.disable_fog = true
	fan_m.render_priority = 1
	fan.material_override = fan_m
	fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fan.top_level = true
	add_child(fan)
	qs = U.label3d(self, "?", Color("#ffd23f"), 0.9)
	qs.position.y = 1.25
	qs.visible = false
	ex = U.label3d(self, "!", Color("#ff3d5a"), 1.0)
	ex.position.y = 1.25
	ex.visible = false
	visible = false
	fan.visible = false


func _fan_mesh() -> ArrayMesh:
	## luz do olho no chão: forte perto do Olhudo e sumindo com a distância,
	## com uma linha fina na ponta para mostrar até onde ele enxerga
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var na := 28
	var rs := [0.0, 0.12, 0.25, 0.4, 0.55, 0.7, 0.85, 0.95, 0.955, 1.0]
	var pts := []
	for j in rs.size():
		var row := []
		var r: float = rs[j]
		for i in na + 1:
			var t := float(i) / na
			var a := -HALF + 2.0 * HALF * t
			var edge := smoothstep(0.0, 0.12, minf(t, 1.0 - t))
			var fade := 0.1 + 0.9 * pow(1.0 - r, 1.6)
			if r > 0.95:
				fade = 0.75      # a linha da ponta
			fade *= 0.3 + 0.7 * edge
			row.append([Vector3(sin(a), 0, cos(a)) * RANGE * maxf(r, 0.001), fade])
		pts.append(row)
	for j in rs.size() - 1:
		for i in na:
			var q := [pts[j][i], pts[j][i + 1], pts[j + 1][i + 1], pts[j + 1][i]]
			for k in [0, 2, 1, 0, 3, 2]:
				st.set_color(Color(1, 1, 1, q[k][1]))
				st.add_vertex(q[k][0])
	return st.commit()


func show_me(v: bool) -> void:
	visible = v
	fan.visible = v


func update(dt: float, stealth: bool) -> int:
	## devolve 1 se está em alerta (para o alarme na tela)
	if not alive:
		return 0
	t += dt
	var alarm := 0
	var P: CharacterBody3D = G.player
	var pp := P.global_position
	if stealth:
		var dx := pp.x - pos.x
		var dz := pp.z - pos.z
		var d := Vector2(dx, dz).length()
		var rng := 3.2 if G.sneaking else RANGE
		var fx := sin(yaw)
		var fz := cos(yaw)
		var ang := acos(clampf((dx * fx + dz * fz) / d, -1.0, 1.0)) if d > 0.0 else 0.0
		var sees := state != "distract" and pp.y < 1.5 and d < rng and ang < HALF and not G.blocked(pos.x, pos.z, pp.x, pp.z, 0.9 if G.sneaking else 1.4) and P.zip == null
		var near := d < 1.1 and pp.y < 1.5 and state != "distract"
		if state == "alert":
			alert_t -= dt * (2.0 if pp.y > 1.6 else 1.0)
			alarm = 1
			var sp := 0.6 if pp.y > 1.6 else 3.0
			if d > 0.7:
				pos.x += dx / d * sp * dt
				pos.z += dz / d * sp * dt
			yaw = atan2(dx, dz)
			if d < 0.95 and pp.y < 1.6:
				G.main.hurt_player(pos)
			if alert_t <= 0.0:
				state = "patrol"
				sus = 0.0
				G.main.toast("O Olhudo desistiu de te procurar")
		else:
			if sees or near:
				sus += dt * (0.9 if G.sneaking else 1.8) * (1.6 - d / rng) * (3.0 if near else 1.0)
				if state != "suspicious":
					state = "suspicious"
					Sfx.play("huh")
				yaw = G.lerp_ang(yaw, atan2(dx, dz), dt * 3.0)
				if sus >= 1.0:
					alert()
			else:
				if sus > 0.0:
					sus -= dt * 0.45
					if sus <= 0.0 and state == "suspicious":
						sus = 0.0
						state = "look"
						wait = 1.2
						look_base = yaw
				if state == "patrol":
					var tg := route[wi]
					var tx := tg.x - pos.x
					var tz := tg.z - pos.z
					var td := Vector2(tx, tz).length()
					if td < 0.15:
						state = "look"
						wait = 1.6
						look_base = yaw
					else:
						pos.x += tx / td * 1.35 * dt
						pos.z += tz / td * 1.35 * dt
						yaw = G.lerp_ang(yaw, atan2(tx, tz), dt * 4.0)
				elif state == "look":
					wait -= dt
					yaw = look_base + sin((1.6 - wait) * 3.0) * 0.9
					if wait <= 0.0:
						state = "patrol"
						wi = (wi + 1) % route.size()
				elif state == "investigate" or state == "distract":
					var tx := look_at_p.x - pos.x
					var tz := look_at_p.z - pos.z
					var td := Vector2(tx, tz).length()
					if td > 0.6:
						pos.x += tx / td * 2.0 * dt
						pos.z += tz / td * 2.0 * dt
						yaw = G.lerp_ang(yaw, atan2(tx, tz), dt * 5.0)
					else:
						if state == "distract":
							yaw = G.lerp_ang(yaw, PI / 2, dt * 3.0)
						else:
							yaw += dt * 1.5
						wait -= dt
						if wait <= 0.0 or (state == "distract" and G.room.tv_mode == 0):
							state = "patrol"
	pos.x = clampf(pos.x, -G.RX + 0.6, G.RX - 0.6)
	pos.z = clampf(pos.z, -G.RZ + 0.6, G.RZ - 0.6)
	position = Vector3(pos.x, 1.25 + sin(t * 2.5) * 0.1, pos.z)
	rotation.y = yaw
	for i in wings.size():
		wings[i].rotation.y = (1.0 if i == 1 else -1.0) * sin(t * 14.0) * 0.5
	blink -= dt
	if blink < -0.12:
		blink = randf_range(2.0, 4.0)
	lid.rotation.x = -0.2 if blink < 0.0 else -1.5
	qs.visible = state == "suspicious" or state == "investigate"
	ex.visible = state == "alert"
	if qs.visible:
		qs.modulate.a = 0.6 + sus * 0.4
	var c: Color = FANC.get(state, Color("#ffd23f"))
	# luz do olho no chão: suave, como uma lanterna (mais forte quando ele te vê)
	fan_m.albedo_color = Color(c.lerp(Color.WHITE, 0.3), 0.32 if state == "alert" else 0.11 + sin(G.time * 3.0) * 0.015)
	bulb_m.albedo_color = c
	bulb_m.emission = c
	fan.global_position = Vector3(pos.x, 0.045, pos.z)
	fan.rotation = Vector3(0, yaw, 0)
	var sc := 0.64 if G.sneaking else 1.0
	fan.scale = Vector3(sc, 1, sc)
	if state == "alert" or state == "suspicious":
		iris.position.x = clampf(sin(atan2(pp.x - pos.x, pp.z - pos.z) - yaw) * 0.1, -0.1, 0.1)
	else:
		iris.position.x = sin(t * 1.3) * 0.08
	eye_sm.set_shader_parameter("look", Vector2(iris.position.x * 8.0, 0.0))
	eye_sm.set_shader_parameter("iris_tint", Color(1.0, 0.15, 0.2, 0.8) if state == "alert" else Color(1, 1, 1, 0))
	eye_sm.set_shader_parameter("glow", 1.5 if state == "alert" else 0.0)
	if flash > 0.0:
		flash -= dt
		bod_m.emission_energy_multiplier = flash * 4.0
	else:
		bod_m.emission_energy_multiplier = 0.0
	return alarm


func alert() -> void:
	if state == "alert":
		alert_t = 6.0
		return
	state = "alert"
	alert_t = 6.0
	sus = 1.0
	Sfx.play("alarm")
	G.main.shake = 0.15
	G.main.on_alert()


func investigate(p: Vector3, w: float, distract := false) -> void:
	if not alive or state == "alert":
		return
	state = "distract" if distract else "investigate"
	look_at_p = Vector3(p.x, 0, p.z)
	wait = w
