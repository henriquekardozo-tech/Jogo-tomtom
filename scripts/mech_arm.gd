extends Node3D
## Um braço mecânico (estilo tentáculo de metal) que sai da mochila.
## role: "fight" (ataque), "hook" (gancho), "grab" (pegador).

var side := 1
var tier := 0
var role := "fight"
# as 16 vértebras e mangueiras são desenhadas em 3 "lotes" (MultiMesh): 3 desenhos em vez de 32
var mm_steel: MultiMesh
var mm_acc: MultiMesh
var mm_hose: MultiMesh
var radii: Array[float] = []
var claw: Node3D
var fingers: Array[Node3D] = []
var C: Array[Vector3] = []     # pontos de controle (locais)
var W: Array[Vector3] = []     # posição com mola (mundo)
var V: Array[Vector3] = []
var atk_t := -1.0              # tempo do golpe (-1 = parado)
var hit_done := true
var on_hit: Callable
var reach = null               # Vector3 no mundo ou null
var hold := false
var spawn := 1.0               # 0..1 animação de aparecer
var aim := Vector3(0, 1.2, 2.6)

const N := 16


func setup(s: int, t: int, r: String, tint: Color) -> void:
	side = s
	tier = t
	role = r
	var steel := U.metal(Color("#9aa1aa"), 0.35)
	var dark := U.mat(Color("#2a2d33"), 0.55, 0.2)
	var accent := U.mat(tint.lerp(Color("#8a8f96"), 0.45), 0.4, 0.6)
	# vértebra de metal (anel) + mangueira de borracha até a próxima
	for i in N:
		radii.append(lerpf(0.07, 0.045, float(i) / N))
	mm_steel = _batch(U.cyl(1.0, 1.0, 0.045, 18), steel, N - 4)      # 4 das 16 vértebras são coloridas
	mm_acc = _batch(U.cyl(1.0, 1.0, 0.045, 18), accent, 4)
	mm_hose = _batch(U.cyl(1.0, 1.0, 1.0, 12), dark, N)
	claw = Node3D.new()
	add_child(claw)
	U.add(claw, U.sph(0.09, 16, 12), steel)
	var core := U.add(claw, U.sph(0.05, 10, 8), U.glow(Color("#3ee6e0"), 3.0), Vector3(0, 0, 0.09))
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in 3:
		var f := Node3D.new()
		f.rotation.z = k * TAU / 3.0
		claw.add_child(f)
		var piv := Node3D.new()
		piv.position = Vector3(0, 0.08, 0.05)
		f.add_child(piv)
		var fm := U.add(piv, U.rbox(0.05, 0.05, 0.22), steel, Vector3(0, 0, 0.11))
		fm.rotation.x = 0.0
		var tip := U.add(piv, U.rbox(0.045, 0.045, 0.1), dark, Vector3(0, -0.03, 0.24))
		tip.rotation.x = 0.5
		fingers.append(piv)
	for i in 4:
		C.append(Vector3.ZERO)
	U.outline_tree(self, 0.012)


