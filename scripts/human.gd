class_name Human
extends Node3D
## Uma pessoa realista (corpo MakeHuman CC0 + animações de captura de movimento CC0).
## kind: "hero_boy", "hero_girl" ou "mom".

const K := 1.6           # escala do mundo: 1 metro de verdade = 1,6 unidades do jogo (móveis e pessoas iguais)
const LIB_PATH := "res://assets/anim/human_anims.res"

# tons de pele: textura base + cor que multiplica
const SKINS := [
	["light", Color(1.0, 1.0, 1.0)],
	["light", Color(0.9, 0.76, 0.64)],
	["dark", Color(1.55, 1.42, 1.32)],
	["dark", Color(1.12, 1.06, 1.0)],
	["dark", Color(0.8, 0.76, 0.74)],
]

static var _lib: AnimationLibrary
static var _tex := {}

var kind := ""
var model: Node3D
var skel: Skeleton3D
var ap: AnimationPlayer
var manifest := {}
var meshes := {}
var cur_anim := ""
var arms_up := 0.0       # 0..1: levanta os dois braços (pendurado no gancho)
var arm_reach := 0.0     # 0..1: estica o braço direito pra frente (mexendo em algo)
var head_turn := 0.0
var skin_mat: StandardMaterial3D
var hair_mat_list: Array[StandardMaterial3D] = []
var hold_last := false   # para animações que não repetem: fica parado no último quadro


static func lib() -> AnimationLibrary:
	if _lib == null:
		_lib = load(LIB_PATH)
	return _lib


static func tex(file: String) -> Texture2D:
	if not _tex.has(file):
		_tex[file] = load("res://assets/people/" + file)
	return _tex[file]


func setup(k: String) -> Human:
	kind = k
	model = load("res://assets/people/%s.glb" % k).instantiate()
	add_child(model)
	model.scale = Vector3.ONE * K
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	manifest = JSON.parse_string(FileAccess.get_file_as_string("res://assets/people/%s.json" % k))
	skin_mat = StandardMaterial3D.new()
	var sk: Dictionary = manifest.get("Skin", {})
	skin_mat.albedo_texture = tex("tex/" + String(sk.get("albedo", "")))
	skin_mat.roughness = 0.58
	skin_mat.metallic_specular = 0.35
	skin_mat.subsurf_scatter_enabled = true
	skin_mat.subsurf_scatter_strength = 0.22
	skin_mat.subsurf_scatter_skin_mode = true
	skin_mat.rim_enabled = true
	skin_mat.rim = 0.12
	skin_mat.rim_tint = 0.6
	for m in model.find_children("*", "MeshInstance3D", true, false):
		meshes[String(m.name)] = m
		_apply_mat(m)
	ap = AnimationPlayer.new()
	model.add_child(ap)
	ap.add_animation_library("", lib())
	ap.callback_mode_process = AnimationPlayer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	ap.playback_default_blend_time = 0.2
	play("Idle")
	return self


