# VillageBuilder — the whole village, built in code from simple shapes.
# Cosy low-poly: pitched roofs, chimneys, glowing windows, trees, lamps,
# a bridge, a pond, a hill with a summit bench, and the villagers.
# Everything is original procedural geometry — no downloaded assets.
# Returns refs Main needs: delivery points, markers, route blockers,
# NPCs, and the materials/nodes that change with season and time of day.
extends Node
class_name VillageBuilder

var refs: Dictionary = {}
var _mats: Dictionary = {}
# Identical immutable geometry can share one mesh. Transforms and materials
# still belong to each instance; collision shapes are unchanged.
var _box_meshes: Dictionary[Vector3, BoxMesh] = {}
var _cylinder_meshes: Dictionary[Vector2, CylinderMesh] = {}
var _cone_meshes: Dictionary[Vector2, CylinderMesh] = {}
var _sphere_meshes: Dictionary[float, SphereMesh] = {}
var _foliage_mats: Array = []
var _snow_caps: Array = []
var _flowers: Array = []
var _lamp_lights: Array = []
var _clouds: Array = []
var _canopies: Array = []
var _sheep_anim: Array = []
var _flutter: Array = []
var _chimneys: Array = []
var _birds: Array = []
var _noise_texture: ImageTexture


func build(parent: Node3D) -> Dictionary:
	var village := Node3D.new()
	village.name = "Village"
	parent.add_child(village)
	_ground(village)
	_paths(village)
	_post_office(village)
	_shop(village)
	_homes(village)
	_farm(village)
	_hill(village)
	_river_and_pond(village)
	_garden_gate(village)
	_people(village)
	_nature(village)
	_details(village)
	_valley_edges_and_life(village)
	_layout_readability(village)
	_atmosphere(village)
	_clouds_make(village)
	refs["foliage_materials"] = _foliage_mats
	refs["snow_caps"] = _snow_caps
	refs["flowers"] = _flowers
	refs["lamp_lights"] = _lamp_lights
	refs["clouds"] = _clouds
	refs["canopies"] = _canopies
	refs["sheep"] = _sheep_anim
	refs["flutter"] = _flutter
	refs["birds"] = _birds
	_batch_static_meshes(village)
	return refs


func _collect_node_ids(value: Variant, ids: Dictionary) -> void:
	if value is Node:
		ids[(value as Node).get_instance_id()] = true
	elif value is Dictionary:
		for item in (value as Dictionary).values():
			_collect_node_ids(item, ids)
	elif value is Array:
		for item in (value as Array):
			_collect_node_ids(item, ids)


func _has_dynamic_ancestor(node: Node, root: Node, dynamic_ids: Dictionary) -> bool:
	var cur: Node = node
	while cur != null and cur != root:
		if dynamic_ids.has(cur.get_instance_id()):
			return true
		cur = cur.get_parent()
	return false


func _relative_transform(node: Node3D, root: Node3D) -> Transform3D:
	var xf := node.transform
	var cur := node.get_parent()
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _batch_static_meshes(village: Node3D) -> void:
	# Static geometry sharing a mesh and material becomes one MultiMesh draw.
	# Anything referenced by refs (animated markers, NPCs, foliage visibility,
	# gates, weather, route blockers, etc.) keeps its own nodes.
	var dynamic_ids: Dictionary = {}
	_collect_node_ids(refs, dynamic_ids)
	var batches: Dictionary = {}
	var stack: Array[Node] = [village]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		for child in cur.get_children():
			stack.append(child)
			if not (child is MeshInstance3D):
				continue
			var mi := child as MeshInstance3D
			if mi.mesh == null or mi.get_child_count() > 0 or not mi.visible:
				continue
			if _has_dynamic_ancestor(mi, village, dynamic_ids):
				continue
			var mat: Material = mi.material_override
			var key := "%d|%d|%d|%d" % [mi.mesh.get_instance_id(),
				mat.get_instance_id() if mat != null else 0,
				int(mi.cast_shadow), mi.layers]
			var entry: Dictionary = batches.get(key, {
				"mesh": mi.mesh, "material": mat, "cast_shadow": mi.cast_shadow,
				"layers": mi.layers, "instances": []})
			(entry["instances"] as Array).append({
				"node": mi, "transform": _relative_transform(mi, village)})
			batches[key] = entry
	var batch_index := 0
	var batch_instances := 0
	for entry_value in batches.values():
		var entry: Dictionary = entry_value
		var items: Array = entry["instances"]
		if items.size() < 2:
			continue
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = entry["mesh"]
		multi.instance_count = items.size()
		for i in items.size():
			var item: Dictionary = items[i]
			multi.set_instance_transform(i, item["transform"])
			var old := item["node"] as MeshInstance3D
			var parent := old.get_parent()
			if parent != null:
				parent.remove_child(old)
			old.queue_free()
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "StaticBatch%d" % batch_index
		mmi.multimesh = multi
		mmi.material_override = entry["material"]
		mmi.cast_shadow = int(entry["cast_shadow"])
		mmi.layers = int(entry["layers"])
		village.add_child(mmi)
		batch_index += 1
		batch_instances += items.size()
	refs["static_batch_count"] = batch_index
	refs["static_batch_instances"] = batch_instances


# --- small building blocks ---------------------------------------------------

func _get_noise_texture() -> ImageTexture:
	if _noise_texture:
		return _noise_texture
	var image := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261212
	for y in 128:
		for x in 128:
			var grain := 0.94 + rng.randf() * 0.09
			var weave := 0.985 + 0.015 * sin(float(x + y) * 0.55)
			var v := clampf(grain * weave, 0.9, 1.0)
			image.set_pixel(x, y, Color(v, v, v))
	_noise_texture = ImageTexture.create_from_image(image)
	return _noise_texture


