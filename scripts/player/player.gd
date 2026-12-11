class_name Player
extends CharacterBody3D
## First-person player: movement, health, weapons, perks and interaction.

signal health_changed(current: float, maximum: float)
signal weapon_changed(weapon: WeaponInstance)
signal ammo_changed(weapon: WeaponInstance)
signal perks_changed(perks: Array[String])
signal prompt_changed(text: String)

const HIP_OFFSET := Vector3(0.22, -0.2, -0.45)
const AIM_OFFSET := Vector3(0.0, -0.11, -0.35)

@export_group("Movement")
@export var walk_speed := 4.5
@export var sprint_speed := 7.0
@export var jump_velocity := 4.5
@export var mouse_sensitivity := 0.0025

@export_group("Health")
@export var base_max_health := 100.0
@export var regen_delay := 4.0
@export var regen_rate := 50.0

@export_group("Combat")
@export var starting_weapon_id := "p9"
@export var base_weapon_slots := 2
@export var melee_damage := 150.0
@export var melee_range := 2.0
@export var melee_cooldown := 0.6
@export var interact_range := 2.5
@export var hip_fov := 75.0
@export var aim_fov := 55.0

var max_health := 100.0
var health := 100.0
var weapons: Array[WeaponInstance] = []
var current_index := 0
var perks: Array[String] = []
var is_dead := false

var head: Node3D
var camera: Camera3D

var _weapon_pivot: Node3D
var _view_model: Node3D
var _muzzle_light: OmniLight3D
var _audio: AudioStreamPlayer
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _since_hit := 99.0
var _invulnerable := 0.0
var _fire_cooldown := 0.0
var _melee_timer := 0.0
var _melee_anim := 0.0
var _reloading := false
var _reload_timer := 0.0
var _recoil := 0.0
var _bob := 0.0
var _last_prompt := ""


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1 | 4
	_build_body()
	max_health = base_max_health
	health = max_health
	Game.register_player(self)
	var start := Game.get_weapon(starting_weapon_id)
	if start:
		give_weapon(start)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	health_changed.emit(health, max_health)


func _build_body() -> void:
	if get_node_or_null("CollisionShape3D") == null:
		var shape := CollisionShape3D.new()
		shape.name = "CollisionShape3D"
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.35
		capsule.height = 1.8
		shape.shape = capsule
		shape.position.y = 0.9
		add_child(shape)
	head = Node3D.new()
	head.name = "Head"
	head.position.y = 1.65
	add_child(head)
	camera = Camera3D.new()
	camera.fov = hip_fov
	camera.near = 0.03
	head.add_child(camera)
	camera.current = true
	_weapon_pivot = Node3D.new()
	_weapon_pivot.position = HIP_OFFSET
	camera.add_child(_weapon_pivot)
	_muzzle_light = OmniLight3D.new()
	_muzzle_light.light_color = Color(1.0, 0.75, 0.4)
	_muzzle_light.omni_range = 5.0
	_muzzle_light.light_energy = 0.0
	_muzzle_light.position = Vector3(0.2, -0.1, -1.0)
	camera.add_child(_muzzle_light)
	_audio = AudioStreamPlayer.new()
	add_child(_audio)


# --- Input ------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if is_dead:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		rotate_y(-motion.relative.x * mouse_sensitivity)
		head.rotate_x(-motion.relative.y * mouse_sensitivity)
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-89.0), deg_to_rad(89.0))
	elif event.is_action_pressed("pause"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.is_pressed() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("weapon_next") and weapons.size() > 1:
		switch_weapon((current_index + 1) % weapons.size())
	elif event.is_action_pressed("weapon_prev") and weapons.size() > 1:
		switch_weapon((current_index - 1 + weapons.size()) % weapons.size())
	elif event.is_action_pressed("weapon_1"):
		switch_weapon(0)
	elif event.is_action_pressed("weapon_2"):
		switch_weapon(1)
	elif event.is_action_pressed("weapon_3"):
		switch_weapon(2)


# --- Frame update -----------------------------------------------------------

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input.x, 0.0, input.y)).normalized()
	var aiming := is_aiming()
	var sprinting := Input.is_action_pressed("sprint") and input.y < -0.1 and not aiming
	var speed := sprint_speed if sprinting else walk_speed
	if has_perk("fleet_foot"):
		speed *= 1.15
	if aiming:
		speed *= 0.6
	if direction != Vector3.ZERO:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed)
		velocity.z = move_toward(velocity.z, 0.0, speed)
	move_and_slide()

	_update_health(delta)
	_update_weapon(delta, sprinting)
	_update_interaction()
	_update_view(delta, input.length() > 0.1 and is_on_floor(), sprinting)


func _update_health(delta: float) -> void:
	_since_hit += delta
	_invulnerable = maxf(0.0, _invulnerable - delta)
	if _since_hit >= regen_delay and health < max_health:
		health = minf(max_health, health + regen_rate * delta)
		health_changed.emit(health, max_health)


