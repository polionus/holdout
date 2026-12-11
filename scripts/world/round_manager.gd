class_name RoundManager
extends Node
## Runs the rounds: how many zombies spawn, how tough and fast they are, and
## the break between rounds. Tune the formulas in the static functions below.

@export var zombie_scene: PackedScene
## Node zombies are added under. Defaults to this node's parent.
@export var zombie_parent: Node
@export var first_round_delay := 6.0
@export var intermission_time := 12.0
## Most zombies alive at once; the rest wait their turn.
@export var max_alive := 24
@export var spawn_interval := 1.8
## Spawn points closer than this to the player are skipped when possible.
@export var min_spawn_distance := 9.0

var zombies_left_to_spawn := 0
var alive := 0
var in_round := false
var _timer := 0.0


static func zombie_count(r: int) -> int:
	return int(4.0 + 2.5 * r + 0.18 * r * r)


static func zombie_health(r: int) -> float:
	if r < 10:
		return 150.0 + 100.0 * (r - 1)
	return 950.0 * pow(1.1, r - 9)


static func runner_chance(r: int) -> float:
	return clampf((r - 2) * 0.12, 0.0, 0.9)


static func zombie_speed(r: int) -> float:
	if randf() < runner_chance(r):
		return randf_range(3.2, 4.4)
	return randf_range(1.0, 1.6) + minf(r * 0.05, 0.6)


func _ready() -> void:
	_timer = first_round_delay
	if zombie_parent == null:
		zombie_parent = get_parent()


func _process(delta: float) -> void:
	if Game.is_over:
		return
	_timer -= delta
	if not in_round:
		if _timer <= 0.0:
			_start_round()
		return
	if zombies_left_to_spawn > 0:
		if alive < max_alive and _timer <= 0.0:
			_spawn_one()
			_timer = maxf(0.4, spawn_interval - Game.round_number * 0.08)
	elif alive <= 0:
		in_round = false
		_timer = intermission_time
		Game.notify("Round %d survived" % Game.round_number)


func _start_round() -> void:
	var r := Game.start_next_round()
	zombies_left_to_spawn = zombie_count(r)
	in_round = true
	_timer = 1.0
	Game.notify("Round %d" % r)


func _spawn_one() -> void:
	var point := _pick_spawn()
	if point == null or zombie_scene == null:
		return
	var z := zombie_scene.instantiate() as Zombie
	z.setup(zombie_health(Game.round_number), zombie_speed(Game.round_number))
	zombie_parent.add_child(z)
	z.global_position = point.global_position
	z.died.connect(_on_zombie_died)
	alive += 1
	zombies_left_to_spawn -= 1


func _on_zombie_died(_z: Zombie) -> void:
	alive -= 1


func _pick_spawn() -> ZombieSpawn:
	var active: Array = []
	for n in get_tree().get_nodes_in_group("zombie_spawn"):
		var s := n as ZombieSpawn
		if s and s.is_active():
			active.append(s)
	if active.is_empty():
		return null
	var player := Game.player
	if player == null:
		return active.pick_random()
	var pp := player.global_position
	active.sort_custom(func(a: ZombieSpawn, b: ZombieSpawn) -> bool:
		return a.global_position.distance_to(pp) < b.global_position.distance_to(pp))
	var far := active.filter(func(s: ZombieSpawn) -> bool:
		return s.global_position.distance_to(pp) >= min_spawn_distance)
	if far.is_empty():
		return active.back()
	# The nearest few spawn points beyond the minimum distance, so zombies
	# reach the player quickly without popping in right next to them.
	return far.slice(0, 3).pick_random()
