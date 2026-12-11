class_name ViewModelRig
extends Node3D
## Procedural first-person weapon animation. Lives under the camera.
##
## Everything is layered on one pivot: hip/aim position, walk bob, look sway,
## spring-driven kicks (recoil, landing, reload jolts), and poses (sprint,
## reload, weapon switch, wall obstruction, melee). No animation files are
## needed, so any gun model works.

signal model_changed(model: Node3D)

## Spring stiffness and damping for position and rotation kicks.
const POS_K := 170.0
const POS_D := 17.0
const ROT_K := 210.0
const ROT_D := 19.0
const SWITCH_DOWN_TIME := 0.16
const SWITCH_UP_TIME := 0.32
const ARMS_CONFIG := "res://data/arms.tres"

var weapon: WeaponInstance
var model: Node3D
## Rigged first-person arms (null until data/arms.tres exists).
var arms: FirstPersonArms
## 0 = hip, 1 = fully aimed.
var aim_blend := 0.0

var _pivot: Node3D
var _flash: Node3D
var _flash_time := 0.0
var _light: OmniLight3D
var _points := {}

var _pos := Vector3.ZERO
var _pos_v := Vector3.ZERO
var _rot := Vector3.ZERO
var _rot_v := Vector3.ZERO
var _look := Vector2.ZERO
var _bob_phase := 0.0
var _bob_amount := 0.0
var _sprint := 0.0
var _obstruct := 0.0
var _time := 0.0

var _switch := 0.0 # 1 = lowered out of view
var _pending: WeaponInstance
var _has_pending := false

var _reload_t := -1.0 # 0..1 while reloading a magazine
var _reload_jolts := 0
var _single := 0.0 # pose blend while loading rounds one at a time
var _cycle_t := -1.0
var _cycle_kind := WeaponData.Cycle.NONE
var _melee_t := -1.0


func _ready() -> void:
	_pivot = Node3D.new()
	_pivot.name = "Pivot"
	add_child(_pivot)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.72, 0.38)
	_light.omni_range = 6.0
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	_pivot.add_child(_light)
	_flash = _make_flash()
	_pivot.add_child(_flash)
	if ResourceLoader.exists(ARMS_CONFIG):
		var cfg := load(ARMS_CONFIG) as ArmsConfig
		if cfg:
			arms = FirstPersonArms.new()
			arms.name = "Arms"
			add_child(arms)
			if not arms.setup(cfg):
				arms.queue_free()
				arms = null


# --- Commands ---------------------------------------------------------------

## Lowers the current gun (if any) and raises `w`.
func equip(w: WeaponInstance) -> void:
	_pending = w
	_has_pending = true
	_reload_t = -1.0
	_single = 0.0
	_cycle_t = -1.0
	if model == null:
		_switch = 1.0


## True while the gun is up and ready to fire.
func is_ready() -> bool:
	return not _has_pending and _switch < 0.25 and _melee_t < 0.0 and _obstruct < 0.5


func fire() -> void:
	if weapon == null:
		return
	var d := weapon.data
	var k := d.recoil * (0.55 if aim_blend > 0.5 else 1.0)
	_pos_v += Vector3(randf_range(-0.15, 0.15) * k, 0.35 * k, 2.6 * k + 0.25)
	_rot_v += Vector3(7.0 * k + 0.6, randf_range(-2.0, 2.0) * k, randf_range(-3.0, 3.0) * k)
	_flash_time = 0.045
	_flash.rotation.z = randf() * TAU
	_flash.scale = Vector3.ONE * randf_range(0.8, 1.25) * (1.0 + d.recoil)
	_flash.visible = model != null and model.visible
	_light.light_energy = 4.0
	if d.cycle != WeaponData.Cycle.NONE:
		_cycle_kind = d.cycle
		_cycle_t = -0.12 # short delay before the pump or bolt moves


func start_reload() -> void:
	if weapon and weapon.data.reload_style == WeaponData.ReloadStyle.SINGLE:
		return
	_reload_t = 0.0
	_reload_jolts = 0


## Progress 0..1 of a magazine reload, driven by the player's timer.
func set_reload_progress(t: float) -> void:
	if _reload_t >= 0.0:
		_reload_t = clampf(t, 0.0, 1.0)


func end_reload() -> void:
	_reload_t = -1.0


## Blend toward the pose for loading rounds one at a time.
func set_single_loading(on: bool) -> void:
	_single = 1.0 if on else 0.0


## Kick for each round pushed in.
func insert_round() -> void:
	_pos_v += Vector3(0.0, 0.25, -0.6)
	_rot_v += Vector3(-1.5, 0.0, 0.8)


func melee() -> void:
	_melee_t = 0.0


