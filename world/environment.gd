@tool
class_name DayNightEnvironment
extends Environment

@export_group("Time of Day")
@export_color_no_alpha var day_ambient := Color("c7dbff"):
	set(value):
		day_ambient = value
		_update_ambient_color()

@export_color_no_alpha var twilight_ambient := Color("b08c99"):
	set(value):
		twilight_ambient = value
		_update_ambient_color()

@export_color_no_alpha var night_ambient := Color("536296"):
	set(value):
		night_ambient = value
		_update_ambient_color()

var _daylight: float
var _twilight: float


func set_sunlight(daylight: float, twilight: float) -> void:
	_daylight = daylight
	_twilight = twilight
	_update_ambient_color()


func _update_ambient_color() -> void:
	var ambient := night_ambient.lerp(twilight_ambient, _twilight)
	ambient_light_color = ambient.lerp(day_ambient, _daylight)


func _validate_property(property: Dictionary) -> void:
	if property.name == "ambient_light_color":
		property.usage &= ~PROPERTY_USAGE_STORAGE
		property.usage |= PROPERTY_USAGE_READ_ONLY
