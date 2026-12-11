extends SceneTree
## Generates starting content: weapon data and materials (only if missing),
## the player and zombie scenes (only if missing) and the interactable
## prefabs in scenes/prefabs/ (always regenerated from their build_visuals()).
## The map itself is built by tools/build_map.gd.
##
##   godot --headless --path . --script res://tools/bootstrap.gd
##
## WARNING: prefabs are overwritten. If you have edited a prefab in the
## editor, don't re-run this.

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

## Handling values, applied to the weapon files every run (other fields are
## only set when a file is first created). cycle: 0 none, 1 pump, 2 bolt.
## reload_style: 0 magazine, 1 one round at a time.
const HANDLING := {
	"p9": {"aim_fov": 60.0, "aim_time": 0.14},
	"ranger": {"cycle": 1, "reload_style": 1, "reload_time": 1.0, "insert_time": 0.42, "aim_fov": 60.0, "aim_time": 0.2},
	"hornet": {"aim_fov": 58.0, "aim_time": 0.16},
	"sentinel": {"aim_fov": 50.0, "aim_time": 0.2},
	"longbow": {"aim_fov": 40.0, "aim_time": 0.24},
	"reaper": {"aim_fov": 55.0, "aim_time": 0.32},
	"howler": {"aim_fov": 58.0, "aim_time": 0.18},
	"thrasher": {"aim_fov": 60.0, "aim_time": 0.22},
	"raptor": {"cycle": 2, "aim_fov": 18.0, "aim_time": 0.32, "scope_overlay": true},
}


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
	print("Bootstrap complete.")
	quit()


# --- Weapons and materials --------------------------------------------------

func _make_weapons() -> void:
	var script := load("res://scripts/weapons/weapon_data.gd")
	for entry: Dictionary in WEAPONS:
		var path := "res://data/weapons/%s.tres" % entry["id"]
		var w: Resource
		if FileAccess.file_exists(path):
			w = load(path)
		else:
			w = script.new()
			for key: String in entry:
				w.set(key, entry[key])
		for key: String in HANDLING.get(entry["id"], {}):
			w.set(key, HANDLING[entry["id"]][key])
		_save(w, path)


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
	if not FileAccess.file_exists(path):
		_save(m, path)


# --- Prefabs ----------------------------------------------------------------

func _make_prefab(script_path: String, node_name: String, out_path: String) -> void:
	var node = load(script_path).new()
	node.name = node_name
	node.build_visuals()
	PropUtils.mark_editable_instances(node)
	_save_scene(node, out_path)
	node.free()


func _make_simple_scene(script_path: String, node_name: String, out_path: String) -> void:
	if FileAccess.file_exists(out_path):
		return
	var node: Node = load(script_path).new()
	node.name = node_name
	_save_scene(node, out_path)
	node.free()


# --- Saving -----------------------------------------------------------------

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
