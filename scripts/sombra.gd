extends Node3D
## SOMBRA: o medo do escuro (chefe do nível 3) e as Sombrinhas (filhotes).
## Forte no escuro (escudo). Acenda uma luz para deixá-la tonta e aí ataque!

var r := 1.0
var big := false
var mat: StandardMaterial3D
var wisps: Array[MeshInstance3D] = []
var brows: Array[MeshInstance3D] = []
var shield: MeshInstance3D
var shield_m: StandardMaterial3D
var stars: Node3D

# estado do chefe
var hp := 12
var max_hp := 12
var stun := 0.0
var flash := 0.0
var speed := 1.5
var state := "hidden"
var t := 0.0
var spawn_t := 5.0
var pos := Vector3(-4.4, 0, -4)
var scl := 0.2
var slam_cd := 6.0
var slam = null
var stage := 1


func setup(radius: float, is_big: bool) -> void:
	r = radius
	big = is_big
	# sombra "de verdade": quase preta, fosca, com um brilho frio só na borda
	mat = U.pbr("Carpet016", Color("#14101c"), 0.6)
	mat.roughness = 0.65     # com 1.0 o "rim" do Godot vira luz no corpo todo (ficava lilás claro)
	mat.emission_enabled = true
	mat.emission = Color("#2b0f55")
	mat.emission_energy_multiplier = 0.35
	mat.rim_enabled = true
	mat.rim = 0.8
	mat.rim_tint = 0.3
	# sem reflexo nem luz ambiente: senão ela espelhava o quarto e ficava azul-lilás clara
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.disable_ambient_light = true
	var b := U.add(self, U.sph(r, 28, 20), mat)
	b.scale.y = 1.1
	for i in 7:
		var a := i / 7.0 * TAU
		var cone := CylinderMesh.new()
		cone.top_radius = r * 0.28
		cone.bottom_radius = 0.0
		cone.height = r * 0.9
		var c := U.add(self, cone, mat, Vector3(cos(a) * r * 0.62, -r * 0.95, sin(a) * r * 0.62))
		wisps.append(c)
	var eye_m := U.glow(Color("#ffd27a"), 4.0)
	eye_m.emission = Color("#ffb347")
	var pup := U.mat(Color("#050308"), 0.9)
	for s in [-1, 1]:
		# olhos acesos e estreitos (sem cara de desenho)
		var e := U.add(self, U.sph(r * 0.2, 16, 12), eye_m, Vector3(s * r * 0.32, r * 0.24, r * 0.84))
		e.scale = Vector3(1.2, 0.38, 0.5)
		e.rotation.z = -s * 0.25
		if big:
			var br := U.add(self, U.rbox(r * 0.4, r * 0.09, r * 0.09), pup, Vector3(s * r * 0.33, r * 0.52, r * 0.88))
			br.rotation.z = s * 0.35
			brows.append(br)
	var mouth := U.add(self, U.torus(r * 0.26, r * 0.025), U.glow(Color("#ff7a3a"), 2.0), Vector3(0, -r * 0.18, r * 0.88))
	mouth.rotation.x = PI / 2
	mouth.scale = Vector3(1, 1, 0.22)
	# fumaça escura saindo do corpo
	var fx := GPUParticles3D.new()
	fx.amount = 40 if big else 14
	fx.lifetime = 1.6
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = r * 0.9
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 40.0
	pm.initial_velocity_min = 0.2
	pm.initial_velocity_max = 0.6
	pm.gravity = Vector3(0, 0.3, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.3))
	curve.add_point(Vector2(0.4, 1.0))
	curve.add_point(Vector2(1, 0.0))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	fx.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2.ONE * r * 0.9
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = U.tex("glow")
	sm.albedo_color = Color(0.05, 0.02, 0.09, 0.55)
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.disable_fog = true     # 40 camadas de fumaça somavam a névoa e a Sombra ficava lilás clara
	sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	q.material = sm
	fx.draw_pass_1 = q
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fx)
	U.outline_tree(self, r * 0.05)
	if big:
		shield_m = U.additive(Color("#4a2a8a"), 0.12)
		shield_m.rim_enabled = true
		shield = U.add(self, U.sph(1.5, 24, 16), shield_m, Vector3.ZERO, false)
		stars = Node3D.new()
		stars.position.y = 1.4
		add_child(stars)
		for i in 4:
			var a := i / 4.0 * TAU
			var st := U.add(stars, U.sph(0.12, 4, 2), U.glow(Color("#ffd23f"), 3.0), Vector3(cos(a) * 0.6, 0, sin(a) * 0.6))
			st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func set_look(stunned: bool) -> void:
	if flash > 0.0:
		mat.emission = Color.WHITE
		mat.emission_energy_multiplier = 1.5
	elif stunned:
		mat.emission = Color("#6b3fd0")
		mat.emission_energy_multiplier = 0.8
		mat.albedo_color = Color("#4a3480")
	else:
		mat.emission = Color("#2b0f55")
		mat.emission_energy_multiplier = 0.35
		mat.albedo_color = Color("#14101c")


func animate_wisps(speed_k: float) -> void:
	for i in wisps.size():
		wisps[i].rotation.z = sin(G.time * speed_k + i) * 0.35
