class_name HandAlignModifier
extends SkeletonModifier3D
## Runs after the arm IK: turns each hand bone to a target orientation, so
## fingers wrap the grip instead of pointing wherever the IK left them.

var bones := {} # bone index -> Node3D whose global basis the bone copies


func _process_modification_with_delta(_delta: float) -> void:
	var skel := get_skeleton()
	if skel == null:
		return
	var skel_inv := skel.global_transform.affine_inverse()
	for bone: int in bones:
		var target := bones[bone] as Node3D
		if target == null or not is_instance_valid(target):
			continue
		var pose := skel.get_bone_global_pose(bone)
		var basis := (skel_inv.basis * target.global_transform.basis).orthonormalized()
		pose.basis = basis.scaled(pose.basis.get_scale())
		skel.set_bone_global_pose(bone, pose)