func _update_weapon(delta: float, sprinting: bool) -> void:
	_fire_cooldown -= delta
	_melee_timer -= delta
	_melee_anim = maxf(0.0, _melee_anim - delta)
	_recoil = move_toward(_recoil, 0.0, delta * 5.0)
	_muzzle_light.light_energy = move_toward(_muzzle_light.light_energy, 0.0, delta * 60.0)
	if _reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_finish_reload()

	if Input.is_action_just_pressed("melee") and _melee_timer <= 0.0:
		_melee()
		return
	var w := current_weapon()
	if w == null:
		return
	if Input.is_action_just_pressed("reload"):
		start_reload()
	var trigger := Input.is_action_pressed("fire") if w.data.automatic else Input.is_action_just_pressed("fire")
	if trigger and not sprinting and not _reloading and _fire_cooldown <= 0.0 and _melee_anim <= 0.0:
		if w.mag > 0:
			_fire(w)
		elif w.reserve > 0:
			start_reload()


func _update_interaction() -> void:
	var space := get_world_3d().direct_space_state
	var origin := camera.global_position
	var forward := -camera.global_transform.basis.z
	var query := PhysicsRayQueryParameters3D.create(origin, origin + forward * interact_range, 8)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit := space.intersect_ray(query)
	var target: Interactable = null
	if not hit.is_empty():
		target = hit["collider"] as Interactable
	var prompt := target.get_prompt(self) if target else ""
	if prompt != _last_prompt:
		_last_prompt = prompt
		prompt_changed.emit(prompt)
	if target and Input.is_action_just_pressed("interact"):
		target.interact(self)


func _update_view(delta: float, moving: bool, sprinting: bool) -> void:
	var aiming := is_aiming()
	camera.fov = lerpf(camera.fov, aim_fov if aiming else hip_fov, minf(1.0, delta * 12.0))
	if moving:
		_bob += delta * (11.0 if sprinting else 7.0)
	var bob := Vector3(sin(_bob) * 0.012, absf(cos(_bob)) * 0.015, 0.0) * (0.25 if aiming else 1.0)
	var target := (AIM_OFFSET if aiming else HIP_OFFSET) + bob
	target.z += _recoil * 0.08
	if _reloading:
		target.y -= 0.12
	var rot := Vector3(_recoil * 0.15, 0.0, 0.0)
	if _reloading:
		rot.z = 0.5
	if sprinting:
		rot.y = 0.6
		target += Vector3(-0.05, -0.04, 0.0)
	if _melee_anim > 0.0:
		rot = Vector3(-0.5, 0.9, 0.3)
		target += Vector3(-0.1, 0.0, -0.15)
	var t := minf(1.0, delta * 14.0)
	_weapon_pivot.position = _weapon_pivot.position.lerp(target, t)
	_weapon_pivot.rotation = _weapon_pivot.rotation.lerp(rot, t)


# --- Combat -----------------------------------------------------------------

func is_aiming() -> bool:
	return Input.is_action_pressed("aim") and not _reloading and current_weapon() != null and not is_dead


func _fire(w: WeaponInstance) -> void:
	w.mag -= 1
	_fire_cooldown = 1.0 / w.fire_rate(has_perk("rapid_fire"))
	var space := get_world_3d().direct_space_state
	var cam_basis := camera.global_transform.basis
	var origin := camera.global_position
	var spread := w.data.spread_degrees * (0.3 if is_aiming() else 1.0)
	for i in w.data.pellets:
		var dir := -cam_basis.z
		dir = dir.rotated(cam_basis.x, deg_to_rad(randf_range(-spread, spread)))
		dir = dir.rotated(cam_basis.y, deg_to_rad(randf_range(-spread, spread)))
		var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * w.data.max_range, 1 | 4)
		query.exclude = [get_rid()]
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			continue
		var zombie := hit["collider"] as Zombie
		if zombie:
			zombie.take_hit(w.damage(), hit["position"], w.data.headshot_multiplier, false)
		else:
			Effects.impact(get_tree().current_scene, hit["position"], hit["normal"])
	_recoil = minf(_recoil + w.data.recoil, 1.0)
	head.rotation.x = minf(head.rotation.x + deg_to_rad(w.data.recoil * 2.0), deg_to_rad(89.0))
	_muzzle_light.light_energy = 3.0
	if w.data.fire_sound:
		_audio.stream = w.data.fire_sound
		_audio.play()
	ammo_changed.emit(w)
	if w.mag == 0 and w.reserve > 0:
		start_reload()