func land(speed: float) -> void:
	var k := clampf(speed / 8.0, 0.0, 1.0)
	_pos_v += Vector3(0.0, -1.2 * k, 0.0)
	_rot_v += Vector3(-3.0 * k, 0.0, 0.0)


## Look input for sway, in radians this frame.
func add_look(delta_yaw: float, delta_pitch: float) -> void:
	_look += Vector2(delta_yaw, delta_pitch)


## Global position of the muzzle (for flashes and tracers).
func muzzle_position() -> Vector3:
	return _pivot.global_transform * (_points.get("muzzle", Vector3(0, 0, -0.4)) as Vector3)


## Global position of the ejection port.
func eject_position() -> Vector3:
	return _pivot.global_transform * (_points.get("eject", Vector3.ZERO) as Vector3)


## Global transform of a hand placement ("right_hand" or "left_hand").
func hand_transform(which: String) -> Transform3D:
	var t: Transform3D = _points.get(which, Transform3D())
	return _pivot.global_transform * t


## Extra rotation for the camera itself (radians), from kicks.
func camera_kick() -> Vector3:
	return Vector3(_rot.x * 0.12, _rot.y * 0.08, _rot.z * 0.05)


# --- Update -----------------------------------------------------------------

## `state`: aiming (bool), speed (horizontal m/s), sprinting (bool),
## on_floor (bool), obstruction (0..1).
func update(delta: float, state: Dictionary) -> void:
	_time += delta
	_update_switch(delta)
	var d: WeaponData = weapon.data if weapon else null

	var aiming: bool = state.get("aiming", false) and d != null and is_ready()
	var aim_rate := 1.0 / maxf(d.aim_time if d else 0.2, 0.05)
	aim_blend = move_toward(aim_blend, 1.0 if aiming else 0.0, delta * aim_rate)
	var a := _ease(aim_blend)

	var speed: float = state.get("speed", 0.0)
	var on_floor: bool = state.get("on_floor", true)
	var sprinting: bool = state.get("sprinting", false)
	_sprint = move_toward(_sprint, 1.0 if sprinting else 0.0, delta * 5.0)
	_obstruct = move_toward(_obstruct, state.get("obstruction", 0.0), delta * 6.0)

	# Walk bob: a figure-eight whose size follows speed.
	var moving := speed > 0.3 and on_floor
	_bob_amount = lerpf(_bob_amount, clampf(speed / 7.0, 0.0, 1.0) if moving else 0.0, minf(1.0, delta * 8.0))
	_bob_phase += delta * (5.0 + speed * 1.15)
	var bob := Vector3(sin(_bob_phase) * 0.014, -absf(cos(_bob_phase)) * 0.016, 0.0) * _bob_amount
	var bob_rot := Vector3(0.0, sin(_bob_phase) * 0.02, sin(_bob_phase) * 0.025) * _bob_amount

	# Look sway: the gun lags behind the view and settles.
	var look_target := Vector2(clampf(_look.x * 2.2, -0.12, 0.12), clampf(_look.y * 2.2, -0.1, 0.1))
	_look = Vector2.ZERO
	var sway_k := minf(1.0, delta * 10.0)
	_sway = _sway.lerp(look_target, sway_k)

	# Springs.
	_pos_v += (-_pos * POS_K - _pos_v * POS_D) * delta
	_pos += _pos_v * delta
	_rot_v += (-_rot * ROT_K - _rot_v * ROT_D) * delta
	_rot += _rot_v * delta

	# Base position: hip blending to aimed (sight on the view axis).
	var hip: Vector3 = d.hip_offset if d else Vector3(0.2, -0.2, -0.42)
	var sight: Vector3 = _points.get("sight", Vector3(0, 0.08, 0))
	var eye := d.aim_eye_distance if d else 0.26
	var aim_pos := Vector3(0, 0, -eye) - sight
	var pos := hip.lerp(aim_pos, a)
	var rot := Vector3.ZERO

	var breathe := sin(_time * 1.3)
	pos += Vector3(0.0, breathe * 0.0018, 0.0) * (1.0 - a * 0.7)
	rot += Vector3(breathe * 0.004, 0.0, 0.0) * (1.0 - a * 0.7)
	pos += bob * (1.0 - a * 0.85)
	rot += bob_rot * (1.0 - a * 0.85)
	pos += Vector3(_sway.x * 0.15, -_sway.y * 0.15, 0.0) * (1.0 - a * 0.75)
	rot += Vector3(_sway.y, _sway.x, _sway.x * 0.8) * (1.0 - a * 0.65)
	pos += _pos * 0.01 * Vector3(1, 1, 1) * (1.0 - a * 0.4)
	rot += _rot * 0.01

	# Sprint: gun canted down and in.
	var s := _ease(_sprint) * (1.0 - a)
	pos += Vector3(-0.06, -0.05, 0.03) * s
	rot += Vector3(-0.35, 0.75, 0.25) * s

	# Near a wall: pull the gun up and back so it doesn't clip.
	var o := _ease(_obstruct)
	pos += Vector3(-0.02, 0.0, 0.14) * o
	rot += Vector3(0.75, 0.45, 0.25) * o

	_apply_reload(delta, d)
	pos += _reload_pos
	rot += _reload_rot

	_apply_cycle(delta)
	pos += _cycle_pos
	rot += _cycle_rot

	if _melee_t >= 0.0:
		_melee_t += delta / 0.32
		var m := sin(clampf(_melee_t, 0.0, 1.0) * PI)
		pos += Vector3(-0.12, 0.03, -0.12) * m
		rot += Vector3(-0.35, 1.1, 0.6) * m
		if _melee_t >= 1.0:
			_melee_t = -1.0

	var sw := _ease(_switch)
	pos += Vector3(0.0, -0.28, 0.06) * sw
	rot += Vector3(-0.9, 0.2, 0.3) * sw

	_pivot.transform = Transform3D(Basis.from_euler(rot), pos)
	_update_arms()

	# Muzzle flash and light.
	_flash_time -= delta
	_flash.visible = _flash.visible and _flash_time > 0.0
	_flash.position = _points.get("muzzle", Vector3(0, 0, -0.4))
	_light.position = _flash.position + Vector3(0, 0.05, 0)
	_light.light_energy = move_toward(_light.light_energy, 0.0, delta * 70.0)

	# Scopes replace the gun when fully aimed.
	if model:
		model.visible = not (d and d.scope_overlay and aim_blend > 0.97)


