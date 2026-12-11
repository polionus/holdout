class_name UpgradeMachine
extends Interactable
## The Arc Forge: hand over the weapon you're holding, wait, then collect an
## upgraded version (more damage, bigger magazine, more ammo, new name).
## Collect it in time or the forge keeps it.

enum State { IDLE, WORKING, READY }

@export var price := 5000
@export var work_time := 4.0
@export var collect_time := 15.0

var _state := State.IDLE
var _timer := 0.0
var _stored: WeaponInstance
var _display: Node3D
var _light: OmniLight3D


func build_visuals() -> void:
	# An old military compressor (Poly Haven) with two glowing coils on top.
	var model := _make_model_root()
	var base := PropUtils.make_prop("old_military_compressor", {"name": "Compressor", "collide": false})
	_own(base, model)
	base.get_node("Model").owner = self
	var steel: Material = load("res://materials/metal.tres")
	var top := 1.18
	for i in 2:
		var z := -0.7 if i == 0 else 0.7
		_mesh_box(model, Vector3(0.1, 1.2, 0.1), Vector3(0, top + 0.6, z), steel, "Pillar%d" % i)
		_mesh_box(model, Vector3(0.2, 0.5, 0.2), Vector3(0, top + 0.7, z), glow(Color(0.6, 0.2, 1.0), 2.5), "Coil%d" % i)
	_mesh_box(model, Vector3(0.18, 0.1, 1.6), Vector3(0, top + 1.25, 0), steel, "Bridge")
	_make_light(model, Vector3(0.5, 1.6, 0), Color(0.6, 0.2, 1.0), 0.8, 3.5)
	var label := _make_label(model, Vector3(0, 2.9, 0), 40)
	label.text = "ARC FORGE"
	_static_box(model, Vector3(0.7, top, 1.7), Vector3(0, top * 0.5, 0))
	_interact_shape(Vector3(1.8, 2.0, 2.4), Vector3(0.4, 1.0, 0))


func _setup() -> void:
	_light = get_node_or_null("Model/Light") as OmniLight3D
	_set_label("Arc Forge  %d" % price)


func _set_label(text: String) -> void:
	var label := get_node_or_null("Model/Label") as Label3D
	if label:
		label.text = text


func get_prompt(player: Player) -> String:
	match _state:
		State.IDLE:
			var w := player.current_weapon()
			if w == null:
				return "You need a weapon in your hands to upgrade"
			if w.upgraded:
				return "%s is already upgraded" % w.display_name()
			return "Press E to upgrade %s [%d]" % [w.display_name(), price]
		State.READY:
			return "Press E to take %s" % _upgraded_name()
	return ""


func interact(player: Player) -> void:
	match _state:
		State.IDLE:
			var w := player.current_weapon()
			if w == null or w.upgraded:
				return
			if Game.try_spend(price):
				_stored = player.take_current_weapon()
				_state = State.WORKING
				_timer = work_time
				_show(false)
		State.READY:
			_stored.upgraded = true
			_stored.refill()
			player.give_weapon_instance(_stored)
			_stored = null
			_reset()


func _upgraded_name() -> String:
	if _stored == null:
		return ""
	return _stored.data.upgraded_name if _stored.data.upgraded_name != "" else _stored.data.display_name + " II"


func _process(delta: float) -> void:
	if _light:
		var pulse := 0.8
		if _state == State.WORKING:
			pulse = 1.6 + sin(Time.get_ticks_msec() * 0.02) * 1.0
		_light.light_energy = pulse
	match _state:
		State.WORKING:
			_timer -= delta
			if _display:
				_display.rotation.y += delta * 6.0
			if _timer <= 0.0:
				_state = State.READY
				_timer = collect_time
				_show(true)
				_set_label(_upgraded_name())
		State.READY:
			_timer -= delta
			if _display:
				_display.rotation.y += delta * 1.5
			if _timer <= 0.0:
				Game.notify("The forge kept your weapon")
				_stored = null
				_reset()


func _show(upgraded: bool) -> void:
	if _display:
		_display.queue_free()
	_display = WeaponVisuals.make_world_model(_stored.data, upgraded)
	_display.position = Vector3(0, 1.5, 0)
	add_child(_display)


func _reset() -> void:
	_state = State.IDLE
	if _display:
		_display.queue_free()
		_display = null
	_set_label("Arc Forge  %d" % price)
