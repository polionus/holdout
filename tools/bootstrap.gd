extends SceneTree
## Generates the starting content: weapon data, materials, prefab scenes and
## the graybox map (scenes/main.tscn).
##
## Run once from the project folder:
##   godot --headless --path . --script res://tools/bootstrap.gd
##
## WARNING: re-running OVERWRITES those files, including any edits you made
## to them in the editor. After the first run, edit things in the editor.

const WALL_H := 4.0
const WALL_T := 0.4

const WEAPONS := [
	{"id": "p9", "display_name": "P9 Sidearm", "upgraded_name": "P9 Hellcat",
		"damage": 40.0, "fire_rate": 5.0, "automatic": false, "spread_degrees": 1.2,
		"magazine_size": 8, "reserve_ammo": 80, "reload_time": 1.4, "recoil": 0.15,
		"in_mystery_box": false, "placeholder_color": Color(0.15, 0.15, 0.17), "placeholder_length": 0.22},
	{"id": "ranger", "display_name": "Ranger 12", "upgraded_name": "Ranger Thunderclap",
		"damage": 35.0, "fire_rate": 1.4, "automatic": false, "pellets": 8, "spread_degrees": 5.0,
		"max_range": 25.0, "magazine_size": 6, "reserve_ammo": 42, "reload_time": 2.6, "recoil": 0.6,
		"placeholder_color": Color(0.32, 0.22, 0.13), "placeholder_length": 0.6},
	{"id": "hornet", "display_name": "Hornet SMG", "upgraded_name": "Hornet Swarm",
		"damage": 35.0, "fire_rate": 12.0, "automatic": true, "spread_degrees": 2.2,
		"magazine_size": 30, "reserve_ammo": 150, "reload_time": 2.0, "recoil": 0.08,
		"placeholder_color": Color(0.2, 0.2, 0.22), "placeholder_length": 0.4},
	{"id": "sentinel", "display_name": "Sentinel Rifle", "upgraded_name": "Sentinel Vanguard",
		"damage": 55.0, "fire_rate": 10.0, "automatic": true, "spread_degrees": 1.6,
		"magazine_size": 30, "reserve_ammo": 180, "reload_time": 2.3, "recoil": 0.12,
		"placeholder_color": Color(0.25, 0.27, 0.2), "placeholder_length": 0.65},
	{"id": "longbow", "display_name": "Longbow DMR", "upgraded_name": "Longbow Skypiercer",
		"damage": 150.0, "headshot_multiplier": 3.0, "fire_rate": 3.0, "automatic": false,
		"spread_degrees": 0.4, "magazine_size": 10, "reserve_ammo": 60, "reload_time": 2.6, "recoil": 0.35,
		"placeholder_color": Color(0.18, 0.2, 0.16), "placeholder_length": 0.8},
	{"id": "reaper", "display_name": "Reaper LMG", "upgraded_name": "Reaper Harvester",
		"damage": 70.0, "fire_rate": 11.0, "automatic": true, "spread_degrees": 2.5,
		"magazine_size": 100, "reserve_ammo": 300, "reload_time": 4.5, "recoil": 0.1,
		"placeholder_color": Color(0.15, 0.15, 0.13), "placeholder_length": 0.75},
	{"id": "howler", "display_name": "Howler .50", "upgraded_name": "Howler Banshee",
		"damage": 300.0, "headshot_multiplier": 2.5, "fire_rate": 2.2, "automatic": false,
		"spread_degrees": 0.8, "magazine_size": 6, "reserve_ammo": 48, "reload_time": 2.4, "recoil": 0.5,
		"placeholder_color": Color(0.6, 0.6, 0.62), "placeholder_length": 0.3},
	{"id": "thrasher", "display_name": "Thrasher Auto-Shotgun", "upgraded_name": "Thrasher Maelstrom",
		"damage": 30.0, "fire_rate": 4.0, "automatic": true, "pellets": 8, "spread_degrees": 6.0,
		"max_range": 20.0, "magazine_size": 12, "reserve_ammo": 60, "reload_time": 3.0, "recoil": 0.4,
		"placeholder_color": Color(0.1, 0.12, 0.1), "placeholder_length": 0.65},
	{"id": "raptor", "display_name": "Raptor Bolt Sniper", "upgraded_name": "Raptor Deadeye",
		"damage": 600.0, "headshot_multiplier": 4.0, "fire_rate": 1.0, "automatic": false,
		"spread_degrees": 0.2, "magazine_size": 5, "reserve_ammo": 40, "reload_time": 3.2, "recoil": 0.8,
		"box_weight": 0.6, "placeholder_color": Color(0.2, 0.17, 0.12), "placeholder_length": 0.9},
]

