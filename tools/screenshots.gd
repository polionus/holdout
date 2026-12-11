extends SceneTree
## Renders the level from fixed viewpoints to PNGs, offscreen, and measures
## frame time from the player's view. Needs a GPU (not --headless).
##   godot --path . --script res://tools/screenshots.gd -- <output_dir>

const SIZE := Vector2i(1920, 1080)
## Frames to wait per view, so GI, TAA and auto exposure settle.
const SETTLE := 90

const VIEWS := [
	["start", Vector3(0, 1.65, 6), Vector3(0, 1.4, -10)],
	["start_desk", Vector3(-3, 1.65, 1), Vector3(-8, 0.8, 5)],
	["start_back", Vector3(0, 1.65, -6), Vector3(-3, 1.2, 10)],
	["courtyard_ground", Vector3(0, 1.65, -13), Vector3(-2, 1.2, -32)],
	["courtyard_box", Vector3(-3, 1.65, -33), Vector3(0, 0.8, -39)],
	["courtyard", Vector3(0, 9, -8), Vector3(0, 0, -30)],
	["workshop", Vector3(12, 1.8, 6), Vector3(30, 1.0, -2)],
	["workshop_forge", Vector3(22, 1.65, -1), Vector3(29, 1.0, 1)],
	["overview", Vector3(7, 55, -12), Vector3(7, 0, -15.01)],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else OS.get_user_data_dir()
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.use_taa = true
	root.add_child(vp)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	vp.add_child(main)
	main.get_node("RoundManager").process_mode = Node.PROCESS_MODE_DISABLED
	var player = main.get_node("Player")
	player.process_mode = Node.PROCESS_MODE_DISABLED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# A few zombies to look at.
	var zscene: PackedScene = load("res://scenes/zombie.tscn")
	for p: Vector3 in [Vector3(-1.5, 0, -2), Vector3(1.2, 0, -4), Vector3(0, 0, -6.5)]:
		var z = zscene.instantiate()
		z.process_mode = Node.PROCESS_MODE_DISABLED
		main.add_child(z)
		z.global_position = p
		z.rotation.y = PI * 0.1
	var cam := Camera3D.new()
	cam.fov = 75.0
	main.add_child(cam)
	cam.make_current()
	for v in VIEWS:
		cam.look_at_from_position(v[1], v[2])
		await _settle()
		vp.get_texture().get_image().save_png(out_dir.path_join("%s.png" % v[0]))
		print("saved ", v[0])
	player.camera.make_current()
	await _settle()
	vp.get_texture().get_image().save_png(out_dir.path_join("player_view.png"))
	print("saved player_view")
	var t0 := Time.get_ticks_usec()
	for i in 240:
		await process_frame
	var fps := 240.0 / ((Time.get_ticks_usec() - t0) / 1000000.0)
	print("FPS (player view, %dx%d): %.1f" % [SIZE.x, SIZE.y, fps])
	quit()


func _settle() -> void:
	for i in SETTLE:
		await process_frame