func _apply_mat(m: MeshInstance3D) -> void:
	var key := String(m.name)
	if key.begins_with("Body"):
		m.material_override = skin_mat
		return
	var info: Dictionary = manifest.get(key, {})
	var mat := StandardMaterial3D.new()
	if info.has("albedo"):
		mat.albedo_texture = tex("tex/" + String(info.albedo))
	if info.has("normal"):
		mat.normal_enabled = true
		mat.normal_texture = tex("tex/" + String(info.normal))
		mat.normal_scale = 0.8
	mat.roughness = float(info.get("rough", 0.7))
	mat.metallic_specular = 0.3
	if info.get("alpha", false):
		if key.begins_with("Hair"):
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.metallic_specular = 0.55
			mat.roughness = 0.42
		elif key == "Eyes":
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.roughness = 0.08
			mat.metallic_specular = 0.8
		else:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			mat.alpha_scissor_threshold = 0.35
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if key.begins_with("Hair") or key == "Eyebrows":
		hair_mat_list.append(mat)
	if key.begins_with("Outfit") or key == "Shoes":
		mat.roughness = maxf(mat.roughness, 0.8)
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if key in ["Eyes", "Eyebrows", "Eyelashes", "Teeth", "Tongue"] else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Escolhe a aparência. skin_i: 0..4; hair: nome do cabelo ("" = careca); outfit: "1".."6".
func set_look(skin_i: int, hair: String, hair_col: Color, outfit: String) -> void:
	var s: Array = SKINS[clampi(skin_i, 0, SKINS.size() - 1)]
	var tone: String = s[0]
	var file := ""
	if kind == "mom":
		file = "skins/middleage_%sskinned_female_diffuse.jpg" % tone
	elif kind == "hero_girl":
		file = "skins/young_%sskinned_female_diffuse.jpg" % tone
	else:
		file = "skins/young_%sskinned_male_diffuse.jpg" % tone
	skin_mat.albedo_texture = tex(file)
	skin_mat.albedo_color = s[1]
	var has_body_for_outfit := meshes.has("Body_" + outfit)
	for n in meshes:
		var mi: MeshInstance3D = meshes[n]
		if n.begins_with("Hair_"):
			mi.visible = n == "Hair_" + hair
		elif n.begins_with("Outfit_"):
			mi.visible = n == "Outfit_" + outfit or (not meshes.has("Outfit_" + outfit) and n == "Outfit_1")
		elif n.begins_with("Body_"):
			mi.visible = n == "Body_" + outfit if has_body_for_outfit else n == "Body_1"
	for m in hair_mat_list:
		m.albedo_color = hair_col


func play(n: String, blend := -1.0, speed := 1.0) -> void:
	if cur_anim != n:
		if not ap.has_animation(n):
			return
		ap.play(n, blend)
		cur_anim = n
	ap.speed_scale = speed


func anim_left() -> float:
	if ap.current_animation == "":
		return 0.0
	return ap.current_animation_length - ap.current_animation_position


func tick(dt: float) -> void:
	ap.advance(dt)
	if arms_up > 0.01:
		_arms_up()
	if arm_reach > 0.01:
		_reach("Right", Vector3(0.0, 0.15, 1.0), arm_reach)
	if absf(head_turn) > 0.01:
		var hb := skel.find_bone("Head")
		var q := skel.get_bone_pose_rotation(hb)
		skel.set_bone_pose_rotation(hb, Quaternion(Vector3.UP, head_turn) * q)


func _point_bone(bone: String, want: Vector3, w: float) -> void:
	var b := skel.find_bone(bone)
	if b < 0:
		return
	var parent := skel.get_bone_parent(b)
	var pg := skel.get_bone_global_pose(parent)
	var cur := skel.get_bone_global_pose(b)
	var ydir := cur.basis.y.normalized()
	var axis := ydir.cross(want.normalized())
	var ang := ydir.angle_to(want.normalized())
	var nb := cur.basis
	if axis.length() > 1e-4:
		nb = Basis(axis.normalized(), ang) * cur.basis
	var blended := cur.basis.get_rotation_quaternion().slerp(nb.get_rotation_quaternion(), w)
	var local := (pg.basis.orthonormalized().inverse() * Basis(blended)).get_rotation_quaternion()
	skel.set_bone_pose_rotation(b, local)


func _arms_up() -> void:
	_point_bone("LeftUpperArm", Vector3(0.18, 1.0, 0.05), arms_up)
	_point_bone("RightUpperArm", Vector3(-0.18, 1.0, 0.05), arms_up)
	_point_bone("LeftLowerArm", Vector3(0.05, 1.0, 0.1), arms_up)
	_point_bone("RightLowerArm", Vector3(-0.05, 1.0, 0.1), arms_up)


func _reach(side: String, dir: Vector3, w: float) -> void:
	var sx := 1.0 if side == "Left" else -1.0
	_point_bone(side + "UpperArm", Vector3(dir.x + sx * 0.2, dir.y, dir.z), w)
	_point_bone(side + "LowerArm", dir, w)


## Posição de um osso no mundo (ex.: "RightHand" para segurar uma lanterna).
func bone_world(bone: String) -> Transform3D:
	var b := skel.find_bone(bone)
	return skel.global_transform * skel.get_bone_global_pose(b)
