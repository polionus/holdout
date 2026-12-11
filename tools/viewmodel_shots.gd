extends SceneTree
## Renders each weapon in first person in several poses (hip, aimed, firing,
## reloading, sprinting) by simulating input. Needs a GPU.
##   godot --path . --always-on-top --script res://tools/viewmodel_shots.gd -- <output_dir> [weapon ids...]

const SIZE := Vector2i(960, 540)

var _vp: SubViewport
var _player
var _out := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else OS.get_user_data_dir()
	var ids: Array = args.slice(1) if args.size() > 1 else \
		["p9", "ranger", "hornet", "sentinel", "longbow", "reaper", "howler", "thrasher", "raptor"]
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(main)
	main.get_node("RoundManager").process_mode = Node.PROCESS_MODE_DISABLED
	_player = main.get_node("Player")
	# Stand in the start room looking at the lit back wall.
	_player.global_position = Vector3(-2.0, 0.05, 2.0)
	_player.rotation.y = 0.35
	await _wait(1.0)
	var game = root.get_node("Game")
	for id in ids:
		var data = game.get_weapon(id)
		if data == null:
			continue
		_player.give_weapon(data)
		await _wait(0.8)
		await _shot(id, "hip")
		Input.action_press("aim")
		await _wait(0.6)
		await _shot(id, "aim")
		Input.action_release("aim")
		await _wait(0.4)
		var w = _player.current_weapon()
		w.mag = w.mag_size()
		_player._fire_cooldown = 0.0
		Input.action_press("fire")
		await _frames(2)
		await _shot(id, "fire")
		Input.action_release("fire")
		await _wait(0.8)
		w.mag = 0
		w.reserve = maxi(w.reserve, 10)
		_player.start_reload()
		var t: float = w.data.reload_time * 0.45 if w.data.reload_style == 0 else w.data.reload_time * 0.5 + w.data.insert_time * 1.5
		await _wait(t)
		await _shot(id, "reload")
		await _wait(w.data.reload_time + w.data.insert_time * w.mag_size() + 0.5)
		Input.action_press("sprint")
		Input.action_press("move_forward")
		await _wait(0.6)
		await _shot(id, "sprint")
		Input.action_release("sprint")
		Input.action_release("move_forward")
		_player.velocity = Vector3.ZERO
		_player.global_position = Vector3(-2.0, 0.05, 2.0)
		await _wait(0.5)
	quit()


func _shot(id: String, pose: String) -> void:
	await RenderingServer.frame_post_draw
	_vp.get_texture().get_image().save_png(_out.path_join("%s_%s.png" % [id, pose]))
	print("saved %s_%s" % [id, pose])


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _frames(n: int) -> void:
	for i in n:
		await process_frame
