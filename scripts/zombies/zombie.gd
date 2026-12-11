class_name Zombie
extends CharacterBody3D
## A zombie that paths to the player and attacks in melee range.
##
## With no model assigned it uses a procedurally animated placeholder body.
## To use realistic characters (e.g. from Mixamo), add them to
## `model_variants` and either name the animations inside the model, or assign
## Animation resources to the slots below. See ASSETS.md.

signal died(zombie: Zombie)

@export_group("Model")
## Rigged zombie models; one is picked at random per zombie.
@export var model_variants: Array[PackedScene] = []
@export var model_scale := 1.0
## Mixamo characters face +Z, Godot's forward is -Z, so they need 180.
@export var model_yaw_degrees := 180.0

@export_group("Animations")
## Animation names inside the model. Partial, case-insensitive matches work,
## so "walk" finds "Zombie Walk".
@export var walk_animation_name := "walk"
@export var run_animation_name := "run"
@export var attack_animation_name := "attack"
@export var death_animation_name := "death"
@export var idle_animation_name := "idle"
## Separate Animation resources (e.g. saved from Mixamo FBX imports).
## These take priority over the names above.
@export var walk_animation: Animation
@export var run_animation: Animation
@export var attack_animation: Animation
@export var death_animation: Animation
@export var idle_animation: Animation
## Movement speed the walk/run animations were authored at, so playback
## speed can match movement and feet don't slide.
@export var walk_animation_speed := 1.3
@export var run_animation_speed := 4.0

@export_group("Combat")
@export var attack_damage := 50.0
@export var attack_range := 1.5
@export var attack_cooldown := 1.3
@export var attack_windup := 0.45
## Hits at least this high above the feet count as headshots.
@export var head_height := 1.45
## Zombies faster than this use the run animation.
@export var run_speed_threshold := 2.6

@export_group("Audio")
@export var groan_sounds: Array[AudioStream] = []

var max_health := 150.0
var health := 150.0
var move_speed := 1.4

var _dead := false
var _attack_timer := 0.0
var _attacking := 0.0
var _stun := 0.0
var _repath := 0.0
var _flash := 0.0
var _groan_timer := 0.0
var _phase := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _agent: NavigationAgent3D
var _model: Node3D
var _anim: AnimationPlayer
var _anim_names := {}
var _audio: AudioStreamPlayer3D
# Placeholder body parts (only used without a real model).
var _parts := {}
var _skin_mat: StandardMaterial3D


## Called by the RoundManager before the zombie is added to the scene.
func setup(hp: float, speed: float) -> void:
	max_health = hp
	health = hp
	move_speed = speed


func _ready() -> void:
	add_to_group("zombies")
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	_phase = randf() * TAU
	_groan_timer = randf_range(2.0, 6.0)
	if get_node_or_null("CollisionShape3D") == null:
		var shape := CollisionShape3D.new()
		shape.name = "CollisionShape3D"
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.35
		capsule.height = 1.8
		shape.shape = capsule
		shape.position.y = 0.9
		add_child(shape)
	_agent = NavigationAgent3D.new()
	_agent.path_desired_distance = 0.6
	_agent.target_desired_distance = 0.8
	_agent.radius = 0.4
	_agent.height = 1.8
	add_child(_agent)
	_audio = AudioStreamPlayer3D.new()
	_audio.position.y = 1.6
	_audio.max_distance = 30.0
	add_child(_audio)
	_build_model()


func is_dead() -> bool:
	return _dead


func stun(seconds: float) -> void:
	_stun = maxf(_stun, seconds)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	if not is_on_floor():
		velocity.y -= _gravity * delta
	_attack_timer -= delta
	_attacking = maxf(0.0, _attacking - delta)
	_stun -= delta
	_update_groan(delta)

	var target := Game.player
	if target == null or target.is_dead or _stun > 0.0:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		_animate(delta, false)
		return

	var to_player := target.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()
	var moving := dist > attack_range
	if not moving:
		velocity.x = 0.0
		velocity.z = 0.0
		_face(to_player, delta)
		if _attack_timer <= 0.0:
			_attack(target)
	else:
		_repath -= delta
		if _repath <= 0.0:
			_agent.target_position = target.global_position
			_repath = 0.3
		var dir := _agent.get_next_path_position() - global_position
		dir.y = 0.0
		if _agent.is_navigation_finished() or dir.length() < 0.05:
			dir = to_player
		dir = dir.normalized()
		velocity.x = dir.x * move_speed
		velocity.z = dir.z * move_speed
		_face(dir, delta)
	move_and_slide()
	_animate(delta, moving)


