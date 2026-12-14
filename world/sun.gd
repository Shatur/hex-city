@tool
extends DirectionalLight3D

@export_group("Orbit")
## Measured from world +Z toward +X.
##
## Exclude +-90 because sunrise would be parallel to the shadow map's up vector.
@export_range(-89.0, 89.0, 0.01, "radians_as_degrees") var noon_azimuth := deg_to_rad(38.280965):
	set(value):
		noon_azimuth = value
		_update_orbit()

@export_range(20.0, 90.0, 0.01, "radians_as_degrees") var noon_elevation := deg_to_rad(53.234322):
	set(value):
		noon_elevation = value
		_update_orbit()


@export_group("Direct Light")
@export_color_no_alpha var daylight_color := Color("ffedd4"):
	set(value):
		daylight_color = value
		_update_lighting()

@export_color_no_alpha var horizon_color := Color("ff9254"):
	set(value):
		horizon_color = value
		_update_lighting()

@export_color_no_alpha var moonlight_color := Color("92baff"):
	set(value):
		moonlight_color = value
		_update_lighting()

@export_range(0.0, 16.0, 0.01, "or_greater") var daylight_energy := 1.0:
	set(value):
		daylight_energy = value
		_update_lighting()

## Peak moonlight as a fraction of daylight energy.
@export_range(0.0, 1.0, 0.01) var moonlight_ratio := 0.18:
	set(value):
		moonlight_ratio = value
		_update_lighting()

var _noon_direction: Vector3
var _sunrise_direction: Vector3
var _last_light_angle := NAN

@onready var _clock: WorldClock = %Clock
@onready var _environment: DayNightEnvironment = get_world_3d().environment


func _validate_property(property: Dictionary) -> void:
	# Computed dynamically.
	match property.name:
		"light_color", "light_energy", "position", "transform", "rotation", "quaternion", "basis", "scale":
			property.usage &= ~PROPERTY_USAGE_STORAGE
			property.usage |= PROPERTY_USAGE_READ_ONLY


func _ready() -> void:
	_clock.time_changed.connect(_update_lighting)
	_update_orbit()


func _update_orbit() -> void:
	var orbit := Basis.from_euler(Vector3(-noon_elevation, noon_azimuth, 0.0))
	_noon_direction = orbit.z
	_sunrise_direction = orbit.x
	_last_light_angle = NAN
	_update_lighting()


func _update_lighting() -> void:
	if not is_node_ready():
		return

	var angle := (_clock.hour - 6.0) * TAU / 24.0
	# Use the continuous sun height for color and brightness.
	var height := _noon_direction.y * sin(angle)
	var daylight := smoothstep(0.0, 0.55, height)
	var twilight := smoothstep(-0.25, 0.0, height)
	if _environment:
		_environment.set_sunlight(daylight, twilight)

	# Reuse the sun for moonlight. Both fade to zero at the horizon.
	var night := height < 0.0
	light_color = moonlight_color if night else horizon_color.lerp(daylight_color, daylight)
	var energy := daylight_energy * moonlight_ratio if night else daylight_energy
	light_energy = energy * smoothstep(0.0, 0.45, absf(height))

	# Step the light direction every 2 game minutes to reduce shadow shimmer.
	const ROTATION_STEP := deg_to_rad(0.5)
	var light_angle := snappedf(fposmod(angle, PI), ROTATION_STEP)
	if light_angle == _last_light_angle:
		return
	_last_light_angle = light_angle
	var to_light := _sunrise_direction * cos(light_angle) + _noon_direction * sin(light_angle)

	# Rotate the shadow map. Normally, a diagonal shadow edge gets converted
	# into a staircase twice: first by the shadow map, then by the game camera.
	# By aligning the shadow map with world Z, edges along that axis become
	# vertical in its pixel grid. This produces an even staircase pattern.
	# This doesn't change the sunlight direction.
	global_basis = Basis.looking_at(-to_light, Vector3.BACK)
