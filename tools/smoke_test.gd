extends SceneTree
## Headless smoke test: loads the level and exercises every system.
##   godot --headless --path . --script res://tools/smoke_test.gd

var _failures := 0
var _game: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, what: String) -> void:
	if cond:
		print("  PASS  ", what)
	else:
		print("  FAIL  ", what)
		_failures += 1


func _count_shells(n: Node) -> int:
	var c := 0
	for child in n.get_children():
		if child.get_script() and child.get_script().resource_path.ends_with("shell_casing.gd"):
			c += 1
	return c


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _run() -> void:
	_game = root.get_node_or_null("Game")
	if _game == null:
		print("FAIL: Game autoload missing in --script mode")
		quit(1)
		return
	var RM = load("res://scripts/world/round_manager.gd")
	Engine.time_scale = 3.0
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _wait(0.5)

	var player = _game.player
	var rounds = main.get_node("RoundManager")
	var level = main.get_node("Level")
	print("Setup")
	_check(player != null, "player registered")
	_check(level.navigation_mesh.get_polygon_count() > 0, "navmesh baked (%d polygons)" % level.navigation_mesh.get_polygon_count())
	_check(player.current_weapon() != null and player.current_weapon().data.id == "p9", "player starts with P9")
	_check(_game.points == 500, "starting points 500")

	print("Rounds")
	_check(RM.zombie_count(1) == 6 and RM.zombie_count(10) > 40, "zombie count scales (r1=%d r10=%d r20=%d)" % [RM.zombie_count(1), RM.zombie_count(10), RM.zombie_count(20)])
	_check(RM.zombie_health(10) > RM.zombie_health(1), "zombie health scales (r1=%d r10=%d r20=%d)" % [RM.zombie_health(1), RM.zombie_health(10), RM.zombie_health(20)])
	player.set_physics_process(false)  # stand still during the test
	player._invulnerable = 99999.0
	await _wait(8.0)
	_check(_game.round_number == 1, "round 1 started")
	var zombies = get_nodes_in_group("zombies")
	_check(zombies.size() > 0, "zombies spawned (%d alive)" % zombies.size())
	if zombies.size() > 0:
		var z = zombies[0]
		var d0 = z.global_position.distance_to(player.global_position)
		await _wait(3.0)
		if is_instance_valid(z):
			var d1 = z.global_position.distance_to(player.global_position)
			_check(d1 < d0 - 0.5, "zombie walks toward player (%.1f m -> %.1f m)" % [d0, d1])

	var before = _game.points
	var killed := 0
	for n in get_nodes_in_group("zombies"):
		var z = n
		z.take_hit(10000.0, z.global_position + Vector3.UP * 1.7, 2.0, false)
		killed += 1
	_check(_game.points == before + killed * 100, "headshot kills award 100 points each")
	rounds.zombies_left_to_spawn = 0
	await _wait(1.0)
	_check(not rounds.in_round, "round ends when all zombies are dead")

	print("Purchases")
	_game.points = 50000
	var ix = main.get_node("Level/Interactables")
	var door = ix.get_node("Door_Courtyard")
	door.interact(player)
	_check(_game.is_zone_unlocked("courtyard"), "door unlocks courtyard")
	await _wait(1.5)
	_check(door.collision_layer == 0 and door.get_node_or_null("Model/Body") == null, "door opens (collider and prompt removed)")

	var wall = ix.get_node("WallBuy_Hornet")
	wall.interact(player)
	_check(player.has_weapon("hornet"), "wall buy gives Hornet SMG")
	player.current_weapon().mag = 0
	var p0 = _game.points
	wall.interact(player)
	_check(player.current_weapon().is_full() and _game.points == p0 - 500, "wall buy refills ammo for half price")

	var perk = ix.get_node("Perk_IronHide")
	perk.interact(player)
	_check(player.has_perk("iron_hide") and player.max_health == 250.0, "Iron Hide raises max health to 250")
	ix.get_node("Perk_PackMule").interact(player)
	_check(player.weapon_slots() == 3, "Pack Mule gives a third slot")

	var box = ix.get_node("MysteryBox")
	var had = player.weapons.size()
	box.interact(player)
	await _wait(box.roll_time + 0.3)
	box.interact(player)
	_check(player.weapons.size() == had + 1, "mystery box gives a new weapon (%s)" % player.current_weapon().display_name())

	var forge = ix.get_node("ArcForge")
	var name_before = player.current_weapon().display_name()
	forge.interact(player)
	_check(player.weapons.size() == had, "forge takes the weapon")
	await _wait(forge.work_time + 0.3)
	forge.interact(player)
	var w = player.current_weapon()
	_check(w != null and w.upgraded and w.display_name() != name_before, "forge returns upgraded weapon (%s -> %s)" % [name_before, w.display_name() if w else "none"])

	print("Weapon handling")
	# The player's physics is paused in this test, so drive the parts directly.
	player.give_weapon(_game.get_weapon("ranger"))
	var rig = player.rig
	for i in 10:
		rig.update(0.05, {})
	_check(rig.weapon != null and rig.weapon.data.id == "ranger" and rig.is_ready(), "weapon switch lowers and raises the new gun")
	var rw = player.current_weapon()
	var mag0: int = rw.mag
	var shells0 := _count_shells(main)
	player._fire(rw)
	await _wait(0.5)
	_check(rw.mag == mag0 - 1, "firing uses a round")
	_check(_count_shells(main) > shells0, "firing ejects a shell casing")
	rw.mag = 0
	rw.reserve = 10
	player.start_reload()
	var loaded := []
	for i in 40:
		player._update_reload(0.1)
		loaded.append(rw.mag)
	_check(loaded.has(1) and loaded.has(2) and rw.mag == rw.mag_size(), "shotgun loads one shell at a time (%s)" % [loaded.slice(0, 12)])
	rw.mag = 0
	rw.reserve = 10
	player._reloading = false
	player.start_reload()
	for i in 16:
		player._update_reload(0.1)
	var partial: int = rw.mag
	player._end_single_reload()
	for i in 10:
		player._update_reload(0.1)
	_check(partial > 0 and partial < rw.mag_size() and rw.mag == partial and not player._reloading, "firing can stop a shell-by-shell reload (%d loaded)" % partial)
	_check(player.current_spread() > 0.0, "spread is reported for the crosshair")

	print("Death")
	ix.get_node("Perk_SecondWind").interact(player)
	player._invulnerable = 0.0
	player.take_damage(1000.0)
	_check(not player.is_dead and player.perks.is_empty(), "Second Wind revives once and clears perks")
	player._invulnerable = 0.0  # its timer only ticks in physics, which the test paused
	player.take_damage(1000.0)
	_check(player.is_dead and _game.is_over, "second down ends the game")

	print("")
	print("RESULT: %s (%d failures)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