func _mat(colour: Color, alpha: float = 1.0, emission: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [colour.to_html(), alpha, emission]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(colour.r, colour.g, colour.b, alpha)
	m.albedo_texture = _get_noise_texture()
	m.uv1_scale = Vector3(2.2, 2.2, 2.2)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.88
	m.metallic = 0.015
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = colour
		m.emission_energy_multiplier = emission
	_mats[key] = m
	return m


func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, colour: Color,
		alpha: float = 1.0, emission: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = _mat(colour, alpha, emission)
	parent.add_child(mi)
	return mi


func _box(parent: Node3D, size: Vector3, pos: Vector3, colour: Color,
		collide: bool = false, alpha: float = 1.0, emission: float = 0.0) -> MeshInstance3D:
	var mesh: BoxMesh = _box_meshes.get(size)
	if mesh == null:
		mesh = BoxMesh.new()
		mesh.size = size
		_box_meshes[size] = mesh
	var mi := _mesh(parent, mesh, pos, colour, alpha, emission)
	if collide:
		_collide_box(parent, size, pos)
		mi.set_meta("body", parent.get_child(parent.get_child_count() - 1))
	return mi


func _collide_box(parent: Node3D, size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	body.add_child(shape)
	parent.add_child(body)
	return body


func _collide_cylinder(parent: Node3D, radius: float, height: float, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	shape.shape = cyl
	body.add_child(shape)
	parent.add_child(body)
	return body


func _cyl(parent: Node3D, radius: float, height: float, pos: Vector3, colour: Color,
		alpha: float = 1.0, emission: float = 0.0) -> MeshInstance3D:
	var key := Vector2(radius, height)
	var mesh: CylinderMesh = _cylinder_meshes.get(key)
	if mesh == null:
		mesh = CylinderMesh.new()
		mesh.top_radius = radius
		mesh.bottom_radius = radius
		mesh.height = height
		mesh.radial_segments = 14
		_cylinder_meshes[key] = mesh
	return _mesh(parent, mesh, pos, colour, alpha, emission)


func _cone(parent: Node3D, radius: float, height: float, pos: Vector3, colour: Color) -> MeshInstance3D:
	var key := Vector2(radius, height)
	var mesh: CylinderMesh = _cone_meshes.get(key)
	if mesh == null:
		mesh = CylinderMesh.new()
		mesh.top_radius = 0.02
		mesh.bottom_radius = radius
		mesh.height = height
		mesh.radial_segments = 12
		_cone_meshes[key] = mesh
	return _mesh(parent, mesh, pos, colour)


func _sphere(parent: Node3D, radius: float, pos: Vector3, colour: Color,
		scale_y: float = 1.0, alpha: float = 1.0) -> MeshInstance3D:
	var mesh: SphereMesh = _sphere_meshes.get(radius)
	if mesh == null:
		mesh = SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius * 2.0
		mesh.radial_segments = 14
		mesh.rings = 8
		_sphere_meshes[radius] = mesh
	var mi := _mesh(parent, mesh, pos, colour, alpha)
	mi.scale.y = scale_y
	return mi


func _tube(parent: Node3D, from: Vector3, to: Vector3, radius: float, colour: Color) -> MeshInstance3D:
	var length := from.distance_to(to)
	var mi := _cyl(parent, radius, length, (from + to) * 0.5, colour)
	var dir := (to - from).normalized()
	if absf(dir.dot(Vector3.UP)) < 0.999:
		mi.transform.basis = Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.RIGHT, PI / 2.0)
	return mi


func _label(parent: Node3D, text: String, pos: Vector3, height_m: float = 0.45,
		colour: Color = Color(1, 0.98, 0.92)) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.font_size = 128
	label.width = 2400.0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.pixel_size = height_m / 128.0
	label.modulate = colour
	label.outline_size = 10
	label.outline_modulate = Color(0.16, 0.12, 0.08, 0.9)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = false
	parent.add_child(label)
	return label


func _roof(parent: Node3D, width: float, depth: float, height: float,
		base_y: float, colour: Color) -> MeshInstance3D:
	# Pitched prism, ridge running front-to-back, gable ends facing the doors.
	var w := width / 2.0
	var d := depth / 2.0
	var a := Vector3(-w, 0, -d)
	var b := Vector3(w, 0, -d)
	var c := Vector3(w, 0, d)
	var e := Vector3(-w, 0, d)
	var r1 := Vector3(0, height, -d)
	var r2 := Vector3(0, height, d)
	var tris: Array = [
		[a, r1, r2], [a, r2, e],          # west slope
		[b, c, r2], [b, r2, r1],          # east slope
		[a, b, r1],                        # north gable
		[e, r2, c],                        # south gable
		[a, e, c], [a, c, b],              # underside
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tri in tris:
		for v in tri:
			st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.position = Vector3(0, base_y, 0)
	mi.material_override = _mat(colour)
	parent.add_child(mi)
	# Ridge roll and shingle rows catch the light instead of one flat slope.
	var ridge := _cyl(parent, 0.11, depth + 0.12, Vector3(0, base_y + height + 0.02, 0), colour.darkened(0.16))
	ridge.rotation.x = PI / 2.0
	var slope := atan2(height, w)
	var slope_length := sqrt(w * w + height * height)
	for side in [-1.0, 1.0]:
		for row in 5:
			var t := (float(row) + 0.55) / 5.5
			var strip := _box(parent, Vector3(slope_length / 5.2, 0.045, depth + 0.04),
				Vector3(side * w * (1.0 - t), base_y + height * t + 0.035, 0),
				colour.darkened(0.05 + float(row % 2) * 0.045))
			strip.rotation.z = -side * slope
	# Snow cap: a slightly larger, thinner prism shown only in winter.
	var cap := MeshInstance3D.new()
	cap.mesh = mi.mesh
	cap.position = Vector3(0, base_y + 0.07, 0)
	cap.scale = Vector3(1.01, 0.55, 1.01)
	cap.material_override = _mat(Color(0.96, 0.97, 1.0))
	cap.visible = false
	parent.add_child(cap)
	_snow_caps.append(cap)
	return mi


func _building(parent: Node3D, pos: Vector3, size: Vector3, wall: Color,
		roof_colour: Color, sign_text: String, door_side: float = 1.0,
		door_colour: Color = Color(0.45, 0.28, 0.18)) -> Node3D:
	var b := Node3D.new()
	b.position = pos
	parent.add_child(b)
	_box(b, size, Vector3(0, size.y / 2.0, 0), wall, true)
	# Stone plinth and corner trim so walls don't read as plain boxes.
	_box(b, Vector3(size.x + 0.25, 0.5, size.z + 0.25), Vector3(0, 0.25, 0), Color(0.62, 0.58, 0.52))
	_roof(b, size.x + 1.1, size.z + 1.1, size.y * 0.52, size.y, roof_colour)
	# Chimney with a cap.
	_box(b, Vector3(0.7, 1.6, 0.7), Vector3(size.x * 0.28, size.y + size.y * 0.42, 0),
		Color(0.66, 0.42, 0.36), true)
	_box(b, Vector3(0.95, 0.22, 0.95), Vector3(size.x * 0.28, size.y + size.y * 0.42 + 0.85, 0),
		Color(0.5, 0.46, 0.42))
	_chimneys.append(pos + Vector3(size.x * 0.28, size.y + size.y * 0.42 + 0.98, 0))
	for cx in [-size.x / 2.0, size.x / 2.0]:
		for cz in [-size.z / 2.0, size.z / 2.0]:
			_box(b, Vector3(0.18, size.y, 0.18), Vector3(cx, size.y / 2.0, cz),
				Color(0.96, 0.94, 0.88))
	var front_z := door_side * (size.z / 2.0)
	# Door, step and a little porch roof.
	_box(b, Vector3(1.15, 2.25, 0.14), Vector3(0, 1.12, front_z + door_side * 0.06), door_colour)
	_sphere(b, 0.07, Vector3(0.38, 1.1, front_z + door_side * 0.16), Color(0.9, 0.75, 0.3))
	_box(b, Vector3(1.7, 0.18, 0.9), Vector3(0, 0.09, front_z + door_side * 0.5), Color(0.62, 0.58, 0.52))
	var porch := _box(b, Vector3(2.0, 0.12, 1.1), Vector3(0, 2.55, front_z + door_side * 0.5), roof_colour)
	porch.rotation.x = door_side * deg_to_rad(14.0)
	# Windows: warm glass (glows at night via shared material), white frames.
	var win_mat := _window_material()
	for sx in [-1.0, 1.0]:
		_box(b, Vector3(1.15, 1.25, 0.1), Vector3(sx * size.x * 0.3, size.y * 0.55,
			front_z + door_side * 0.04), Color(0.96, 0.95, 0.9))
		var glass := _box(b, Vector3(0.95, 1.05, 0.12), Vector3(sx * size.x * 0.3, size.y * 0.55,
			front_z + door_side * 0.05), Color(0.65, 0.8, 0.9))
		glass.material_override = win_mat
		_box(b, Vector3(0.08, 1.05, 0.14), Vector3(sx * size.x * 0.3, size.y * 0.55,
			front_z + door_side * 0.06), Color(0.96, 0.95, 0.9))
		for shutter_side in [-0.72, 0.72]:
			_box(b, Vector3(0.3, 1.18, 0.07),
				Vector3(sx * size.x * 0.3 + shutter_side, size.y * 0.55,
				front_z + door_side * 0.08), door_colour.lightened(0.08))
		# Flower box under each front window.
		_box(b, Vector3(1.1, 0.28, 0.35), Vector3(sx * size.x * 0.3, size.y * 0.55 - 0.78,
			front_z + door_side * 0.22), Color(0.5, 0.36, 0.24))
		for fx in [-0.35, 0.0, 0.35]:
			var flower := _sphere(b, 0.16, Vector3(sx * size.x * 0.3 + fx,
				size.y * 0.55 - 0.58, front_z + door_side * 0.24),
				[Color(0.9, 0.4, 0.5), Color(0.95, 0.75, 0.3), Color(0.85, 0.5, 0.85)][int(absf(fx * 10.0)) % 3])
			_flowers.append(flower)
	# Back windows, so no wall reads as a blank slab.
	for sx in [-1.0, 1.0]:
		var back_glass := _box(b, Vector3(0.95, 1.05, 0.12), Vector3(sx * size.x * 0.28,
			size.y * 0.55, -front_z - door_side * 0.05), Color(0.42, 0.58, 0.72))
		back_glass.material_override = win_mat
	# Side windows.
	for sx in [-1.0, 1.0]:
		var glass := _box(b, Vector3(0.12, 1.0, 0.95), Vector3(sx * (size.x / 2.0 + 0.03),
			size.y * 0.55, 0), Color(0.65, 0.8, 0.9))
		glass.material_override = win_mat
	# Hanging sign by the door.
	var sign_width := maxf(2.6, float(sign_text.length()) * 0.31)
	_box(b, Vector3(sign_width, 0.62, 0.1), Vector3(0, size.y - 0.45, front_z + door_side * 0.12),
		Color(0.32, 0.24, 0.18))
	_label(b, sign_text, Vector3(0, size.y - 0.45, front_z + door_side * 0.85), 0.36)
	return b


func _window_material() -> StandardMaterial3D:
	if not refs.has("window_material"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.42, 0.58, 0.72)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.78, 0.45)
		m.emission_energy_multiplier = 0.0
		refs["window_material"] = m
	return refs["window_material"]


func _marker(parent: Node3D, pos: Vector3, colour: Color, kind: String) -> Node3D:
	# Floating icon + light beacon + text label (#264): pickup and delivery
	# markers differ by shape and words, not colour alone, so they stay
	# distinguishable in greyscale / for colour-blind players.
	#   pickup  = ◆ diamond icon, round beacon, "PICK UP"/"RETURN" label
	#   deliver = ▼ pin over a parcel, square beacon, "DELIVER …" label
	# Main._refresh_markers keeps the label text current.
	var group := Node3D.new()
	group.name = "Marker_" + kind
	group.position = pos
	parent.add_child(group)
	var parcel := Node3D.new()
	parcel.name = "Parcel"
	parcel.position = Vector3(0, 1.5, 0)
	group.add_child(parcel)
	var icon_colour := colour.darkened(0.45)  # reads in greyscale too
	if kind == "pickup":
		_cone(parcel, 0.55, 0.8, Vector3(0, 0.4, 0), icon_colour)
		var lower := _cone(parcel, 0.55, 0.8, Vector3(0, -0.4, 0), icon_colour)
		lower.rotation.x = PI
	else:
		_box(parcel, Vector3(0.72, 0.55, 0.72), Vector3.ZERO, Color(0.78, 0.6, 0.38))
		_box(parcel, Vector3(0.76, 0.14, 0.2), Vector3.ZERO, Color(0.62, 0.45, 0.28))
		_box(parcel, Vector3(0.2, 0.14, 0.76), Vector3(0, 0.02, 0), Color(0.62, 0.45, 0.28))
		var pin := _cone(parcel, 0.45, 0.75, Vector3(0, 0.78, 0), icon_colour)
		pin.rotation.x = PI  # ▼ pointing down at the parcel/door
	group.set_meta("parcel", parcel)
	group.set_meta("marker_kind", kind)
	group.set_meta("marker_shape", "diamond" if kind == "pickup" else "pin")
	var label := _label(group, "PICK UP" if kind == "pickup" else "DELIVER",
		Vector3(0, 3.1, 0), 0.5)
	label.name = "MarkerLabel"
	label.no_depth_test = true  # readable like the beacon, through rooftops
	# Dark text, white halo: legible against pale walls and dark roofs alike.
	label.modulate = Color(0.1, 0.09, 0.07)
	label.outline_size = 18
	label.outline_modulate = Color(1, 1, 1, 0.95)
	group.set_meta("marker_label", label)
	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = Color(colour.r, colour.g, colour.b, 0.10)
	beacon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beacon_mat.no_depth_test = true
	var beacon := MeshInstance3D.new()
	if kind == "pickup":
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.34
		cyl.bottom_radius = 0.55
		cyl.height = 7.5
		cyl.radial_segments = 16
		beacon.mesh = cyl
	else:
		var column := BoxMesh.new()
		column.size = Vector3(0.72, 7.5, 0.72)
		beacon.mesh = column
	beacon.position = Vector3(0, 3.75, 0)
	beacon.material_override = beacon_mat
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.add_child(beacon)
	group.set_meta("beacon", beacon)
	group.set_meta("beacon_shape", "round" if kind == "pickup" else "square")
	group.set_meta("beacon_material", beacon_mat)
	group.set_meta("base_y", pos.y)
	return group


# --- the village -------------------------------------------------------------

func _ground(village: Node3D) -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(170, 170)
	ground.mesh = plane
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.42, 0.64, 0.34)
	ground_mat.albedo_texture = _get_noise_texture()
	ground_mat.uv1_scale = Vector3(34.0, 34.0, 34.0)
	ground_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	ground_mat.roughness = 1.0
	ground.material_override = ground_mat
	refs["ground_material"] = ground_mat
	village.add_child(ground)
	_collide_box(village, Vector3(170, 1, 170), Vector3(0, -0.5, 0))
	# Mown patches and meadow colour variation (deterministic scatter).
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	for i in 46:
		var x := rng.randf_range(-58.0, 58.0)
		var z := rng.randf_range(-58.0, 58.0)
		var shade := Color(0.38, 0.6, 0.3) if i % 2 == 0 else Color(0.48, 0.68, 0.36)
		var patch := _cyl(village, rng.randf_range(2.0, 5.0), 0.04, Vector3(x, 0.02, z), shade)
		patch.material_override = _foliage_material(shade)
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Hedge boundary: the playable village ends in greenery, not a kerb.
	var edge := 60.0
	for side in 4:
		var horizontal := side < 2
		var sign := 1.0 if side % 2 == 0 else -1.0
		var pos := Vector3(0, 0.9, sign * edge) if horizontal else Vector3(sign * edge, 0.9, 0)
		var size := Vector3(edge * 2.0, 1.8, 1.6) if horizontal else Vector3(1.6, 1.8, edge * 2.0)
		var hedge := _box(village, size, pos, Color(0.24, 0.44, 0.24), true)
		hedge.material_override = _foliage_material(Color(0.24, 0.44, 0.24))
	# Backdrop hills beyond the hedge.
	for i in 14:
		var angle := TAU * float(i) / 14.0 + 0.22
		var dist := 82.0 + float(i % 3) * 9.0
		var hill := _cone(village, 26.0 + float(i % 4) * 5.0, 17.0 + float(i % 3) * 6.0,
			Vector3(cos(angle) * dist, 6.0, sin(angle) * dist), Color(0.36, 0.55, 0.36))
		hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _foliage_material(base: Color) -> StandardMaterial3D:
	# One shared material per base colour so seasons can recolour every tree.
	for entry in _foliage_mats:
		if entry["base"] == base:
			return entry["material"]
	var m := StandardMaterial3D.new()
	m.albedo_color = base
	m.roughness = 0.95
	_foliage_mats.append({"base": base, "material": m})
	return m


func _paths(village: Node3D) -> void:
	var path_mat := StandardMaterial3D.new()
	path_mat.albedo_color = Color(0.76, 0.64, 0.45)
	path_mat.albedo_texture = _get_noise_texture()
	path_mat.uv1_scale = Vector3(7.0, 7.0, 7.0)
	path_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	path_mat.roughness = 1.0
	refs["path_material"] = path_mat
	var segments: Array = [
		# [size, position] — main street, cross lane, branches to every home.
		[Vector3(3.4, 0.06, 48), Vector3(0, 0.03, 4)],        # post office to green to south
		[Vector3(66, 0.06, 3.4), Vector3(3, 0.03, 10)],       # east-west lane
		[Vector3(3.4, 0.06, 30), Vector3(-26, 0.03, 6)],      # riverside path
		[Vector3(16, 0.06, 3.0), Vector3(-32, 0.03, 18)],     # to the bridge
		[Vector3(3.4, 0.06, 56), Vector3(36, 0.03, -8)],      # east lane: orchard + pond
		[Vector3(20, 0.06, 3.0), Vector3(26, 0.03, -32)],     # pond cottage lane
		[Vector3(3.0, 0.06, 14), Vector3(-18, 0.03, -12)],    # hill path approach
		[Vector3(14, 0.06, 3.0), Vector3(12, 0.03, 8)],       # garden shortcut lane
		[Vector3(3.0, 0.06, 18), Vector3(8, 0.03, 18)],       # hilltop cottage lane
		[Vector3(46, 0.06, 3.2), Vector3(-18, 0.03, -16)],     # west lane (#24)
		[Vector3(3.2, 0.06, 30), Vector3(-40, 0.03, -2)],      # westfield lane
		[Vector3(52, 0.06, 3.2), Vector3(24, 0.03, -36)],      # south lane
		[Vector3(3.2, 0.06, 44), Vector3(48, 0.03, -4)],       # east field lane
	]
	# Surface kinds for MUD-164: main streets are road, riverside/bridge
	# approaches are gravel, the rest are paths.
	var kinds := ["road", "road", "gravel", "gravel", "path", "path", "path", "path", "path", "path", "path", "path", "path"]
	var surface_segments: Array = []
	for i in segments.size():
		surface_segments.append({"size": segments[i][0], "pos": segments[i][1],
			"kind": kinds[i]})
	refs["surface_segments"] = surface_segments
	for seg in segments:
		var p := _box(village, seg[0], seg[1], Color(0.76, 0.64, 0.45))
		p.material_override = path_mat
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Village green: a mown circle with a signpost at its heart.
	var green := _cyl(village, 7.5, 0.07, Vector3(0, 0.035, 2), Color(0.5, 0.72, 0.38))
	green.material_override = _foliage_material(Color(0.5, 0.72, 0.38))
	green.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cyl(village, 0.09, 2.6, Vector3(2.6, 1.3, 2), Color(0.45, 0.34, 0.24))
	_collide_cylinder(village, 0.16, 2.6, Vector3(2.6, 1.3, 2))
	var sign1 := _box(village, Vector3(2.5, 0.4, 0.08), Vector3(2.6, 2.35, 2), Color(0.96, 0.93, 0.85))
	sign1.rotation.y = deg_to_rad(-18.0)
	_label(village, "Post Office", Vector3(2.6, 2.35, 2), 0.26, Color(0.25, 0.2, 0.16))
	var sign2 := _box(village, Vector3(2.5, 0.4, 0.08), Vector3(2.6, 1.9, 2), Color(0.96, 0.93, 0.85))
	sign2.rotation.y = deg_to_rad(24.0)
	_label(village, "Cottages", Vector3(2.6, 1.9, 2), 0.26, Color(0.25, 0.2, 0.16))
	# Benches and lamps around the green and lanes.
	for pos in [Vector3(-4.5, 0, -1), Vector3(4.5, 0, 5.5), Vector3(-14, 0, 12.5), Vector3(20, 0, 7.5)]:
		_bench(village, pos)
	for pos in [Vector3(-3, 0, -12), Vector3(3, 0, -2), Vector3(-3, 0, 8), Vector3(14, 0, 12),
			Vector3(-18, 0, 12), Vector3(24, 0, 8), Vector3(34, 0, -12), Vector3(-24, 0, 18)]:
		_lamp(village, pos)


func _bench(parent: Node3D, pos: Vector3) -> void:
	var b := Node3D.new()
	b.position = pos
	b.rotation.y = randf() * 0.6 - 0.3
	parent.add_child(b)
	_box(b, Vector3(1.9, 0.1, 0.55), Vector3(0, 0.48, 0), Color(0.55, 0.4, 0.27))
	_box(b, Vector3(1.9, 0.45, 0.09), Vector3(0, 0.85, -0.26), Color(0.55, 0.4, 0.27))
	for sx in [-0.8, 0.8]:
		_box(b, Vector3(0.12, 0.48, 0.5), Vector3(sx, 0.24, 0), Color(0.3, 0.3, 0.32))
	_collide_box(parent, Vector3(1.9, 0.9, 0.7), pos + Vector3(0, 0.45, 0))


func _lamp(parent: Node3D, pos: Vector3) -> void:
	_cyl(parent, 0.07, 3.1, pos + Vector3(0, 1.55, 0), Color(0.22, 0.26, 0.3))
	_collide_cylinder(parent, 0.14, 3.1, pos + Vector3(0, 1.55, 0))
	_cone(parent, 0.42, 0.4, pos + Vector3(0, 3.45, 0), Color(0.22, 0.26, 0.3))
	var globe := _sphere(parent, 0.27, pos + Vector3(0, 3.12, 0), Color(1.0, 0.88, 0.6), 1.0)
	globe.material_override = _lamp_globe_material()
	var light := OmniLight3D.new()
	light.position = pos + Vector3(0, 3.1, 0)
	light.light_color = Color(1.0, 0.82, 0.55)
	light.omni_range = 9.0
	light.light_energy = 0.0
	parent.add_child(light)
	_lamp_lights.append(light)


func _lamp_globe_material() -> StandardMaterial3D:
	if not refs.has("lamp_globe_material"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.9, 0.68)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.82, 0.5)
		m.emission_energy_multiplier = 0.15
		refs["lamp_globe_material"] = m
	return refs["lamp_globe_material"]


