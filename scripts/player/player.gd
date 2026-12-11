class_name Player
extends CharacterBody3D
## First-person player: movement, health, weapons, perks and interaction.

signal health_changed(current: float, maximum: float)
signal weapon_changed(weapon: WeaponInstance)
signal ammo_changed(weapon: WeaponInstance)
signal perks_changed(perks: Array[String])
signal prompt_changed(text: String)

## Mouse sensitivity scales with zoom while aiming, so the view moves at the
## same speed on screen.
const ADS_SENSITIVITY_SCALE := true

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
@export var sprint_fov_boost := 6.0

var max_health := 100.0
var health := 100.0
var weapons: Array[WeaponInstance] = []
var current_index := 0
var perks: Array[String] = []
var is_dead := false

var head: Node3D
var camera: Camera3D

## Procedural first-person gun animation (and, later, arms).
var rig: ViewModelRig
var _audio: AudioStreamPlayer
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _since_hit := 99.0
var _invulnerable := 0.0
var _fire_cooldown := 0.0
var _melee_timer := 0.0
var _melee_anim := 0.0
var _reloading := false
var _reload_timer := 0.0
var _reload_total := 1.0
## SINGLE reloads: "start", "insert" or "end".
var _reload_phase := ""
## Pitch still to recover from recoil, in radians.
var _recoil_recover := 0.0
var _since_shot := 99.0
## Extra spread from sustained fire.
var _bloom := 0.0
var _was_on_floor := true
var _fall_speed := 0.0
var _cam_bob := 0.0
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
	rig = ViewModelRig.new()
	rig.name = "ViewModelRig"
	camera.add_child(rig)
	_audio = AudioStreamPlayer.new()
	add_child(_audio)


# --- Input ------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if is_dead:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		var sens := mouse_sensitivity
		if ADS_SENSITIVITY_SCALE:
			sens *= tan(deg_to_rad(camera.fov) * 0.5) / tan(deg_to_rad(hip_fov) * 0.5)
		rotate_y(-motion.relative.x * sens)
		head.rotate_x(-motion.relative.y * sens)
		rig.add_look(-motion.relative.x * sens, -motion.relative.y * sens)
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
		_fall_speed = maxf(_fall_speed, -velocity.y)
	elif Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input.x, 0.0, input.y)).normalized()
	var aiming := is_aiming()
	var sprinting := Input.is_action_pressed("sprint") and input.y < -0.1 and not aiming and not _reloading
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
	if is_on_floor() and not _was_on_floor:
		rig.land(_fall_speed)
		_fall_speed = 0.0
	_was_on_floor = is_on_floor()

	_update_health(delta)
	_update_weapon(delta, sprinting)
	_update_interaction()
	_update_view(delta, sprinting)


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
	_since_shot += delta
	_bloom = move_toward(_bloom, 0.0, delta * (1.5 if _since_shot > 0.15 else 0.3))
	# Recoil recovery: the view drifts back down part of the way.
	if _recoil_recover > 0.0 and _since_shot > 0.06:
		var r := minf(_recoil_recover, delta * maxf(deg_to_rad(4.0), _recoil_recover * 7.0))
		head.rotation.x -= r
		_recoil_recover -= r
	if _reloading:
		_update_reload(delta)

	if Input.is_action_just_pressed("melee") and _melee_timer <= 0.0:
		_melee()
		return
	var w := current_weapon()
	if w == null:
		return
	if Input.is_action_just_pressed("reload"):
		start_reload()
	var trigger := Input.is_action_pressed("fire") if w.data.automatic else Input.is_action_just_pressed("fire")
	if not trigger or sprinting or _fire_cooldown > 0.0 or _melee_anim > 0.0 or not rig.is_ready():
		return
	if _reloading:
		# Rounds loaded one at a time: firing stops loading.
		if w.data.reload_style == WeaponData.ReloadStyle.SINGLE and w.mag > 0:
			_end_single_reload()
			_fire_cooldown = 0.12
		return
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


