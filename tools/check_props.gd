extends SceneTree
## Prints each prop's imported size, to catch models with the wrong scale.
##   godot --headless --path . --script res://tools/check_props.gd

func _initialize() -> void:
	var dir := DirAccess.open("res://assets/environment/props")
	for id in dir.get_directories():
		var p := PropUtils.make_prop(id, {"collide": false})
		var b := PropUtils.bounds(p.get_node("Model"), p)
		print("%-32s %6.2f x %6.2f x %6.2f  (scale %s)" % [id, b.size.x, b.size.y, b.size.z, (p.get_node("Model") as Node3D).scale])
		p.free()
	quit()
