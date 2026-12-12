extends SceneTree
## Junta as animações (Quaternius, CC0) num único arquivo leve para o jogo.
## godot --headless -s tools/build_anims.gd
const KEEP := ["Idle", "Walk", "Jog_Fwd", "Sprint", "Crouch_Idle", "Crouch_Fwd", "Jump_Start", "Jump", "Jump_Land",
	"NinjaJump_Start", "NinjaJump_Idle", "NinjaJump_Land", "Punch_Jab", "Punch_Cross", "Hit_Chest", "Hit_Knockback", "Death01",
	"Interact", "PickUp_Table", "OverhandThrow", "Idle_Talking", "Idle_Torch", "Idle_Lantern", "Idle_FoldArms", "Idle_No",
	"Yes", "Dance", "Walk_Formal", "Walk_Carry", "Roll", "Fixing_Kneeling", "Spell_Simple_Idle", "Idle_Rail", "Chest_Open", "Push", "Consume", "Sitting_Idle", "Sitting_Talking", "Crouch_Fwd"]
const LOOP := ["Idle", "Walk", "Jog_Fwd", "Sprint", "Crouch_Idle", "Crouch_Fwd", "Jump", "NinjaJump_Idle", "Idle_Talking", "Idle_Torch",
	"Idle_Lantern", "Idle_FoldArms", "Dance", "Walk_Formal", "Walk_Carry", "Spell_Simple_Idle", "Idle_Rail", "Push", "Sitting_Idle", "Sitting_Talking"]

func _initialize():
	var lib := AnimationLibrary.new()
	for src in ["res://assets/anim/ual1.glb", "res://assets/anim/ual2.glb"]:
		var s = load(src).instantiate()
		var sap: AnimationPlayer = s.get_node("AnimationPlayer")
		for n in sap.get_animation_list():
			if not KEEP.has(String(n)) or lib.has_animation(n):
				continue
			var a: Animation = sap.get_animation(n).duplicate(true)
			var t := a.get_track_count() - 1
			while t >= 0:
				var p := String(a.track_get_path(t))
				var i := p.find("GeneralSkeleton:")
				if i < 0:
					a.remove_track(t)
				else:
					var bone := p.substr(i + 16)
					# só a posição do quadril importa; e sem deslocar o corpo para frente/lado
					if a.track_get_type(t) == Animation.TYPE_POSITION_3D and bone != "Hips":
						a.remove_track(t)
					elif a.track_get_type(t) == Animation.TYPE_SCALE_3D:
						a.remove_track(t)
					else:
						a.track_set_path(t, NodePath("Armature/GeneralSkeleton:" + bone))
				t -= 1
			a.loop_mode = Animation.LOOP_LINEAR if LOOP.has(String(n)) else Animation.LOOP_NONE
			lib.add_animation(n, a)
		s.free()
	print("animações: ", lib.get_animation_list().size())
	ResourceSaver.save(lib, "res://assets/anim/human_anims.res", ResourceSaver.FLAG_COMPRESS)
	quit()
