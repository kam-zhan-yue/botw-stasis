@tool
class_name ParticlePlayer
extends Node3D

@export_tool_button("Play", "Callable") var debug_play = _editor_play

@export var particles: Array[GPUParticles3D]
@export var lifetime := 5.0

func set_emission(color: Color) -> void:
	for particle in particles:
		var mesh: Mesh = particle.get_draw_pass_mesh(0)

		if not mesh:
			continue

		for surface in mesh.get_surface_count():
			var mat := mesh.surface_get_material(surface)

			if mat is StandardMaterial3D:
				var mat_instance := mat.duplicate() as StandardMaterial3D
				mat_instance.emission_enabled = true
				mat_instance.emission = color
				mesh.surface_set_material(surface, mat_instance)


func play() -> void:
	for particle in particles:
		particle.emitting = true
	await Global.seconds(lifetime)
	queue_free()

func _editor_play() -> void:
	for particle in particles:
		particle.restart()
