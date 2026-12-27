# Lighting, seasons, sky/lamps, ambient world animation and delivery
# effects (MUD-178 split from main.gd). `g` is the Main node (weak ref).
extends RefCounted

const SeasonManagerScript = preload("res://scripts/season_manager.gd")
const VillagerScheduleScript = preload("res://scripts/villager_schedule.gd")


var _g_ref: WeakRef
var g:
	get:
		return _g_ref.get_ref()


func _init(game: Node) -> void:
	_g_ref = weakref(game)


func _setup_lighting() -> void:
	g.sun = DirectionalLight3D.new()
	g.sun.name = "Sun"
	g.sun.shadow_enabled = true
	g.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	g.sun.directional_shadow_max_distance = 110.0
	g.sun.directional_shadow_split_1 = 0.08
	g.sun.directional_shadow_split_2 = 0.22
	g.sun.directional_shadow_split_3 = 0.5
	g.sun.directional_shadow_blend_splits = true
	g.sun.shadow_blur = 1.35
	g.sun.shadow_opacity = 0.82
	g.sun.light_angular_distance = 1.4
	g.add_child(g.sun)
	g.moon = DirectionalLight3D.new()
	g.moon.name = "Moon"
	g.moon.rotation_degrees = Vector3(-48.0, 128.0, 0.0)
	g.moon.light_color = Color(0.62, 0.72, 0.95)
	g.moon.light_energy = 0.0
	g.moon.shadow_enabled = false
	g.add_child(g.moon)
	var env_node = WorldEnvironment.new()
	g.environment = Environment.new()
	g.sky_material = ProceduralSkyMaterial.new()
	g.sky_material.sky_top_color = Color(0.22, 0.48, 0.82)
	g.sky_material.sky_horizon_color = Color(0.72, 0.84, 0.94)
	g.sky_material.sky_curve = 0.12
	g.sky_material.sky_energy_multiplier = 1.0
	g.sky_material.ground_bottom_color = Color(0.24, 0.34, 0.24)
	g.sky_material.ground_horizon_color = Color(0.68, 0.78, 0.82)
	g.sky_material.ground_curve = 0.08
	g.sky_material.sun_angle_max = 18.0
	g.sky_material.sun_curve = 0.08
	var sky = Sky.new()
	sky.sky_material = g.sky_material
	sky.process_mode = Sky.PROCESS_MODE_AUTOMATIC
	# The sky only lights soft reflections here (ambient is a plain colour), so
	# the smallest sensible radiance map is plenty and far cheaper to refresh.
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	g.environment.background_mode = Environment.BG_SKY
	g.environment.sky = sky
	g.environment.background_energy_multiplier = 1.0
	g.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	g.environment.ambient_light_color = Color(0.78, 0.84, 0.9)
	g.environment.ambient_light_energy = 0.78
	g.environment.ambient_light_sky_contribution = 0.35
	g.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	g.environment.fog_enabled = true
	g.environment.fog_light_color = Color(0.75, 0.83, 0.92)
	g.environment.fog_light_energy = 0.85
	g.environment.fog_sun_scatter = 0.28
	g.environment.fog_density = 0.00095
	g.environment.fog_sky_affect = 0.42
	g.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	g.environment.tonemap_exposure = 1.14
	g.environment.tonemap_white = 1.08
	g.environment.glow_enabled = true
	g.environment.glow_intensity = 0.32
	g.environment.glow_strength = 0.72
	g.environment.glow_bloom = 0.08
	g.environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	g.environment.adjustment_enabled = true
	g.environment.adjustment_brightness = 1.015
	g.environment.adjustment_contrast = 1.035
	g.environment.adjustment_saturation = 1.03
	env_node.environment = g.environment
	g.add_child(env_node)