func _batch(mesh: Mesh, m: Material, count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	add_child(mi)
	return mm


func base_pose() -> Array[Vector3]:
	var s := float(side)
	var t := float(tier)
	var tm := G.time
	var sway := sin(tm * 1.7 + side * 1.3 + tier) * 0.08
	var p0 := Vector3(s * 0.16, 1.25 + t * 0.14, -0.36)
	var p1 := Vector3(s * 0.45, 1.5 + t * 0.2, -0.65)
	var p2 := Vector3(s * 0.9, 1.75 + t * 0.35 + sway, -0.45)
	var p3 := Vector3(s * (1.05 + t * 0.1), 1.55 + t * 0.55 + sway * 1.5, 0.05 + t * 0.1)
	return [p0, p1, p2, p3]


func update(dt: float) -> void:
	if not visible:
		return
	spawn = minf(1.0, spawn + dt * 2.0)
	var P := base_pose()
	var ext := 0.0
	if atk_t >= 0.0:
		atk_t += dt
		var k := atk_t / 0.32
		ext = sin(minf(1.0, k) * PI)
		if k > 0.35 and not hit_done:
			hit_done = true
			if on_hit.is_valid():
				on_hit.call()
		if k >= 1.0:
			atk_t = -1.0
	if ext > 0.0:
		var tip := Vector3(float(side) * 0.25, 1.15, 2.7)
		P[3] = P[3].lerp(tip, ext)
		P[2] = P[2].lerp(Vector3(float(side) * 0.6, 1.5, 1.2), ext)
	if reach != null:
		var local := to_local(reach as Vector3)
		P[3] = local
		P[2] = P[0].lerp(local, 0.6) + Vector3(0, 0.5, 0)
	elif hold:
		P[3] = Vector3(float(side) * 0.35, 1.35, 0.85)
		P[2] = Vector3(float(side) * 0.7, 1.7, 0.2)
	# aparecer: o braço sai da mochila
	for i in range(1, 4):
		P[i] = P[0].lerp(P[i], ease(spawn, 0.4))
	C[0] = P[0]
	if W.is_empty():
		for i in 4:
			W.append(to_global(P[i]))
			V.append(Vector3.ZERO)
	var snap := atk_t >= 0.0 or reach != null or spawn < 1.0
	var ks := [0.0, 140.0, 90.0, 60.0]
	for i in range(1, 4):
		var tw := to_global(P[i])
		var k: float = 900.0 if snap else ks[i]
		var dmp := 2.0 * sqrt(k) * 0.55
		V[i] += ((tw - W[i]) * k - V[i] * dmp) * dt
		W[i] += V[i] * dt
		if W[i].distance_to(tw) > 2.5:
			W[i] = tw
		C[i] = to_local(W[i])
	var a := bez(1.0)
	var flat := Basis.from_euler(Vector3(PI / 2, 0, 0))
	var si := 0
	var ai := 0
	for i in N:
		var p0 := bez(float(i) / N)
		var p1 := bez(float(i + 1) / N) if i < N - 1 else a
		var d := p1 - p0
		var dl := d.length()
		var ts := Transform3D(Basis.IDENTITY, p0)
		if dl > 0.0005:
			var upv := Vector3.UP if absf(d.y / dl) < 0.95 else Vector3.FORWARD
			ts = Transform3D(Basis.looking_at(d / dl, upv), p0)
		var r0: float = radii[i]
		var disc := ts * Transform3D(flat * Basis.from_scale(Vector3(r0, 1, r0)), Vector3.ZERO)
		if i % 4 == 2:
			mm_acc.set_instance_transform(ai, disc)
			ai += 1
		else:
			mm_steel.set_instance_transform(si, disc)
			si += 1
		var rh := r0 * 0.62
		var hose := ts * Transform3D(Basis.from_scale(Vector3(1, 1, maxf(0.001, dl))), Vector3.ZERO) * Transform3D(flat * Basis.from_scale(Vector3(rh, 1, rh)), Vector3(0, 0, -0.5))
		mm_hose.set_instance_transform(i, hose)
	var b := bez(0.96)
	claw.position = a
	var dir := (a - b)
	if dir.length() > 0.001:
		var up := Vector3.UP if absf(dir.normalized().y) < 0.95 else Vector3.FORWARD
		claw.look_at(to_global(a + dir), global_transform.basis * up, true)
	var open := 0.8 if (atk_t >= 0.0 and atk_t < 0.1) else (0.1 if (reach != null or hold) else 0.3 + sin(G.time * 3.0) * 0.05)
	for f in fingers:
		f.rotation.x = lerpf(f.rotation.x, -open, 0.3)


func bez(t: float) -> Vector3:
	var u := 1.0 - t
	return C[0] * u * u * u + C[1] * 3.0 * u * u * t + C[2] * 3.0 * u * t * t + C[3] * t * t * t


func claw_world() -> Vector3:
	return claw.global_position
