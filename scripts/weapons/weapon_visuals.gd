class_name WeaponVisuals
extends RefCounted
## Builds weapon models: the real model from WeaponData if one is assigned,
## otherwise a simple boxy placeholder gun. Guns point down -Z.

const UPGRADE_GLOW := Color(0.55, 0.15, 1.0)


static func make_view_model(w: WeaponInstance) -> Node3D:
	var d := w.data
	var root := Node3D.new()
	root.name = "ViewModel"
	if d.view_model:
		var m := d.view_model.instantiate() as Node3D
		if m:
			m.position = d.view_model_offset
			m.rotation_degrees = d.view_model_rotation_degrees
			m.scale = Vector3.ONE * d.view_model_scale
			root.add_child(m)
			if w.upgraded:
				_apply_overlay(m, _glow_overlay())
	else:
		root.add_child(make_placeholder(d, w.upgraded))
	_disable_shadows(root)
	return root


## Sight, muzzle, ejection port and hand points for a weapon's view model.
static func points(d: WeaponData) -> Dictionary:
	if d.view_model:
		return {"sight": d.sight_point, "muzzle": d.muzzle_point, "eject": d.eject_point,
			"right_hand": d.right_hand, "left_hand": d.left_hand}
	var length := d.placeholder_length
	return {
		"sight": Vector3(0, 0.083, 0.0),
		"muzzle": Vector3(0, 0.02, -length * 1.1 + 0.1),
		"eject": Vector3(0.04, 0.03, -0.06),
		"right_hand": Transform3D(Basis(), Vector3(0, -0.1, 0.04)),
		"left_hand": Transform3D(Basis(), Vector3(0, -0.12, -length * 0.35)) if length > 0.3
			else Transform3D(Basis(), Vector3(-0.02, -0.11, 0.02)),
	}


static func make_world_model(d: WeaponData, upgraded := false) -> Node3D:
	var root := Node3D.new()
	root.name = "WorldModel"
	if d.world_model:
		var m := d.world_model.instantiate() as Node3D
		if m:
			# Same orientation and scale as in first person, centred.
			m.rotation_degrees = d.view_model_rotation_degrees
			m.scale = Vector3.ONE * d.view_model_scale * d.world_model_scale
			root.add_child(m)
			m.position = -PropUtils.bounds(m, root).get_center()
			if upgraded:
				_apply_overlay(m, _glow_overlay())
	else:
		root.add_child(make_placeholder(d, upgraded))
	return root


static func make_placeholder(d: WeaponData, upgraded: bool) -> Node3D:
	var root := Node3D.new()
	var body := StandardMaterial3D.new()
	body.albedo_color = d.placeholder_color
	body.metallic = 0.6
	body.roughness = 0.4
	if upgraded:
		body.emission_enabled = true
		body.emission = UPGRADE_GLOW
		body.emission_energy_multiplier = 0.8
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.06, 0.06, 0.06)
	dark.roughness = 0.6
	var length := d.placeholder_length
	_box(root, Vector3(0.07, 0.1, length), Vector3(0, 0, -length * 0.5 + 0.1), body)
	_box(root, Vector3(0.035, 0.035, length * 0.5), Vector3(0, 0.02, -length * 0.85 + 0.1), dark)
	var grip := _box(root, Vector3(0.05, 0.14, 0.06), Vector3(0, -0.11, 0.03), dark)
	grip.rotation_degrees.x = 15.0
	_box(root, Vector3(0.045, 0.16, 0.07), Vector3(0, -0.12, -length * 0.35), dark)
	_box(root, Vector3(0.02, 0.03, 0.04), Vector3(0, 0.065, 0.0), dark)
	return root


static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _glow_overlay() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(UPGRADE_GLOW, 0.25)
	return m


static func _apply_overlay(node: Node, mat: Material) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).material_overlay = mat
	for c in node.get_children():
		_apply_overlay(c, mat)


static func _disable_shadows(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_disable_shadows(c)