func _melee() -> void:
	_melee_timer = melee_cooldown
	_melee_anim = 0.25
	_cancel_reload()
	var best: Zombie = null
	var best_dist := melee_range
	var forward := -global_transform.basis.z
	for node in get_tree().get_nodes_in_group("zombies"):
		var z := node as Zombie
		if z == null or z.is_dead():
			continue
		var to := z.global_position - global_position
		to.y = 0.0
		var d := to.length()
		if d < best_dist and (d < 0.6 or forward.dot(to.normalized()) > 0.5):
			best = z
			best_dist = d
	if best:
		best.take_hit(melee_damage, best.global_position + Vector3.UP, 1.0, true)


func start_reload() -> void:
	var w := current_weapon()
	if w == null or _reloading or w.mag >= w.mag_size() or w.reserve <= 0:
		return
	_reloading = true
	_reload_timer = w.data.reload_time * (0.5 if has_perk("quick_hands") else 1.0)
	if w.data.reload_sound:
		_audio.stream = w.data.reload_sound
		_audio.play()


func _finish_reload() -> void:
	_reloading = false
	var w := current_weapon()
	if w == null:
		return
	var take := mini(w.mag_size() - w.mag, w.reserve)
	w.mag += take
	w.reserve -= take
	ammo_changed.emit(w)


func _cancel_reload() -> void:
	_reloading = false


func take_damage(amount: float) -> void:
	if is_dead or _invulnerable > 0.0 or Game.is_over:
		return
	health -= amount
	_since_hit = 0.0
	if health <= 0.0:
		_go_down()
	health_changed.emit(maxf(health, 0.0), max_health)


func _go_down() -> void:
	if has_perk("second_wind"):
		clear_perks()
		health = max_health
		_invulnerable = 3.0
		for node in get_tree().get_nodes_in_group("zombies"):
			var z := node as Zombie
			if z and z.global_position.distance_to(global_position) < 5.0:
				z.stun(2.0)
		Game.notify("Second Wind! You got back up, but lost your perks.")
		return
	is_dead = true
	health = 0.0
	prompt_changed.emit("")
	var tween := create_tween()
	tween.tween_property(head, "position:y", 0.3, 0.8)
	tween.parallel().tween_property(head, "rotation:z", 1.2, 0.8)
	_weapon_pivot.visible = false
	Game.end_game()


# --- Weapons ----------------------------------------------------------------

func current_weapon() -> WeaponInstance:
	if current_index < 0 or current_index >= weapons.size():
		return null
	return weapons[current_index]


func weapon_slots() -> int:
	return base_weapon_slots + (1 if has_perk("pack_mule") else 0)


func find_weapon(id: String) -> WeaponInstance:
	for w in weapons:
		if w.data.id == id:
			return w
	return null


func has_weapon(id: String) -> bool:
	return find_weapon(id) != null


func weapon_ids() -> Array[String]:
	var ids: Array[String] = []
	for w in weapons:
		ids.append(w.data.id)
	return ids


func give_weapon(data: WeaponData, upgraded := false) -> void:
	give_weapon_instance(WeaponInstance.new(data, upgraded))


## Adds a weapon. Replaces a copy you already hold, else fills a free slot,
## else replaces the weapon in your hands.
func give_weapon_instance(inst: WeaponInstance) -> void:
	var existing := find_weapon(inst.data.id)
	if existing:
		current_index = weapons.find(existing)
		weapons[current_index] = inst
	elif weapons.size() >= weapon_slots() and current_weapon() != null:
		weapons[current_index] = inst
	else:
		weapons.append(inst)
		current_index = weapons.size() - 1
	_equip()


## Removes and returns the weapon in your hands (used by the upgrade machine).
func take_current_weapon() -> WeaponInstance:
	var w := current_weapon()
	if w == null:
		return null
	weapons.remove_at(current_index)
	current_index = clampi(current_index, 0, maxi(weapons.size() - 1, 0))
	_equip()
	return w


func switch_weapon(index: int) -> void:
	if index < 0 or index >= weapons.size() or index == current_index:
		return
	current_index = index
	_equip()


func _equip() -> void:
	_cancel_reload()
	_fire_cooldown = 0.25
	if _view_model:
		_view_model.queue_free()
		_view_model = null
	var w := current_weapon()
	if w:
		_view_model = WeaponVisuals.make_view_model(w)
		_weapon_pivot.add_child(_view_model)
	weapon_changed.emit(w)
	ammo_changed.emit(w)


# --- Perks ------------------------------------------------------------------

func has_perk(id: String) -> bool:
	return id in perks


func add_perk(id: String) -> void:
	if has_perk(id):
		return
	perks.append(id)
	if id == "iron_hide":
		max_health = 250.0
		health = max_health
		health_changed.emit(health, max_health)
	perks_changed.emit(perks)


func clear_perks() -> void:
	perks.clear()
	max_health = base_max_health
	health = minf(health, max_health)
	if weapons.size() > weapon_slots():
		weapons.resize(weapon_slots())
		current_index = mini(current_index, weapons.size() - 1)
		_equip()
	perks_changed.emit(perks)
	health_changed.emit(health, max_health)
