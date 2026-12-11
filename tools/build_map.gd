extends SceneTree
## Builds scenes/main.tscn: the compound (walls, roofs, Poly Haven props,
## lights), interactables, zombie spawns, player, round manager, HUD, the
## rendering environment and post-processing.
##
##   godot --headless --path . --script res://tools/build_map.gd
##
## WARNING: overwrites scenes/main.tscn. Once you start editing the map in the
## Godot editor, stop running this (or move your edits into this script).
##
## Layout (metres, -Z is north):
##   start      x[-10, 10]  z[-10, 10]   indoor guard post, player spawn
##   courtyard  x[-15, 15]  z[-40, -10]  open-air yard north of start
##   workshop   x[ 10, 30]  z[-10, 10]   indoor workshop east of start
## Doorways are 3 m wide and filled by the gate prefab.

const WALL_H := 4.0
const WALL_T := 0.4
const ROOF_T := 0.3

var _mat := {}
var _counter := 0


func _initialize() -> void:
	for n in ["floor_tile", "floor_asphalt", "floor_concrete", "wall_plaster",
			"wall_brick", "wall_concrete", "wood", "metal"]:
		_mat[n] = load("res://materials/%s.tres" % n)
	var main: Node3D = load("res://scripts/world/main.gd").new()
	main.name = "Main"

	_build_environment(main)

	var level: NavigationRegion3D = load("res://scripts/world/nav_region.gd").new()
	level.name = "Level"
	level.navigation_mesh = _make_navmesh()
	main.add_child(level)

	_build_layout(_group(level, "Geometry"))
	_build_props(_group(level, "Props"))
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

	var post := CanvasLayer.new()
	post.name = "PostFX"
	post.layer = 1
	var rect := ColorRect.new()
	rect.name = "Screen"
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader_mat := ShaderMaterial.new()
	shader_mat.shader = load("res://shaders/post_fx.gdshader")
	rect.material = shader_mat
	post.add_child(rect)
	main.add_child(post)

	var hud: CanvasLayer = load("res://scripts/ui/hud.gd").new()
	hud.name = "HUD"
	hud.layer = 2
	main.add_child(hud)

	_set_owners(main, main)
	PropUtils.mark_editable_instances(main)
	var packed := PackedScene.new()
	var err := packed.pack(main)
	if err == OK:
		err = ResourceSaver.save(packed, "res://scenes/main.tscn")
	print("Map built." if err == OK else "Map build failed: %d" % err)
	main.free()
	quit()


# --- Rendering ---------------------------------------------------------------

