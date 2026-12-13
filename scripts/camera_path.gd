# CameraPath — smooth trailer camera moves from keyframes (#117).
# Record keyframes in photo mode (K), play the path back (P): positions
# follow a Catmull-Rom spline through the keyframes so the camera glides
# instead of cornering, yaw/pitch ease between keyframes. Pair with
# Godot's Movie Maker for clean 60 FPS capture (docs/trailer-capture.md).
extends RefCounted

var keyframes: Array = []  # {position: Vector3, yaw: float, pitch: float}
var seconds_per_segment: float = 3.0


func add_keyframe(position: Vector3, yaw: float, pitch: float) -> int:
	keyframes.append({"position": position, "yaw": yaw, "pitch": pitch})
	return keyframes.size()


func clear() -> void:
	keyframes.clear()


func duration() -> float:
	return maxf(0.0, float(keyframes.size() - 1)) * seconds_per_segment


func sample(time: float) -> Dictionary:
	if keyframes.is_empty():
		return {}
	if keyframes.size() == 1 or duration() <= 0.0:
		return keyframes[0].duplicate()
	var t := clampf(time / duration(), 0.0, 1.0)
	var scaled := t * float(keyframes.size() - 1)
	var index := mini(int(floor(scaled)), keyframes.size() - 2)
	var local := scaled - float(index)
	var p0: Vector3 = keyframes[maxi(index - 1, 0)]["position"]
	var p1: Vector3 = keyframes[index]["position"]
	var p2: Vector3 = keyframes[index + 1]["position"]
	var p3: Vector3 = keyframes[mini(index + 2, keyframes.size() - 1)]["position"]
	# Catmull-Rom spline.
	var local2 := local * local
	var local3 := local2 * local
	var pos := 0.5 * ((2.0 * p1) + (-p0 + p2) * local
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * local2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * local3)
	var eased := local * local * (3.0 - 2.0 * local)
	return {
		"position": pos,
		"yaw": lerp_angle(keyframes[index]["yaw"],
			keyframes[index + 1]["yaw"], eased),
		"pitch": lerpf(keyframes[index]["pitch"],
			keyframes[index + 1]["pitch"], eased),
	}


static func self_test() -> Array[String]:
	var failures: Array[String] = []
	var path = load("res://scripts/camera_path.gd").new()
	path.add_keyframe(Vector3(0, 2, 0), 0.0, -0.2)
	path.add_keyframe(Vector3(10, 4, 0), 1.0, -0.1)
	path.add_keyframe(Vector3(20, 2, 10), 2.0, 0.0)
	if absf(path.duration() - 6.0) > 0.001:
		failures.append("path duration wrong")
	var start: Dictionary = path.sample(0.0)
	var mid: Dictionary = path.sample(3.0)
	var end: Dictionary = path.sample(6.0)
	if (start["position"] as Vector3).distance_to(Vector3(0, 2, 0)) > 0.01:
		failures.append("path does not start at first keyframe")
	if (mid["position"] as Vector3).distance_to(Vector3(10, 4, 0)) > 0.01:
		failures.append("path does not pass through middle keyframe")
	if (end["position"] as Vector3).distance_to(Vector3(20, 2, 10)) > 0.01:
		failures.append("path does not end at last keyframe")
	return failures