func _update_view(delta: float, sprinting: bool) -> void:
	var w := current_weapon()
	var horizontal := Vector2(velocity.x, velocity.z).length()
	# Wall check, so the gun pulls back instead of clipping into walls.
	var obstruction := 0.0
	if w:
		var space := get_world_3d().direct_space_state
		var origin := camera.global_position
		var q := PhysicsRayQueryParameters3D.create(origin, origin - camera.global_transform.basis.z * 0.9, 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			obstruction = clampf((0.9 - origin.distance_to(hit["position"])) / 0.45, 0.0, 1.0)
	rig.update(delta, {
		"aiming": is_aiming(), "speed": horizontal, "sprinting": sprinting,
		"on_floor": is_on_floor(), "obstruction": obstruction,
	})
	var target_fov := hip_fov
	if w:
		target_fov = lerpf(hip_fov, w.data.aim_fov, ViewModelRig._ease(rig.aim_blend))
	if sprinting and horizontal > 1.0:
		target_fov += sprint_fov_boost
	camera.fov = lerpf(camera.fov, target_fov, minf(1.0, delta * 14.0))
	# Subtle camera bob and roll; kicks from the rig.
	if is_on_floor() and horizontal > 0.5:
		_cam_bob += delta * (5.0 + horizontal * 1.15)
	var bob_scale := clampf(horizontal / 7.0, 0.0, 1.0) * (1.0 - rig.aim_blend * 0.8)
	camera.position = Vector3(0.0, -absf(sin(_cam_bob)) * 0.025 * bob_scale, 0.0)
	var strafe := (global_transform.basis.inverse() * velocity).x
	var kick := rig.camera_kick()
	camera.rotation = Vector3(kick.x, kick.y, kick.z - strafe * 0.0035 + sin(_cam_bob) * 0.004 * bob_scale)


## Current spread in degrees, for the HUD crosshair and firing.
func current_spread() -> float:
	var w := current_weapon()
	if w == null:
		return 0.0
	var horizontal := Vector2(velocity.x, velocity.z).length()
	var s := w.data.spread_degrees * (1.0 + clampf(horizontal / walk_speed, 0.0, 1.5) * 0.6 + _bloom)
	if not is_on_floor():
		s *= 1.8
	return s * lerpf(1.0, 0.3, rig.aim_blend)


# --- Combat -----------------------------------------------------------------

func is_aiming() -> bool:
	return Input.is_action_pressed("aim") and not _reloading and current_weapon() != null and not is_dead


## True when a scoped weapon is fully aimed (the HUD shows the scope).
func is_scoped() -> bool:
	var w := current_weapon()
	return w != null and w.data.scope_overlay and rig.aim_blend > 0.97


func _fire(w: WeaponInstance) -> void:
	w.mag -= 1
	_fire_cooldown = 1.0 / w.fire_rate(has_perk("rapid_fire"))
	var space := get_world_3d().direct_space_state
	var cam_basis := camera.global_transform.basis
	var origin := camera.global_position
	var spread := current_spread()
	var muzzle := rig.muzzle_position()
	for i in w.data.pellets:
		var dir := -cam_basis.z
		dir = dir.rotated(cam_basis.x, deg_to_rad(randf_range(-spread, spread)))
		dir = dir.rotated(cam_basis.y, deg_to_rad(randf_range(-spread, spread)))
		var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * w.data.max_range, 1 | 4)
		query.exclude = [get_rid()]
		var hit := space.intersect_ray(query)
		var end: Vector3 = origin + dir * minf(w.data.max_range, 60.0) if hit.is_empty() else hit["position"]
		if i < 3 and randf() < (0.5 if w.data.pellets > 1 else 0.85):
			Effects.tracer(get_tree().current_scene, muzzle, end)
		if hit.is_empty():
			continue
		var zombie := hit["collider"] as Zombie
		if zombie:
			zombie.take_hit(w.damage(), hit["position"], w.data.headshot_multiplier, false)
		else:
			Effects.impact(get_tree().current_scene, hit["position"], hit["normal"])
	# Camera recoil: climbs, drifts sideways, and partly recovers.
	var climb := deg_to_rad(w.data.recoil * 3.2) * (0.75 if is_aiming() else 1.0)
	var before := head.rotation.x
	head.rotation.x = minf(head.rotation.x + climb, deg_to_rad(89.0))
	_recoil_recover += (head.rotation.x - before) * 0.65
	rotate_y(deg_to_rad(randf_range(-1.0, 1.0) * w.data.recoil * 1.2))
	_since_shot = 0.0
	_bloom = minf(_bloom + w.data.recoil * 0.6, 2.0)
	rig.fire()
	_eject_shell(w)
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
	rig.melee()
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
	var speed := 0.5 if has_perk("quick_hands") else 1.0
	if w.data.reload_style == WeaponData.ReloadStyle.SINGLE:
		_reload_phase = "start"
		_reload_timer = w.data.reload_time * 0.5 * speed
		rig.set_single_loading(true)
	else:
		_reload_phase = ""
		_reload_total = w.data.reload_time * speed
		_reload_timer = _reload_total
		rig.start_reload()
	if w.data.reload_sound:
		_audio.stream = w.data.reload_sound
		_audio.play()