var _materials := {}
var _counter := 0


func _initialize() -> void:
	for d in ["res://data/weapons", "res://materials", "res://scenes/prefabs"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(d))
	_make_weapons()
	_make_materials()
	_make_prefab("res://scripts/interactables/wall_buy.gd", "WallBuy", "res://scenes/prefabs/wall_buy.tscn")
	_make_prefab("res://scripts/interactables/mystery_box.gd", "MysteryBox", "res://scenes/prefabs/mystery_box.tscn")
	_make_prefab("res://scripts/interactables/perk_machine.gd", "PerkMachine", "res://scenes/prefabs/perk_machine.tscn")
	_make_prefab("res://scripts/interactables/upgrade_machine.gd", "UpgradeMachine", "res://scenes/prefabs/upgrade_machine.tscn")
	_make_prefab("res://scripts/interactables/buyable_door.gd", "BuyableDoor", "res://scenes/prefabs/buyable_door.tscn")
	_make_simple_scene("res://scripts/player/player.gd", "Player", "res://scenes/player.tscn")
	_make_simple_scene("res://scripts/zombies/zombie.gd", "Zombie", "res://scenes/zombie.tscn")
	_make_main()
	print("Bootstrap complete.")
	quit()


# --- Weapons and materials --------------------------------------------------

func _make_weapons() -> void:
	var script := load("res://scripts/weapons/weapon_data.gd")
	for entry: Dictionary in WEAPONS:
		var w: Resource = script.new()
		for key: String in entry:
			w.set(key, entry[key])
		_save(w, "res://data/weapons/%s.tres" % entry["id"])


func _make_materials() -> void:
	# Triplanar, world-aligned materials: drop realistic PBR textures into
	# these files later and every surface using them updates.
	_material("floor_tile", Color(0.55, 0.53, 0.5), 0.7)
	_material("floor_asphalt", Color(0.17, 0.17, 0.18), 0.95)
	_material("floor_concrete", Color(0.4, 0.4, 0.39), 0.9)
	_material("wall_plaster", Color(0.58, 0.55, 0.48), 0.9)
	_material("wall_brick", Color(0.38, 0.2, 0.15), 0.95)
	_material("wall_concrete", Color(0.35, 0.36, 0.36), 0.9)
	_material("wood", Color(0.35, 0.24, 0.14), 0.85)
	_material("metal", Color(0.3, 0.31, 0.33), 0.45, 0.8)


func _material(material_name: String, color: Color, roughness: float, metallic := 0.0) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.5, 0.5, 0.5)
	var path := "res://materials/%s.tres" % material_name
	_save(m, path)
	_materials[material_name] = load(path)


# --- Prefabs ----------------------------------------------------------------

func _make_prefab(script_path: String, node_name: String, out_path: String) -> void:
	var node = load(script_path).new()
	node.name = node_name
	node.build_visuals()
	_save_scene(node, out_path)
	node.free()


func _make_simple_scene(script_path: String, node_name: String, out_path: String) -> void:
	var node: Node = load(script_path).new()
	node.name = node_name
	_save_scene(node, out_path)
	node.free()


# --- Map --------------------------------------------------------------------

