extends NavigationRegion3D
## Bakes the zombie navigation mesh from the level's static colliders when
## the level loads, and again whenever a door opens.

var _pending := false


func _ready() -> void:
	add_to_group("nav_region")
	bake_finished.connect(_on_bake_finished)
	bake_navigation_mesh(false)


func rebake() -> void:
	if is_baking():
		_pending = true
		return
	bake_navigation_mesh(true)


func _on_bake_finished() -> void:
	if _pending:
		_pending = false
		bake_navigation_mesh(true)
