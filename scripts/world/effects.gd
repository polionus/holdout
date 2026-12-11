class_name Effects
extends RefCounted
## Small one-shot visual effects: blood bursts and bullet impacts.

static var _blood_mesh: SphereMesh
static var _dust_mesh: SphereMesh
static var _hole_mesh: QuadMesh


static func blood(parent: Node, pos: Vector3) -> void:
	if parent == null:
		return
	if _blood_mesh == null:
		_blood_mesh = _sphere(0.03, Color(0.4, 0.02, 0.02))
	_burst(parent, pos, Vector3.UP, _blood_mesh, 10, 3.5)


static func impact(parent: Node, pos: Vector3, normal: Vector3) -> void:
	if parent == null:
		return
	if _dust_mesh == null:
		_dust_mesh = _sphere(0.02, Color(0.55, 0.5, 0.45))
	if _hole_mesh == null:
		_hole_mesh = QuadMesh.new()
		_hole_mesh.size = Vector2(0.07, 0.07)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.03, 0.03, 0.03)
		m.roughness = 1.0
		_hole_mesh.material = m
	_burst(parent, pos, normal, _dust_mesh, 6, 2.0)
	var hole := MeshInstance3D.new()
	hole.mesh = _hole_mesh
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(hole)
	var up := Vector3.UP if absf(normal.y) < 0.99 else Vector3.RIGHT
	hole.look_at_from_position(pos + normal * 0.01, pos - normal, up)
	hole.get_tree().create_timer(8.0).timeout.connect(hole.queue_free)


static func _burst(parent: Node, pos: Vector3, dir: Vector3, mesh: Mesh, count: int, speed: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = count
	p.lifetime = 0.5
	p.explosiveness = 1.0
	p.direction = dir
	p.spread = 55.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -9.8, 0)
	p.mesh = mesh
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.get_tree().create_timer(1.0).timeout.connect(p.queue_free)


static func _sphere(radius: float, color: Color) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 6
	s.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	s.material = m
	return s


# --- Tracers and shell casings ----------------------------------------------

static var _tracer_mat: StandardMaterial3D
static var _shell_meshes := {}
const MAX_SHELLS := 24
static var _shells: Array[Node3D] = []


## A short bright streak along a bullet's path that fades in a few frames.
static func tracer(parent: Node, from: Vector3, to: Vector3) -> void:
	if parent == null or from.distance_to(to) < 1.0:
		return
	if _tracer_mat == null:
		_tracer_mat = StandardMaterial3D.new()
		_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tracer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_tracer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_tracer_mat.albedo_color = Color(1.0, 0.8, 0.5, 0.55)
	# Skip the first metre so the streak starts in front of the gun.
	var dir := (to - from).normalized()
	var start := from + dir * 1.0
	var length := randf_range(2.0, 5.0)
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.008, 0.008, length)
	mi.mesh = box
	mi.material_override = _tracer_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = start + dir * length * 0.5
	if absf(dir.dot(Vector3.UP)) < 0.99:
		mi.look_at(mi.global_position + dir, Vector3.UP)
	var travel := maxf(0.0, start.distance_to(to) - length)
	var tw := mi.create_tween()
	tw.tween_property(mi, "global_position", mi.global_position + dir * travel, travel / 400.0 + 0.02)
	tw.tween_callback(mi.queue_free)


## A spent case thrown from the ejection port. `kind`: pistol, rifle, shotgun.
static func shell_casing(parent: Node, pos: Vector3, velocity: Vector3, kind: String) -> void:
	if parent == null:
		return
	if not _shell_meshes.has(kind):
		var c := CylinderMesh.new()
		var m := StandardMaterial3D.new()
		m.metallic = 1.0
		m.roughness = 0.3
		match kind:
			"shotgun":
				c.top_radius = 0.0105; c.bottom_radius = 0.0105; c.height = 0.065
				m.albedo_color = Color(0.55, 0.08, 0.06)
				m.metallic = 0.2
				m.roughness = 0.5
			"rifle":
				c.top_radius = 0.0045; c.bottom_radius = 0.0058; c.height = 0.045
				m.albedo_color = Color(0.85, 0.62, 0.3)
			_:
				c.top_radius = 0.0048; c.bottom_radius = 0.0048; c.height = 0.019
				m.albedo_color = Color(0.85, 0.62, 0.3)
		c.radial_segments = 10
		c.rings = 1
		c.material = m
		_shell_meshes[kind] = c
	_shells = _shells.filter(func(n: Node3D) -> bool: return is_instance_valid(n))
	if _shells.size() >= MAX_SHELLS:
		_shells.pop_front().queue_free()
	var shell := ShellCasing.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _shell_meshes[kind]
	mi.rotation_degrees.x = 90.0
	shell.add_child(mi)
	shell.velocity = velocity
	shell.spin = Vector3(randf_range(-20, 20), randf_range(-30, 30), randf_range(-20, 20))
	parent.add_child(shell)
	shell.global_position = pos
	_shells.append(shell)
