extends SceneTree
## Checks the first-person arm IK on a synthetic skeleton: bone names are
## found, both hands reach their targets, and hands take the target rotation.
##   godot --headless --path . --script res://tools/test_arms_ik.gd

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)
	if not ok:
		failures += 1


func _make_arms() -> PackedScene:
	var root := Node3D.new()
	root.name = "Arms"
	var skel := Skeleton3D.new()
	skel.name = "Skeleton3D"
	root.add_child(skel)
	skel.owner = root
	skel.add_bone("spine")
	for side in [["R", 1.0], ["L", -1.0]]:
		var sx: float = side[1]
		var sh := skel.get_bone_count()
		skel.add_bone("shoulder.%s" % side[0])
		skel.set_bone_parent(sh, 0)
		skel.set_bone_rest(sh, Transform3D(Basis(), Vector3(0.18 * sx, -0.22, 0.12)))
		var up := skel.get_bone_count()
		skel.add_bone("upper_arm.%s" % side[0])
		skel.set_bone_parent(up, sh)
		skel.set_bone_rest(up, Transform3D(Basis(), Vector3.ZERO))
		var lo := skel.get_bone_count()
		skel.add_bone("forearm.%s" % side[0])
		skel.set_bone_parent(lo, up)
		skel.set_bone_rest(lo, Transform3D(Basis(), Vector3(0, 0, -0.29)))
		var ha := skel.get_bone_count()
		skel.add_bone("hand.%s" % side[0])
		skel.set_bone_parent(ha, lo)
		skel.set_bone_rest(ha, Transform3D(Basis(), Vector3(0, 0, -0.27)))
		var fi := skel.get_bone_count()
		skel.add_bone("finger_index.%s" % side[0])
		skel.set_bone_parent(fi, ha)
		skel.set_bone_rest(fi, Transform3D(Basis(), Vector3(0, 0, -0.08)))
	skel.reset_bone_poses()
	var ps := PackedScene.new()
	ps.pack(root)
	root.free()
	return ps


func _run() -> void:
	var cfg = load("res://scripts/player/arms_config.gd").new()
	cfg.scene = _make_arms()
	var cam := Node3D.new()
	root.add_child(cam)
	cam.position = Vector3(0, 1.6, 0)
	var arms = load("res://scripts/player/first_person_arms.gd").new()
	cam.add_child(arms)
	_check(arms.setup(cfg), "arms set up")
	var names: Dictionary = arms.find_arm_bones(arms.skeleton, cfg)
	_check(names.get("right_upper") == "upper_arm.R" and names.get("right_lower") == "forearm.R" \
		and names.get("right_hand") == "hand.R", "right bones found: %s" % [names])
	_check(names.get("left_hand") == "hand.L", "left hand found")
	var rot := Basis.from_euler(Vector3(0.3, 0.2, -0.4))
	var right := cam.global_transform * Transform3D(rot, Vector3(0.16, -0.2, -0.38))
	var left := cam.global_transform * Transform3D(rot, Vector3(0.0, -0.2, -0.36))
	var skel: Skeleton3D = arms.skeleton
	var poses := {}
	skel.skeleton_updated.connect(func() -> void:
		for b in ["upper_arm.R", "forearm.R", "hand.R", "hand.L"]:
			poses[b] = skel.get_bone_global_pose(skel.find_bone(b)))
	for i in 6:
		arms.set_hands(right, left)
		await process_frame
	print("    captured ", poses.size(), " poses")
	for b in ["upper_arm.R", "forearm.R", "hand.R"]:
		print("    ", b, " ", (skel.global_transform * (poses.get(b, Transform3D()) as Transform3D)).origin - cam.global_position)
	print("    target ", right.origin - cam.global_position)
	var rh := skel.global_transform * (poses["hand.R"] as Transform3D)
	var lh := skel.global_transform * (poses["hand.L"] as Transform3D)
	_check(rh.origin.distance_to(right.origin) < 0.01, "right hand reaches grip (%.3f m off)" % rh.origin.distance_to(right.origin))
	_check(lh.origin.distance_to(left.origin) < 0.01, "left hand reaches handguard (%.3f m off)" % lh.origin.distance_to(left.origin))
	var ang := rh.basis.get_rotation_quaternion().angle_to(right.basis.get_rotation_quaternion())
	_check(ang < 0.05, "right hand takes the grip rotation (%.3f rad off)" % ang)
	var el := skel.global_transform * (poses["forearm.R"] as Transform3D)
	_check(el.origin.x > right.origin.x - 0.02, "right elbow bends outward")
	print("RESULT: %s (%d failures)" % ["OK" if failures == 0 else "FAILED", failures])
	quit(1 if failures else 0)
