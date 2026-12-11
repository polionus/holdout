extends SceneTree
## Measures frame rate at 1920x1080 from two views for each graphics preset.
## Needs a GPU; close other games first, as they share it.
##   godot --path . --always-on-top --script res://tools/benchmark.gd

const SIZE := Vector2i(1920, 1080)
const VIEWS := [
	["start", Vector3(0, 1.65, 6), Vector3(0, 1.4, -10)],
	["courtyard", Vector3(0, 1.65, -13), Vector3(-2, 1.2, -32)],
]

var _env: Environment
var _vp: SubViewport
var _main: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.use_taa = true
	root.add_child(_vp)
	_main = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_main)
	_main.get_node("RoundManager").process_mode = Node.PROCESS_MODE_DISABLED
	_main.get_node("Player").process_mode = Node.PROCESS_MODE_DISABLED
	_env = (_main.get_node("WorldEnvironment") as WorldEnvironment).environment
	var cam := Camera3D.new()
	cam.fov = 75.0
	_main.add_child(cam)
	cam.make_current()
	var gs = load("res://scripts/world/graphics_settings.gd")
	for v in VIEWS:
		cam.look_at_from_position(v[1], v[2])
		for preset in gs.PRESETS:
			gs.apply(preset, _vp, _env)
			print("%-10s %-8s %6.1f fps" % [v[0], preset, await _measure()])
	quit()


func _measure() -> float:
	for i in 60:
		await process_frame
	var t0 := Time.get_ticks_usec()
	for i in 120:
		await process_frame
	return 120.0 / ((Time.get_ticks_usec() - t0) / 1000000.0)
