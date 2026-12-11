extends SceneTree
## Applies the downloaded Poly Haven textures to materials/*.tres and puts the
## night HDRI on the sky in scenes/main.tscn. Safe to re-run.
##   godot --headless --path . --script res://tools/apply_environment.gd

const TEX := "res://assets/environment/textures"
const SKY := "res://assets/environment/sky/moonlit_golf_2k.hdr"

## material -> [Poly Haven id, real-world tile size in metres, metallic]
const MATERIALS := {
	"floor_tile": ["floor_tiles_06", 3.0, 0.0],
	"floor_asphalt": ["asphalt_02", 3.0, 0.0],
	"floor_concrete": ["concrete_floor_worn_001", 3.0, 0.0],
	"wall_plaster": ["painted_plaster_wall", 2.0, 0.0],
	"wall_brick": ["red_brick_03", 1.0, 0.0],
	"wall_concrete": ["cracked_concrete_wall", 1.0, 0.0],
	"wood": ["weathered_brown_planks", 1.8, 0.0],
	"metal": ["rusty_metal_02", 1.0, 0.4],
}


func _initialize() -> void:
	for mat_name: String in MATERIALS:
		_apply_material(mat_name)
	_apply_sky()
	print("Environment applied.")
	quit()


func _apply_material(mat_name: String) -> void:
	var entry: Array = MATERIALS[mat_name]
	var id: String = entry[0]
	var tile_size: float = entry[1]
	var dir := "%s/%s/%s" % [TEX, mat_name, id]
	var path := "res://materials/%s.tres" % mat_name
	var m := load(path) as StandardMaterial3D
	m.albedo_color = Color.WHITE
	m.albedo_texture = load(dir + "_albedo.jpg")
	m.normal_enabled = true
	m.normal_texture = load(dir + "_normal.jpg")
	m.roughness = 1.0
	m.roughness_texture = load(dir + "_roughness.jpg")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.ao_enabled = true
	m.ao_texture = load(dir + "_ao.jpg")
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.metallic = entry[2]
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / tile_size
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var err := ResourceSaver.save(m, path)
	print("  %s <- %s (%s)" % [mat_name, id, "ok" if err == OK else "error %d" % err])


func _apply_sky() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var main := scene.instantiate()
	var world_env := main.get_node("WorldEnvironment") as WorldEnvironment
	var env := world_env.environment
	var sky_mat := PanoramaSkyMaterial.new()
	sky_mat.panorama = load(SKY)
	sky_mat.energy_multiplier = 0.6
	env.sky.sky_material = sky_mat
	env.sky_rotation = Vector3(0, deg_to_rad(40.0), 0)
	# Light the scene from the HDRI, with a cool tint so it reads as night.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 1.1
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# Keep the fog off the sky so the stars and moon show through.
	env.fog_sky_affect = 0.15
	var packed := PackedScene.new()
	packed.pack(main)
	var err := ResourceSaver.save(packed, "res://scenes/main.tscn")
	print("  sky <- moonlit_golf (%s)" % ("ok" if err == OK else "error %d" % err))
	main.free()
