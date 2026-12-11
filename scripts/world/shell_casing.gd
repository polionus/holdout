class_name ShellCasing
extends Node3D
## A spent case: falls, bounces a couple of times, then fades out.
## Cheap custom physics (one ray per frame) instead of a rigid body.

const GRAVITY := 9.8
const LIFETIME := 5.0

var velocity := Vector3.ZERO
var spin := Vector3.ZERO
var _age := 0.0
var _resting := false


func _physics_process(delta: float) -> void:
	_age += delta
	if _age > LIFETIME:
		queue_free()
		return
	if _resting:
		return
	velocity.y -= GRAVITY * delta
	var step := velocity * delta
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + step + step.normalized() * 0.01, 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		global_position += step
		rotation += spin * delta
		return
	var n: Vector3 = hit["normal"]
	global_position = hit["position"] + n * 0.006
	velocity = velocity.bounce(n) * 0.35
	velocity *= Vector3(0.7, 1.0, 0.7)
	spin *= 0.5
	if velocity.length() < 0.4 and n.y > 0.7:
		_resting = true
		# Lie on its side.
		rotation = Vector3(0.0, randf() * TAU, 0.0)
