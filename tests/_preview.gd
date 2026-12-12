extends SceneTree
# Prévia de personagem: godot -s tests/_preview.gd -- res://x.glb anim tempo saida.png [yaw]
var frames := 0
var args: PackedStringArray
var ap: AnimationPlayer
func _initialize():
	pass
func _setup():
	args = OS.get_cmdline_user_args()
	var w := Node3D.new(); root.add_child(w)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.35,0.37,0.4)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.5,0.5,0.55); e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = e; w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 30, 0); sun.light_energy = 2.0; sun.shadow_enabled = true; w.add_child(sun)
	var ch: Node3D = load(args[0]).instantiate(); w.add_child(ch)
	for m in ch.find_children("*", "MeshInstance3D", true, false):
		if m.name.begins_with("Hair_"): m.visible = m.name == OS.get_environment("PV_HAIR")
		if m.name.begins_with("Outfit_"): m.visible = m.name == OS.get_environment("PV_OUT")
	if args.size() > 4: ch.rotation_degrees.y = float(args[4])
	ap = AnimationPlayer.new(); ch.add_child(ap)
	var lib := AnimationLibrary.new()
	var pre := OS.get_environment("PV_PREFIX")
	if pre == "": pre = "Armature/"
	for src in ["res://assets/anim/ual1.glb", "res://assets/anim/ual2.glb"]:
		var s = load(src).instantiate()
		var sap: AnimationPlayer = s.get_node("AnimationPlayer")
		for n in sap.get_animation_list():
			var a: Animation = sap.get_animation(n).duplicate()
			for t in a.get_track_count():
				var p := String(a.track_get_path(t))
				var i := p.find("GeneralSkeleton")
				if i >= 0: a.track_set_path(t, NodePath(pre + p.substr(i)))
			if not lib.has_animation(n): lib.add_animation(n, a)
		s.free()
	ap.add_animation_library("", lib)
	if args[1] == "list": print(lib.get_animation_list())
	var cam := Camera3D.new(); w.add_child(cam)
	var h := 1.25 if args[0].find("mom") < 0 else 1.65
	cam.position = Vector3(0, h*0.6, h*1.5); cam.look_at(Vector3(0, h*0.52, 0))
	cam.fov = 45
	if args.size() > 5:
		cam.position = Vector3(0, h*0.87, h*0.3); cam.look_at(Vector3(0, h*0.86, 0))
	if args[1] != "-":
		ap.play(args[1]); ap.seek(float(args[2]), true)
func _process(_d):
	frames += 1
	if frames == 1: _setup()
	if frames == 8:
		root.get_texture().get_image().save_png(args[3])
		quit()
	return false
