extends Node3D

var _smolder_timer: SceneTreeTimer

@onready var _light_smoke: GPUParticles3D = $LightSmoke
@onready var _heavy_smoke: GPUParticles3D = $HeavySmoke
@onready var _fire_smoke: GPUParticles3D = $FireSmoke
@onready var _fire: GPUParticles3D = $Fire
@onready var _embers: GPUParticles3D = $Embers


func _ready() -> void:
	var vehicle := get_parent() as Vehicle
	if not vehicle:
		return

	vehicle.damage.level_changed.connect(_update_effects)
	vehicle.damage.destroyed.connect(_smolder)
	_update_effects(vehicle.damage.level)


func _update_effects(level: float) -> void:
	if _smolder_timer:
		_smolder_timer.timeout.disconnect(_stop_smoldering)
		_smolder_timer = null

	var intensity := smoothstep(0.3, 0.6, level)
	var heavy := smoothstep(0.6, 0.8, level)
	var burning := level == 1.0
	_set_emission(_light_smoke, intensity * (1.0 - heavy))
	_set_emission(_heavy_smoke, 0.0 if burning else heavy)
	_fire_smoke.emitting = burning
	_fire.emitting = burning
	_embers.emitting = burning


func _smolder() -> void:
	_fire_smoke.emitting = false
	_fire.emitting = false
	_embers.emitting = false
	_set_emission(_heavy_smoke, 0.4)

	const SMOKE_DURATION := 5.0
	_smolder_timer = get_tree().create_timer(SMOKE_DURATION, false)
	_smolder_timer.timeout.connect(_stop_smoldering)


func _stop_smoldering() -> void:
	_smolder_timer = null
	_heavy_smoke.emitting = false


func _set_emission(emitter: GPUParticles3D, ratio: float) -> void:
	emitter.amount_ratio = ratio
	emitter.emitting = not is_zero_approx(ratio)
