extends SceneTree
## Fits downloaded gun and arm models into the game. Run after
## tools/unpack_downloads.py and an import (`godot --headless --path . --import`).
##   godot --headless --path . --script res://tools/import_weapons.gd [ids...]
##
## For each data/weapons/<id>.tres that has a model in assets/weapons/<id>/:
## works out which way the muzzle and the top of the gun face, scales it to
## its real length (tools/weapon_fit.json), and finds the muzzle, sights,
## ejection port and hand positions. The right-hand grip becomes the origin,
## so recoil and reload motion pivot around the hand. Writes data/arms.tres
## for a rigged arms model in assets/arms/.

const FIT := "res://tools/weapon_fit.json"


func _initialize() -> void:
	var fit: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIT))
	var only := OS.get_cmdline_user_args()
	for id: String in fit:
		if id.begins_with("_") or (not only.is_empty() and not id in only):
			continue
		_fit_weapon(id, fit[id])
	if only.is_empty() or "arms" in only:
		_fit_arms()
	quit()


# --- Weapons ----------------------------------------------------------------

func _fit_weapon(id: String, f: Dictionary) -> void:
	var path := _find_model("res://assets/weapons/%s" % id)
	if path == "":
		return
	var ps := load(path) as PackedScene
	if ps == null:
		print("%s: could not load %s" % [id, path])
		return
	var inst := ps.instantiate() as Node3D
	var pts := _vertices(inst, inst)
	inst.free()
	if pts.size() < 10:
		print("%s: no geometry" % id)
		return
	var box := _aabb(pts)
	# Axes by extent: longest = barrel, middle = height, shortest = width.
	var axes := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	axes.sort_custom(func(a: Vector3, b: Vector3) -> bool: return box.size.dot(a) > box.size.dot(b))
	var long_ax: Vector3 = axes[0]
	var up_ax: Vector3 = axes[1]
	# The muzzle end is the end whose slice is shortest in height.
	var lo := box.position.dot(long_ax)
	var hi := lo + box.size.dot(long_ax)
	var span := hi - lo
	var h_lo := _slice_extent(pts, long_ax, up_ax, lo, lo + span * 0.06)
	var h_hi := _slice_extent(pts, long_ax, up_ax, hi - span * 0.06, hi)
	var forward := long_ax if h_hi.x < h_lo.x else -long_ax
	if f.get("flip", false):
		forward = -forward
	# The barrel sits high: the muzzle slice's centre is above the middle.
	var muzzle_mid: float = (h_hi.y if h_hi.x < h_lo.x else h_lo.y)
	var mid := box.get_center().dot(up_ax)
	var up := up_ax if muzzle_mid >= mid else -up_ax
	var zv := -forward
	var yv := up
	var xv := yv.cross(zv)
	var b := Basis(xv, yv, zv).transposed()
	if f.has("rotation"):
		var r: Array = f["rotation"]
		b = Basis.from_euler(Vector3(r[0], r[1], r[2]) * PI / 180.0) * b
	var s: float = f.get("length", 0.8) / span
	var q := PackedVector3Array()
	q.resize(pts.size())
	for i in pts.size():
		q[i] = b * pts[i] * s
	var qb := _aabb(q)
	var zmin := qb.position.z
	var zmax := qb.end.z
	var length := zmax - zmin
	var pistol: bool = f.get("kind", "long") == "pistol"

	var muzzle := _centroid(q, func(p: Vector3) -> bool: return p.z < zmin + length * 0.03)
	muzzle.z = zmin
	var bore := muzzle.y
	var cx := muzzle.x
	var front_top := _max_y(q, func(p: Vector3) -> bool: return p.z < zmin + length * 0.12)
	var sight_y: float = bore + f["sight_height"] if f.has("sight_height") else front_top
	var zg := zmax - float(f.get("grip", 0.3)) * length
	var right := Vector3(cx, bore - (0.035 if pistol else 0.05), zg)
	var left: Vector3
	if pistol:
		left = right + Vector3(-0.025, -0.02, 0.01)
	else:
		var zl := zmax - float(f.get("left", 0.6)) * length
		var under := _min_y(q, func(p: Vector3) -> bool: return absf(p.z - zl) < length * 0.03 and p.y > bore - 0.12)
		left = Vector3(cx, minf(under, bore - 0.02), zl)
	var sight := Vector3(cx, sight_y, (zmax - 0.01) if pistol else (zg - 0.06))
	var ze := zmax - (0.55 if pistol else 0.45) * length
	var side := _max_x(q, func(p: Vector3) -> bool: return absf(p.z - ze) < length * 0.03 and absf(p.y - bore) < 0.03)
	var eject := Vector3(minf(side, cx + 0.05), bore + 0.01, ze)
	if f.has("right_offset"):
		right += _v(f["right_offset"])
	if f.has("left_offset"):
		left += _v(f["left_offset"])

	var off := -right
	var w = load("res://data/weapons/%s.tres" % id)
	w.view_model = ps
	w.world_model = ps
	w.view_model_offset = off
	w.view_model_rotation_degrees = b.get_euler() * 180.0 / PI
	w.view_model_scale = s
	w.world_model_scale = 1.0
	w.muzzle_point = muzzle + off
	w.sight_point = sight + off
	w.eject_point = eject + off
	w.right_hand = Transform3D(Basis(), Vector3.ZERO)
	w.left_hand = Transform3D(Basis(), left + off)
	w.hip_offset = _v(f["hip"]) if f.has("hip") else (Vector3(0.18, -0.19, -0.36) if pistol else Vector3(0.15, -0.19, -0.26))
	w.aim_eye_distance = f.get("eye", 0.32 if pistol else 0.14)
	w.placeholder_length = length
	var err := ResourceSaver.save(w, "res://data/weapons/%s.tres" % id)
	print("%-9s %s  scale %.4f  length %.2f m  muzzle %s  sight %s  left hand %s  %s" % [
		id, path.get_file(), s, length, w.muzzle_point, w.sight_point, w.left_hand.origin,
		"saved" if err == OK else "save error %d" % err])