func _build_environment(main: Node3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := PanoramaSkyMaterial.new()
	sky_mat.panorama = load("res://assets/environment/sky/moonlit_golf_2k.hdr")
	sky_mat.energy_multiplier = 0.5
	sky.sky_material = sky_mat
	env.sky = sky
	env.sky_rotation = Vector3(0, deg_to_rad(40.0), 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.1

	# Real-time global illumination: light bounces off walls and floors, and
	# indoor rooms are properly darker than the open courtyard.
	env.sdfgi_enabled = true
	env.sdfgi_use_occlusion = true
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.15
	env.sdfgi_energy = 1.0

	env.ssao_enabled = true
	env.ssao_intensity = 1.6
	env.ssil_enabled = true
	env.ssr_enabled = true
	env.ssr_max_steps = 48

	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0

	env.fog_enabled = false
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.012
	env.volumetric_fog_albedo = Color(0.62, 0.66, 0.76)
	env.volumetric_fog_emission = Color(0.012, 0.014, 0.02)
	env.volumetric_fog_anisotropy = 0.35
	env.volumetric_fog_length = 48.0
	env.volumetric_fog_gi_inject = 0.6
	env.volumetric_fog_sky_affect = 0.3

	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 0.85

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	var cam_attr := CameraAttributesPractical.new()
	cam_attr.auto_exposure_enabled = true
	cam_attr.auto_exposure_scale = 0.35
	cam_attr.auto_exposure_speed = 0.8
	cam_attr.auto_exposure_min_sensitivity = 100.0
	cam_attr.auto_exposure_max_sensitivity = 800.0
	world_env.camera_attributes = cam_attr
	main.add_child(world_env)

	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.rotation_degrees = Vector3(-38, 220, 0)
	moon.light_color = Color(0.62, 0.72, 1.0)
	moon.light_energy = 0.35
	moon.light_volumetric_fog_energy = 1.5
	moon.shadow_enabled = true
	moon.shadow_blur = 1.5
	moon.directional_shadow_max_distance = 60.0
	main.add_child(moon)


func _make_navmesh() -> NavigationMesh:
	var nav := NavigationMesh.new()
	nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav.geometry_collision_mask = 1
	nav.cell_size = 0.25
	nav.cell_height = 0.25
	nav.agent_height = 1.75
	nav.agent_radius = 0.5
	nav.agent_max_climb = 0.25
	# Ignore roofs and anything above head height.
	nav.filter_baking_aabb = AABB(Vector3(-20, -1, -45), Vector3(55, 3.5, 60))
	return nav


# --- Structure ---------------------------------------------------------------

func _build_layout(geo: Node3D) -> void:
	var m := _mat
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

	# Roofs over the two indoor rooms.
	_box(geo, "Roof", Vector3(20.4 + t * 2, ROOF_T, 20.4), Vector3(0, WALL_H + ROOF_T * 0.5, 0), m["wall_plaster"])
	_box(geo, "Roof", Vector3(20.4, ROOF_T, 20.4), Vector3(20, WALL_H + ROOF_T * 0.5, 0), m["wall_concrete"])

	# A concrete planter in the middle of the courtyard to run around.
	_box(geo, "Planter", Vector3(4, 0.9, 4), Vector3(0, 0.45, -25), m["wall_concrete"])


# --- Props -------------------------------------------------------------------

## [id, position, yaw degrees, options]. Position is the bottom centre for
## floor props, or the mounting point for anchor "origin" props.
func _prop_list() -> Array:
	var wall := {"anchor": "origin", "collide": false}
	var small := {"collide": false}
	return [
		# --- Start room: an abandoned guard post
		["metal_office_desk", Vector3(-7.6, 0, 4.0), 90.0, {}],
		["metal_stool_02", Vector3(-6.4, 0, 4.4), 25.0, {}],
		["ammo_box", Vector3(-7.8, 0.78, 3.5), 12.0, small],
		["medical_box", Vector3(-7.5, 0.78, 4.6), -20.0, small],
		# This model ships at 10x real size.
		["steel_frame_shelves_01", Vector3(-9.5, 0, 7.6), 90.0, {"scale": 0.1}],
		["wooden_crate_02", Vector3(6.6, 0, 5.2), 4.0, {}],
		["wooden_crate_01", Vector3(6.5, 0.46, 5.2), 12.0, {}],
		["cardboard_box_01", Vector3(7.9, 0, 6.2), 28.0, {}],
		["Barrel_01", Vector3(8.9, 0, 3.2), 0.0, {}],
		["barrel_03", Vector3(8.9, 0, 4.0), 40.0, {}],
		["korean_fire_extinguisher_01", Vector3(2.3, 0, -9.55), 180.0, small],
		["WetFloorSign_01", Vector3(2.6, 0, 1.4), 30.0, small],
		["wall_clock", Vector3(3.0, 2.9, 9.8), 180.0, wall],
		["mounted_fluorescent_lights", Vector3(-5, WALL_H, -5), 90.0, {"anchor": "origin", "collide": false, "keep": ["mounted_fluorescent_lights_d"], "scale": 1.6}],
		["mounted_fluorescent_lights", Vector3(-5, WALL_H, 0), 90.0, {"anchor": "origin", "collide": false, "keep": ["mounted_fluorescent_lights_d"], "scale": 1.6}],
		["mounted_fluorescent_lights", Vector3(-5, WALL_H, 5), 90.0, {"anchor": "origin", "collide": false, "keep": ["mounted_fluorescent_lights_d"], "scale": 1.6}],
		["mounted_fluorescent_lights", Vector3(5, WALL_H, -5), 90.0, {"anchor": "origin", "collide": false, "keep": ["mounted_fluorescent_lights_d"], "scale": 1.6}],
		["mounted_fluorescent_lights", Vector3(5, WALL_H, 0), 90.0, {"anchor": "origin", "collide": false, "keep": ["mounted_fluorescent_lights_d"], "scale": 1.6}],
		["mounted_fluorescent_lights", Vector3(5, WALL_H, 5), 90.0, {"anchor": "origin", "collide": false, "keep": ["mounted_fluorescent_lights_d"], "scale": 1.6}],

		# --- Courtyard: a fenced-in yard
		["covered_car", Vector3(-7, 0, -30), 15.0, {}],
		["concrete_road_barrier", Vector3(4.5, 0, -17.5), 30.0, {}],
		["concrete_road_barrier_02", Vector3(-3.8, 0, -20.0), -12.0, {}],
		["concrete_road_barrier", Vector3(9.0, 0, -27.0), 80.0, {}],
		["metal_trash_can", Vector3(-14.45, 0, -27.0), 90.0, {}],
		["barrel_stove", Vector3(3.2, 0, -31.0), 0.0, {}],
		["old_tyre", Vector3(-10.6, 0, -14.6), 0.0, {"tilt": 90.0, "collide": false}],
		["old_tyre", Vector3(-10.5, 0.17, -14.5), 30.0, {"tilt": 90.0, "collide": false}],
		["street_lamp_01", Vector3(-13.6, 0, -24.0), 90.0, {}],
		["street_lamp_01", Vector3(13.6, 0, -36.0), -90.0, {}],
		["utility_box_01", Vector3(14.5, 0, -14.0), -90.0, {}],
		["utility_box_02", Vector3(-14.5, 0, -37.2), 90.0, {}],
		["exterior_aircon_unit", Vector3(7.0, 0, -39.55), 0.0, {}],
		["water_manhole_cover", Vector3(0, 0.0, -15.0), 0.0, small],
		["wooden_military_crate", Vector3(-4.6, 0, -37.6), 10.0, {}],
		["old_military_crate", Vector3(5.5, 0, -22.4), -20.0, {}],
		["propane_tank", Vector3(10.6, 0, -39.3), 0.0, {}],
		["metal_jerrycan", Vector3(11.3, 0, -39.4), 20.0, small],
		["portable_generator", Vector3(-11.4, 0, -38.9), 0.0, {}],
		["security_light", Vector3(-5.0, 3.3, -39.8), 0.0, wall],
		["security_light", Vector3(-8.0, 3.3, -10.2), 180.0, wall],

		# --- Workshop
		["tool_cart", Vector3(16.0, 0, -5.0), 0.0, {}],
		["metal_tool_chest", Vector3(17.6, 0, -9.5), 0.0, {}],
		["old_drill_press", Vector3(27.6, 0, -9.4), 0.0, {}],
		["portable_welding_cart", Vector3(28.6, 0, -3.4), -90.0, {}],
		["steel_frame_shelves_03", Vector3(25.3, 0, 9.42), 180.0, {}],
		["worn_metal_rack", Vector3(15.6, 0, 9.5), 180.0, {}],
		["hand_truck", Vector3(22.2, 0, -4.2), 35.0, {}],
		["wooden_ladder", Vector3(20.2, 0, -9.3), 0.0, {}],
		["small_lpg_tank", Vector3(11.0, 0, 9.4), 0.0, {}],
		["plastic_container", Vector3(11.6, 0, 6.0), 15.0, {}],
		["old_military_compressor", Vector3(21.0, 0, 4.0), 90.0, {}],
		["power_box_01", Vector3(29.75, 1.5, -6.0), -90.0, wall],
		["modular_industrial_pipes_01", Vector3(14.4, 0, -9.62), 0.0, {"collide": false}],
		["hanging_industrial_lamp", Vector3(15, WALL_H, -4), 0.0, wall],
		["hanging_industrial_lamp", Vector3(15, WALL_H, 5), 0.0, wall],
		["hanging_industrial_lamp", Vector3(24, WALL_H, -4), 0.0, wall],
		["hanging_industrial_lamp", Vector3(24, WALL_H, 5), 0.0, wall],
	]


func _build_props(parent: Node3D) -> void:
	for entry: Array in _prop_list():
		var opts: Dictionary = entry[3].duplicate()
		opts["name"] = _unique(entry[0])
		var prop := PropUtils.make_prop(entry[0], opts)
		prop.position = entry[1]
		prop.rotation_degrees.y = entry[2]
		parent.add_child(prop)
	# Fire in the barrel stove.
	var fire := _light(parent, "StoveFire", Vector3(3.2, 1.0, -31.0), Color(1.0, 0.5, 0.18), 2.2, 7.0, true)
	fire.set_script(load("res://scripts/world/flicker_light.gd"))
	fire.set("mode", "fire")
	parent.add_child(_embers(Vector3(3.2, 0.85, -31.0)))


func _embers(pos: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "StoveEmbers"
	p.position = pos
	p.amount = 40
	p.lifetime = 2.0
	p.direction = Vector3.UP
	p.spread = 18.0
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.2
	p.gravity = Vector3(0.15, 0.3, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.2
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var quad := QuadMesh.new()
	quad.size = Vector2(0.03, 0.03)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(1.0, 0.55, 0.15)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.45, 0.1)
	m.emission_energy_multiplier = 6.0
	quad.material = m
	p.mesh = quad
	return p


# --- Lights ------------------------------------------------------------------

func _build_lights(parent: Node3D) -> void:
	var tube := Color(0.82, 0.9, 1.0)
	var sodium := Color(1.0, 0.62, 0.3)
	var tungsten := Color(1.0, 0.75, 0.48)
	# Start room: two rows of fluorescent tubes; one is failing. Only every
	# other tube casts shadows, to keep the shadow atlas cheap.
	for x: float in [-5.0, 5.0]:
		for z: float in [-5.0, 0.0, 5.0]:
			var l := _light(parent, "Tube", Vector3(x, 3.85, z), tube, 1.4, 9.0, z == 0.0)
			if x == 5.0 and z == 0.0:
				l.name = _unique("TubeFaulty")
				l.set_script(load("res://scripts/world/flicker_light.gd"))
				l.set("mode", "faulty")
	# Courtyard street lamps and wall floodlights.
	_spot(parent, "StreetLamp", Vector3(-13.6, 3.7, -24.0), Vector3(-90, 0, 0), sodium, 6.0, 14.0, 60.0)
	_spot(parent, "StreetLamp", Vector3(13.6, 3.7, -36.0), Vector3(-90, 0, 0), sodium, 6.0, 14.0, 60.0)
	_spot(parent, "Floodlight", Vector3(-5.0, 3.1, -39.4), Vector3(-50, 180, 0), Color(0.9, 0.95, 1.0), 4.0, 20.0, 45.0)
	_spot(parent, "Floodlight", Vector3(-8.0, 3.1, -10.6), Vector3(-50, 0, 0), Color(0.9, 0.95, 1.0), 3.0, 18.0, 45.0)
	# Workshop hanging lamps.
	for p: Vector3 in [Vector3(15, 2.75, -4), Vector3(15, 2.75, 5), Vector3(24, 2.75, -4), Vector3(24, 2.75, 5)]:
		_light(parent, "Lamp", p, tungsten, 2.4, 11.0, p.z < 0.0)


func _light(parent: Node, base: String, pos: Vector3, color: Color, energy: float, light_range: float, shadows: bool) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = _unique(base)
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	l.omni_attenuation = 1.2
	l.shadow_enabled = shadows
	l.light_volumetric_fog_energy = 1.2
	parent.add_child(l)
	return l


func _spot(parent: Node, base: String, pos: Vector3, rot_deg: Vector3, color: Color, energy: float, light_range: float, angle: float) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.name = _unique(base)
	l.position = pos
	l.rotation_degrees = rot_deg
	l.light_color = color
	l.light_energy = energy
	l.spot_range = light_range
	l.spot_angle = angle
	l.spot_angle_attenuation = 0.8
	l.shadow_enabled = true
	l.light_volumetric_fog_energy = 2.0
	parent.add_child(l)
	return l


# --- Gameplay objects ----------------------------------------------------------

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
		"start": [Vector3(-8.5, 0.1, 8.7), Vector3(8.5, 0.1, 8.7), Vector3(-8.5, 0.1, -8.5), Vector3(8.5, 0.1, -5)],
		"courtyard": [Vector3(-13, 0.1, -39), Vector3(13, 0.1, -38), Vector3(-13, 0.1, -12.5), Vector3(6, 0.1, -12.5)],
		"workshop": [Vector3(13.5, 0.1, -8), Vector3(26, 0.1, -6.5), Vector3(13.5, 0.1, 7.5)],
	}
	for zone: String in spawns:
		for p: Vector3 in spawns[zone]:
			var s: Marker3D = script.new()
			s.name = _unique("Spawn_" + zone)
			s.set("zone", zone)
			s.position = p
			parent.add_child(s)


# --- Helpers -----------------------------------------------------------------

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
