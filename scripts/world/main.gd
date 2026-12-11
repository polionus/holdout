extends Node3D
## Root of the level. Resets game state on load, applies the graphics
## preset, and handles restart.

var _preset := GraphicsSettings.DEFAULT


func _ready() -> void:
	Game.reset()
	_preset = GraphicsSettings.load_preset()
	_apply_graphics()
	Game.notify("Survive. Buy weapons off the walls; the box is in the courtyard.")


func _unhandled_input(event: InputEvent) -> void:
	if Game.is_over and event.is_action_pressed("reload"):
		get_tree().reload_current_scene()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F2:
		_preset = GraphicsSettings.next_preset(_preset)
		GraphicsSettings.save_preset(_preset)
		_apply_graphics()
		Game.notify("Graphics: %s" % _preset.capitalize())


func _apply_graphics() -> void:
	var we := get_node_or_null("WorldEnvironment") as WorldEnvironment
	GraphicsSettings.apply(_preset, get_viewport(), we.environment if we else null)