func _apply_season() -> void:
	_lamp_applied = -1000.0  # season toggles fireflies; re-apply the lamp state
	var season: int = g.season_manager.current_season
	var riverside: int = g.season_manager.get_route_state("riverside_path")
	var pond: int = g.season_manager.get_route_state("pond_crossing")
	var flood: Node3D = g.village["flood_water"]
	flood.visible = riverside == g.SeasonManagerScript.RouteState.BLOCKED
	g._set_blocker_solid(g.village["flood_blocker"], riverside == g.SeasonManagerScript.RouteState.BLOCKED)
	var ice: Node3D = g.village["ice"]
	ice.visible = pond == g.SeasonManagerScript.RouteState.OPEN
	g._set_blocker_solid(g.village["pond_blocker"], pond != g.SeasonManagerScript.RouteState.OPEN)
	g._set_blocker_solid(g.village["garden_blocker"], not g.delivery_manager.garden_shortcut_open)
	# Foliage recolours per season, derived from each material's own base
	# colour so hedges stay hedges and pines stay pines.
	for entry in g.village["foliage_materials"]:
		var base: Color = entry["base"]
		var coloured = base
		match season:
			g.SeasonManagerScript.Season.SPRING:
				coloured = base.lerp(Color(0.5, 0.74, 0.4), 0.18)
			g.SeasonManagerScript.Season.SUMMER:
				coloured = base
			g.SeasonManagerScript.Season.AUTUMN:
				var warmth = clampf((base.g - base.r) * 2.2, 0.25, 0.9)
				coloured = base.lerp(Color(0.85, 0.48, 0.18), warmth)
			g.SeasonManagerScript.Season.WINTER:
				var grey = (base.r + base.g + base.b) / 3.0
				coloured = Color(grey, grey, grey).lerp(Color(0.88, 0.92, 0.96), 0.45).lerp(base, 0.25)
		(entry["material"] as StandardMaterial3D).albedo_color = coloured
	for cap in g.village["snow_caps"]:
		(cap as Node3D).visible = season == g.SeasonManagerScript.Season.WINTER
	for flower in g.village["flowers"]:
		(flower as Node3D).visible = season != g.SeasonManagerScript.Season.WINTER
	var ground_colours: Array = [Color(0.5, 0.72, 0.39), Color(0.46, 0.69, 0.36),
		Color(0.64, 0.62, 0.36), Color(0.92, 0.94, 0.98)]
	(g.village["ground_material"] as StandardMaterial3D).albedo_color = ground_colours[season]
	var path_colours: Array = [Color(0.82, 0.7, 0.5), Color(0.84, 0.72, 0.52),
		Color(0.78, 0.64, 0.45), Color(0.9, 0.91, 0.94)]
	(g.village["path_material"] as StandardMaterial3D).albedo_color = path_colours[season]
	var river_mat = g.village["river_material"] as ShaderMaterial
	if river_mat:
		river_mat.set_shader_parameter("base_color",
			Color(0.55, 0.72, 0.88, 0.95) if season == g.SeasonManagerScript.Season.WINTER
			else Color(0.28, 0.55, 0.82, 0.92))
		river_mat.set_shader_parameter("frozen",
			1.0 if season == g.SeasonManagerScript.Season.WINTER else 0.0)
	if g.village.has("grass"):
		# Low quality hides grass tufts (#330); a season change must not
		# bring them back. Winter hides them on every preset.
		(g.village["grass"] as Node3D).visible = g.current_quality != "Low" \
			and season != g.SeasonManagerScript.Season.WINTER
	if g.village.has("seasonal_particles"):
		var particles: Dictionary = g.village["seasonal_particles"]
		(particles["petals"] as Node3D).visible = season == g.SeasonManagerScript.Season.SPRING
		(particles["leaves"] as Node3D).visible = season == g.SeasonManagerScript.Season.AUTUMN
		(particles["snow"] as Node3D).visible = season == g.SeasonManagerScript.Season.WINTER
		(particles["motes"] as Node3D).visible = season == g.SeasonManagerScript.Season.SUMMER
		if particles.has("rain"):
			(particles["rain"] as Node3D).visible = season == g.SeasonManagerScript.Season.SPRING
	# Colour grading per season (#38): sun tint/energy shifts with the year.
	if g.sun:
		var grades: Array = [Color(1.0, 0.96, 0.88), Color(1.0, 0.98, 0.9),
			Color(1.0, 0.85, 0.68), Color(0.88, 0.92, 1.0)]
		g.sun.light_color = grades[season]