func _make_main() -> void:
	var main: Node3D = load("res://scripts/world/main.gd").new()
	main.name = "Main"

	_make_environment(main)

	var level: NavigationRegion3D = load("res://scripts/world/nav_region.gd").new()
	level.name = "Level"
	var nav := NavigationMesh.new()
	nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav.geometry_collision_mask = 1
	nav.cell_size = 0.25
	nav.cell_height = 0.25
	nav.agent_height = 1.75
	nav.agent_radius = 0.5
	nav.agent_max_climb = 0.25
	level.navigation_mesh = nav
	main.add_child(level)

	var geo := _group(level, "Geometry")
	_build_layout(geo)
	_build_props(geo)
	_build_lights(_group(level, "Lights"))
	_build_interactables(_group(level, "Interactables"))
	_build_spawns(_group(main, "ZombieSpawns"))

	var player: Node3D = load("res://scenes/player.tscn").instantiate()
	player.position = Vector3(0, 0.1, 5)
	main.add_child(player)

	var zombies := _group(main, "Zombies")
	var rounds: Node = load("res://scripts/world/round_manager.gd").new()
	rounds.name = "RoundManager"
	rounds.set("zombie_scene", load("res://scenes/zombie.tscn"))
	main.add_child(rounds)
	rounds.set("zombie_parent", zombies)

	var hud: CanvasLayer = load("res://scripts/ui/hud.gd").new()
	hud.name = "HUD"
	main.add_child(hud)

	_set_owners(main, main)
	_save_scene(main, "res://scenes/main.tscn")
	main.free()


func _make_environment(main: Node3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.02, 0.03, 0.07)
	sky_mat.sky_horizon_color = Color(0.09, 0.1, 0.14)
	sky_mat.ground_horizon_color = Color(0.09, 0.1, 0.14)
	sky_mat.ground_bottom_color = Color(0.02, 0.02, 0.02)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.33, 0.45)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ssao_enabled = true
	env.glow_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color(0.1, 0.11, 0.15)
	env.fog_density = 0.015
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	main.add_child(world_env)

	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.rotation_degrees = Vector3(-55, 35, 0)
	moon.light_color = Color(0.6, 0.7, 1.0)
	moon.light_energy = 0.5
	moon.shadow_enabled = true
	main.add_child(moon)


## Three zones:
##   start      x[-10, 10]  z[-10, 10]   spawn room
##   courtyard  x[-15, 15]  z[-40, -10]  north of start
##   workshop   x[ 10, 30]  z[-10, 10]   east of start
## Door gaps are 3 m wide; the BuyableDoor prefabs fill them.
func _build_layout(geo: Node3D) -> void:
	var m := _materials
	_floor(geo, Rect2(-10, -10, 20, 20), m["floor_tile"])
	_floor(geo, Rect2(-15, -40, 30, 30), m["floor_asphalt"])
	_floor(geo, Rect2(10, -10, 20, 20), m["floor_concrete"])

	var t := WALL_T * 0.5
	# Start room
	_wall_x(geo, 10.0, -10.0 - t, 10.0, [], m["wall_plaster"])
	_wall_z(geo, -10.0, -10.0, 10.0, [], m["wall_plaster"])
	_wall_z(geo, 10.0, -10.0, 10.0, [Vector2(-1.5, 1.5)], m["wall_plaster"])
	# Long wall between start/workshop (south) and courtyard (north)
	_wall_x(geo, -10.0, -15.0 - t, 30.0 + t, [Vector2(-1.5, 1.5), Vector2(11.0, 14.0)], m["wall_brick"])
	# Courtyard
	_wall_z(geo, -15.0, -40.0, -10.0, [], m["wall_brick"])
	_wall_z(geo, 15.0, -40.0, -10.0, [], m["wall_brick"])
	_wall_x(geo, -40.0, -15.0 - t, 15.0 + t, [], m["wall_brick"])
	# Workshop
	_wall_x(geo, 10.0, 10.0, 30.0 + t, [], m["wall_concrete"])
	_wall_z(geo, 30.0, -10.0, 10.0, [], m["wall_concrete"])


func _build_props(geo: Node3D) -> void:
	var wood: Material = _materials["wood"]
	var concrete: Material = _materials["wall_concrete"]
	var metal: Material = _materials["metal"]
	# Start room
	_box(geo, "Crate", Vector3(1, 1, 1), Vector3(5.5, 0.5, 4), wood)
	_box(geo, "Crate", Vector3(1, 1, 1), Vector3(5.5, 1.5, 4), wood)
	_box(geo, "Desk", Vector3(2, 0.9, 1), Vector3(-5, 0.45, 2), wood)
	# Courtyard
	_box(geo, "Planter", Vector3(4, 1, 4), Vector3(0, 0.5, -25), concrete)
	_box(geo, "Crate", Vector3(1.2, 1.2, 1.2), Vector3(-8, 0.6, -18), wood)
	_box(geo, "Crate", Vector3(1.2, 1.2, 1.2), Vector3(9, 0.6, -33), wood)
	_box(geo, "WreckedCar", Vector3(2, 1.4, 4.2), Vector3(-7, 0.7, -31), metal)
	_box(geo, "Pillar", Vector3(0.8, 4, 0.8), Vector3(7, 2, -22), concrete)
	# Workshop
	_box(geo, "Workbench", Vector3(3, 1, 1), Vector3(16, 0.5, -5), wood)
	_box(geo, "Shelf", Vector3(3, 2.5, 0.6), Vector3(23, 1.25, 3), metal)


