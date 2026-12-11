extends Node3D
## Root of the level. Resets game state on load and handles restart.


func _ready() -> void:
	Game.reset()
	Game.notify("Survive. Buy weapons off the walls; the box is in the courtyard.")


func _unhandled_input(event: InputEvent) -> void:
	if Game.is_over and event.is_action_pressed("reload"):
		get_tree().reload_current_scene()
