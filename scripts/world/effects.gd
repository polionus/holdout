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
