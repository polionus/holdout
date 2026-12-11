extends SceneTree
## Renders the level from fixed viewpoints to PNGs (needs a window/GPU).
##   godot --path . --script res://tools/screenshots.gd -- <output_dir>

const VIEWS := [
	["start", Vector3(0, 1.65, 6), Vector3(0, 1.4, -10)],
	["start_back", Vector3(0, 1.65, -6), Vector3(-3, 1.2, 10)],
	["courtyard", Vector3(0, 9, -8), Vector3(0, 0, -30)],
	["workshop", Vector3(12, 1.8, 6), Vector3(30, 1.0, -2)],
	["overview", Vector3(7, 55, -12), Vector3(7, 0, -15.01)],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else OS.get_user_data_dir()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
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
	cam.current = true
	for i in 10:
		await process_frame
	for v in VIEWS:
		cam.look_at_from_position(v[1], v[2])
		for i in 6:
			await process_frame
		var img := root.get_texture().get_image()
		img.save_png(out_dir.path_join("%s.png" % v[0]))
		print("saved ", v[0])
	player.camera.current = true
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png(out_dir.path_join("player_view.png"))
	print("saved player_view")
	quit()
