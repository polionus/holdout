class_name FirstPersonArms
extends Node3D
## A rigged arms model whose hands are placed on the gun by two-bone IK.
## Lives in camera space (under the ViewModelRig); call `set_hands()` every
## frame with the global transforms the hands should take.

var config: ArmsConfig
var skeleton: Skeleton3D
var model: Node3D
var ok := false

var _right_target: Node3D
var _left_target: Node3D
var _right_aligned: Node3D
var _left_aligned: Node3D
var _right_pole: Node3D
var _left_pole: Node3D


func setup(cfg: ArmsConfig) -> bool:
	config = cfg
	if cfg.scene == null:
		return false
	model = cfg.scene.instantiate() as Node3D
	if model == null:
		return false
	model.position = cfg.offset
	model.rotation_degrees = cfg.rotation_degrees
	model.scale = Vector3.ONE * cfg.scale
	add_child(model)
	_no_shadows(model)
	skeleton = _find_skeleton(model)
	if skeleton == null:
		push_warning("Arms model has no Skeleton3D; arms disabled.")
		model.queue_free()
		return false
	var names := find_arm_bones(skeleton, cfg)
	if names.is_empty():
		push_warning("Could not find arm bones; set them in data/arms.tres.")
		model.queue_free()
		return false
	# Targets live in camera space beside the model.
	_right_target = _marker("RightHandTarget")
	_left_target = _marker("LeftHandTarget")
	_right_aligned = _marker("RightHandAligned")
	_left_aligned = _marker("LeftHandAligned")
	_right_pole = _marker("RightElbowPole")
	_left_pole = _marker("LeftElbowPole")
	_right_pole.position = cfg.right_pole
	_left_pole.position = cfg.left_pole

	var ik := TwoBoneIK3D.new()
	ik.name = "ArmIK"
	ik.setting_count = 2
	skeleton.add_child(ik)
	var sides := [
		["right", _right_target, _right_pole],
		["left", _left_target, _left_pole],
	]
	for i in 2:
		var side: String = sides[i][0]
		ik.set_root_bone_name(i, names[side + "_upper"])
		ik.set_middle_bone_name(i, names[side + "_lower"])
		ik.set_end_bone_name(i, names[side + "_hand"])
		ik.set_target_node(i, ik.get_path_to(sides[i][1]))
		ik.set_pole_node(i, ik.get_path_to(sides[i][2]))
	var align := HandAlignModifier.new()
	align.name = "HandAlign"
	skeleton.add_child(align)
	align.bones = {
		skeleton.find_bone(names["right_hand"]): _right_aligned,
		skeleton.find_bone(names["left_hand"]): _left_aligned,
	}
	ok = true
	return true


## Places both hands. Transforms are global; the hand corrections from the
## config are applied on top.
func set_hands(right: Transform3D, left: Transform3D) -> void:
	if not ok:
		return
	_right_target.global_transform = right
	_left_target.global_transform = left
	var rc := Basis.from_euler(config.right_hand_correction * PI / 180.0)
	var lc := Basis.from_euler(config.left_hand_correction * PI / 180.0)
	_right_aligned.global_transform = Transform3D(right.basis * rc, right.origin)
	_left_aligned.global_transform = Transform3D(left.basis * lc, left.origin)


## Finds upper arm, forearm and hand bones for both sides. Uses names from
## the config where given. Returns {} if any is missing.
static func find_arm_bones(skel: Skeleton3D, cfg: ArmsConfig = null) -> Dictionary:
	var result := {}
	var given := {}
	if cfg:
		given = {"right_upper": cfg.right_upper, "right_lower": cfg.right_lower, "right_hand": cfg.right_hand,
			"left_upper": cfg.left_upper, "left_lower": cfg.left_lower, "left_hand": cfg.left_hand}
	for side in ["right", "left"]:
		for part in ["upper", "lower", "hand"]:
			var key: String = side + "_" + part
			var name: String = given.get(key, "")
			if name == "":
				name = _guess_bone(skel, side, part)
			if name == "" or skel.find_bone(name) < 0:
				return {}
			result[key] = name
	return result


static func _guess_bone(skel: Skeleton3D, side: String, part: String) -> String:
	var best := ""
	var best_score := 0
	for i in skel.get_bone_count():
		var raw := skel.get_bone_name(i)
		var n := raw.to_lower()
		if not _is_side(n, side):
			continue
		var score := 0
		match part:
			"upper":
				if "upperarm" in n or "upper_arm" in n or "arm_upper" in n or "uparm" in n:
					score = 3
				elif n.ends_with("arm") or ("arm" in n and not "fore" in n and not "lower" in n and not "low" in n and not "twist" in n):
					score = 1 if not ("forearm" in n or "lowerarm" in n or "lower_arm" in n) else 0
			"lower":
				if "forearm" in n or "lowerarm" in n or "lower_arm" in n or "arm_lower" in n or "lowarm" in n:
					score = 3 if not "twist" in n else 0
			"hand":
				if "hand" in n and not ("finger" in n or "thumb" in n or "index" in n or "middle" in n \
						or "ring" in n or "pinky" in n or "little" in n or "ik" in n or "_end" in n):
					score = 3
		if score > best_score:
			best_score = score
			best = raw
	return best


static func _is_side(n: String, side: String) -> bool:
	var s := n.replace("mixamorig:", "").replace("mixamorig_", "")
	var c := "r" if side == "right" else "l"
	return side in s or s.ends_with("." + c) or s.ends_with("_" + c) or s.ends_with(" " + c) \
		or s.begins_with(c + "_") or s.begins_with(c + ".") or ("_%s_" % c) in s or ("_%s." % c) in s


func _marker(n: String) -> Node3D:
	var m := Node3D.new()
	m.name = n
	add_child(m)
	return m


static func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var s := _find_skeleton(c)
		if s:
			return s
	return null


static func _no_shadows(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_no_shadows(c)