func _update_reload(delta: float) -> void:
	var w := current_weapon()
	if w == null:
		_cancel_reload()
		return
	_reload_timer -= delta
	if w.data.reload_style == WeaponData.ReloadStyle.MAGAZINE:
		rig.set_reload_progress(1.0 - _reload_timer / maxf(_reload_total, 0.01))
		if _reload_timer <= 0.0:
			_finish_reload()
		return
	if _reload_timer > 0.0:
		return
	var speed := 0.5 if has_perk("quick_hands") else 1.0
	match _reload_phase:
		"start", "insert":
			if _reload_phase == "insert":
				w.mag += 1
				w.reserve -= 1
				rig.insert_round()
				ammo_changed.emit(w)
			if w.mag >= w.mag_size() or w.reserve <= 0:
				_end_single_reload()
			else:
				_reload_phase = "insert"
				_reload_timer = w.data.insert_time * speed
		"end":
			_reloading = false
			_reload_phase = ""


func _end_single_reload() -> void:
	rig.set_single_loading(false)
	var w := current_weapon()
	_reload_phase = "end"
	_reload_timer = (w.data.reload_time * 0.3 if w else 0.3) * (0.5 if has_perk("quick_hands") else 1.0)


func _finish_reload() -> void:
	_reloading = false
	rig.end_reload()
	var w := current_weapon()
	if w == null:
		return
	var take := mini(w.mag_size() - w.mag, w.reserve)
	w.mag += take
	w.reserve -= take
	ammo_changed.emit(w)


func _cancel_reload() -> void:
	_reloading = false
	_reload_phase = ""
	if rig:
		rig.end_reload()
		rig.set_single_loading(false)


func _eject_shell(w: WeaponInstance) -> void:
	var kind := "shotgun" if w.data.pellets > 1 else ("pistol" if w.data.placeholder_length < 0.35 else "rifle")
	var right := camera.global_transform.basis.x
	var up := camera.global_transform.basis.y
	var back := camera.global_transform.basis.z
	var v := right * randf_range(1.6, 2.4) + up * randf_range(1.2, 2.0) + back * randf_range(-0.2, 0.4) + velocity
	if w.data.cycle != WeaponData.Cycle.NONE:
		# Pump and bolt guns throw the case when they cycle.
		get_tree().create_timer(0.3).timeout.connect(func():
			if is_instance_valid(rig):
				Effects.shell_casing(get_tree().current_scene, rig.eject_position(), v, kind))
	else:
		Effects.shell_casing(get_tree().current_scene, rig.eject_position(), v, kind)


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
	rig.visible = false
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
	var w := current_weapon()
	rig.equip(w)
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
