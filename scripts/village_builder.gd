# VillageBuilder — grey-box village, built in code (no art yet, by design).
# Post office hub, village green + shop, 3 cottages, farm, riverside path,
# hill, frozen-pond area. Returns the nodes Main needs to drive seasons,
# deliveries and the trust unlock.
extends Node
class_name VillageBuilder

var refs: Dictionary = {}

func build(parent: Node3D) -> Dictionary:
	var village := Node3D.new()
	village.name = "Village"
	parent.add_child(village)

	_ground(village)
	_paths(village)
	_post_office(village)
	_shop(village)
	_cottages(village)
	_farm(village)
	_hill(village)
	_river_and_pond(village)
	_garden_gate(village)
	_npc(village)
	_fences(village)
	return refs

func _mat(colour: Color, transparent: bool = false, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(colour.r, colour.g, colour.b, alpha)
	m.roughness = 0.9
	if transparent:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _box(parent: Node3D, size: Vector3, pos: Vector3, colour: Color, collide: bool = false, transparent: bool = false, alpha: float = 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = _mat(colour, transparent, alpha)
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		body.position = pos
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = size
		shape.shape = box_shape
		body.add_child(shape)
		parent.add_child(body)
		mi.set_meta("body", body)
	return mi

func _disc(parent: Node3D, radius: float, pos: Vector3, colour: Color, transparent: bool = false, alpha: float = 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.15
	mi.mesh = cyl
	mi.position = pos
	mi.material_override = _mat(colour, transparent, alpha)
	parent.add_child(mi)
	return mi

func _label(parent: Node3D, text: String, pos: Vector3, size: int = 64) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.font_size = size
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.outline_size = 8
	parent.add_child(label)
	return label

func _ground(village: Node3D) -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(130, 130)
	ground.mesh = plane
	ground.material_override = _mat(Color(0.45, 0.65, 0.35))
	village.add_child(ground)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(130, 1, 130)
	shape.shape = box_shape
	body.position = Vector3(0, -0.5, 0)
	body.add_child(shape)
	village.add_child(body)
	# The grass stops at 65m. Without a kerb, riding past it drops you out of
	# the world and you never land. A low wall turns that into a bump.
	var edge := 62.0
	var wall_h := 1.6
	var curb := Color(0.42, 0.36, 0.28)
	_box(village, Vector3(126.0, wall_h, 1.2), Vector3(0, wall_h * 0.5, edge), curb, true)
	_box(village, Vector3(126.0, wall_h, 1.2), Vector3(0, wall_h * 0.5, -edge), curb, true)
	_box(village, Vector3(1.2, wall_h, 126.0), Vector3(edge, wall_h * 0.5, 0), curb, true)
	_box(village, Vector3(1.2, wall_h, 126.0), Vector3(-edge, wall_h * 0.5, 0), curb, true)

func _paths(village: Node3D) -> void:
	# Dirt paths: post office -> green -> cottages, and the low riverside path.
	_box(village, Vector3(3, 0.06, 40), Vector3(0, 0.03, 2), Color(0.72, 0.6, 0.42))
	_box(village, Vector3(44, 0.06, 3), Vector3(0, 0.03, 10), Color(0.72, 0.6, 0.42))
	_box(village, Vector3(3, 0.06, 26), Vector3(-26, 0.03, 8), Color(0.72, 0.6, 0.42))

func _building(village: Node3D, pos: Vector3, size: Vector3, wall: Color, roof: Color, sign_text: String) -> Node3D:
	var b := Node3D.new()
	b.position = pos
	village.add_child(b)
	_box(b, size, Vector3(0, size.y / 2.0, 0), wall, true)
	_box(b, Vector3(size.x + 1.0, 1.2, size.z + 1.0), Vector3(0, size.y + 0.6, 0), roof, true)
	_label(b, sign_text, Vector3(0, size.y + 2.2, 0), 72)
	return b

func _post_office(village: Node3D) -> void:
	_building(village, Vector3(0, 0, -18), Vector3(10, 5, 7), Color(0.85, 0.75, 0.55), Color(0.7, 0.25, 0.2), "POST OFFICE")
	# Parcel pickup marker in front of the post office.
	var marker := _box(village, Vector3(1.0, 0.8, 1.0), Vector3(0, 0.6, -13.2), Color(0.95, 0.75, 0.25))
	marker.name = "PickupMarker"
	_label(village, "PARCELS — press E", Vector3(0, 2.0, -13.2), 48)
	refs["pickup_point"] = Vector3(0, 0, -13.2)
	refs["pickup_marker"] = marker

func _shop(village: Node3D) -> void:
	_building(village, Vector3(-14, 0, -6), Vector3(7, 4, 6), Color(0.7, 0.6, 0.45), Color(0.25, 0.4, 0.6), "SHOP")

func _cottages(village: Node3D) -> void:
	var spots: Dictionary = {
		"cottage_a": Vector3(-20, 0, 10),
		"cottage_b": Vector3(18, 0, 12),
		"cottage_c": Vector3(8, 0, 26),
	}
	var colours: Dictionary = {
		"cottage_a": Color(0.9, 0.8, 0.6),
		"cottage_b": Color(0.75, 0.85, 0.9),
		"cottage_c": Color(0.9, 0.7, 0.65),
	}
	var delivery_points: Dictionary = {}
	var markers: Dictionary = {}
	for cottage_id in spots.keys():
		var pos: Vector3 = spots[cottage_id]
		_building(village, pos, Vector3(6, 4, 5), colours[cottage_id], Color(0.55, 0.35, 0.25), cottage_id.to_upper().replace("COTTAGE_", "COTTAGE "))
		var door: Vector3 = pos + Vector3(0, 0, -3.4)
		delivery_points[cottage_id] = door
		var marker := _box(village, Vector3(0.8, 0.7, 0.8), door + Vector3(0, 0.5, 0), Color(0.95, 0.75, 0.25))
		markers[cottage_id] = marker
		_label(village, "Deliver here — E", door + Vector3(0, 1.8, 0), 40)
	refs["delivery_points"] = delivery_points
	refs["parcel_markers"] = markers

func _farm(village: Node3D) -> void:
	_building(village, Vector3(28, 0, -16), Vector3(8, 5, 6), Color(0.65, 0.3, 0.25), Color(0.4, 0.3, 0.2), "FARM")
	_box(village, Vector3(14, 0.06, 10), Vector3(28, 0.03, -4), Color(0.6, 0.45, 0.25))

func _hill(village: Node3D) -> void:
	# A real ramp, not just a tilted picture. The old box was rotated on the
	# mesh only, had no collision, and its south face was a step, so the bike
	# either fell through it or would have stopped dead on the lip.
	# Positive X tilt puts the south end (toward the village, +Z) down and the
	# north end up. The top of that south lip is 2 cm above the grass, so it
	# reads as flush instead of a kerb the bike would stop on.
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
	mesh.material_override = _mat(Color(0.5, 0.6, 0.35))
	ramp.add_child(mesh)
	var shape_node := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = ramp_size
	shape_node.shape = box_shape
	ramp.add_child(shape_node)
	# Dirt stripe so the rideable line reads. No extra collision — the ramp body has that.
	var stripe := MeshInstance3D.new()
	var stripe_mesh := BoxMesh.new()
	stripe_mesh.size = Vector3(3.2, 0.06, ramp_size.z - 0.4)
	stripe.mesh = stripe_mesh
	stripe.position = Vector3(0.0, half_y + 0.03, 0.0)
	stripe.material_override = _mat(Color(0.62, 0.5, 0.32))
	ramp.add_child(stripe)
	_label(village, "HILL", Vector3(-18, center_y + 3.2, -38), 72)
	var hill_centre := Vector3(-18.0, 0.0, -30.0)
	refs["hill_centre"] = hill_centre
	# Winter slows you anywhere on the slope, including the high corners.
	# A fixed 14 m circle missed those corners (they sit about 15 m out).
	var furthest := 0.0
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var local := Vector3(sx * ramp_size.x, sy * ramp_size.y, sz * ramp_size.z) * 0.5
				furthest = maxf(furthest, ramp.to_global(local).distance_to(hill_centre))
	refs["hill_radius"] = furthest + 1.0

func _river_and_pond(village: Node3D) -> void:
	# River along the west edge.
	_box(village, Vector3(6, 0.1, 60), Vector3(-32, 0.05, 0), Color(0.3, 0.55, 0.8))
	# Spring flood water over the low riverside path (hidden unless spring).
	var flood := _box(village, Vector3(4, 0.5, 26), Vector3(-26, 0.25, 8), Color(0.3, 0.55, 0.85), false, true, 0.75)
	flood.visible = true
	refs["flood_water"] = flood
	# Flood blocker: a wall across the path while flooded.
	var flood_body := StaticBody3D.new()
	flood_body.position = Vector3(-26, 1.0, 8)
	var flood_shape := CollisionShape3D.new()
	var flood_box := BoxShape3D.new()
	flood_box.size = Vector3(4, 2.5, 26)
	flood_shape.shape = flood_box
	flood_body.add_child(flood_shape)
	village.add_child(flood_body)
	refs["flood_blocker"] = flood_body
	# Pond in the north-east.
	_disc(village, 7.0, Vector3(24, 0.08, -24), Color(0.3, 0.55, 0.8))
	_label(village, "POND", Vector3(24, 2.0, -24), 64)
	# Ice sheet over the pond (visible only in winter).
	var ice := _disc(village, 7.0, Vector3(24, 0.22, -24), Color(0.85, 0.92, 0.97))
	ice.visible = false
	refs["ice"] = ice
	# Pond blocker: stops the bike crossing open water; removed in winter.
	var pond_body := StaticBody3D.new()
	pond_body.position = Vector3(24, 1.0, -24)
	var pond_shape := CollisionShape3D.new()
	var pond_box := BoxShape3D.new()
	pond_box.size = Vector3(14, 2.5, 14)
	pond_shape.shape = pond_box
	pond_body.add_child(pond_shape)
	village.add_child(pond_body)
	refs["pond_blocker"] = pond_body
	refs["pond_centre"] = Vector3(24, 0, -24)

func _garden_gate(village: Node3D) -> void:
	# Garden shortcut gate between the green and cottage B.
	# Closed until the first delivery earns the village's trust.
	var gate := _box(village, Vector3(0.4, 2.2, 3.0), Vector3(12, 1.1, 8), Color(0.4, 0.3, 0.2), true)
	_label(village, "GARDEN GATE", Vector3(12, 3.2, 8), 48)
	refs["garden_gate"] = gate
	var gate_body: StaticBody3D = gate.get_meta("body")
	refs["garden_blocker"] = gate_body

func _npc(village: Node3D) -> void:
	# Mabel, the slice's one NPC, on the village green.
	var npc := Node3D.new()
	npc.name = "Mabel"
	npc.position = Vector3(-4, 0, 2)
	village.add_child(npc)
	_box(npc, Vector3(0.5, 1.0, 0.35), Vector3(0, 0.7, 0), Color(0.6, 0.35, 0.55))
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.28
	sphere.height = 0.56
	head.mesh = sphere
	head.position = Vector3(0, 1.45, 0)
	head.material_override = _mat(Color(0.95, 0.8, 0.65))
	npc.add_child(head)
	_label(npc, "Mabel — press E to chat", Vector3(0, 2.2, 0), 44)
	refs["npc_position"] = Vector3(-4, 0, 2)

func _fences(village: Node3D) -> void:
	for x in range(-8, 9, 4):
		_box(village, Vector3(3.4, 0.9, 0.15), Vector3(x, 0.45, -2), Color(0.55, 0.4, 0.25))
