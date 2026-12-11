class_name PerkMachine
extends Interactable
## Sells one perk. Perk names, prices and effects live in Game.perk_info.
## The node's +Z axis is the machine's front.

@export var perk_id := "iron_hide"
## -1 uses the price from Game.perk_info.
@export var price_override := -1

var _info: Dictionary = {}


func build_visuals() -> void:
	var model := _make_model_root()
	var shell: Material = load("res://materials/metal.tres")
	_mesh_box(model, Vector3(1.1, 2.1, 0.8), Vector3(0, 1.05, 0), shell, "Cabinet")
	_mesh_box(model, Vector3(0.9, 1.2, 0.02), Vector3(0, 1.3, 0.405), glow(Color(1, 1, 1), 1.5), "Panel")
	_mesh_box(model, Vector3(0.35, 0.2, 0.1), Vector3(0, 0.35, 0.42), mat(Color(0.05, 0.05, 0.05)), "Slot")
	_make_light(model, Vector3(0, 1.4, 0.9), Color(1, 1, 1), 0.7, 3.0)
	var label := _make_label(model, Vector3(0, 2.4, 0.2), 36)
	label.text = "PERK"
	_static_box(model, Vector3(1.1, 2.1, 0.8), Vector3(0, 1.05, 0))
	_interact_shape(Vector3(1.5, 2.2, 1.6), Vector3(0, 1.1, 0.4))


func _setup() -> void:
	_info = Game.perk_info.get(perk_id, {})
	if _info.is_empty():
		push_warning("PerkMachine: unknown perk '%s'" % perk_id)
		return
	var color: Color = _info["color"]
	var panel := get_node_or_null("Model/Panel") as MeshInstance3D
	if panel:
		panel.material_override = glow(color, 1.8)
	var light := get_node_or_null("Model/Light") as OmniLight3D
	if light:
		light.light_color = color
	var label := get_node_or_null("Model/Label") as Label3D
	if label:
		label.text = "%s\n%d" % [_info["name"], price()]
		label.modulate = color.lightened(0.4)


func price() -> int:
	if price_override >= 0:
		return price_override
	return _info.get("price", 0)


func get_prompt(player: Player) -> String:
	if _info.is_empty():
		return ""
	if player.has_perk(perk_id):
		return "You already have %s" % _info["name"]
	if player.perks.size() >= Game.PERK_LIMIT:
		return "Perk limit reached (%d)" % Game.PERK_LIMIT
	return "Press E to buy %s [%d] - %s" % [_info["name"], price(), _info["desc"]]


func interact(player: Player) -> void:
	if _info.is_empty() or player.has_perk(perk_id) or player.perks.size() >= Game.PERK_LIMIT:
		return
	if Game.try_spend(price()):
		player.add_perk(perk_id)
		Game.notify("%s: %s" % [_info["name"], _info["desc"]])