# One in-game hour is 60 real seconds, so the sky moves very slowly. Rewriting
# the procedural sky and Environment every frame forces the renderer to treat
# the sky as changed each frame (radiance cubemap refresh, uniform uploads),
# which is costly in the single-threaded WebGL build (#286). Re-apply it only
# when the time of day has moved this far (about 0.3 s of real time).
const SKY_UPDATE_HOUR_STEP: float = 0.005
const LAMP_UPDATE_STEP: float = 0.002
var _sky_hour_applied: float = -1000.0
var _lamp_applied: float = -1000.0
var sky_update_count: int = 0


func _update_sky_and_lamps(delta: float = 1.0 / 60.0) -> void:
	g.day_cycle.apply_to_sun(g.sun)
	var hour_now: float = g.day_cycle.time_of_day
	if absf(hour_now - _sky_hour_applied) >= SKY_UPDATE_HOUR_STEP:
		_sky_hour_applied = hour_now
		sky_update_count += 1
		_apply_sky(hour_now)
	var daylight: float = clampf(sin(g.day_cycle.sun_angle()), 0.0, 1.0)
	var lamp_target = clampf((0.38 - daylight) / 0.24, 0.0, 1.0)
	g._lamp_amount = lerpf(g._lamp_amount, lamp_target,
		1.0 - exp(-2.8 * clampf(delta, 0.0, 0.05)))
	if absf(g._lamp_amount - _lamp_applied) >= LAMP_UPDATE_STEP \
			or (g._lamp_amount == lamp_target and _lamp_applied != g._lamp_amount):
		_lamp_applied = g._lamp_amount
		_apply_lamps()
	g.bike.call("set_headlamp", g._lamp_amount > 0.35 and g.is_riding())


func _apply_sky(hour: float) -> void:
	var daylight: float = clampf(sin(g.day_cycle.sun_angle()), 0.0, 1.0)
	var dusk = clampf(1.0 - minf(absf(hour - 18.2), absf(hour - 6.2)) / 1.7, 0.0, 1.0)
	var day_top = Color(0.3, 0.56, 0.9)
	var night_top = Color(0.025, 0.045, 0.13)
	var day_horizon = Color(0.72, 0.84, 0.94)
	var night_horizon = Color(0.1, 0.14, 0.28)
	var top = night_top.lerp(day_top, daylight).lerp(Color(0.42, 0.36, 0.62), dusk * 0.42)
	var horizon = night_horizon.lerp(day_horizon, daylight).lerp(
		Color(0.99, 0.6, 0.38), dusk * 0.68)
	if g.sky_material:
		g.sky_material.sky_top_color = top
		g.sky_material.sky_horizon_color = horizon
		g.sky_material.ground_horizon_color = horizon.lerp(Color(0.34, 0.46, 0.34), 0.35)
		g.sky_material.sky_energy_multiplier = lerpf(0.42, 1.05, daylight)
	g.environment.background_color = horizon
	g.environment.fog_light_color = horizon
	g.environment.fog_density = lerpf(0.0017, 0.00085, daylight) + dusk * 0.00025
	g.environment.ambient_light_color = Color(0.42, 0.5, 0.72).lerp(Color(0.8, 0.86, 0.9), daylight)
	g.environment.ambient_light_energy = lerpf(0.42, 0.82, daylight)
	g.environment.tonemap_exposure = lerpf(1.0, 1.15, daylight) + dusk * 0.02
	g.environment.glow_intensity = lerpf(0.55, 0.26, daylight)
	if g.moon:
		g.moon.light_energy = lerpf(0.34, 0.0, clampf(daylight * 2.2, 0.0, 1.0))


func _apply_lamps() -> void:
	for light in g.village["lamp_lights"]:
		(light as OmniLight3D).light_energy = 1.55 * g._lamp_amount
	(g.village["lamp_globe_material"] as StandardMaterial3D).emission_energy_multiplier = \
		lerpf(0.15, 2.5, g._lamp_amount)
	(g.village["window_material"] as StandardMaterial3D).emission_energy_multiplier = \
		1.75 * g._lamp_amount
	if g.village.has("fireflies"):
		(g.village["fireflies"] as Node3D).visible = g._lamp_amount > 0.45 and \
			g.season_manager.current_season != g.SeasonManagerScript.Season.WINTER


