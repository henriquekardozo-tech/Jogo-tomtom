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
	mat = U.mat(Color("#1b1035"), 0.35)
	mat.emission_enabled = true
	mat.emission = Color("#2b0f55")
	mat.emission_energy_multiplier = 0.9
	mat.rim_enabled = true
	mat.rim = 1.0
	mat.rim_tint = 0.2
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
	var eye_m := U.glow(Color("#fff6b0"), 2.5)
	eye_m.emission = Color("#ffe35a")
	var pup := U.mat(Color("#120a20"), 0.1)
	pup.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for s in [-1, 1]:
		var e := U.add(self, U.sph(r * 0.25, 16, 12), eye_m, Vector3(s * r * 0.34, r * 0.22, r * 0.8))
		e.scale.z = 0.6
		U.add(self, U.sph(r * 0.11, 10, 8), pup, Vector3(s * r * 0.31, r * 0.19, r * 0.96))
		if big:
			var br := U.add(self, U.rbox(r * 0.4, r * 0.09, r * 0.09), pup, Vector3(s * r * 0.33, r * 0.52, r * 0.88))
			br.rotation.z = s * 0.35
			brows.append(br)
	var mouth := U.add(self, U.torus(r * 0.28, r * 0.05), eye_m, Vector3(0, -r * 0.15, r * 0.9))
	mouth.rotation.x = PI / 2
	mouth.scale = Vector3(1, 1, 0.5)
	U.outline_tree(self, r * 0.05)
	if big:
		shield_m = U.additive(Color("#8a4dff"), 0.22)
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
		mat.emission_energy_multiplier = 0.9
		mat.albedo_color = Color("#1b1035")


func animate_wisps(speed_k: float) -> void:
	for i in wisps.size():
		wisps[i].rotation.z = sin(G.time * speed_k + i) * 0.35