func _face(dir: Vector3, delta: float) -> void:
	if dir.length_squared() < 0.0001:
		return
	var yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, yaw, minf(1.0, delta * 8.0))


func _attack(target: Player) -> void:
	_attack_timer = attack_cooldown
	_attacking = attack_windup + 0.35
	_play("attack", 0.1)
	await get_tree().create_timer(attack_windup).timeout
	if _dead or not is_instance_valid(target):
		return
	if global_position.distance_to(target.global_position) <= attack_range + 0.5:
		target.take_damage(attack_damage)


func take_hit(amount: float, hit_position: Vector3, headshot_multiplier := 2.0, melee := false) -> void:
	if _dead:
		return
	var headshot := not melee and hit_position.y - global_position.y >= head_height
	health -= amount * (headshot_multiplier if headshot else 1.0)
	Effects.blood(get_parent(), hit_position)
	_flash = 0.08
	if health <= 0.0:
		Game.add_points(130 if melee else (100 if headshot else 60))
		Game.hit_confirmed.emit(true, headshot)
		_die()
	else:
		Game.add_points(10)
		Game.hit_confirmed.emit(false, headshot)


func _die() -> void:
	_dead = true
	remove_from_group("zombies")
	collision_layer = 0
	collision_mask = 0
	died.emit(self)
	if _anim and _anim_names.has("death"):
		_play("death", 0.1)
	else:
		var tween := create_tween()
		tween.tween_property(_model, "rotation:x", PI * 0.5, 0.45).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(_model, "position:y", 0.2, 0.45)
	get_tree().create_timer(4.0).timeout.connect(queue_free)


func _update_groan(delta: float) -> void:
	if groan_sounds.is_empty():
		return
	_groan_timer -= delta
	if _groan_timer <= 0.0:
		_groan_timer = randf_range(4.0, 9.0)
		_audio.stream = groan_sounds.pick_random()
		_audio.play()


# --- Model and animation ----------------------------------------------------

func _build_model() -> void:
	if model_variants.is_empty():
		_model = _build_placeholder()
		add_child(_model)
		return
	var scene: PackedScene = model_variants.pick_random()
	_model = scene.instantiate() as Node3D
	_model.scale = Vector3.ONE * model_scale
	_model.rotation_degrees.y = model_yaw_degrees
	add_child(_model)
	_anim = _find_anim_player(_model)
	_install_animation_resources()
	_resolve_animation_names()


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var found := _find_anim_player(c)
		if found:
			return found
	return null


func _install_animation_resources() -> void:
	var extra := {
		"walk": walk_animation, "run": run_animation, "attack": attack_animation,
		"death": death_animation, "idle": idle_animation,
	}
	var lib := AnimationLibrary.new()
	for key: String in extra:
		var a: Animation = extra[key]
		if a == null:
			continue
		a = a.duplicate()
		a.loop_mode = Animation.LOOP_LINEAR if key in ["walk", "run", "idle"] else Animation.LOOP_NONE
		lib.add_animation(key, a)
	if lib.get_animation_list().is_empty():
		return
	if _anim == null:
		_anim = AnimationPlayer.new()
		_model.add_child(_anim)
		_anim.root_node = NodePath("..")
	if _anim.has_animation_library("zombie"):
		_anim.remove_animation_library("zombie")
	_anim.add_animation_library("zombie", lib)


