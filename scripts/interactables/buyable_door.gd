class_name BuyableDoor
extends Interactable
## A barricade that blocks a doorway. Buying it opens the way, unlocks the
## zone behind it (activating that zone's zombie spawns) and rebakes the
## navigation mesh so zombies can path through.

@export var price := 1000
@export var unlocks_zone := "courtyard"

var _opened := false


const GATE_LEFT := "Model/Gate/large_iron_gate_left_door"
const GATE_RIGHT := "Model/Gate/large_iron_gate_right_door"
const GATE_BOLT := "Model/Gate/large_iron_gate_bolt"


## A 3 m sliding iron gate (Poly Haven "large_iron_gate"). Its two halves
## slide into the walls when bought.
func build_visuals() -> void:
	var model := _make_model_root()
	var gate := PropUtils.instantiate("large_iron_gate")
	gate.name = "Gate"
	_own(gate, model)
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
	var tween := create_tween().set_parallel(true)
	var left := get_node_or_null(GATE_LEFT) as Node3D
	var right := get_node_or_null(GATE_RIGHT) as Node3D
	var bolt := get_node_or_null(GATE_BOLT) as Node3D
	if left and right:
		# Slide each half into the wall beside the doorway.
		tween.tween_property(left, "position:x", left.position.x - 1.45, 1.4).set_trans(Tween.TRANS_SINE)
		tween.tween_property(right, "position:x", right.position.x + 1.45, 1.4).set_trans(Tween.TRANS_SINE)
		if bolt:
			tween.tween_property(bolt, "position:x", bolt.position.x + 1.45, 1.4).set_trans(Tween.TRANS_SINE)
	else:
		tween.tween_property($Model, "position:y", -3.2, 1.0).set_ease(Tween.EASE_IN)
	# The gate stays (open) as scenery; only its interaction goes away.
	tween.chain().tween_callback(func() -> void: set_process(false))