func _post_office(village: Node3D) -> void:
	_building(village, Vector3(0, 0, -18), Vector3(10, 5, 7),
		Color(0.92, 0.84, 0.66), Color(0.72, 0.24, 0.2), "POST OFFICE", 1.0, Color(0.72, 0.2, 0.18))
	# Front counter scene (#41): counter, parcel shelves, scales, queue rope.
	_box(village, Vector3(6.5, 1.05, 0.8), Vector3(0, 0.53, -13.2), Color(0.55, 0.4, 0.28))
	_box(village, Vector3(6.9, 0.12, 1.0), Vector3(0, 1.12, -13.2), Color(0.72, 0.56, 0.38))
	for sx in [-2.4, -0.8, 0.8, 2.4]:
		_box(village, Vector3(0.7, 0.5, 0.55), Vector3(sx, 1.45, -13.2), Color(0.78, 0.64, 0.42))
	_label(village, "PARCELS", Vector3(0, 2.15, -12.6), 0.34)
	refs["post_office_counter"] = Vector3(0, 1.1, -13.2)
	# Red post box and a stack of parcels by the door.
	_cyl(village, 0.42, 1.25, Vector3(3.4, 0.62, -13.6), Color(0.78, 0.16, 0.14))
	_sphere(village, 0.42, Vector3(3.4, 1.25, -13.6), Color(0.78, 0.16, 0.14), 0.55)
	_box(village, Vector3(0.55, 0.09, 0.1), Vector3(3.4, 1.02, -13.16), Color(0.2, 0.16, 0.14))
	_collide_cylinder(village, 0.45, 1.3, Vector3(3.4, 0.65, -13.6))
	for i in 3:
		var parcel := _box(village, Vector3(0.8, 0.6, 0.8),
			Vector3(-3.2 + float(i % 2) * 0.9, 0.3 + float(i / 2) * 0.62, -13.7),
			Color(0.78, 0.6, 0.38))
		parcel.rotation.y = float(i) * 0.35
	var marker := _marker(village, Vector3(0, 0, -12.6), Color(1.0, 0.78, 0.25), "pickup")
	marker.name = "PickupMarker"
	refs["pickup_point"] = Vector3(0, 0, -12.6)
	refs["pickup_marker"] = marker


func _shop(village: Node3D) -> void:
	_building(village, Vector3(-14, 0, -6), Vector3(7, 4, 6),
		Color(0.94, 0.88, 0.72), Color(0.3, 0.45, 0.62), "VILLAGE SHOP", 1.0, Color(0.3, 0.45, 0.62))
	# Striped awning and crates of produce.
	for i in 6:
		var stripe := _box(village, Vector3(0.95, 0.08, 1.6),
			Vector3(-16.4 + float(i) * 0.96, 2.75, -2.2),
			Color(0.85, 0.35, 0.3) if i % 2 == 0 else Color(0.97, 0.94, 0.88))
		stripe.rotation.x = deg_to_rad(18.0)
	for i in 3:
		_box(village, Vector3(0.85, 0.5, 0.85), Vector3(-16.6 + float(i) * 1.05, 0.25, -2.1),
			Color(0.62, 0.47, 0.3))
		for j in 4:
			_sphere(village, 0.15, Vector3(-16.85 + float(i) * 1.05 + float(j % 2) * 0.45,
				0.58, -2.3 + float(j / 2) * 0.4),
				[Color(0.9, 0.3, 0.25), Color(0.95, 0.6, 0.2), Color(0.55, 0.75, 0.3)][i])


