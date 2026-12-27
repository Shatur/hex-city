class_name GlassShatter
extends GPUParticles3D


func setup(pane: MeshInstance3D, velocity: Vector3, kick := Vector3.ZERO) -> void:
	var bounds := pane.get_aabb()
	transform = pane.global_transform.translated_local(bounds.get_center())

	var particles := process_material as ParticleProcessMaterial
	particles.emission_box_extents = bounds.size * 0.5
	var drift := velocity * 0.25 + Vector3.UP * 2.5
	particles.direction = (basis.inverse() * (kick + drift)).normalized()


func _ready() -> void:
	finished.connect(queue_free)
	emitting = true
