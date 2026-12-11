class_name BuyableDoor
extends Interactable
## A barricade that blocks a doorway. Buying it opens the way, unlocks the
## zone behind it (activating that zone's zombie spawns) and rebakes the
## navigation mesh so zombies can path through.

@export var price := 1000
@export var unlocks_zone := "courtyard"

var _opened := false


func build_visuals() -> void:
	var model := _make_model_root()
	var wood := mat(Color(0.35, 0.24, 0.14), 0.0, 0.9)
	var metal := mat(Color(0.2, 0.2, 0.2), 0.8, 0.4)
	for i in 5:
		var plank := _mesh_box(model, Vector3(3.0, 0.5, 0.12), Vector3(0, 0.35 + i * 0.6, 0), wood, "Plank%d" % i)
		plank.rotation.z = (randf() - 0.5) * 0.08
	_mesh_box(model, Vector3(0.12, 3.0, 0.2), Vector3(-1.2, 1.5, 0.08), metal, "BraceL")
	_mesh_box(model, Vector3(0.12, 3.0, 0.2), Vector3(1.2, 1.5, 0.08), metal, "BraceR")
	var label := _make_label(model, Vector3(0, 1.6, 0), 40)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.text = "DOOR"
	_static_box(model, Vector3(3.0, 3.0, 0.3), Vector3(0, 1.5, 0))
	_interact_shape(Vector3(3.2, 3.0, 3.0), Vector3(0, 1.5, 0))


func _setup() -> void:
	var label := get_node_or_null("Model/Label") as Label3D
	if label:
		label.text = "Clear debris  %d" % price


func get_prompt(_player: Player) -> String:
	if _opened:
		return ""
	return "Press E to clear the way [%d]" % price


func interact(_player: Player) -> void:
	if _opened or not Game.try_spend(price):
		return
	_opened = true
	Game.unlock_zone(unlocks_zone)
	# Remove the collider right away so the navigation rebake sees the gap.
	var body := get_node_or_null("Model/Body")
	if body:
		body.get_parent().remove_child(body)
		body.queue_free()
	get_tree().call_group("nav_region", "rebake")
	collision_layer = 0
	var label := get_node_or_null("Model/Label")
	if label:
		label.queue_free()
	var tween := create_tween()
	tween.tween_property($Model, "position:y", -3.2, 1.0).set_ease(Tween.EASE_IN)
	tween.finished.connect(queue_free)
