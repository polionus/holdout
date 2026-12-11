class_name WallBuy
extends Interactable
## A weapon mounted on a wall. Buy it, or buy ammo if you already have it.
## The node's +Z axis points out of the wall.

@export var weapon_id := "hornet"
@export var price := 1000
## Ammo refill price. -1 means half the weapon price.
@export var ammo_price := -1
@export var upgraded_ammo_price := 3000

var _data: WeaponData


func build_visuals() -> void:
	var model := _make_model_root()
	var chalk := mat(Color(0.85, 0.85, 0.8, 0.35))
	chalk.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mesh_box(model, Vector3(1.3, 0.55, 0.02), Vector3.ZERO, chalk, "Outline")
	var slot := Node3D.new()
	slot.name = "GunSlot"
	slot.position = Vector3(0, 0, 0.08)
	_own(slot, model)
	var label := _make_label(model, Vector3(0, 0.5, 0.1), 32)
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	label.text = "WALL WEAPON"
	_interact_shape(Vector3(1.6, 1.4, 1.4), Vector3(0, -0.2, 0.7))


func _setup() -> void:
	_data = Game.get_weapon(weapon_id)
	if _data == null:
		push_warning("WallBuy: unknown weapon id '%s'" % weapon_id)
		return
	var label := get_node_or_null("Model/Label") as Label3D
	if label:
		label.text = "%s  %d" % [_data.display_name, price]
	var slot := get_node_or_null("Model/GunSlot") as Node3D
	if slot:
		var gun := WeaponVisuals.make_world_model(_data)
		gun.rotation_degrees.y = 90.0
		slot.add_child(gun)


func _ammo_cost(w: WeaponInstance) -> int:
	if w.upgraded:
		return upgraded_ammo_price
	return ammo_price if ammo_price >= 0 else price / 2


func get_prompt(player: Player) -> String:
	if _data == null:
		return ""
	var owned := player.find_weapon(weapon_id)
	if owned:
		if owned.is_full():
			return "%s ammo is full" % owned.display_name()
		return "Press E to buy ammo for %s [%d]" % [owned.display_name(), _ammo_cost(owned)]
	return "Press E to buy %s [%d]" % [_data.display_name, price]


func interact(player: Player) -> void:
	if _data == null:
		return
	var owned := player.find_weapon(weapon_id)
	if owned:
		if owned.is_full():
			return
		if Game.try_spend(_ammo_cost(owned)):
			owned.refill()
			player.ammo_changed.emit(player.current_weapon())
	elif Game.try_spend(price):
		player.give_weapon(_data)