var _sway := Vector2.ZERO
var _reload_pos := Vector3.ZERO
var _reload_rot := Vector3.ZERO
var _cycle_pos := Vector3.ZERO
var _cycle_rot := Vector3.ZERO
var _single_blend := 0.0


func _apply_reload(delta: float, d: WeaponData) -> void:
	_reload_pos = Vector3.ZERO
	_reload_rot = Vector3.ZERO
	var pistol := d != null and d.placeholder_length < 0.35 and d.magazine_size <= 12
	if _reload_t >= 0.0:
		var t := _reload_t
		var e := _ease(clampf(t / 0.15, 0.0, 1.0)) * _ease(clampf((1.0 - t) / 0.15, 0.0, 1.0))
		if pistol:
			_reload_pos = Vector3(-0.04, -0.02, 0.03) * e
			_reload_rot = Vector3(0.35, 0.3, 0.5) * e
		else:
			_reload_pos = Vector3(-0.05, -0.06, 0.02) * e
			_reload_rot = Vector3(0.12, 0.35, 0.7) * e
		# Jolts: magazine out, magazine in, chamber.
		var marks := [0.28, 0.6, 0.8]
		if _reload_jolts < marks.size() and t >= marks[_reload_jolts]:
			match _reload_jolts:
				0: _pos_v += Vector3(0.0, -0.9, 0.0); _rot_v += Vector3(-2.0, 0.0, 1.0)
				1: _pos_v += Vector3(0.0, 1.6, -0.3); _rot_v += Vector3(3.5, 0.0, -1.5)
				2: _pos_v += Vector3(0.3, 0.0, 1.4); _rot_v += Vector3(1.0, -2.5, 0.0)
			_reload_jolts += 1
	_single_blend = move_toward(_single_blend, _single, delta * 5.0)
	if _single_blend > 0.0:
		var e2 := _ease(_single_blend)
		_reload_pos += Vector3(-0.03, -0.04, 0.02) * e2
		_reload_rot += Vector3(0.25, 0.25, -0.55) * e2


func _apply_cycle(delta: float) -> void:
	_cycle_pos = Vector3.ZERO
	_cycle_rot = Vector3.ZERO
	if _cycle_t == -1.0:
		return
	_cycle_t += delta / (0.38 if _cycle_kind == WeaponData.Cycle.PUMP else 0.6)
	if _cycle_t < 0.0:
		return
	var m := sin(clampf(_cycle_t, 0.0, 1.0) * PI)
	if _cycle_kind == WeaponData.Cycle.PUMP:
		_cycle_pos = Vector3(0.0, -0.01, 0.045) * m
		_cycle_rot = Vector3(0.05, 0.0, 0.08) * m
	else:
		_cycle_pos = Vector3(-0.02, -0.02, 0.02) * m
		_cycle_rot = Vector3(0.1, 0.2, 0.45) * m
	if _cycle_t >= 1.0:
		_cycle_t = -1.0


