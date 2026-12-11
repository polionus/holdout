class_name Interactable
extends Area3D
## Base for anything the player looks at and presses E on.
##
## Each subclass builds placeholder visuals in `build_visuals()` under a child
## named "Model". The prefab scenes in scenes/prefabs/ were generated with
## those visuals saved in, so to use a realistic model, open the prefab and
## replace the meshes under "Model" (keep Label, Body and InteractShape).

func _ready() -> void:
	collision_layer = 8
	collision_mask = 0
	monitoring = false
	if get_node_or_null("Model") == null:
		build_visuals()
	_setup()


## Builds placeholder meshes, a blocking collider and the interaction area.
func build_visuals() -> void:
	pass


## Runtime setup after visuals exist (labels, colours, lookups).
func _setup() -> void:
	pass


func get_prompt(_player: Player) -> String:
	return ""


func interact(_player: Player) -> void:
	pass


# --- Helpers for build_visuals ----------------------------------------------

func _own(node: Node, parent: Node = null) -> Node:
	if parent == null:
		parent = self
	parent.add_child(node)
	node.owner = self
	return node


func _make_model_root() -> Node3D:
	var model := Node3D.new()
	model.name = "Model"
	_own(model)
	return model


func _mesh_box(parent: Node, size: Vector3, pos: Vector3, mat: Material, node_name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if node_name != "":
		mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	_own(mi, parent)
	return mi


func _static_box(parent: Node, size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Body"
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	_own(body, parent)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	_own(cs, body)
	return body


func _interact_shape(size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.name = "InteractShape"
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	_own(cs)


func _make_label(parent: Node, pos: Vector3, font_size := 40) -> Label3D:
	var l := Label3D.new()
	l.name = "Label"
	l.position = pos
	l.font_size = font_size
	l.pixel_size = 0.004
	l.outline_size = 10
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.modulate = Color(1.0, 0.95, 0.85)
	_own(l, parent)
	return l


func _make_light(parent: Node, pos: Vector3, color: Color, energy := 1.2, light_range := 4.0) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = "Light"
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	_own(light, parent)
	return light


static func mat(color: Color, metallic := 0.0, roughness := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m


static func glow(color: Color, energy := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m
