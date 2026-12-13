# Lod — visibility ranges for village props (#78).
# The village is about 112m across, so everything is always drawn today.
# Small dressing (flowers, stones, window boxes…) fades out at distance
# where it is a few pixels anyway; buildings, trees and markers — the
# landmarks you navigate by — never disappear. Fading (not popping) is
# what keeps it invisible at normal riding speed.
extends RefCounted

# [max AABB dimension, visibility_range_end] — first match wins.
const TIERS: Array = [
	[0.6, 38.0],   # tiny: flowers, pebbles, knobs
	[1.6, 55.0],   # small: windows, crates, lamp globes
	[4.0, 85.0],   # medium: fences, bushes, sheep, NPC parts
]
const FADE_MARGIN: float = 10.0


static func range_for_size(max_dimension: float) -> float:
	for tier in TIERS:
		if max_dimension <= float(tier[0]):
			return float(tier[1])
	return 0.0  # 0 = always visible (landmarks, ground, roofs, canopies)


static func apply(root: Node) -> int:
	# Returns how many meshes got a visibility range.
	var count := 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.append(child)
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			if _is_marker(mi):
				continue
			var aabb := mi.get_aabb()
			var size := aabb.size * mi.global_transform.basis.get_scale()
			var max_dim := maxf(size.x, maxf(size.y, size.z))
			var range_end := range_for_size(max_dim)
			if range_end > 0.0:
				mi.visibility_range_end = range_end
				mi.visibility_range_end_margin = FADE_MARGIN
				mi.visibility_range_fade_mode = \
					GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
				count += 1
	return count


static func _is_marker(node: Node) -> bool:
	var current: Node = node
	while current:
		if current.name.contains("Marker"):
			return true
		current = current.get_parent()
	return false


static func self_test(village_root: Node) -> Array[String]:
	var failures: Array[String] = []
	if range_for_size(0.3) != 38.0 or range_for_size(1.0) != 55.0 \
			or range_for_size(3.0) != 85.0 or range_for_size(20.0) != 0.0:
		failures.append("LOD tiers wrong")
	var applied := apply(village_root)
	if applied < 50:
		failures.append("suspiciously few props got LOD ranges: %d" % applied)
	return failures