func _resolve_animation_names() -> void:
	if _anim == null:
		return
	var wanted := {
		"walk": walk_animation_name, "run": run_animation_name,
		"attack": attack_animation_name, "death": death_animation_name,
		"idle": idle_animation_name,
	}
	var available := _anim.get_animation_list()
	for key: String in wanted:
		if _anim.has_animation("zombie/" + key):
			_anim_names[key] = "zombie/" + key
			continue
		var want: String = wanted[key]
		if _anim.has_animation(want):
			_anim_names[key] = want
			continue
		for n in available:
			if want != "" and String(n).to_lower().contains(want.to_lower()):
				_anim_names[key] = String(n)
				break
	if not _anim_names.has("run") and _anim_names.has("walk"):
		_anim_names["run"] = _anim_names["walk"]


func _play(key: String, blend := 0.2, speed := 1.0) -> void:
	if _anim == null or not _anim_names.has(key):
		return
	var n: String = _anim_names[key]
	if _anim.current_animation == n:
		_anim.speed_scale = speed
		return
	_anim.play(n, blend)
	_anim.speed_scale = speed


func _animate(delta: float, moving: bool) -> void:
	if _anim:
		if _attacking > 0.0:
			pass
		elif moving and move_speed >= run_speed_threshold:
			_play("run", 0.2, move_speed / run_animation_speed)
		elif moving:
			_play("walk", 0.2, move_speed / walk_animation_speed)
		else:
			_play("idle")
		return
	_animate_placeholder(delta, moving)


func _build_placeholder() -> Node3D:
	var root := Node3D.new()
	root.name = "PlaceholderBody"
	_skin_mat = StandardMaterial3D.new()
	_skin_mat.albedo_color = Color(0.42, 0.5, 0.38).lerp(Color(0.5, 0.45, 0.42), randf())
	_skin_mat.roughness = 0.9
	_skin_mat.emission = Color(1, 1, 1)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.2, 0.18, 0.15).lerp(Color(0.15, 0.2, 0.28), randf())
	cloth.roughness = 1.0
	var eye := StandardMaterial3D.new()
	eye.albedo_color = Color(1, 0.6, 0.1)
	eye.emission_enabled = true
	eye.emission = Color(1.0, 0.5, 0.05)
	eye.emission_energy_multiplier = 3.0

	var torso := Node3D.new()
	torso.position.y = 0.95
	root.add_child(torso)
	_part_box(torso, Vector3(0.5, 0.65, 0.28), Vector3(0, 0.3, 0), cloth)
	var head := _part_box(torso, Vector3(0.26, 0.3, 0.28), Vector3(0, 0.82, 0), _skin_mat)
	_part_box(head, Vector3(0.05, 0.04, 0.02), Vector3(-0.06, 0.03, -0.145), eye)
	_part_box(head, Vector3(0.05, 0.04, 0.02), Vector3(0.06, 0.03, -0.145), eye)
	_parts["torso"] = torso
	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(0.32 * side, 0.58, 0)
		torso.add_child(arm)
		_part_box(arm, Vector3(0.13, 0.62, 0.13), Vector3(0, -0.3, 0), _skin_mat)
		_parts["arm_l" if side < 0 else "arm_r"] = arm
		var leg := Node3D.new()
		leg.position = Vector3(0.13 * side, 0.92, 0)
		root.add_child(leg)
		_part_box(leg, Vector3(0.17, 0.9, 0.18), Vector3(0, -0.45, 0), cloth)
		_parts["leg_l" if side < 0 else "leg_r"] = leg
	return root


func _part_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _animate_placeholder(delta: float, moving: bool) -> void:
	if moving:
		_phase += delta * (2.0 + move_speed * 2.2)
	var swing := sin(_phase) * (0.7 if moving else 0.0)
	(_parts["leg_l"] as Node3D).rotation.x = swing
	(_parts["leg_r"] as Node3D).rotation.x = -swing
	var arm_base := 1.35
	if _attacking > 0.0:
		arm_base = 0.4 + _attacking * 2.0
	(_parts["arm_l"] as Node3D).rotation.x = arm_base + sin(_phase * 0.5) * 0.15
	(_parts["arm_r"] as Node3D).rotation.x = arm_base - sin(_phase * 0.5) * 0.15
	(_parts["torso"] as Node3D).rotation.x = -0.15 - (0.15 if move_speed >= run_speed_threshold else 0.0)
	_flash = maxf(0.0, _flash - delta)
	_skin_mat.emission_enabled = _flash > 0.0
