class_name Crowd
extends Node3D

## Trackside spectators. The FBX ships no usable animation binding, so each
## figure is merged to one mesh and animated with a light procedural sway.
const MODEL_PATH: String = "res://assets/characters/Model/characterMedium.fbx"
const FIGURE_HEIGHT: float = 1.8
const MODEL_HEIGHT: float = 3.765

var _figures: Array[Node3D] = []
var _model_scene: PackedScene
var _time: float = 0.0


func _ready() -> void:
	_model_scene = load(MODEL_PATH) as PackedScene
	if _model_scene == null:
		push_error("Crowd: character model failed to load.")
		return
	var track := get_parent().get_node_or_null("CurvedTrackBuilder") as CurvedTrackBuilder
	if track != null:
		_spawn_along_track(track)
	var arena := get_parent().get_node_or_null("DriftArena") as DriftArena
	if arena != null:
		arena.arena_ready.connect(_spawn_in_arena)


func _spawn_along_track(track: CurvedTrackBuilder) -> void:
	for index in range(10):
		var side_sign := -1.0 if index % 2 == 0 else 1.0
		var distance := 34.0 + float(index / 2) * 9.0
		var pose: Transform3D = track.get_course_transform(
			distance,
			side_sign * (9.5 + float(index % 3) * 1.5)
		)
		var ground: float = track.get_ground_height(pose.origin.x, pose.origin.z)
		_add_figure(Vector3(pose.origin.x, ground, pose.origin.z), side_sign)


func _spawn_in_arena() -> void:
	var arena := get_parent().get_node_or_null("DriftArena") as DriftArena
	if arena == null:
		return
	var center: Vector3 = arena.get_start_transform().origin
	for index in range(8):
		var angle := TAU * float(index) / 8.0
		var radius := 15.0 + float(index % 3) * 3.0
		var position := center + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		position.y = center.y - 0.7
		_add_figure(position, -1.0 if index % 2 == 0 else 1.0)


func _add_figure(position: Vector3, facing_sign: float) -> void:
	var figure := _model_scene.instantiate() as Node3D
	figure.name = "Spectator%d" % (_figures.size() + 1)
	figure.scale = Vector3.ONE * (FIGURE_HEIGHT / MODEL_HEIGHT)
	figure.position = position
	figure.rotation.y = PI if facing_sign > 0.0 else 0.0
	add_child(figure)

	# One merged mesh per spectator so a crowd costs one draw call each.
	var merged := MeshMerge.merge_visible(figure, figure)
	for child in figure.get_children():
		figure.remove_child(child)
		child.queue_free()
	figure.add_child(merged)

	figure.set_meta("base_y", position.y)
	figure.set_meta("base_yaw", figure.rotation.y)
	_figures.append(figure)


func _process(delta: float) -> void:
	_time += delta
	for index in range(_figures.size()):
		var figure := _figures[index]
		var offset := float(index) * 1.7
		var bob := sin(_time * 1.6 + offset) * 0.02
		figure.position.y = float(figure.get_meta("base_y")) + bob
		var base_yaw: float = figure.get_meta("base_yaw")
		figure.rotation.y = base_yaw + sin(_time * 0.7 + offset) * 0.09