func _animate_world(delta: float) -> void:
	delta = clampf(delta, 0.0, 0.05)
	# Gate: a soft spring settle rather than a robotic constant-speed swing.
	var target_angle = deg_to_rad(-105.0) if g.delivery_manager.garden_shortcut_open else 0.0
	var gate_accel = (target_angle - g._gate_angle) * 26.0 - g._gate_velocity * 7.4
	g._gate_velocity += gate_accel * delta
	g._gate_angle += g._gate_velocity * delta
	if absf(target_angle - g._gate_angle) < 0.001 and absf(g._gate_velocity) < 0.01:
		g._gate_angle = target_angle
		g._gate_velocity = 0.0
	(g.village["garden_gate"] as Node3D).rotation.y = g._gate_angle
	# Markers bob, turn and pulse; clouds drift and breathe.
	var bob = sin(g._elapsed * 2.4) * 0.18
	var all_markers: Array = []
	var markers: Dictionary = g.village["parcel_markers"]
	for home_id in markers.keys():
		all_markers.append(markers[home_id])
	all_markers.append(g.village["pickup_marker"])
	for marker_value in all_markers:
		var marker = marker_value as Node3D
		if marker.visible:
			marker.position.y = float(marker.get_meta("base_y", 0.0)) + bob
			var parcel = marker.get_meta("parcel") as Node3D
			if parcel:
				parcel.rotation.y = g._elapsed * 0.85
				parcel.rotation.z = sin(g._elapsed * 2.1) * 0.06
			var beacon = marker.get_meta("beacon") as Node3D
			if beacon:
				var pulse = 1.0 + sin(g._elapsed * 2.8) * 0.08
				beacon.scale = Vector3(pulse, 1.0, pulse)
	for cloud in g.village["clouds"]:
		var c = cloud as Node3D
		c.position.x += delta * float(c.get_meta("speed", 0.55))
		c.position.y = float(c.get_meta("base_y", c.position.y)) + \
			sin(g._elapsed * 0.16 + float(c.get_meta("phase", 0.0))) * 0.45
		if c.position.x > 100.0:
			c.position.x = -100.0
	# Wind through canopies and bushes, each with its own phase.
	if g.village.has("canopies"):
		for entry in g.village["canopies"]:
			var node = entry["node"] as Node3D
			var phase = float(entry["phase"])
			var strength = float(entry["strength"])
			node.rotation.z = sin(g._elapsed * 0.9 + phase) * 0.018 * strength
			node.rotation.x = cos(g._elapsed * 0.73 + phase * 1.3) * 0.012 * strength
	if g.village.has("flutter"):
		for item in g.village["flutter"]:
			var node = item as Node3D
			var base: Vector3 = node.get_meta("base_rotation", node.rotation)
			var phase = float(node.get_meta("phase", 0.0))
			node.rotation = base + Vector3(
				sin(g._elapsed * 3.1 + phase) * 0.07,
				sin(g._elapsed * 2.3 + phase * 1.7) * 0.1,
				cos(g._elapsed * 2.7 + phase) * 0.05)
	if g.village.has("sheep"):
		for entry in g.village["sheep"]:
			var sheep = entry["node"] as Node3D
			var head = entry["head"] as Node3D
			var phase = float(entry["phase"])
			var graze = smoothstep(0.15, 0.85, 0.5 + 0.5 * sin(g._elapsed * 0.42 + phase))
			if head:
				head.rotation.x = lerpf(-0.08, 0.72, graze)
			var wander = Vector3(sin(g._elapsed * 0.11 + phase) * 0.55, 0,
				cos(g._elapsed * 0.09 + phase * 1.4) * 0.45)
			sheep.position = (entry["home"] as Vector3) + wander
			sheep.position.y = absf(sin(g._elapsed * 2.2 + phase)) * 0.018
			sheep.rotation.y = float(entry["base_yaw"]) + sin(g._elapsed * 0.13 + phase) * 0.35
	if g.village.has("birds"):
		for entry in g.village["birds"]:
			var bird = entry["node"] as Node3D
			var phase = float(entry["phase"])
			var angle = g._elapsed * 0.075 + phase
			var radius = float(entry["radius"])
			bird.position = Vector3(cos(angle) * radius,
				float(entry["height"]) + sin(g._elapsed * 0.7 + phase) * 0.8,
				sin(angle) * radius)
			bird.rotation.y = -angle
			bird.rotation.z = 0.18
			var flap = sin(g._elapsed * 7.0 + phase * 3.0) * 0.55
			var wings: Array = entry["wings"]
			if wings.size() == 2:
				(wings[0] as Node3D).rotation.z = flap
				(wings[1] as Node3D).rotation.z = -flap
	for stamp_id in g._stamp_nodes.keys():
		var stamp_node = g._stamp_nodes[stamp_id] as Node3D
		if stamp_node.visible:
			stamp_node.rotation.y = g._elapsed * 1.5
			stamp_node.position.y = 1.0 + sin(g._elapsed * 2.6 + float(stamp_id.hash() % 7)) * 0.15
	# Villagers breathe, look at you, wave, and walk their schedules.
	for person_id in g.village["npcs"].keys():
		var npc: Dictionary = g.village["npcs"][person_id]
		var node = npc["node"] as Node3D
		var phase = float(npc.get("phase", 0.0))
		var home: Vector3 = npc.get("home", npc["position"])
		# Daily schedule (MUD-193): walk smoothly to the scheduled place,
		# with a small wander around it so nobody stands like a statue.
		var scheduled: Vector3 = g.VillagerScheduleScript.position_for(
			person_id, g.day_cycle.time_of_day, home)
		var patrol = Vector3(sin(g._elapsed * 0.18 + phase) * 1.6, 0,
			cos(g._elapsed * 0.13 + phase) * 1.2)
		var desired_pos = scheduled + patrol
		var to_desired = desired_pos - node.position
		to_desired.y = 0.0
		var walk_step = 1.4 * delta  # gentle walking pace, m/s
		var walking = clampf(to_desired.length() / 3.0, 0.0, 1.0)
		if to_desired.length() > walk_step:
			node.position += to_desired.normalized() * walk_step
		else:
			node.position.x = desired_pos.x
			node.position.z = desired_pos.z
		node.position.y = absf(sin(g._elapsed * (2.0 + walking * 3.2) + phase)) * (0.025 + walking * 0.045)
		npc["position"] = Vector3(node.position.x, 0, node.position.z)
		if npc.has("body"):
			var body = npc["body"] as Node3D
			body.position.x = node.position.x
			body.position.z = node.position.z
		var wave_timer = maxf(0.0, float(npc.get("wave_timer", 0.0)) - delta)
		npc["wave_timer"] = wave_timer
		g.village["npcs"][person_id] = npc
		var body_node = node.get_node_or_null("Body") as Node3D
		if body_node:
			var breathe = 1.0 + sin(g._elapsed * 1.65 + phase) * 0.018
			body_node.scale = Vector3(breathe, 1.0, 0.78 * breathe)
		var head = node.get_node_or_null("Head") as Node3D
		var arm_l = node.get_node_or_null("ArmL") as Node3D
		var arm_r = node.get_node_or_null("ArmR") as Node3D
		var swing = sin(g._elapsed * (2.0 + walking * 4.0) + phase) * (0.06 + walking * 0.34)
		if arm_l:
			arm_l.rotation.x = swing
			arm_l.rotation.z = -0.18 + sin(g._elapsed * 1.4 + phase) * 0.025
		if arm_r:
			if wave_timer > 0.0:
				var wave_in = clampf(minf(wave_timer, 2.2 - wave_timer) * 4.0, 0.0, 1.0)
				arm_r.rotation.z = lerpf(0.18, 2.45, wave_in)
				arm_r.rotation.x = sin(g._elapsed * 9.0 + phase) * 0.42 * wave_in
			else:
				arm_r.rotation.x = -swing
				arm_r.rotation.z = 0.18 - sin(g._elapsed * 1.4 + phase) * 0.025
		var to_bike: Vector3 = g.bike.global_position - node.global_position
		to_bike.y = 0.0
		var dist = to_bike.length()
		if dist < 11.0 and dist > 0.1:
			var target_yaw = atan2(-to_bike.x, -to_bike.z)
			node.rotation.y = lerp_angle(node.rotation.y, target_yaw,
				1.0 - exp(-4.2 * delta))
			if head:
				head.rotation.y = clampf(wrapf(target_yaw - node.rotation.y, -PI, PI), -0.55, 0.55)
				head.rotation.x = clampf((1.35 - g.bike.global_position.y) * 0.05, -0.08, 0.16)
		elif walking > 0.08:
			var travel_yaw = atan2(-patrol.x, -patrol.z) if patrol.length() > 0.2 else node.rotation.y
			node.rotation.y = lerp_angle(node.rotation.y, travel_yaw,
				1.0 - exp(-2.0 * delta))
			if head:
				head.rotation.y = lerpf(head.rotation.y, sin(g._elapsed * 0.5 + phase) * 0.18,
					1.0 - exp(-2.0 * delta))
				head.rotation.x = lerpf(head.rotation.x, 0.0, 1.0 - exp(-2.0 * delta))


