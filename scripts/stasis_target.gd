class_name StasisTarget
extends Node3D

enum State { Idle, Active, Highlight, Stasis }

@export var flash_interval_curve: Curve
@export var flash_interval := 2.0
@export var flash_duration := 0.2
@export var mesh_instance: CSGSphere3D
@export var hurtbox: Hurtbox
@export var rigidbody: RigidBody3D
@export var max_visual_force := 5000.0
@export var stasis_trail: Trail3D

@export var stasis_effect_scene: PackedScene
@export var stasis_release_scene: PackedScene
@export var stasis_arrow_scene: PackedScene
@export var hit_particles_scene: PackedScene

var shader_material: ShaderMaterial

var state := State.Idle

var flash_timer := 0.0
var flash_duration_timer := 0.0
var stasis_duration := 0.0
var stasis_elapsed_time := 0.0
var stasis_launch_magnitude := 0.0
var stasis_launch_direction := Vector3.ZERO
var stasis_arrow: StasisArrow

func _ready() -> void:
	mesh_instance.material = mesh_instance.material.duplicate()
	shader_material = mesh_instance.material as ShaderMaterial
	hurtbox.on_hit.connect(_on_hit)
	Services.on_init.connect(_register)

func _register() -> void:
	Services.level.add_target(self)

func set_active(value: bool) -> void:
	if state == State.Stasis: return
	if value:
		_set_state(State.Active)
	else:
		_set_state(State.Idle)

func set_highlighted(value: bool) -> void:
	if state == State.Stasis: return
	if value:
		_set_state(State.Highlight)
	else:
		_set_state(State.Active)

func _process(delta: float) -> void:
	if state != State.Stasis:
		return

	stasis_elapsed_time += delta
	shader_material.set_shader_parameter("stasis_elapsed_time", stasis_elapsed_time)

	var progress := clampf(stasis_elapsed_time / stasis_duration, 0.0, 1.0)
	var multiplier := flash_interval_curve.sample(progress)
	var current_interval := flash_interval * multiplier
	var current_duration := flash_duration * multiplier

	flash_timer += delta
	if flash_timer >= current_interval:
		flash_timer -= current_interval
		flash_duration_timer = current_duration

	flash_duration_timer -= delta
	var stasis_color = _get_stasis_color()
	shader_material.set_shader_parameter("flashing_color", stasis_color)
	shader_material.set_shader_parameter("flashing", flash_duration_timer > 0.0)


func stasis(time: float) -> void:
	_set_state(State.Stasis)

	flash_timer = 0.0
	flash_duration_timer = 0.0
	stasis_launch_magnitude = 0.0
	stasis_elapsed_time = 0.0
	stasis_launch_direction = Vector3.ZERO
	stasis_duration = time
	shader_material.set_shader_parameter("stasis_weight", 0)
	rigidbody.freeze = true
	rigidbody.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC

	_play_stasis_start_particles()

	await Global.seconds(time)
	
	_set_state(State.Idle)

	rigidbody.freeze = false
	shader_material.set_shader_parameter("stasis_weight", 0)
	shader_material.set_shader_parameter("flashing", false)
	_clear_stasis_arrow()
	_apply_stasis_vector()
	_play_stasis_end_particles()
	_set_trail_color()

func _play_stasis_start_particles() -> void:
	var stasis_effect := stasis_effect_scene.instantiate() as StasisEffect
	Services.level.add_child(stasis_effect)
	stasis_effect.global_position = global_position
	stasis_effect.play()

func _play_stasis_end_particles() -> void:
	var particles := stasis_release_scene.instantiate() as ParticlePlayer
	Services.level.add_child(particles)
	particles.global_position = global_position
	particles.set_emission(_get_stasis_color())
	particles.play()

func _set_trail_color() -> void:
	stasis_trail.color = _get_stasis_color()

func _set_state(new_state: State) -> void:
	state = new_state
	shader_material.set_shader_parameter("state", state)



func _on_hit(hit: Hit) -> void:
	_play_hit_particles(hit.origin_point)
	if state != State.Stasis:
		return

	var direction := global_position - hit.origin_point
	stasis_launch_magnitude += hit.magnitude;
	stasis_launch_direction = direction.normalized()

	var stasis_weight = _get_stasis_weight()
	shader_material.set_shader_parameter("stasis_weight", stasis_weight)

	_update_stasis_arrow()

func _play_hit_particles(target: Vector3) -> void:
	var particles := hit_particles_scene.instantiate() as ParticlePlayer
	Services.level.add_child(particles)
	particles.global_position = target

	if state == State.Stasis:
		particles.set_emission(_get_stasis_color())
	particles.play()

func _get_stasis_weight() -> float:
	var stasis_weight = min(stasis_launch_magnitude / max_visual_force, 1.0)
	return stasis_weight


func _get_stasis_color() -> Color:
	var stasis_weight = _get_stasis_weight()
	var stasis_start_color = shader_material.get_shader_parameter("stasis_start_color")
	var stasis_end_color = shader_material.get_shader_parameter("stasis_end_color")
	var stasis_color := lerp(stasis_start_color, stasis_end_color, stasis_weight) as Color
	return stasis_color


func _update_stasis_arrow() -> void:
	if stasis_arrow == null:
		stasis_arrow = stasis_arrow_scene.instantiate() as StasisArrow
		add_child(stasis_arrow)
		stasis_arrow.init()
	stasis_arrow.update_direction(stasis_launch_direction.normalized())
	stasis_arrow.update_color(_get_stasis_color())
	stasis_arrow.update_scale(_get_stasis_weight())

func _clear_stasis_arrow() -> void:
	if stasis_arrow != null:
		stasis_arrow.queue_free()
		stasis_arrow = null

func _apply_stasis_vector() -> void:
	var launch_vector := stasis_launch_direction.normalized() * stasis_launch_magnitude;
	rigidbody.apply_impulse(launch_vector)
