extends Node3D
## TROVÃOZINHO: o medo de trovão. Uma nuvem rabugenta que solta raios.
## Depois de cada raio ela cansa e desce: é a hora de acertar!

var alive := false
var hp := 3
var pos := Vector3.ZERO
var y := 3.6
var t := 0.0
var strike = null
var tired := 0.0
var flash := 0.0
var mat: StandardMaterial3D
var ring: MeshInstance3D
var ring_m: StandardMaterial3D
var bolt: MeshInstance3D
var bolt_m: StandardMaterial3D


func setup() -> void:
	mat = U.mat(Color("#9a93c9"), 0.95)
	mat.emission_enabled = true
	mat.emission = Color("#2b2060")
	mat.emission_energy_multiplier = 0.6
	for p in [[0, 0, 0, 0.6], [0.5, -0.1, 0, 0.45], [-0.5, -0.1, 0, 0.45], [0.2, 0.3, 0, 0.42], [-0.25, 0.25, 0.1, 0.4]]:
		U.add(self, U.sph(p[3], 16, 12), mat, Vector3(p[0], p[1], p[2]))
	var black := U.mat(Color("#120a20"), 0.2)
	for s in [-1, 1]:
		U.add(self, U.sph(0.09, 10, 8), U.mat(Color.WHITE, 0.2), Vector3(s * 0.2, 0.02, 0.55))
		U.add(self, U.sph(0.045, 8, 6), black, Vector3(s * 0.2, 0.02, 0.63))
		var br := U.add(self, U.rbox(0.18, 0.04, 0.04), black, Vector3(s * 0.2, 0.16, 0.58))
		br.rotation.z = -s * 0.4
	var mini := U.add(self, U.rbox(0.06, 0.3, 0.04), U.glow(Color("#ffd23f"), 3.0), Vector3(0, -0.6, 0.3))
	mini.rotation.z = 0.4
	U.outline_tree(self, 0.035)
	visible = false
	ring_m = U.unshaded(Color("#ffd23f"), 0.0)
	ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.15
	ring.mesh = tm
	ring.material_override = ring_m
	ring.scale = Vector3(1, 0.05, 1)
	ring.top_level = true
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	bolt_m = U.unshaded(Color("#fff7b0"), 0.0)
	bolt = MeshInstance3D.new()
	bolt.mesh = U.cyl(0.12, 0.25, 6.0, 6)
	bolt.material_override = bolt_m
	bolt.top_level = true
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bolt)


func spawn_at(p: Vector3) -> void:
	alive = true
	hp = 3
	visible = true
	pos = Vector3(p.x, 0, p.z)
	y = 3.6
	t = 2.0
	tired = 0.0
	strike = null


func kill() -> void:
	alive = false
	visible = false
	strike = null
	ring_m.albedo_color.a = 0.0
	bolt_m.albedo_color.a = 0.0


func update(dt: float, fighting: bool) -> void:
	bolt_m.albedo_color.a = maxf(0.0, bolt_m.albedo_color.a - dt * 4.0)
	if not alive:
		return
	t -= dt
	var pp: Vector3 = G.player.global_position
	var tx := pp.x + sin(G.time * 0.7) * 2.0
	var tz := pp.z + cos(G.time * 0.6) * 2.0
	if strike == null and tired <= 0.0:
		pos.x = lerpf(pos.x, tx, dt * 0.9)
		pos.z = lerpf(pos.z, tz, dt * 0.9)
	pos.x = clampf(pos.x, -G.RX + 1, G.RX - 1)
	pos.z = clampf(pos.z, -G.RZ + 1, G.RZ - 1)
	if tired > 0.0:
		tired -= dt
		y = lerpf(y, 1.7, dt * 4.0)
	else:
		y = lerpf(y, 3.6, dt * 2.0)
	if fighting and strike == null and tired <= 0.0 and t <= 0.0:
		strike = {"t": 0.0, "x": pp.x, "z": pp.z, "hit": false}
		Sfx.play("huh")
	if strike != null:
		var s: Dictionary = strike
		s.t += dt
		ring.global_position = Vector3(s.x, 0.05, s.z)
		var k := minf(1.0, s.t / 1.2)
		var sc := lerpf(1.6, 1.0, k)
		ring.scale = Vector3(sc, 0.05, sc)
		ring_m.albedo_color.a = 0.4 + sin(s.t * 20.0) * 0.3
		pos.x = lerpf(pos.x, s.x, dt * 3.0)
		pos.z = lerpf(pos.z, s.z, dt * 3.0)
		if s.t >= 1.2 and not s.hit:
			s.hit = true
			Sfx.play("zap")
			G.main.flash(Color("#fff7b0"), 0.45)
			bolt.global_position = Vector3(s.x, 3, s.z)
			bolt_m.albedo_color.a = 1.0
			ring_m.albedo_color.a = 0.0
			G.main.burst(Vector3(s.x, 0.2, s.z), Color("#ffd23f"), 16, 4.0)
			if Vector2(pp.x - s.x, pp.z - s.z).length() < 1.2 and pp.y < 1.0:
				G.main.hurt_player(Vector3(s.x, 0, s.z))
		if s.t > 1.5:
			strike = null
			tired = 2.8
			t = 3.2
			G.main.toast("O Trovãozinho cansou: acerte ele agora!", 1.6)
	position = Vector3(pos.x, y + sin(G.time * 2.0) * 0.1, pos.z)
	var look := Vector3(pp.x, position.y, pp.z)
	if look.distance_to(position) > 0.1:
		look_at(look, Vector3.UP, true)
	if flash > 0.0:
		flash -= dt
		mat.emission = Color.WHITE
	else:
		mat.emission = Color("#4b3b8f") if tired > 0.0 else Color("#2b2060")
