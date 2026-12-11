extends SceneTree
## Applies the downloaded Poly Haven textures to materials/*.tres.
## Safe to re-run. (The sky is set up by tools/build_map.gd.)
##   godot --headless --path . --script res://tools/apply_environment.gd

const TEX := "res://assets/environment/textures"

## material -> [Poly Haven id, real-world tile size in metres, metallic,
##              file suffix ("_4k" for the 4K sets, "" for 2K),
##              optional texture folder when shared with another material]
const MATERIALS := {
	"floor_tile": ["floor_tiles_06", 3.0, 0.0, "_4k"],
	"floor_asphalt": ["asphalt_02", 3.0, 0.0, "_4k"],
	"floor_concrete": ["concrete_floor_worn_001", 3.0, 0.0, "_4k"],
	"wall_plaster": ["painted_plaster_wall", 2.0, 0.0, "_4k"],
	"wall_brick": ["red_brick_03", 1.0, 0.0, "_4k"],
	"wall_concrete": ["concrete_floor_worn_001", 2.5, 0.0, "_4k", "floor_concrete"],
	"wood": ["weathered_brown_planks", 1.8, 0.0, ""],
	"metal": ["rusty_metal_02", 1.0, 0.4, ""],
}


func _initialize() -> void:
	for mat_name: String in MATERIALS:
		_apply_material(mat_name)
	print("Environment applied.")
	quit()


func _apply_material(mat_name: String) -> void:
	var entry: Array = MATERIALS[mat_name]
	var id: String = entry[0]
	var tile_size: float = entry[1]
	var folder: String = entry[4] if entry.size() > 4 else mat_name
	var dir := "%s/%s/%s" % [TEX, folder, id]
	var suffix: String = entry[3]
	var path := "res://materials/%s.tres" % mat_name
	var m := load(path) as StandardMaterial3D
	m.albedo_color = Color.WHITE
	m.albedo_texture = load(dir + "_albedo" + suffix + ".jpg")
	m.normal_enabled = true
	m.normal_texture = load(dir + "_normal" + suffix + ".jpg")
	m.roughness = 1.0
	m.roughness_texture = load(dir + "_roughness" + suffix + ".jpg")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.ao_enabled = true
	m.ao_texture = load(dir + "_ao" + suffix + ".jpg")
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.metallic = entry[2]
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / tile_size
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var err := ResourceSaver.save(m, path)
	print("  %s <- %s (%s)" % [mat_name, id, "ok" if err == OK else "error %d" % err])