func _build_lights(parent: Node3D) -> void:
	for p: Vector3 in [Vector3(0, 3.6, 0), Vector3(0, 3.8, -25), Vector3(-8, 3.8, -35),
			Vector3(8, 3.8, -15), Vector3(20, 3.6, 0)]:
		var light := OmniLight3D.new()
		light.name = _unique("Lamp")
		light.position = p
		light.light_color = Color(1.0, 0.8, 0.55)
		light.light_energy = 2.0
		light.omni_range = 13.0
		light.shadow_enabled = true
		parent.add_child(light)
		var bulb := MeshInstance3D.new()
		bulb.name = "Bulb"
		var sphere := SphereMesh.new()
		sphere.radius = 0.12
		sphere.height = 0.24
		bulb.mesh = sphere
		var glow := StandardMaterial3D.new()
		glow.emission_enabled = true
		glow.emission = Color(1.0, 0.8, 0.55)
		glow.emission_energy_multiplier = 4.0
		bulb.material_override = glow
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		light.add_child(bulb)


## Facing: rotation y = 0 faces +Z, PI faces -Z, PI/2 faces +X, -PI/2 faces -X.
func _build_interactables(parent: Node3D) -> void:
	var wall_buy := load("res://scenes/prefabs/wall_buy.tscn") as PackedScene
	var perk := load("res://scenes/prefabs/perk_machine.tscn") as PackedScene
	var door := load("res://scenes/prefabs/buyable_door.tscn") as PackedScene
	var box := load("res://scenes/prefabs/mystery_box.tscn") as PackedScene
	var forge := load("res://scenes/prefabs/upgrade_machine.tscn") as PackedScene

	# Start room
	_place(parent, wall_buy, "WallBuy_Hornet", Vector3(-4, 1.5, 9.78), PI, {"weapon_id": "hornet", "price": 1000})
	_place(parent, wall_buy, "WallBuy_Ranger", Vector3(-9.78, 1.5, -2), PI / 2, {"weapon_id": "ranger", "price": 500})
	_place(parent, perk, "Perk_SecondWind", Vector3(7, 0, -9.38), 0.0, {"perk_id": "second_wind"})
	_place(parent, door, "Door_Courtyard", Vector3(0, 0, -10), 0.0, {"price": 1000, "unlocks_zone": "courtyard"})
	_place(parent, door, "Door_Workshop", Vector3(10, 0, 0), PI / 2, {"price": 1250, "unlocks_zone": "workshop"})
	# Courtyard
	_place(parent, box, "MysteryBox", Vector3(0, 0, -39.38), 0.0, {})
	_place(parent, perk, "Perk_IronHide", Vector3(-14.38, 0, -20), PI / 2, {"perk_id": "iron_hide"})
	_place(parent, perk, "Perk_RapidFire", Vector3(14.38, 0, -30), -PI / 2, {"perk_id": "rapid_fire"})
	_place(parent, wall_buy, "WallBuy_Sentinel", Vector3(14.78, 1.5, -20), -PI / 2, {"weapon_id": "sentinel", "price": 1200})
	_place(parent, wall_buy, "WallBuy_Longbow", Vector3(-14.78, 1.5, -33), PI / 2, {"weapon_id": "longbow", "price": 1500})
	_place(parent, door, "Door_CourtyardWorkshop", Vector3(12.5, 0, -10), 0.0, {"price": 1250, "unlocks_zone": "workshop"})
	# Workshop
	_place(parent, forge, "ArcForge", Vector3(29.15, 0, 0), -PI / 2, {})
	_place(parent, perk, "Perk_QuickHands", Vector3(20, 0, 9.38), PI, {"perk_id": "quick_hands"})
	_place(parent, perk, "Perk_FleetFoot", Vector3(24, 0, -9.38), 0.0, {"perk_id": "fleet_foot"})
	_place(parent, perk, "Perk_PackMule", Vector3(29.38, 0, 6.5), -PI / 2, {"perk_id": "pack_mule"})


