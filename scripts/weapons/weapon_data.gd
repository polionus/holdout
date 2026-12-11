class_name WeaponData
extends Resource
## Static definition of a weapon. One .tres per weapon lives in data/weapons/.
## To use a realistic model, assign `view_model` (first person) and
## `world_model` (shown on wall buys, the mystery box and the upgrade machine).

@export var id := ""
@export var display_name := ""

@export_group("Stats")
@export var damage := 40.0
@export var headshot_multiplier := 2.0
## Shots per second.
@export var fire_rate := 5.0
@export var automatic := false
## Projectiles per shot (shotguns > 1). Each pellet does full `damage`.
@export var pellets := 1
@export var spread_degrees := 1.0
@export var max_range := 100.0
@export var magazine_size := 8
@export var reserve_ammo := 80
@export var reload_time := 1.5
## Visual kick, 0..1.
@export var recoil := 0.15

@export_group("Economy")
@export var in_mystery_box := true
@export var box_weight := 1.0

@export_group("Upgraded")
@export var upgraded_name := ""
@export var upgraded_damage_multiplier := 2.5
@export var upgraded_magazine_multiplier := 1.5
@export var upgraded_reserve_multiplier := 2.0
@export var upgraded_fire_rate_multiplier := 1.0

@export_group("Presentation")
@export var view_model: PackedScene
@export var view_model_offset := Vector3.ZERO
@export var view_model_rotation_degrees := Vector3.ZERO
@export var view_model_scale := 1.0
@export var world_model: PackedScene
@export var world_model_scale := 1.0
@export var fire_sound: AudioStream
@export var reload_sound: AudioStream
## Used by the generated placeholder gun until a real model is assigned.
@export var placeholder_color := Color(0.2, 0.2, 0.22)
@export var placeholder_length := 0.45
