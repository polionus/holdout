class_name MysteryBox
extends Interactable
## Pay to roll a random weapon. Weapons you already carry are excluded.
## After the roll you have a few seconds to take it before the box closes.

enum State { IDLE, ROLLING, OFFERING }

@export var price := 950
@export var roll_time := 3.5
@export var offer_time := 9.0

var _state := State.IDLE
var _timer := 0.0
var _cycle_timer := 0.0
var _result: WeaponData
var _pool: Array[WeaponData] = []
var _display: Node3D
var _lid: Node3D
var _latch: Node3D
var _light: OmniLight3D


const CRATE_SCALE := 1.35
const LID_PATH := "Model/Crate/wooden_military_crate_lid"
const LATCH_PATH := "Model/Crate/wooden_military_crate_latch"


## A military weapons crate (Poly Haven "wooden_military_crate") whose lid
## swings open, with a light beam marking it from across the map.
func build_visuals() -> void:
	var model := _make_model_root()
	var crate := PropUtils.instantiate("wooden_military_crate")
	crate.name = "Crate"
	crate.scale = Vector3.ONE * CRATE_SCALE
	# Its footprint is off-centre in Z; centre it on this node.
	crate.position.z = -0.105 * CRATE_SCALE
	_own(crate, model)
	var beam := MeshInstance3D.new()
	beam.name = "Beam"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.15
	cyl.bottom_radius = 0.25
	cyl.height = 12.0
	beam.mesh = cyl
	var beam_mat := StandardMaterial3D.new()
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.albedo_color = Color(0.4, 0.85, 1.0, 0.12)
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = beam_mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position.y = 6.6
	_own(beam, model)
	_make_light(model, Vector3(0, 1.2, 0.3), Color(0.4, 0.85, 1.0), 1.5, 5.0)
	var label := _make_label(model, Vector3(0, 1.9, 0), 40)
	label.text = "?"
	_static_box(model, Vector3(1.65, 0.6, 0.72), Vector3(0, 0.3, 0))
	_interact_shape(Vector3(2.2, 1.6, 1.8), Vector3(0, 0.8, 0.3))


func _setup() -> void:
	_lid = get_node_or_null(LID_PATH) as Node3D
	_latch = get_node_or_null(LATCH_PATH) as Node3D
	_light = get_node_or_null("Model/Light") as OmniLight3D
	_set_label("Mystery Box  %d" % price)


func _set_label(text: String) -> void:
	var label := get_node_or_null("Model/Label") as Label3D
	if label:
		label.text = text


func get_prompt(_player: Player) -> String:
	match _state:
		State.IDLE:
			return "Press E for a random weapon [%d]" % price
		State.OFFERING:
			return "Press E to take %s" % _result.display_name
	return ""


func interact(player: Player) -> void:
	match _state:
		State.IDLE:
			_pool = Game.mystery_box_pool(player.weapon_ids())
			if _pool.is_empty():
				Game.notify("The box has nothing new for you")
				return
			if Game.try_spend(price):
				_start_roll()
		State.OFFERING:
			player.give_weapon(_result)
			_close()


func _start_roll() -> void:
	_result = _weighted_pick(_pool)
	_state = State.ROLLING
	_timer = roll_time
	_cycle_timer = 0.0


func _process(delta: float) -> void:
	if _lid:
		var open := _state != State.IDLE
		_lid.rotation.x = lerp_angle(_lid.rotation.x, -1.9 if open else 0.0, minf(1.0, delta * 6.0))
		if _latch:
			_latch.visible = _lid.rotation.x > -0.1
	if _light:
		_light.light_energy = 1.5 + (sin(Time.get_ticks_msec() * 0.01) * 0.8 if _state == State.ROLLING else 0.0)
	match _state:
		State.ROLLING:
			_timer -= delta
			_cycle_timer -= delta
			var progress := 1.0 - _timer / roll_time
			if _cycle_timer <= 0.0:
				_cycle_timer = lerpf(0.06, 0.3, progress)
				_show(_pool.pick_random())
			if _display:
				_display.position.y = lerpf(0.65, 1.25, progress)
			if _timer <= 0.0:
				_show(_result)
				_display.position.y = 1.25
				_set_label(_result.display_name)
				_state = State.OFFERING
				_timer = offer_time
		State.OFFERING:
			_timer -= delta
			if _display:
				_display.position.y = lerpf(0.65, 1.25, clampf(_timer / offer_time * 1.5, 0.0, 1.0))
			if _timer <= 0.0:
				_close()


func _show(w: WeaponData) -> void:
	var y := 0.65
	if _display:
		y = _display.position.y
		_display.queue_free()
	_display = WeaponVisuals.make_world_model(w)
	_display.position = Vector3(0, y, 0)
	_display.rotation_degrees.y = 90.0
	add_child(_display)


func _close() -> void:
	_state = State.IDLE
	_result = null
	if _display:
		_display.queue_free()
		_display = null
	_set_label("Mystery Box  %d" % price)


static func _weighted_pick(pool: Array[WeaponData]) -> WeaponData:
	var total := 0.0
	for w in pool:
		total += w.box_weight
	var r := randf() * total
	for w in pool:
		r -= w.box_weight
		if r <= 0.0:
			return w
	return pool.back()
