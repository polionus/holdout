class_name WeaponData
extends Resource

## Animation played after each shot.
enum Cycle { NONE, PUMP, BOLT }
## MAGAZINE swaps the whole magazine; SINGLE loads one round at a time and
## can be interrupted by firing.
enum ReloadStyle { MAGAZINE, SINGLE }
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

@export_group("Handling")
@export var cycle := Cycle.NONE
@export var reload_style := ReloadStyle.MAGAZINE
## SINGLE reloads: seconds per round. `reload_time` is then the time to
## bring the gun up and down around the loading.
@export var insert_time := 0.5
## Camera field of view when aiming down sights.
@export var aim_fov := 55.0
## Seconds to raise the sights.
@export var aim_time := 0.18
## Show a full-screen scope (and hide the gun) when fully aimed.
@export var scope_overlay := false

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
## Where the gun sits at the hip, in camera space.
@export var hip_offset := Vector3(0.2, -0.2, -0.42)
## Gun points in view-model space (after offset, rotation and scale; the gun
## points down -Z). Placeholder guns compute these themselves; the weapon
## import tool fills them in for real models.
@export var sight_point := Vector3(0, 0.07, 0.0)
@export var muzzle_point := Vector3(0, 0.02, -0.4)
@export var eject_point := Vector3(0.04, 0.03, -0.05)
## Hand placements for the first-person arms, in view-model space.
@export var right_hand := Transform3D(Basis(), Vector3(0, -0.08, 0.03))
@export var left_hand := Transform3D(Basis(), Vector3(0, -0.09, -0.2))
## Distance from the eye to the rear sight when aiming.
@export var aim_eye_distance := 0.26
@export var world_model: PackedScene
@export var world_model_scale := 1.0
@export var fire_sound: AudioStream
@export var reload_sound: AudioStream
## Used by the generated placeholder gun until a real model is assigned.
@export var placeholder_color := Color(0.2, 0.2, 0.22)
@export var placeholder_length := 0.45