func _homes(village: Node3D) -> void:
	var homes: Array = [
		# id, position, wall, roof, sign
		["rose_cottage", Vector3(-20, 0, 10), Color(0.96, 0.88, 0.76), Color(0.62, 0.36, 0.3), "ROSE COTTAGE"],
		["brook_cottage", Vector3(18, 0, 12), Color(0.84, 0.9, 0.94), Color(0.4, 0.48, 0.58), "BROOK COTTAGE"],
		["hilltop_cottage", Vector3(8, 0, 26), Color(0.94, 0.8, 0.72), Color(0.55, 0.38, 0.26), "HILLTOP COTTAGE"],
		["orchard_cottage", Vector3(36, 0, 16), Color(0.9, 0.92, 0.78), Color(0.45, 0.55, 0.32), "ORCHARD COTTAGE"],
		["pond_cottage", Vector3(36, 0, -32), Color(0.88, 0.86, 0.94), Color(0.42, 0.4, 0.6), "POND COTTAGE"],
		# New addresses (#10) incl. the west lane area (#24); placeholder
		# resident names pending Humza's roster approval (MUD-201).
		["willow_cottage", Vector3(-36, 0, 10), Color(0.9, 0.94, 0.82), Color(0.35, 0.5, 0.35), "WILLOW COTTAGE"],
		["lantern_house", Vector3(-12, 0, 22), Color(0.96, 0.9, 0.78), Color(0.6, 0.42, 0.25), "LANTERN HOUSE"],
		["bramble_cottage", Vector3(26, 0, 24), Color(0.92, 0.84, 0.88), Color(0.45, 0.35, 0.5), "BRAMBLE COTTAGE"],
		["millers_rest", Vector3(48, 0, 10), Color(0.88, 0.82, 0.72), Color(0.5, 0.38, 0.28), "MILLER'S REST"],
		["foxglove_cottage", Vector3(48, 0, -18), Color(0.94, 0.86, 0.9), Color(0.55, 0.4, 0.55), "FOXGLOVE COTTAGE"],
		["harbour_view", Vector3(14, 0, -36), Color(0.84, 0.9, 0.92), Color(0.35, 0.45, 0.6), "HARBOUR VIEW"],
		["stonebridge_house", Vector3(-44, 0, 28), Color(0.86, 0.84, 0.8), Color(0.48, 0.46, 0.42), "STONEBRIDGE HOUSE"],
		["westfield_cottage", Vector3(-40, 0, -16), Color(0.92, 0.9, 0.8), Color(0.58, 0.4, 0.3), "WESTFIELD COTTAGE"],
	]
	var delivery_points: Dictionary = {}
	var markers: Dictionary = {}
	var variant_sizes: Array = [Vector3(6, 4, 5), Vector3(5.2, 3.6, 4.6),
		Vector3(6.8, 4.4, 5.4), Vector3(5.6, 4.8, 4.8)]
	var door_colours: Array = [Color(0.45, 0.28, 0.18), Color(0.25, 0.45, 0.4),
		Color(0.65, 0.3, 0.3), Color(0.3, 0.35, 0.6), Color(0.85, 0.6, 0.2)]
	for hi in homes.size():
		var home: Array = homes[hi]
		var pos: Vector3 = home[1]
		_building(village, pos, variant_sizes[hi % variant_sizes.size()],
			home[2], home[3], home[4], -1.0, door_colours[hi % door_colours.size()])
		# Post box by every door (#10): red box on a post, readable from bike.
		_cyl(village, 0.07, 0.9, pos + Vector3(2.2, 0.45, -3.4), Color(0.4, 0.3, 0.2))
		_box(village, Vector3(0.55, 0.7, 0.4), pos + Vector3(2.2, 1.15, -3.4),
			Color(0.78, 0.22, 0.2), true)
		var door := pos + Vector3(0, 0, -3.6)
		delivery_points[home[0]] = door
		markers[home[0]] = _marker(village, door, Color(0.45, 0.95, 0.55), "deliver")
		# Front garden: low hedge, gate posts, flowers.
		for sx in [-2.6, 2.6]:
			var hedge := _box(village, Vector3(2.6, 0.75, 0.7), pos + Vector3(sx, 0.38, -4.6),
				Color(0.3, 0.52, 0.3), true)
			hedge.material_override = _foliage_material(Color(0.3, 0.52, 0.3))
		for i in 5:
			var flower := _sphere(village, 0.17, pos + Vector3(-2.4 + float(i) * 1.2, 0.3, -3.9),
				[Color(0.92, 0.45, 0.55), Color(0.96, 0.8, 0.35), Color(0.9, 0.9, 0.95)][i % 3])
			_flowers.append(flower)
	refs["delivery_points"] = delivery_points
	refs["parcel_markers"] = markers


func _farm(village: Node3D) -> void:
	_building(village, Vector3(28, 0, -16), Vector3(8, 5, 6),
		Color(0.72, 0.34, 0.28), Color(0.45, 0.34, 0.24), "VALLEY FARM", 1.0, Color(0.5, 0.3, 0.2))
	# Crop field with rows.
	var field := _box(village, Vector3(15, 0.08, 11), Vector3(28, 0.04, -4), Color(0.55, 0.42, 0.28))
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for row in 6:
		for i in 9:
			var crop := _cone(village, 0.32, 0.75,
				Vector3(21.8 + float(i) * 1.55, 0.42, -8.2 + float(row) * 1.65), Color(0.45, 0.68, 0.3))
			crop.material_override = _foliage_material(Color(0.45, 0.68, 0.3))
	# Hay bales and a sheep paddock.
	for pos in [Vector3(14.5, 0.65, -17), Vector3(33.5, 0.65, -9)]:
		var bale := _cyl(village, 0.65, 1.1, pos, Color(0.88, 0.74, 0.4))
		bale.rotation.z = PI / 2.0
		_collide_cylinder(village, 0.7, 1.2, Vector3(pos.x, 0.6, pos.z))
	_fence_run(village, Vector3(12, 0, -20), Vector3(12, 0, -12))
	_fence_run(village, Vector3(12, 0, -20), Vector3(18.5, 0, -20))
	for pos in [Vector3(14, 0, -18), Vector3(16.5, 0, -15.5), Vector3(13.5, 0, -13.5), Vector3(17, 0, -18.5)]:
		_sheep(village, pos)


func _sheep(parent: Node3D, pos: Vector3) -> void:
	var s := Node3D.new()
	s.position = pos
	s.rotation.y = randf() * TAU
	parent.add_child(s)
	_sphere(s, 0.55, Vector3(0, 0.72, 0), Color(0.95, 0.93, 0.88), 0.85)
	_sphere(s, 0.42, Vector3(0.25, 0.95, 0.15), Color(0.97, 0.95, 0.9), 0.8)
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 0.82, -0.48)
	s.add_child(head)
	_sphere(head, 0.24, Vector3(0, -0.04, -0.16), Color(0.3, 0.27, 0.26), 0.9)
	for sx in [-0.24, 0.24]:
		var ear := _sphere(head, 0.11, Vector3(sx, 0.08, -0.08), Color(0.36, 0.32, 0.3), 0.55)
		ear.scale.x = 1.5
	for lx in [-0.28, 0.28]:
		for lz in [-0.32, 0.32]:
			_cyl(s, 0.06, 0.5, Vector3(lx, 0.25, lz), Color(0.3, 0.27, 0.26))
	_sheep_anim.append({"node": s, "head": head, "home": pos,
		"phase": randf() * TAU, "base_yaw": s.rotation.y})


