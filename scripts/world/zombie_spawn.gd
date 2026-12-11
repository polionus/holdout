class_name ZombieSpawn
extends Marker3D
## A place zombies can appear. Only used once its zone has been unlocked
## (a door into that zone was bought).

@export var zone := "start"


func _ready() -> void:
	add_to_group("zombie_spawn")


func is_active() -> bool:
	return Game.is_zone_unlocked(zone)
