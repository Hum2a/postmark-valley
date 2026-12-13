# DayCycle — day/night for the vertical slice.
# One in-game hour passes every 60 real seconds; day rolls over at midnight.
# The sun (DirectionalLight3D) is driven from the time of day.
extends Node
class_name DayCycle

signal day_changed(new_day: int)

const HOURS_PER_REAL_SECOND: float = 1.0 / 60.0
const DAY_START_HOUR: float = 8.0
# The story week (MUD-184). Week shape is data, easily changed when Humza
# decides MUD-183; this uses his example: 7 days, Monday to Sunday.
const FINAL_DAY: int = 7
const DAY_NAMES: Array[String] = ["Monday", "Tuesday", "Wednesday", "Thursday",
	"Friday", "Saturday", "Sunday"]

var day: int = 1
var time_of_day: float = DAY_START_HOUR  # 0.0 - 24.0
var paused: bool = false

func _process(delta: float) -> void:
	if paused:
		return
	time_of_day += HOURS_PER_REAL_SECOND * delta
	if time_of_day >= 24.0:
		time_of_day -= 24.0
		day += 1
		day_changed.emit(day)

func advance_hours(hours: float) -> void:
	time_of_day += hours
	while time_of_day >= 24.0:
		time_of_day -= 24.0
		day += 1
		day_changed.emit(day)

func sun_angle() -> float:
	# 6:00 sunrise on the horizon, 12:00 overhead, 18:00 sunset.
	return (time_of_day - 6.0) / 12.0 * PI

func is_night() -> bool:
	return time_of_day < 6.0 or time_of_day >= 18.5

func time_string() -> String:
	var hour: int = int(time_of_day)
	var minute: int = int((time_of_day - hour) * 60.0)
	return "%02d:%02d" % [hour, minute]

func apply_to_sun(sun: DirectionalLight3D) -> void:
	var angle: float = sun_angle()
	sun.rotation_degrees = Vector3(-rad_to_deg(angle) + 90.0, -30.0, 0.0)
	# Dim at night, bright at midday.
	var daylight: float = clampf(sin(angle), 0.0, 1.0)
	sun.light_energy = lerpf(0.055, 1.32, pow(daylight, 0.72))
	var warm := clampf(1.0 - daylight / 0.42, 0.0, 1.0)
	sun.light_color = Color(1.0, 0.96, 0.88).lerp(Color(1.0, 0.68, 0.46), warm)

func day_name(for_day: int = -1) -> String:
	if for_day < 0:
		for_day = day
	return DAY_NAMES[clampi(for_day - 1, 0, DAY_NAMES.size() - 1)]

func is_final_day(for_day: int = -1) -> bool:
	return (day if for_day < 0 else for_day) >= FINAL_DAY

func days_left(for_day: int = -1) -> int:
	return maxi(0, FINAL_DAY - (day if for_day < 0 else for_day))

func calendar_text() -> String:
	return "%s (Day %d of %d)" % [day_name(), mini(day, FINAL_DAY), FINAL_DAY]