func villager_anim_state(person_id: String) -> String:
	# Villager animations (#30): idle/talk/wave/walk/react, derived live.
	var npc: Dictionary = g.village.get("npcs", {}).get(person_id, {})
	if npc.is_empty():
		return "idle"
	if float(npc.get("wave_timer", 0.0)) > 0.0:
		return "wave"
	if g._dialogue_open:
		return "talk"
	var dist: float = g.bike.global_position.distance_to(npc["position"])
	if dist < 6.0 and absf(float(g.bike.get("speed"))) > 7.0:
		return "react"
	return "walk" if dist > 11.0 else "idle"


func _spawn_delivery_fx(home_id: String) -> void:
	# Tiny celebration (MUD-162): parcel arcs from basket to door over
	# ~0.55 s with a particle pop. Controls are never taken away, so a
	# slow ride-by delivery works exactly like a stopped one.
	g.delivery_fx_count += 1
	var door: Vector3 = g.village["delivery_points"][home_id] + Vector3(0, 1.1, 0)
	var start: Vector3 = g.bike.global_position + Vector3(0, 1.15, 0)
	var parcel = MeshInstance3D.new()
	parcel.name = "DeliveryParcel"
	var box = BoxMesh.new()
	box.size = Vector3(0.42, 0.32, 0.36)
	parcel.mesh = box
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.8, 0.62, 0.4)
	parcel.material_override = mat
	g.add_child(parcel)
	parcel.global_position = start
	var tween = g.create_tween()
	tween.tween_method(func(t: float) -> void:
		if is_instance_valid(parcel):
			parcel.global_position = start.lerp(door, t) + Vector3(0, sin(t * PI) * 0.9, 0)
			parcel.rotation.y = t * TAU
			parcel.rotation.x = t * PI
	, 0.0, 1.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		_spawn_delivery_pop(door)
		if is_instance_valid(parcel):
			parcel.queue_free())
	# Nearest resident waves; basket parcels already tick down via markers.
	var best_id = ""
	var best_dist = INF
	for person_id in g.village["npcs"].keys():
		var npc: Dictionary = g.village["npcs"][person_id]
		var dist: float = door.distance_to(npc["position"])
		if dist < best_dist:
			best_dist = dist
			best_id = person_id
	if best_id != "" and best_dist < 14.0:
		var npc: Dictionary = g.village["npcs"][best_id]
		npc["wave_timer"] = 2.2
		g.village["npcs"][best_id] = npc


func _spawn_delivery_pop(at: Vector3) -> void:
	var pop = CPUParticles3D.new()
	pop.name = "DeliveryPop"
	# Wait until parented and correctly placed before the first emission.
	pop.emitting = false
	pop.amount = 22
	pop.lifetime = 0.7
	pop.one_shot = true
	pop.explosiveness = 0.9
	pop.direction = Vector3(0, 1, 0)
	pop.spread = 55.0
	pop.initial_velocity_min = 1.2
	pop.initial_velocity_max = 2.4
	pop.gravity = Vector3(0, -3.5, 0)
	pop.scale_amount_min = 0.6
	pop.scale_amount_max = 1.2
	var mesh = SphereMesh.new()
	mesh.radius = 0.05
	mesh.height = 0.1
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.82, 0.35)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	pop.mesh = mesh
	pop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(pop)
	pop.global_position = at
	pop.emitting = true
	var cleanup = g.create_tween()
	cleanup.tween_interval(1.0)
	cleanup.tween_callback(func() -> void:
		if is_instance_valid(pop):
			pop.queue_free())