func _build_spawns(parent: Node3D) -> void:
	var script := load("res://scripts/world/zombie_spawn.gd")
	var spawns := {
		"start": [Vector3(-8.5, 0.1, 8.5), Vector3(8.5, 0.1, 8.5), Vector3(-8.5, 0.1, -8.5), Vector3(8.5, 0.1, -5)],
		"courtyard": [Vector3(-13, 0.1, -38), Vector3(13, 0.1, -38), Vector3(-13, 0.1, -13), Vector3(6, 0.1, -13)],
		"workshop": [Vector3(14, 0.1, -8), Vector3(28, 0.1, -8), Vector3(13, 0.1, 8)],
	}
	for zone: String in spawns:
		for p: Vector3 in spawns[zone]:
			var s: Marker3D = script.new()
			s.name = _unique("Spawn_" + zone)
			s.set("zone", zone)
			s.position = p
			parent.add_child(s)


# --- Geometry helpers -------------------------------------------------------

func _place(parent: Node, scene: PackedScene, node_name: String, pos: Vector3, yaw: float, props: Dictionary) -> void:
	var node := scene.instantiate() as Node3D
	node.name = node_name
	node.position = pos
	node.rotation.y = yaw
	for key: String in props:
		node.set(key, props[key])
	parent.add_child(node)


func _floor(geo: Node3D, r: Rect2, mat: Material) -> void:
	var center := r.get_center()
	_box(geo, "Floor", Vector3(r.size.x, 0.5, r.size.y), Vector3(center.x, -0.25, center.y), mat)


## Wall along X at depth z, from x0 to x1, leaving door gaps (with lintels).
func _wall_x(geo: Node3D, z: float, x0: float, x1: float, gaps: Array, mat: Material) -> void:
	for s in _segments(x0, x1, gaps):
		_box(geo, "Wall", Vector3(s.y - s.x, WALL_H, WALL_T), Vector3((s.x + s.y) * 0.5, WALL_H * 0.5, z), mat)
	for g: Vector2 in gaps:
		_box(geo, "Lintel", Vector3(g.y - g.x, 1.0, WALL_T), Vector3((g.x + g.y) * 0.5, 3.5, z), mat)


## Wall along Z at x, from z0 to z1, leaving door gaps (with lintels).
func _wall_z(geo: Node3D, x: float, z0: float, z1: float, gaps: Array, mat: Material) -> void:
	for s in _segments(z0, z1, gaps):
		_box(geo, "Wall", Vector3(WALL_T, WALL_H, s.y - s.x), Vector3(x, WALL_H * 0.5, (s.x + s.y) * 0.5), mat)
	for g: Vector2 in gaps:
		_box(geo, "Lintel", Vector3(WALL_T, 1.0, g.y - g.x), Vector3(x, 3.5, (g.x + g.y) * 0.5), mat)


func _segments(a: float, b: float, gaps: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var cur := a
	for g: Vector2 in gaps:
		if g.x > cur:
			out.append(Vector2(cur, g.x))
		cur = maxf(cur, g.y)
	if cur < b:
		out.append(Vector2(cur, b))
	return out


func _box(parent: Node, base_name: String, size: Vector3, center: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = _unique(base_name)
	body.position = center
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.name = "Collision"
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	parent.add_child(body)
	return body


func _group(parent: Node, node_name: String) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	parent.add_child(n)
	return n


func _unique(base: String) -> String:
	_counter += 1
	return "%s_%d" % [base, _counter]


func _set_owners(node: Node, root: Node) -> void:
	for child in node.get_children():
		child.owner = root
		if child.scene_file_path.is_empty():
			_set_owners(child, root)


func _save(res: Resource, path: String) -> void:
	var err := ResourceSaver.save(res, path)
	if err != OK:
		push_error("Failed to save %s (%d)" % [path, err])


func _save_scene(root: Node, path: String) -> void:
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err != OK:
		push_error("Failed to pack %s (%d)" % [path, err])
		return
	_save(packed, path)
