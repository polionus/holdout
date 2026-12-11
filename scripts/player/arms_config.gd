class_name ArmsConfig
extends Resource
## How the first-person arms model is placed and rigged. Saved as
## data/arms.tres by tools/import_weapons.gd; the arms appear in game only
## when that file exists.

@export var scene: PackedScene
## Model placement in camera space.
@export var offset := Vector3.ZERO
@export var rotation_degrees := Vector3.ZERO
@export var scale := 1.0
## Bone names. Empty = found automatically from common naming schemes
## (Mixamo, Blender/Rigify, Unreal).
@export var right_upper := ""
@export var right_lower := ""
@export var right_hand := ""
@export var left_upper := ""
@export var left_lower := ""
@export var left_hand := ""
## Rotation applied to each hand on top of the gun's hand placement, to
## match this rig's bone axes (degrees, XYZ Euler).
@export var right_hand_correction := Vector3.ZERO
@export var left_hand_correction := Vector3.ZERO
## Where the elbows point, in camera space (outward and down).
@export var right_pole := Vector3(0.6, -0.6, 0.2)
@export var left_pole := Vector3(-0.6, -0.6, 0.2)