# --- Arms -------------------------------------------------------------------

func _fit_arms() -> void:
	var path := _find_model("res://assets/arms")
	if path == "":
		return
	var ps := load(path) as PackedScene
	var inst := ps.instantiate() as Node3D
	var arms_script = load("res://scripts/player/first_person_arms.gd")
	var skel: Skeleton3D = arms_script._find_skeleton(inst)
	if skel == null:
		print("arms: no skeleton in %s (the model must be rigged)" % path)
		inst.free()
		return
	var names: Dictionary = arms_script.find_arm_bones(skel)
	if names.is_empty():
		print("arms: could not identify arm bones. Bones are:")
		for i in skel.get_bone_count():
			print("   ", skel.get_bone_name(i))
		inst.free()
		return
	var to_root := _xform_to(skel, inst)
	var bp := {}
	for k: String in names:
		bp[k] = to_root * skel.get_bone_global_rest(skel.find_bone(names[k])).origin
	var arm_len: float = ((bp["right_upper"] - bp["right_lower"]) as Vector3).length() \
		+ ((bp["right_lower"] - bp["right_hand"]) as Vector3).length()
	var scale := 0.56 / maxf(arm_len, 0.0001)
	var across: Vector3 = (bp["right_upper"] - bp["left_upper"]).normalized()
	var reach: Vector3 = (bp["right_hand"] - bp["right_upper"]) + (bp["left_hand"] - bp["left_upper"])
	var fwd := (reach - across * reach.dot(across)).normalized()
	if fwd.length() < 0.5:
		fwd = Vector3.FORWARD
	var u := (-fwd).cross(across).normalized()
	var m := Basis(across, u, -fwd).transposed()
	var mid: Vector3 = (bp["right_upper"] + bp["left_upper"]) * 0.5
	var offset := Vector3(0.0, -0.24, 0.12) - m * (mid * scale)
	var cfg = load("res://scripts/player/arms_config.gd").new()
	if ResourceLoader.exists("res://data/arms.tres"):
		cfg = load("res://data/arms.tres") # keep hand calibration
	cfg.scene = ps
	cfg.offset = offset
	cfg.rotation_degrees = m.get_euler() * 180.0 / PI
	cfg.scale = scale
	cfg.right_upper = names["right_upper"]
	cfg.right_lower = names["right_lower"]
	cfg.right_hand = names["right_hand"]
	cfg.left_upper = names["left_upper"]
	cfg.left_lower = names["left_lower"]
	cfg.left_hand = names["left_hand"]
	inst.free()
	var err := ResourceSaver.save(cfg, "res://data/arms.tres")
	print("arms      %s  bones %s  scale %.4f  %s" % [path.get_file(), names, scale, "saved" if err == OK else "error %d" % err])


# --- Helpers ----------------------------------------------------------------

func _find_model(dir_path: String) -> String:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return ""
	for f in dir.get_files():
		if f.get_extension() in ["gltf", "glb"]:
			return dir_path.path_join(f)
	for d in dir.get_directories():
		var found := _find_model(dir_path.path_join(d))
		if found != "":
			return found
	return ""


func _vertices(node: Node, root: Node3D, out := PackedVector3Array()) -> PackedVector3Array:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh:
		var mi := node as MeshInstance3D
		var t := _xform_to(mi, root)
		var mesh := mi.mesh
		for si in mesh.get_surface_count():
			var arr := mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var step := maxi(1, verts.size() / 20000)
			for i in range(0, verts.size(), step):
				out.append(t * verts[i])
	for c in node.get_children():
		_vertices(c, root, out)
	return out


func _xform_to(node: Node, root: Node) -> Transform3D:
	var t := Transform3D()
	var n := node
	while n != null and n != root:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


func _aabb(pts: PackedVector3Array) -> AABB:
	var box := AABB(pts[0], Vector3.ZERO)
	for p in pts:
		box = box.expand(p)
	return box


## Returns (height extent, mean height) of points whose position along `axis`
## lies in [a, b].
func _slice_extent(pts: PackedVector3Array, axis: Vector3, up_ax: Vector3, a: float, b: float) -> Vector2:
	var lo := INF
	var hi := -INF
	var sum := 0.0
	var n := 0
	for p in pts:
		var d := p.dot(axis)
		if d < a or d > b:
			continue
		var h := p.dot(up_ax)
		lo = minf(lo, h)
		hi = maxf(hi, h)
		sum += h
		n += 1
	if n == 0:
		return Vector2(INF, 0.0)
	return Vector2(hi - lo, sum / n)


func _centroid(pts: PackedVector3Array, keep: Callable) -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for p in pts:
		if keep.call(p):
			sum += p
			n += 1
	return sum / maxi(n, 1)


func _max_y(pts: PackedVector3Array, keep: Callable) -> float:
	var v := -INF
	for p in pts:
		if keep.call(p):
			v = maxf(v, p.y)
	return v


func _min_y(pts: PackedVector3Array, keep: Callable) -> float:
	var v := INF
	for p in pts:
		if keep.call(p):
			v = minf(v, p.y)
	return v


func _max_x(pts: PackedVector3Array, keep: Callable) -> float:
	var v := -INF
	for p in pts:
		if keep.call(p):
			v = maxf(v, p.x)
	return v if v > -INF else 0.0


func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
