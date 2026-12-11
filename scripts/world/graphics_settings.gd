class_name GraphicsSettings
extends RefCounted
## Graphics quality presets. The chosen preset is saved to
## user://settings.cfg and applied when the level loads; F2 cycles it.
##
## Upscaling: below Ultra the 3D scene renders at a lower resolution and
## FSR 2 reconstructs it (FSR 2 also replaces TAA as the anti-aliasing).

const PRESETS := ["low", "medium", "high", "ultra"]
const DEFAULT := "medium"
const CONFIG_PATH := "user://settings.cfg"

## preset -> settings
const TABLE := {
	"low": {
		"scale": 0.59, "shadow": RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
		"sdfgi": false, "cascades": 2, "gi_half": true, "ssr": false, "ssil": false,
		"ssao": true, "fog": false, "fog_size": 64,
	},
	"medium": {
		"scale": 0.67, "shadow": RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		"sdfgi": true, "cascades": 3, "gi_half": true, "ssr": false, "ssil": false,
		"ssao": true, "fog": true, "fog_size": 64,
	},
	"high": {
		"scale": 0.77, "shadow": RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		"sdfgi": true, "cascades": 4, "gi_half": true, "ssr": true, "ssil": true,
		"ssao": true, "fog": true, "fog_size": 96,
	},
	"ultra": {
		"scale": 1.0, "shadow": RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
		"sdfgi": true, "cascades": 4, "gi_half": false, "ssr": true, "ssil": true,
		"ssao": true, "fog": true, "fog_size": 128,
	},
}


static func load_preset() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		var p: String = cfg.get_value("graphics", "preset", DEFAULT)
		if p in PRESETS:
			return p
	return DEFAULT


static func save_preset(preset: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(CONFIG_PATH)
	cfg.set_value("graphics", "preset", preset)
	cfg.save(CONFIG_PATH)


static func next_preset(preset: String) -> String:
	return PRESETS[(PRESETS.find(preset) + 1) % PRESETS.size()]


## Applies a preset to a viewport and the level's environment.
static func apply(preset: String, vp: Viewport, env: Environment) -> void:
	var s: Dictionary = TABLE.get(preset, TABLE[DEFAULT])
	var scale: float = s["scale"]
	if scale < 1.0:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
		vp.scaling_3d_scale = scale
		vp.use_taa = false
	else:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = 1.0
		vp.use_taa = true
	RenderingServer.directional_soft_shadow_filter_set_quality(s["shadow"])
	RenderingServer.positional_soft_shadow_filter_set_quality(s["shadow"])
	RenderingServer.gi_set_use_half_resolution(s["gi_half"])
	RenderingServer.environment_set_volumetric_fog_volume_size(s["fog_size"], s["fog_size"])
	if env:
		env.sdfgi_enabled = s["sdfgi"]
		env.sdfgi_cascades = s["cascades"]
		env.ssr_enabled = s["ssr"]
		env.ssil_enabled = s["ssil"]
		env.ssao_enabled = s["ssao"]
		env.volumetric_fog_enabled = s["fog"]