func _fence_run(parent: Node3D, from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	var posts := int(length / 1.8) + 1
	for i in posts + 1:
		var p := from.lerp(to, float(i) / float(posts))
		_box(parent, Vector3(0.14, 1.05, 0.14), p + Vector3(0, 0.52, 0), Color(0.52, 0.4, 0.28))
	for rail_y in [0.42, 0.82]:
		_tube(parent, from + Vector3(0, rail_y, 0), to + Vector3(0, rail_y, 0), 0.055, Color(0.58, 0.45, 0.32))
	# Low fence: solid enough that you ride around, not through.
	var mid := (from + to) * 0.5
	var size := Vector3(maxf(absf(to.x - from.x), 0.3), 1.0, maxf(absf(to.z - from.z), 0.3))
	_collide_box(parent, size, mid + Vector3(0, 0.5, 0))


func _hill(village: Node3D) -> void:
	# Rideable ramp up to a summit plateau with a bench and a flag.
	# Positive X tilt puts the south end (toward the village, +Z) on the ground.
	var ramp_size := Vector3(16.0, 0.3, 24.0)
	var tilt_deg := 11.0
	var tilt := deg_to_rad(tilt_deg)
	var half_z := ramp_size.z * 0.5
	var half_y := ramp_size.y * 0.5
	var south_top_y := half_y * cos(tilt) - half_z * sin(tilt)
	var center_y := 0.02 - south_top_y
	var ramp := StaticBody3D.new()
	ramp.name = "HillRamp"
	ramp.position = Vector3(-18.0, center_y, -30.0)
	ramp.rotation_degrees = Vector3(tilt_deg, 0.0, 0.0)
	village.add_child(ramp)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = ramp_size
	mesh.mesh = box
	mesh.material_override = _foliage_material(Color(0.46, 0.64, 0.36))
	ramp.add_child(mesh)
	var shape_node := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = ramp_size
	shape_node.shape = box_shape
	ramp.add_child(shape_node)
	var stripe := MeshInstance3D.new()
	var stripe_mesh := BoxMesh.new()
	stripe_mesh.size = Vector3(3.2, 0.06, ramp_size.z - 0.4)
	stripe.mesh = stripe_mesh
	stripe.position = Vector3(0.0, half_y + 0.03, 0.0)
	stripe.material_override = _mat(Color(0.72, 0.6, 0.42))
	ramp.add_child(stripe)
	# Summit plateau level with the ramp top (y ≈ 4.7), so you can stop,
	# turn round and ride back down instead of falling off the back.
	var top_y := center_y + half_z * sin(tilt) + half_y * cos(tilt)
	_box(village, Vector3(18, top_y, 13), Vector3(-18, top_y / 2.0 - 0.05, -48),
		Color(0.46, 0.64, 0.36), true).material_override = _foliage_material(Color(0.46, 0.64, 0.36))
	# Grassy shoulders either side of the ramp.
	for sx in [-29.0, -7.0]:
		var shoulder := _cone(village, 11.0, 6.5, Vector3(sx, 1.6, -34), Color(0.42, 0.6, 0.34))
		shoulder.material_override = _foliage_material(Color(0.42, 0.6, 0.34))
	# Summit: bench, flag, sign, a lone tree.
	_bench(village, Vector3(-21, top_y, -47))
	_cyl(village, 0.06, 3.4, Vector3(-15, top_y + 1.7, -47), Color(0.9, 0.9, 0.88))
	var flag := _box(village, Vector3(1.5, 0.85, 0.06), Vector3(-14.2, top_y + 2.95, -47),
		Color(0.78, 0.2, 0.2))
	flag.rotation.y = deg_to_rad(12.0)
	flag.set_meta("base_rotation", flag.rotation)
	flag.set_meta("phase", 0.7)
	_flutter.append(flag)
	_label(village, "Summit — best view in the valley", Vector3(-18, top_y + 2.4, -44), 0.42)
	_tree(village, Vector3(-24.5, top_y, -50), 1.15, Color(0.3, 0.55, 0.32))
	var hill_centre := Vector3(-18.0, 0.0, -30.0)
	refs["hill_centre"] = hill_centre
	# Winter slows you anywhere on the slope, including the high corners
	# (e89277c). A fixed 14 m circle missed those corners (~15 m out), so
	# measure the furthest ramp corner and cover it.
	var furthest := 0.0
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var local := Vector3(sx * ramp_size.x, sy * ramp_size.y, sz * ramp_size.z) * 0.5
				furthest = maxf(furthest, ramp.to_global(local).distance_to(hill_centre))
	refs["hill_radius"] = furthest + 1.0


func _water_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, specular_schlick_ggx;
uniform vec4 base_color : source_color = vec4(0.28, 0.55, 0.82, 0.92);
uniform vec4 sparkle_color : source_color = vec4(0.82, 0.94, 1.0, 1.0);
uniform float frozen = 0.0;
void vertex() {
	float wave = sin(VERTEX.x * 1.7 + TIME * 1.35) + cos(VERTEX.z * 1.35 - TIME * 1.1);
	VERTEX.y += wave * 0.018 * (1.0 - frozen);
}
void fragment() {
	vec2 flow = UV * vec2(7.0, 22.0);
	float ripple = sin(flow.x * 6.2831 + TIME * 1.7) * sin(flow.y * 3.1415 - TIME * 1.25);
	float sparkle = smoothstep(0.72, 0.98, ripple) * (1.0 - frozen);
	vec3 colour = mix(base_color.rgb, sparkle_color.rgb, sparkle * 0.38);
	ALBEDO = colour;
	ALPHA = base_color.a;
	ROUGHNESS = mix(0.16, 0.42, frozen);
	SPECULAR = mix(0.72, 0.38, frozen);
	NORMAL_MAP = vec3(0.5 + ripple * 0.035 * (1.0 - frozen), 0.5, 1.0);
}
"""
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("base_color", Color(0.28, 0.55, 0.82, 0.92))
	m.set_shader_parameter("frozen", 0.0)
	return m


func _river_and_pond(village: Node3D) -> void:
	# River along the west side, with sandy banks and a wooden bridge.
	var river_mat := _water_material()
	refs["river_material"] = river_mat
	var river := _box(village, Vector3(6.5, 0.12, 92), Vector3(-32, 0.06, -4), Color(0.28, 0.55, 0.82))
	river.material_override = river_mat
	river.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for bank_x in [-36.0, -28.0]:
		var bank := _box(village, Vector3(1.6, 0.1, 92), Vector3(bank_x, 0.05, -4), Color(0.82, 0.74, 0.55))
		bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# River collision in two runs, leaving a gap where the bridge crosses (z 15.5..20.5).
	_collide_box(village, Vector3(6.5, 2.2, 62), Vector3(-32, 1.0, -15.5))
	_collide_box(village, Vector3(6.5, 2.2, 24), Vector3(-32, 1.0, 32.5))
	# Bridge: gently arched planks + rails. Deck collision is three shallow
	# ramps so the bike rolls over instead of stepping.
	for i in 9:
		var t := float(i) / 8.0
		var x := lerpf(-37.5, -26.5, t)
		var y := 0.28 + sin(t * PI) * 0.55
		var plank := _box(village, Vector3(1.45, 0.16, 4.4), Vector3(x, y, 18), Color(0.6, 0.46, 0.32))
		plank.rotation.z = cos(t * PI) * 0.24
	for rz in [15.95, 20.05]:
		for i in 5:
			var t := float(i) / 4.0
			_cyl(village, 0.07, 1.0, Vector3(lerpf(-37.2, -26.8, t), 0.75 + sin(t * PI) * 0.55, rz),
				Color(0.52, 0.4, 0.28))
		_tube(village, Vector3(-37.2, 1.35, rz), Vector3(-32, 1.95, rz), 0.06, Color(0.58, 0.45, 0.32))
		_tube(village, Vector3(-32, 1.95, rz), Vector3(-26.8, 1.35, rz), 0.06, Color(0.58, 0.45, 0.32))
		_collide_box(village, Vector3(11.5, 1.1, 0.25), Vector3(-32, 0.9, rz))
	var deck_west := _collide_box(village, Vector3(5.8, 0.3, 4.4), Vector3(-34.8, 0.32, 18))
	deck_west.rotation.z = deg_to_rad(9.0)
	var deck_east := _collide_box(village, Vector3(5.8, 0.3, 4.4), Vector3(-29.2, 0.32, 18))
	deck_east.rotation.z = deg_to_rad(-9.0)
	_label(village, "Brook Bridge", Vector3(-32, 3.1, 18), 0.42)
	# West meadow picnic spot across the bridge.
	_tree(village, Vector3(-44, 0, 14), 1.3, Color(0.32, 0.56, 0.3))
	_bench(village, Vector3(-43, 0, 19))
	_box(village, Vector3(2.6, 0.08, 2.6), Vector3(-41, 0.06, 17), Color(0.85, 0.4, 0.38))
	# Spring flood water over the low riverside path (hidden unless spring).
	var flood := _box(village, Vector3(4.2, 0.45, 26), Vector3(-26, 0.22, 6),
		Color(0.3, 0.55, 0.85), false, 0.72)
	flood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	refs["flood_water"] = flood
	refs["flood_blocker"] = _collide_box(village, Vector3(4.2, 2.5, 26), Vector3(-26, 1.0, 6))
	# Reeds along the banks.
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for i in 26:
		var side := -28.6 if i % 2 == 0 else -35.4
		var reed := _cone(village, 0.16, rng.randf_range(0.9, 1.5),
			Vector3(side + rng.randf_range(-0.4, 0.4), 0.55, rng.randf_range(-38.0, 34.0)),
			Color(0.4, 0.62, 0.36))
		reed.material_override = _foliage_material(Color(0.4, 0.62, 0.36))
	# Pond in the north-east with a little dock.
	var pond := _cyl(village, 7.0, 0.14, Vector3(24, 0.07, -24), Color(0.28, 0.55, 0.82))
	pond.material_override = river_mat
	pond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rim := _cyl(village, 7.7, 0.09, Vector3(24, 0.045, -24), Color(0.82, 0.74, 0.55))
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 5:
		_box(village, Vector3(1.15, 0.14, 0.95), Vector3(29.6 - float(i) * 1.05, 0.32, -20.5),
			Color(0.6, 0.46, 0.32))
	_collide_box(village, Vector3(5.6, 0.3, 1.1), Vector3(27.5, 0.2, -20.5))
	for pos in [Vector3(21, 0.16, -27), Vector3(26.5, 0.16, -22), Vector3(23, 0.16, -20.5)]:
		var lily := _cyl(village, 0.55, 0.06, pos, Color(0.35, 0.62, 0.38))
		lily.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sphere(village, 0.16, pos + Vector3(0.2, 0.14, 0), Color(0.95, 0.65, 0.75))
	_label(village, "Mill Pond", Vector3(24, 2.3, -24), 0.45)
	var ice := _cyl(village, 7.0, 0.2, Vector3(24, 0.16, -24), Color(0.86, 0.93, 0.98))
	var ice_mat := StandardMaterial3D.new()
	ice_mat.albedo_color = Color(0.86, 0.93, 0.98)
	ice_mat.albedo_texture = _get_noise_texture()
	ice_mat.uv1_scale = Vector3(5.0, 5.0, 5.0)
	ice_mat.roughness = 0.28
	ice_mat.metallic = 0.08
	ice_mat.emission_enabled = true
	ice_mat.emission = Color(0.65, 0.82, 0.95)
	ice_mat.emission_energy_multiplier = 0.08
	ice.material_override = ice_mat
	ice.visible = false
	refs["ice"] = ice
	refs["pond_blocker"] = _collide_cylinder(village, 7.1, 2.5, Vector3(24, 1.0, -24))
	refs["pond_centre"] = Vector3(24, 0, -24)


func _garden_gate(village: Node3D) -> void:
	# Hedge row with a gap; Mabel's gate fills it until trust opens it.
	for seg in [[-2.0, 6.0], [10.0, 20.0]]:
		var length: float = seg[1] - seg[0]
		var hedge := _box(village, Vector3(1.1, 1.7, length),
			Vector3(12, 0.85, (seg[0] + seg[1]) / 2.0), Color(0.28, 0.5, 0.3), true)
		hedge.material_override = _foliage_material(Color(0.28, 0.5, 0.3))
	# Roses in the hedge.
	for i in 14:
		var z := -1.0 + float(i) * 1.5
		if z > 5.4 and z < 10.6:
			continue
		var rose := _sphere(village, 0.17, Vector3(11.4, 1.15 + float(i % 3) * 0.25, z),
			Color(0.88, 0.35, 0.45))
		_flowers.append(rose)
	for gz in [6.0, 10.0]:
		_box(village, Vector3(0.32, 2.0, 0.32), Vector3(12, 1.0, gz), Color(0.5, 0.38, 0.27), true)
		_sphere(village, 0.24, Vector3(12, 2.1, gz), Color(0.62, 0.58, 0.52))
	var pivot := Node3D.new()
	pivot.name = "GardenGate"
	pivot.position = Vector3(12, 0, 6.0)
	village.add_child(pivot)
	for i in 5:
		_box(pivot, Vector3(0.09, 1.5, 0.34), Vector3(0, 0.85, 0.45 + float(i) * 0.78),
			Color(0.96, 0.94, 0.9))
	_box(pivot, Vector3(0.07, 0.22, 3.9), Vector3(0, 1.35, 2.0), Color(0.96, 0.94, 0.9))
	_box(pivot, Vector3(0.07, 0.22, 3.9), Vector3(0, 0.45, 2.0), Color(0.96, 0.94, 0.9))
	_label(village, "Mabel's Garden Gate", Vector3(12, 2.7, 8), 0.4)
	refs["garden_gate"] = pivot
	refs["garden_blocker"] = _collide_box(village, Vector3(0.5, 2.2, 4.0), Vector3(12, 1.1, 8))


func _person(parent: Node3D, pos: Vector3, outfit: Color, hair: Color,
		skin: Color, hat: String) -> Node3D:
	var p := Node3D.new()
	p.position = pos
	parent.add_child(p)
	for sx in [-0.14, 0.14]:
		_cyl(p, 0.09, 0.62, Vector3(sx, 0.31, 0), Color(0.32, 0.3, 0.38))
		_box(p, Vector3(0.16, 0.09, 0.3), Vector3(sx, 0.045, -0.05), Color(0.25, 0.2, 0.18))
	var body := _cyl(p, 0.3, 0.78, Vector3(0, 1.0, 0), outfit)
	body.name = "Body"
	body.scale.z = 0.78
	# Shoulder pivots make breathing and waving read as animation, not sliding.
	for side in [-1.0, 1.0]:
		var shoulder := Node3D.new()
		shoulder.name = "ArmL" if side < 0.0 else "ArmR"
		shoulder.position = Vector3(side * 0.34, 1.3, 0)
		shoulder.rotation.z = side * 0.18
		p.add_child(shoulder)
		_cyl(shoulder, 0.08, 0.62, Vector3(side * 0.06, -0.3, 0), outfit)
		_sphere(shoulder, 0.09, Vector3(side * 0.11, -0.62, 0), skin)
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 1.66, 0)
	p.add_child(head)
	_sphere(head, 0.27, Vector3.ZERO, skin)
	for sx in [-0.1, 0.1]:
		_sphere(head, 0.035, Vector3(sx, 0.04, -0.24), Color(0.15, 0.12, 0.1))
	_sphere(head, 0.045, Vector3(0, -0.08, -0.26), skin.darkened(0.08))
	match hat:
		"bun":
			_sphere(head, 0.29, Vector3(0, 0.12, 0.05), hair, 0.72)
			_sphere(head, 0.15, Vector3(0, 0.29, 0.14), hair)
		"flatcap":
			var cap := _cyl(head, 0.3, 0.11, Vector3(0, 0.22, 0), hair)
			cap.scale.z = 0.9
			_box(head, Vector3(0.34, 0.05, 0.3), Vector3(0, 0.18, -0.32), hair)
		"bobble":
			_sphere(head, 0.3, Vector3(0, 0.14, 0.03), hair, 0.78)
			_sphere(head, 0.12, Vector3(0, 0.42, 0), Color(0.95, 0.9, 0.85))
		"cap":
			var cap2 := _cyl(head, 0.29, 0.14, Vector3(0, 0.2, 0), outfit.darkened(0.15))
			cap2.scale.z = 0.92
			_box(head, Vector3(0.36, 0.04, 0.34), Vector3(0, 0.15, -0.36), outfit.darkened(0.15))
		"ponytail":
			_sphere(head, 0.29, Vector3(0, 0.13, 0.05), hair, 0.75)
			_cyl(head, 0.09, 0.55, Vector3(0, -0.05, 0.3), hair)
		"scarf":
			_sphere(head, 0.3, Vector3(0, 0.14, 0.04), hair, 0.78)
			var scarf := _cyl(p, 0.24, 0.2, Vector3(0, 1.42, 0), Color(0.92, 0.62, 0.25))
			scarf.scale.z = 0.85
	return p


func _people(village: Node3D) -> void:
	var npcs: Dictionary = {}
	var cast: Array = [
		["mabel", "Mabel", Vector3(-4, 0, 2), Color(0.62, 0.38, 0.58), Color(0.82, 0.8, 0.78),
			Color(0.95, 0.8, 0.65), "bun"],
		["tom", "Old Tom", Vector3(20.5, 0, -11), Color(0.42, 0.5, 0.36), Color(0.45, 0.4, 0.34),
			Color(0.9, 0.72, 0.58), "flatcap"],
		["priya", "Priya", Vector3(-11.5, 0, -1.5), Color(0.85, 0.45, 0.3), Color(0.2, 0.14, 0.12),
			Color(0.72, 0.5, 0.38), "scarf"],
		# New residents (#12), placeholder names pending MUD-201 approval.
		["ada", "Ada", Vector3(-34, 0, 5), Color(0.35, 0.6, 0.45), Color(0.55, 0.35, 0.2), Color(0.9, 0.72, 0.58), "bobble"],
		["felix", "Felix", Vector3(-10, 0, 17), Color(0.85, 0.65, 0.25), Color(0.25, 0.2, 0.18), Color(0.95, 0.8, 0.65), "cap"],
		["noor", "Noor", Vector3(24, 0, 19), Color(0.55, 0.4, 0.7), Color(0.15, 0.12, 0.1), Color(0.72, 0.5, 0.38), "scarf"],
		["stan", "Stan", Vector3(46, 0, 5), Color(0.5, 0.45, 0.4), Color(0.7, 0.68, 0.65), Color(0.9, 0.72, 0.58), "flatcap"],
		["ivy", "Ivy", Vector3(46, 0, -23), Color(0.75, 0.4, 0.55), Color(0.65, 0.3, 0.15), Color(0.95, 0.8, 0.65), "ponytail"],
		["moss", "Moss", Vector3(12, 0, -31), Color(0.3, 0.5, 0.55), Color(0.3, 0.25, 0.2), Color(0.6, 0.42, 0.3), "bobble"],
		["ruth", "Ruth", Vector3(-42, 0, 23), Color(0.7, 0.35, 0.35), Color(0.85, 0.83, 0.8), Color(0.9, 0.72, 0.58), "bun"],
		["emrys", "Emrys", Vector3(-38, 0, -11), Color(0.4, 0.45, 0.65), Color(0.2, 0.16, 0.14), Color(0.72, 0.5, 0.38), "cap"],
		# Household representatives (#269): dialogue/schedules already in
		# data under these person_ids; household names only, first names
		# pending MUD-201. Spots follow the other residents: in front of
		# Brook Cottage (18, 12) and Pond Cottage (36, -32).
		["hartleys", "the Hartleys", Vector3(16, 0, 7), Color(0.3, 0.55, 0.6),
			Color(0.35, 0.25, 0.18), Color(0.9, 0.72, 0.58), "flatcap"],
		["wrens", "the Wrens", Vector3(34, 0, -27), Color(0.45, 0.62, 0.38),
			Color(0.5, 0.32, 0.2), Color(0.95, 0.8, 0.65), "ponytail"],
	]
	for entry in cast:
		var node := _person(village, entry[2], entry[3], entry[4], entry[5], entry[6])
		node.name = entry[1]
		_label(node, entry[1], Vector3(0, 2.35, 0), 0.4)
		var body := _collide_cylinder(village, 0.42, 1.8, entry[2] + Vector3(0, 0.9, 0))
		npcs[entry[0]] = {"node": node, "body": body, "position": entry[2],
			"home": entry[2], "name": entry[1], "phase": randf() * TAU,
			"wave_timer": 0.0}
	refs["npcs"] = npcs
	refs["npc_position"] = Vector3(-4, 0, 2)


func _tree(parent: Node3D, pos: Vector3, scale_factor: float, foliage: Color) -> void:
	var t := Node3D.new()
	t.position = pos
	t.scale = Vector3.ONE * scale_factor
	t.rotation.y = randf() * TAU
	parent.add_child(t)
	_cyl(t, 0.22, 1.9, Vector3(0, 0.95, 0), Color(0.48, 0.36, 0.26))
	_tube(t, Vector3(0, 1.6, 0), Vector3(0.7, 2.5, 0.2), 0.1, Color(0.48, 0.36, 0.26))
	_tube(t, Vector3(0, 1.8, 0), Vector3(-0.65, 2.7, -0.15), 0.09, Color(0.48, 0.36, 0.26))
	var mat := _foliage_material(foliage)
	var canopy := Node3D.new()
	canopy.name = "Canopy"
	canopy.position = Vector3(0, 2.25, 0)
	t.add_child(canopy)
	for blob in [[0.0, 1.05, 0.0, 1.55], [0.95, 0.45, 0.3, 1.05], [-0.9, 0.6, -0.25, 1.1],
			[0.15, 1.9, -0.1, 1.1]]:
		var s := _sphere(canopy, blob[3], Vector3(blob[0], blob[1], blob[2]), foliage, 0.88)
		s.material_override = mat
	_canopies.append({"node": canopy, "phase": randf() * TAU, "strength": scale_factor})
	_collide_cylinder(parent, 0.34 * scale_factor, 2.2, pos + Vector3(0, 1.1, 0))


func _pine(parent: Node3D, pos: Vector3, scale_factor: float) -> void:
	var t := Node3D.new()
	t.position = pos
	t.scale = Vector3.ONE * scale_factor
	parent.add_child(t)
	_cyl(t, 0.18, 1.2, Vector3(0, 0.6, 0), Color(0.42, 0.32, 0.24))
	var mat := _foliage_material(Color(0.22, 0.46, 0.3))
	var canopy := Node3D.new()
	canopy.name = "Canopy"
	canopy.position = Vector3(0, 1.05, 0)
	t.add_child(canopy)
	for i in 3:
		var cone := _cone(canopy, 1.5 - float(i) * 0.38, 1.9,
			Vector3(0, 0.65 + float(i) * 1.05, 0), Color(0.22, 0.46, 0.3))
		cone.material_override = mat
	_canopies.append({"node": canopy, "phase": randf() * TAU, "strength": scale_factor * 0.55})
	_collide_cylinder(parent, 0.3 * scale_factor, 2.0, pos + Vector3(0, 1.0, 0))


func _nature(village: Node3D) -> void:
	var greens: Array = [Color(0.3, 0.56, 0.3), Color(0.36, 0.62, 0.32), Color(0.26, 0.5, 0.34)]
	var tree_spots: Array = [
		Vector3(-8, 0, -14), Vector3(8, 0, -13), Vector3(-9, 0, 6), Vector3(6, 0, 14),
		Vector3(-15, 0, 16), Vector3(-24, 0, 4), Vector3(-13, 0, -18), Vector3(14, 0, -8),
		Vector3(22, 0, 4), Vector3(14, 0, 20), Vector3(-6, 0, 24), Vector3(-16, 0, 30),
		Vector3(2, 0, 34), Vector3(18, 0, 30), Vector3(30, 0, 24), Vector3(42, 0, 8),
		Vector3(44, 0, -20), Vector3(42, 0, -38), Vector3(30, 0, -40), Vector3(12, 0, -34),
		Vector3(-4, 0, -30), Vector3(-38, 0, -8), Vector3(-42, 0, 28), Vector3(-20, 0, 38),
		Vector3(8, 0, 44), Vector3(34, 0, 38), Vector3(-34, 0, 44), Vector3(48, 0, 26),
		Vector3(-48, 0, -24), Vector3(50, 0, -6),
	]
	for i in tree_spots.size():
		_tree(village, tree_spots[i], 0.9 + float(i % 4) * 0.16, greens[i % greens.size()])
	for pos in [Vector3(-10, 0, -26), Vector3(4, 0, -38), Vector3(46, 0, -30), Vector3(-44, 0, -34),
			Vector3(16, 0, -44), Vector3(-52, 0, 8), Vector3(52, 0, 40)]:
		_pine(village, pos, 1.15)
	# Orchard rows beside Orchard Cottage — Priya's jam jars explained.
	for row in 3:
		for i in 4:
			_tree(village, Vector3(41.5 + float(row) * 3.4, 0, 20.0 + float(i) * 3.6), 0.72,
				Color(0.4, 0.64, 0.32))
	# Bushes, rocks and flower drifts.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in 34:
		var pos := Vector3(rng.randf_range(-54.0, 54.0), 0, rng.randf_range(-54.0, 54.0))
		if absf(pos.x) < 4.0 or absf(pos.z - 10.0) < 3.0:
			continue
		var bush := _sphere(village, rng.randf_range(0.5, 0.95), pos + Vector3(0, 0.42, 0),
			greens[i % greens.size()], 0.72)
		bush.material_override = _foliage_material(greens[i % greens.size()])
		_canopies.append({"node": bush, "phase": randf() * TAU, "strength": 0.35})
	for i in 16:
		var pos := Vector3(rng.randf_range(-54.0, 54.0), 0, rng.randf_range(-54.0, 54.0))
		_sphere(village, rng.randf_range(0.35, 0.8), pos + Vector3(0, 0.22, 0),
			Color(0.6, 0.6, 0.58), 0.62)
	for i in 70:
		var pos := Vector3(rng.randf_range(-50.0, 50.0), 0, rng.randf_range(-50.0, 50.0))
		if absf(pos.x) < 2.6 or absf(pos.z - 10.0) < 2.4:
			continue
		var flower := _sphere(village, 0.15, pos + Vector3(0, 0.24, 0),
			[Color(0.94, 0.55, 0.6), Color(0.97, 0.85, 0.4), Color(0.92, 0.92, 0.96),
			Color(0.75, 0.6, 0.92)][i % 4])
		_flowers.append(flower)


func _clouds_make(village: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in 9:
		var cloud := Node3D.new()
		cloud.position = Vector3(rng.randf_range(-70.0, 70.0), rng.randf_range(30.0, 42.0),
			rng.randf_range(-70.0, 70.0))
		cloud.set_meta("base_y", cloud.position.y)
		cloud.set_meta("phase", rng.randf() * TAU)
		cloud.set_meta("speed", rng.randf_range(0.32, 0.72))
		village.add_child(cloud)
		for j in 4:
			var puff := _sphere(cloud, rng.randf_range(2.2, 4.2),
				Vector3(float(j) * 3.0 - 4.5, rng.randf_range(-0.4, 0.5), rng.randf_range(-1.2, 1.2)),
				Color(1, 1, 1), 0.52, 0.92)
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_clouds.append(cloud)


# --- extra detail & atmosphere -------------------------------------------------

func _details(village: Node3D) -> void:
	# Gentle bump lips (MUD-165): low dirt wedges you can hop off at speed.
	# Visual only — the hop itself is a trigger in Main, so landing can
	# never wedge you against the lip.
	var bump_spots: Array = [Vector3(-18, 0, -13), Vector3(8, 0, 8), Vector3(20, 0, 10)]
	refs["bump_spots"] = bump_spots
	for spot in bump_spots:
		var lip := _box(village, Vector3(2.6, 0.22, 1.1), spot + Vector3(0, 0.08, 0),
			Color(0.62, 0.5, 0.34))
		lip.rotation.x = deg_to_rad(-14.0)
		lip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_instanced_planting(village)
	# Bunting over the green: two sagging strings of coloured pennants.
	_bunting(village, Vector3(-6.5, 3.4, -3.5), Vector3(6.5, 3.4, 7.5))
	_bunting(village, Vector3(-6.5, 3.4, 7.5), Vector3(6.5, 3.4, -3.5))
	# Laundry lines behind cottages and the shop.
	_laundry(village, Vector3(-24.5, 2.5, 13.5), Vector3(-17.5, 2.5, 13.5))
	_laundry(village, Vector3(15.0, 2.5, 15.5), Vector3(21.5, 2.5, 15.5))
	_laundry(village, Vector3(-17.5, 2.5, -9.5), Vector3(-11.0, 2.5, -9.5))
	# Little red post boxes by the homes, so the round reads at a glance.
	for pos in [Vector3(-16.8, 0, 5.8), Vector3(21.4, 0, 7.8), Vector3(11.4, 0, 21.8),
			Vector3(39.4, 0, 11.8), Vector3(39.4, 0, -36.2)]:
		_cyl(village, 0.3, 1.05, pos + Vector3(0, 0.52, 0), Color(0.78, 0.16, 0.14))
		_sphere(village, 0.3, pos + Vector3(0, 1.05, 0), Color(0.78, 0.16, 0.14), 0.55)
		_box(village, Vector3(0.4, 0.07, 0.08), pos + Vector3(0, 0.86, -0.28), Color(0.2, 0.16, 0.14))
		_collide_cylinder(village, 0.34, 1.1, pos + Vector3(0, 0.55, 0))
	# Stone abutments where Brook Bridge meets the banks.
	for x in [-37.8, -26.2]:
		_box(village, Vector3(1.5, 1.0, 5.2), Vector3(x, 0.35, 18), Color(0.58, 0.57, 0.54), true)
		_box(village, Vector3(1.7, 0.28, 5.5), Vector3(x, 0.92, 18), Color(0.66, 0.64, 0.6))


# Layout readability (MUD-204): every season route is signposted at its
# entrance, flood/ice markers show where the season bites, and plots are
# reserved so the village can grow to 12-15 homes without moving streets.
func _signpost(parent: Node3D, pos: Vector3, text: String, yaw_deg: float = 0.0) -> Node3D:
	var post := Node3D.new()
	post.position = pos
	post.rotation.y = deg_to_rad(yaw_deg)
	parent.add_child(post)
	_cyl(post, 0.09, 2.4, Vector3(0, 1.2, 0), Color(0.45, 0.34, 0.24))
	var board := _box(post, Vector3(3.4, 0.55, 0.1), Vector3(0, 2.1, 0),
		Color(0.96, 0.93, 0.85))
	board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_label(post, text, Vector3(0, 2.1, 0.4), 0.34, Color(0.25, 0.2, 0.16))
	_collide_cylinder(parent, 0.16, 2.4, pos + Vector3(0, 1.2, 0))
	return post


func _layout_readability(village: Node3D) -> void:
	var signs: Array = []
	# The 3 season routes, signposted where the choice is made.
	signs.append(_signpost(village, Vector3(-23.5, 0, 15),
		"Riverside Path (floods in spring)", 90.0))
	signs.append(_signpost(village, Vector3(30.5, 0, -19),
		"Mill Pond Crossing (winter ice)", -90.0))
	signs.append(_signpost(village, Vector3(-15.5, 0, -7),
		"Hill Path (icy in winter)", 180.0))
	signs.append(_signpost(village, Vector3(2.6, 0, -4),
		"Post Office / Village Green", 0.0))
	refs["route_signs"] = signs
	# Flood marker posts along the riverside path: blue band = spring waterline.
	for z in [-12.0, 0.0, 12.0]:
		_cyl(village, 0.09, 1.6, Vector3(-24.2, 0.8, z), Color(0.5, 0.4, 0.3))
		_cyl(village, 0.11, 0.35, Vector3(-24.2, 1.15, z), Color(0.28, 0.55, 0.82))
	refs["flood_markers"] = 3
	# Reserved cottage plots: foundation outline + sign, room for 13 homes
	# total (5 built + 8 reserved) without touching the street layout.
	var plots: Array = [Vector3(-20, 0, -20), Vector3(-8, 0, -26),
		Vector3(10, 0, -22), Vector3(45, 0, 4), Vector3(45, 0, -18),
		Vector3(-40, 0, 32), Vector3(-12, 0, 32), Vector3(22, 0, 34)]
	for pos in plots:
		var slab := _box(village, Vector3(7, 0.12, 6), pos + Vector3(0, 0.06, 0),
			Color(0.72, 0.68, 0.6))
		slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_label(village, "Future cottage", pos + Vector3(0, 1.1, 0), 0.4,
			Color(0.35, 0.3, 0.25))
	refs["reserved_plots"] = plots


func _instanced_planting(village: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31415
	# Grass tufts: one MultiMesh, hundreds of instances, gentle shader sway.
	var grass_mesh := CylinderMesh.new()
	grass_mesh.top_radius = 0.012
	grass_mesh.bottom_radius = 0.1
	grass_mesh.height = 0.48
	grass_mesh.radial_segments = 5
	var grass_shader := Shader.new()
	grass_shader.code = """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float bend = smoothstep(0.0, 0.48, VERTEX.y);
	VERTEX.x += sin(TIME * 1.7 + world.x * 0.55 + world.z * 0.4) * 0.045 * bend;
	VERTEX.z += cos(TIME * 1.25 + world.z * 0.5) * 0.025 * bend;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.95;
}
"""
	var grass_mat := ShaderMaterial.new()
	grass_mat.shader = grass_shader
	grass_mesh.material = grass_mat
	var grass := MultiMesh.new()
	grass.transform_format = MultiMesh.TRANSFORM_3D
	grass.use_colors = true
	grass.mesh = grass_mesh
	var grass_transforms: Array[Transform3D] = []
	var grass_colours: Array[Color] = []
	var attempts := 0
	while grass_transforms.size() < 850 and attempts < 5000:
		attempts += 1
		var pos := Vector3(rng.randf_range(-57.0, 57.0), 0.22, rng.randf_range(-57.0, 57.0))
		if _planting_blocked(pos):
			continue
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(
			Vector3.ONE * rng.randf_range(0.75, 1.45))
		grass_transforms.append(Transform3D(basis, pos))
		grass_colours.append(Color(0.38, 0.66, 0.32).lerp(
			Color(0.62, 0.8, 0.38), rng.randf()))
	grass.instance_count = grass_transforms.size()
	for i in grass_transforms.size():
		grass.set_instance_transform(i, grass_transforms[i])
		grass.set_instance_color(i, grass_colours[i])
	var grass_node := MultiMeshInstance3D.new()
	grass_node.name = "GrassTufts"
	grass_node.multimesh = grass
	grass_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	village.add_child(grass_node)
	refs["grass"] = grass_node
	# Flower heads as one instanced mesh; hidden in winter with the rest.
	var flower_mesh := SphereMesh.new()
	flower_mesh.radius = 0.13
	flower_mesh.height = 0.26
	flower_mesh.radial_segments = 8
	flower_mesh.rings = 5
	var flower_mat := StandardMaterial3D.new()
	flower_mat.vertex_color_use_as_albedo = true
	flower_mat.roughness = 0.75
	flower_mesh.material = flower_mat
	var flowers := MultiMesh.new()
	flowers.transform_format = MultiMesh.TRANSFORM_3D
	flowers.use_colors = true
	flowers.mesh = flower_mesh
	var flower_transforms: Array[Transform3D] = []
	var flower_colours: Array[Color] = []
	var palette: Array[Color] = [Color(0.94, 0.5, 0.58), Color(0.98, 0.82, 0.36),
		Color(0.94, 0.94, 0.98), Color(0.76, 0.62, 0.94), Color(0.96, 0.62, 0.36)]
	attempts = 0
	while flower_transforms.size() < 240 and attempts < 2500:
		attempts += 1
		var pos := Vector3(rng.randf_range(-54.0, 54.0), 0.28, rng.randf_range(-54.0, 54.0))
		if _planting_blocked(pos):
			continue
		flower_transforms.append(Transform3D(
			Basis().scaled(Vector3.ONE * rng.randf_range(0.75, 1.3)), pos))
		flower_colours.append(palette[rng.randi() % palette.size()])
	flowers.instance_count = flower_transforms.size()
	for i in flower_transforms.size():
		flowers.set_instance_transform(i, flower_transforms[i])
		flowers.set_instance_color(i, flower_colours[i])
	var flower_node := MultiMeshInstance3D.new()
	flower_node.name = "InstancedFlowers"
	flower_node.multimesh = flowers
	flower_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	village.add_child(flower_node)
	_flowers.append(flower_node)
	# Pale stepping stones soften the edges of the busiest paths.
	var stone_mesh := SphereMesh.new()
	stone_mesh.radius = 0.24
	stone_mesh.height = 0.48
	stone_mesh.radial_segments = 9
	stone_mesh.rings = 5
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.72, 0.7, 0.66)
	stone_mat.albedo_texture = _get_noise_texture()
	stone_mat.roughness = 0.95
	stone_mesh.material = stone_mat
	var stones := MultiMesh.new()
	stones.transform_format = MultiMesh.TRANSFORM_3D
	stones.mesh = stone_mesh
	var stone_transforms: Array[Transform3D] = []
	for i in 72:
		var along := -20.0 + float(i) * 0.72
		for side in [-1.95, 1.95]:
			if (i + (1 if side > 0.0 else 0)) % 2 == 0:
				stone_transforms.append(Transform3D(
					Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.0, 0.32, 0.78)),
					Vector3(side + rng.randf_range(-0.12, 0.12), 0.07, along)))
	for i in 58:
		var along_x := -24.0 + float(i) * 1.05
		for side in [-1.95, 1.95]:
			if (i + (1 if side > 0.0 else 0)) % 2 == 0:
				stone_transforms.append(Transform3D(
					Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(0.78, 0.32, 1.0)),
					Vector3(along_x, 0.07, 10.0 + side + rng.randf_range(-0.12, 0.12))))
	stones.instance_count = stone_transforms.size()
	for i in stone_transforms.size():
		stones.set_instance_transform(i, stone_transforms[i])
	var stone_node := MultiMeshInstance3D.new()
	stone_node.name = "PathStones"
	stone_node.multimesh = stones
	stone_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	village.add_child(stone_node)


func _planting_blocked(pos: Vector3) -> bool:
	if absf(pos.x) < 2.4 and pos.z > -22.0 and pos.z < 30.0:
		return true
	if absf(pos.z - 10.0) < 2.4 and pos.x > -30.0 and pos.x < 38.0:
		return true
	if absf(pos.x + 32.0) < 4.6:
		return true
	if pos.distance_to(Vector3(24, 0, -24)) < 8.4:
		return true
	if absf(pos.x - 36.0) < 2.4 and pos.z > -38.0 and pos.z < 22.0:
		return true
	return false


func _bunting(parent: Node3D, from: Vector3, to: Vector3) -> void:
	var colours: Array[Color] = [Color(0.86, 0.32, 0.3), Color(0.96, 0.78, 0.32),
		Color(0.36, 0.62, 0.86), Color(0.94, 0.92, 0.86), Color(0.48, 0.72, 0.42)]
	var previous := from
	for i in range(1, 13):
		var t := float(i) / 12.0
		var point := from.lerp(to, t)
		point.y -= sin(t * PI) * 0.55
		_tube(parent, previous, point, 0.018, Color(0.36, 0.3, 0.26))
		if i < 12:
			var flag := _box(parent, Vector3(0.27, 0.37, 0.035), point + Vector3(0, -0.24, 0),
				colours[i % colours.size()])
			flag.rotation.y = atan2(to.x - from.x, to.z - from.z)
			flag.set_meta("base_rotation", flag.rotation)
			flag.set_meta("phase", float(i) * 0.63)
			_flutter.append(flag)
		previous = point


func _laundry(parent: Node3D, from: Vector3, to: Vector3) -> void:
	for point in [from, to]:
		_cyl(parent, 0.055, 2.5, Vector3(point.x, 1.25, point.z), Color(0.52, 0.42, 0.32))
	_tube(parent, from, to, 0.016, Color(0.9, 0.9, 0.88))
	var colours: Array[Color] = [Color(0.94, 0.94, 0.96), Color(0.55, 0.72, 0.9),
		Color(0.92, 0.58, 0.52), Color(0.62, 0.82, 0.62)]
	for i in 4:
		var t := 0.16 + float(i) * 0.22
		var pos := from.lerp(to, t) + Vector3(0, -0.42, 0)
		var cloth := _box(parent, Vector3(0.72, 0.82, 0.035), pos, colours[i])
		cloth.rotation.y = atan2(to.x - from.x, to.z - from.z) + PI / 2.0
		cloth.set_meta("base_rotation", cloth.rotation)
		cloth.set_meta("phase", float(i) * 0.9 + from.x * 0.1)
		_flutter.append(cloth)


func _particle_mesh(radius: float, colour: Color, emission: float = 0.0) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if emission > 0.0:
		mat.emission_enabled = true
		mat.emission = colour
		mat.emission_energy_multiplier = emission
	mesh.material = mat
	return mesh


func _particles(parent: Node3D, pos: Vector3, amount: int, lifetime: float,
		mesh: Mesh, direction: Vector3, spread: float, velocity: float,
		gravity: Vector3, box_extents: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = lifetime
	p.preprocess = lifetime
	p.mesh = mesh
	p.direction = direction
	p.spread = spread
	p.initial_velocity_min = velocity * 0.65
	p.initial_velocity_max = velocity
	p.gravity = gravity
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = box_extents
	p.scale_amount_min = 0.75
	p.scale_amount_max = 1.35
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p


func _atmosphere(village: Node3D) -> void:
	# Chimney smoke: slow, soft, and cheap enough for the web build.
	var smoke_mesh := _particle_mesh(0.16, Color(0.96, 0.96, 0.98, 0.18))
	for pos in _chimneys:
		_particles(village, pos, 10, 4.8, smoke_mesh, Vector3(0.22, 1, 0.08), 13.0,
			0.72, Vector3(0.08, 0.12, 0), Vector3(0.12, 0.05, 0.12))
	# One seasonal drift system at a time; Main toggles by season.
	var seasonal: Dictionary = {}
	seasonal["petals"] = _particles(village, Vector3(0, 7.5, 2), 90, 7.0,
		_particle_mesh(0.05, Color(0.98, 0.78, 0.86, 0.78)), Vector3(0.35, -1, 0.12),
		38.0, 0.55, Vector3(0.08, -0.22, 0), Vector3(24, 1.5, 24))
	seasonal["leaves"] = _particles(village, Vector3(0, 7.5, 2), 95, 7.5,
		_particle_mesh(0.06, Color(0.9, 0.52, 0.2, 0.85)), Vector3(0.5, -1, 0.18),
		42.0, 0.62, Vector3(0.12, -0.28, 0), Vector3(26, 1.5, 26))
	seasonal["snow"] = _particles(village, Vector3(0, 10.0, 0), 240, 8.0,
		_particle_mesh(0.065, Color(1, 1, 1, 0.95)), Vector3(0.12, -1, 0.04),
		18.0, 0.85, Vector3(0.02, -0.35, 0), Vector3(34, 2.0, 34))
	seasonal["rain"] = _particles(village, Vector3(0, 11.0, 0), 320, 2.2,
		_particle_mesh(0.035, Color(0.65, 0.78, 0.95, 0.75)), Vector3(0.15, -1, 0.05),
		6.0, 3.2, Vector3(0.05, -6.0, 0), Vector3(34, 2.0, 34))
	seasonal["motes"] = _particles(village, Vector3(0, 2.2, 2), 55, 6.0,
		_particle_mesh(0.045, Color(1.0, 0.9, 0.58, 0.65), 0.7), Vector3(0.4, 0.15, 0.2),
		70.0, 0.32, Vector3.ZERO, Vector3(20, 1.6, 20))
	refs["seasonal_particles"] = seasonal
	var fireflies := _particles(village, Vector3(8, 1.5, -4), 52, 5.5,
		_particle_mesh(0.055, Color(0.82, 1.0, 0.45, 0.95), 2.4),
		Vector3(0.5, 0.2, 0.3), 80.0, 0.42, Vector3.ZERO, Vector3(26, 1.2, 26))
	fireflies.visible = false
	refs["fireflies"] = fireflies
	# A small circling flock, animated by Main.
	for i in 6:
		var bird := Node3D.new()
		bird.name = "Bird%d" % i
		village.add_child(bird)
		_sphere(bird, 0.16, Vector3.ZERO, Color(0.22, 0.25, 0.32), 0.72)
		var wings: Array = []
		for side in [-1.0, 1.0]:
			var wing := _box(bird, Vector3(0.72, 0.035, 0.24), Vector3(side * 0.42, 0.04, 0),
				Color(0.28, 0.32, 0.4))
			wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			wings.append(wing)
		_birds.append({"node": bird, "wings": wings, "phase": float(i) * 0.72,
			"radius": 27.0 + float(i % 3) * 4.0, "height": 25.0 + float(i) * 0.8})


func _valley_edges_and_life(village: Node3D) -> void:
	# Natural boundaries (#39): rocks, pines and hedgerow lumps ring the
	# playable edge so the limit reads as landscape, not invisible walls.
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for i in 44:
		var angle := TAU * float(i) / 44.0
		var pos := Vector3(cos(angle) * 57.0, 0, sin(angle) * 57.0)
		if i % 3 == 0:
			_pine(village, pos, rng.randf_range(1.1, 1.7))
		elif i % 3 == 1:
			var rock := _sphere(village, rng.randf_range(0.9, 1.7), pos + Vector3(0, 0.5, 0),
				Color(0.55, 0.55, 0.52), 0.75)
			_collide_cylinder(village, 1.1, 1.6, pos + Vector3(0, 0.8, 0))
		else:
			var lump := _sphere(village, rng.randf_range(1.2, 2.0), pos + Vector3(0, 0.7, 0),
				Color(0.26, 0.48, 0.26), 0.8)
			lump.material_override = _foliage_material(Color(0.26, 0.48, 0.26))
	# Ambient life (#40): cats on walls, ducks on the pond (birds already fly).
	var life: Array = []
	for pos in [Vector3(-4, 0.55, 6), Vector3(20, 0.55, 8), Vector3(-24, 0.55, 14)]:
		var cat := Node3D.new()
		cat.position = pos
		village.add_child(cat)
		_sphere(cat, 0.22, Vector3(0, 0.16, 0), Color(0.25, 0.23, 0.25), 0.8)
		_sphere(cat, 0.15, Vector3(0, 0.38, -0.16), Color(0.25, 0.23, 0.25))
		for sx in [-0.08, 0.08]:
			_cone(cat, 0.06, 0.14, Vector3(sx, 0.55, -0.16), Color(0.25, 0.23, 0.25))
		_tube(cat, Vector3(0, 0.2, 0.2), Vector3(0.25, 0.55, 0.42), 0.035, Color(0.25, 0.23, 0.25))
		life.append({"node": cat, "kind": "cat", "phase": randf() * TAU, "home": pos})
	for i in 4:
		var duck := Node3D.new()
		duck.position = Vector3(30 + i * 2.2, 0.18, -38 + (i % 2) * 2.5)
		village.add_child(duck)
		_sphere(duck, 0.3, Vector3.ZERO, Color(0.95, 0.93, 0.88), 0.75)
		_sphere(duck, 0.17, Vector3(0, 0.28, -0.22), Color(0.3, 0.55, 0.35))
		_box(duck, Vector3(0.16, 0.05, 0.22), Vector3(0, 0.24, -0.42), Color(0.95, 0.65, 0.2))
		life.append({"node": duck, "kind": "duck", "phase": randf() * TAU, "home": duck.position})
	refs["ambient_life"] = life