func _update_switch(delta: float) -> void:
	if _has_pending:
		_switch = move_toward(_switch, 1.0, delta / SWITCH_DOWN_TIME)
		if _switch >= 1.0:
			_swap_model()
	else:
		_switch = move_toward(_switch, 0.0, delta / SWITCH_UP_TIME)


func _swap_model() -> void:
	_has_pending = false
	if model:
		model.queue_free()
		model = null
	weapon = _pending
	_pending = null
	aim_blend = 0.0
	if weapon:
		model = WeaponVisuals.make_view_model(weapon)
		_pivot.add_child(model)
		_points = WeaponVisuals.points(weapon.data)
	else:
		_points = {}
	model_changed.emit(model)


# --- Arms -------------------------------------------------------------------

func _update_arms() -> void:
	if arms == null:
		return
	arms.visible = model != null and model.visible
	if not arms.visible:
		return
	var right: Transform3D = _points.get("right_hand", Transform3D())
	var left: Transform3D = _points.get("left_hand", Transform3D())
	var rl := right.origin
	var ll := left.origin
	var magwell := (rl + ll) * 0.5 + Vector3(0.0, -0.08, 0.0)
	var pistol := absf(ll.z - rl.z) < 0.08
	# Magazine reload: left hand to the magazine, away for a new one, back.
	if _reload_t >= 0.0:
		var t := _reload_t
		var away := _pivot.transform.affine_inverse() * Vector3(-0.12, -0.55, -0.25)
		var p := ll
		if t < 0.12:
			p = ll
		elif t < 0.25:
			p = ll.lerp(magwell, _ease((t - 0.12) / 0.13))
		elif t < 0.38:
			p = magwell.lerp(away, _ease((t - 0.25) / 0.13))
		elif t < 0.55:
			p = away.lerp(magwell, _ease((t - 0.38) / 0.17))
		elif t < 0.7:
			p = magwell
		elif t < 0.85:
			# Pistols: pull the slide; long guns: back to the handguard.
			var rack := rl + Vector3(0.0, 0.07, -0.02) if pistol else ll
			p = magwell.lerp(rack, _ease((t - 0.7) / 0.15))
		else:
			var from := rl + Vector3(0.0, 0.07, -0.02) if pistol else ll
			p = from.lerp(ll, _ease((t - 0.85) / 0.15))
		ll = p
	# Loading rounds one at a time: left hand at the loading port.
	if _single_blend > 0.0:
		var port: Vector3 = (_points.get("eject", rl) as Vector3) + Vector3(-0.02, -0.07, 0.0)
		ll = ll.lerp(port, _ease(_single_blend))
	# Pump or bolt cycling.
	if _cycle_t >= 0.0:
		var m := sin(clampf(_cycle_t, 0.0, 1.0) * PI)
		if _cycle_kind == WeaponData.Cycle.PUMP:
			ll += Vector3(0.0, 0.0, 0.09) * m
		else:
			rl += Vector3(0.05, 0.06, 0.03) * m
	arms.set_hands(_pivot.global_transform * Transform3D(right.basis, rl),
		_pivot.global_transform * Transform3D(left.basis, ll))


static func _ease(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)


func _make_flash() -> Node3D:
	var root := Node3D.new()
	root.name = "MuzzleFlash"
	root.visible = false
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture = _flash_texture()
	mat.albedo_color = Color(1.0, 0.78, 0.45)
	mat.disable_receive_shadows = true
	# Two crossed quads along the barrel, plus one facing the camera.
	for i in 3:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.09, 0.2) if i < 2 else Vector2(0.11, 0.11)
		mi.mesh = q
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i == 0:
			mi.rotation_degrees = Vector3(-90, 0, 0)
			mi.position.z = -0.08
		elif i == 1:
			mi.rotation_degrees = Vector3(0, 90, 90)
			mi.position.z = -0.08
		root.add_child(mi)
	return root


## A soft star-shaped flash, generated once.
static var _flash_tex: Texture2D
static func _flash_texture() -> Texture2D:
	if _flash_tex:
		return _flash_tex
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var p := Vector2(x + 0.5, y + 0.5) / size * 2.0 - Vector2.ONE
			var r := p.length()
			var ang := atan2(p.y, p.x)
			var star := 0.55 + 0.45 * absf(cos(ang * 3.0))
			var v := clampf(1.0 - r / star, 0.0, 1.0)
			v = pow(v, 1.6)
			var core := clampf(1.0 - r * 2.5, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 0.85 + 0.15 * core, 0.6 + 0.4 * core, clampf(v + core, 0.0, 1.0)))
	_flash_tex = ImageTexture.create_from_image(img)
	return _flash_tex
