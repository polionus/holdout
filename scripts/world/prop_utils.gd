class_name PropUtils
extends RefCounted
## Helpers for placing Poly Haven models (assets/environment/props/<id>/).

const PROP_DIR := "res://assets/environment/props"


static func model_path(id: String) -> String:
	return "%s/%s/%s_2k.gltf" % [PROP_DIR, id, id]


static func instantiate(id: String) -> Node3D:
	var scene := load(model_path(id)) as PackedScene
	if scene == null:
		push_error("Prop model missing: " + model_path(id))
		return Node3D.new()
	return scene.instantiate() as Node3D


## Wraps a model in a Node3D. Options:
##   name    node name (default: id)
##   keep    child node names to keep visible (packs often hold several variants)
##   scale   uniform scale (default 1)
##   tilt    rotation around X in degrees, e.g. to lay a tyre flat
##   anchor  "bottom" puts the wrapper origin at the model's bottom centre
##           (for floor props); "origin" keeps the model's own origin (for
##           wall- or ceiling-mounted props)
##   collide add a box collider fitted to the model (default true)
static func make_prop(id: String, opts := {}) -> Node3D:
	var wrapper := Node3D.new()
	wrapper.name = opts.get("name", id)
	var model := instantiate(id)
	model.name = "Model"
	wrapper.add_child(model)
	var keep: Array = opts.get("keep", [])
	if not keep.is_empty():
		for c in model.get_children():
			if c is Node3D and not (String(c.name) in keep):
				(c as Node3D).visible = false
	model.scale = Vector3.ONE * float(opts.get("scale", 1.0))
	model.rotation_degrees.x = float(opts.get("tilt", 0.0))
	var box := bounds(model, wrapper)
	if opts.get("anchor", "bottom") == "bottom":
		var shift := Vector3(box.get_center().x, box.position.y, box.get_center().z)
		model.position -= shift
		box.position -= shift
	if opts.get("collide", true):
		var body := StaticBody3D.new()
		body.name = "Collision"
		body.collision_layer = 1
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		var shape := BoxShape3D.new()
		shape.size = box.size.max(Vector3.ONE * 0.05)
		cs.shape = shape
		cs.position = box.get_center()
		body.add_child(cs)
		wrapper.add_child(body)
	return wrapper


## Combined bounds of the visible meshes under `root`, in `space`'s coordinates.
## Works on nodes that are not in the scene tree yet.
static func bounds(root: Node3D, space: Node3D) -> AABB:
	var result := AABB()
	var first := true
	for mi in _meshes(root):
		if not _visible_up_to(mi, space):
			continue
		var box := _xform_to(mi, space) * mi.get_aabb()
		if first:
			result = box
			first = false
		else:
			result = result.merge(box)
	return result


## Scene saving: instanced models with hidden variant parts must be saved as
## editable instances, or the hidden flags are lost. Call on the scene root.
static func mark_editable_instances(root: Node, node: Node = null) -> void:
	if node == null:
		node = root
	for c in node.get_children():
		if c != root and not c.scene_file_path.is_empty() and _has_hidden(c):
			root.set_editable_instance(c, true)
		mark_editable_instances(root, c)


static func _has_hidden(node: Node) -> bool:
	for c in node.get_children():
		if c is Node3D and not (c as Node3D).visible:
			return true
		if _has_hidden(c):
			return true
	return false


static func _meshes(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		out.append_array(_meshes(c))
	return out


static func _visible_up_to(node: Node, space: Node) -> bool:
	var n := node
	while n != null and n != space:
		if n is Node3D and not (n as Node3D).visible:
			return false
		n = n.get_parent()
	return true


static func _xform_to(node: Node3D, space: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != space:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t
