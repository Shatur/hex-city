@tool
class_name WorldClock
extends Node

signal time_changed
signal hour_changed

## Time represented as fractional hours in 24h format.
##
## For example, 17.75 is 17:45.
## 1 realtime second advances the game clock by 1 minute.
@export_range(0.0, 24.0, 0.01, "suffix:h") var hour := 12.0:
	set(value):
		var previous_hour := floori(hour)
		hour = fposmod(value, 24.0)
		time_changed.emit()
		if floori(hour) != previous_hour:
			hour_changed.emit()


func _ready() -> void:
	set_process(not Engine.is_editor_hint())


func _process(delta: float) -> void:
	hour += delta / 60.0
