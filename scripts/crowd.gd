class_name Crowd
extends Node3D

## Trackside spectators, built in code as low-poly figures. The Kenney FBX
## has no usable animation binding and its skin is not bound, so from the road
## it read as untextured T-poses (white crosses). Each figure is a handful of
## boxes with arms hanging at the sides and vertex-coloured clothing, merged to
## one mesh so a spectator costs one draw call. All figures share one material.

const SHIRTS: Array[Color] = [
	Color(0.85, 0.2, 0.22),
	Color(0.2, 0.45, 0.9),
	Color(0.95, 0.78, 0.2),
	Color(0.22, 0.72, 0.42),
	Color(0.92, 0.92, 0.95),
	Color(0.55, 0.3, 0.8),
	Color(0.95, 0.5, 0.15),
]
const TROUSERS: Array[Color] = [
	Color(0.12, 0.13, 0.18),
	Color(0.3, 0.3, 0.34),
	Color(0.2, 0.22, 0.35),
]
const SKINS: Array[Color] = [
	Color(0.93, 0.76, 0.62),
	Color(0.78, 0.56, 0.42),
	Color(0.5, 0.34, 0.25),
]
const HAIRS: Array[Color] = [
	Color(0.1, 0.08, 0.07),
	Color(0.45, 0.3, 0.15),
	Color(0.75, 0.7, 0.6),
	Color(0.2, 0.12, 0.3),
]

var _figures: Array[Node3D] = []
var _figure_material: StandardMaterial3D
var _time: float = 0.0


func _ready() -> void:
	_figure_material = StandardMaterial3D.new()
	_figure_material.vertex_color_use_as_albedo = true
	_figure_material.roughness = 0.9
	_figure_material.cull_mode = BaseMaterial3D.CULL_DISABLED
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
	var index := _figures.size()
	var figure := MeshInstance3D.new()
	figure.name = "Spectator%d" % (index + 1)
	figure.mesh = _build_figure_mesh(index)
	figure.material_override = _figure_material
	figure.position = position
	figure.rotation.y = PI if facing_sign > 0.0 else 0.0
	add_child(figure)

	figure.set_meta("base_y", position.y)
	figure.set_meta("base_yaw", figure.rotation.y)
	_figures.append(figure)


## Builds one spectator with its feet at the origin, facing +Z. Colours are
## picked from fixed palettes by index so the crowd varies but is repeatable.
static func _build_figure_mesh(index: int) -> ArrayMesh:
	var shirt := SHIRTS[index % SHIRTS.size()]
	var trousers := TROUSERS[(index * 2) % TROUSERS.size()]
	var skin := SKINS[(index * 5) % SKINS.size()]
	var hair := HAIRS[(index * 3) % HAIRS.size()]

	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Legs
	_add_box(tool, Vector3(-0.17, 0.0, -0.09), Vector3(-0.03, 0.82, 0.09), trousers)
	_add_box(tool, Vector3(0.03, 0.0, -0.09), Vector3(0.17, 0.82, 0.09), trousers)
	# Torso
	_add_box(tool, Vector3(-0.22, 0.8, -0.12), Vector3(0.22, 1.5, 0.12), shirt)
	# Arms, hanging at the sides
	_add_box(tool, Vector3(-0.31, 0.86, -0.07), Vector3(-0.23, 1.48, 0.07), shirt)
	_add_box(tool, Vector3(0.23, 0.86, -0.07), Vector3(0.31, 1.48, 0.07), shirt)
	# Head and hair
	_add_box(tool, Vector3(-0.12, 1.5, -0.11), Vector3(0.12, 1.76, 0.11), skin)
	_add_box(tool, Vector3(-0.125, 1.69, -0.115), Vector3(0.125, 1.78, 0.115), hair)
	return tool.commit()


static func _add_box(tool: SurfaceTool, lo: Vector3, hi: Vector3, color: Color) -> void:
	_add_quad(tool, Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(hi.x, hi.y, hi.z), Vector3(hi.x, lo.y, hi.z), Vector3.RIGHT, color)
	_add_quad(tool, Vector3(lo.x, lo.y, hi.z), Vector3(lo.x, hi.y, hi.z), Vector3(lo.x, hi.y, lo.z), Vector3(lo.x, lo.y, lo.z), Vector3.LEFT, color)
	_add_quad(tool, Vector3(lo.x, hi.y, lo.z), Vector3(lo.x, hi.y, hi.z), Vector3(hi.x, hi.y, hi.z), Vector3(hi.x, hi.y, lo.z), Vector3.UP, color)
	_add_quad(tool, Vector3(lo.x, lo.y, lo.z), Vector3(lo.x, lo.y, hi.z), Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, lo.y, lo.z), Vector3.DOWN, color)
	_add_quad(tool, Vector3(lo.x, lo.y, hi.z), Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z), Vector3.BACK, color)
	_add_quad(tool, Vector3(hi.x, lo.y, lo.z), Vector3(lo.x, lo.y, lo.z), Vector3(lo.x, hi.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3.FORWARD, color)


static func _add_quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, color: Color) -> void:
	tool.set_color(color)
	for point in [a, b, c, a, c, d]:
		tool.set_normal(normal)
		tool.add_vertex(point)


func _process(delta: float) -> void:
	_time += delta
	for index in range(_figures.size()):
		var figure := _figures[index]
		var offset := float(index) * 1.7
		var bob := sin(_time * 1.6 + offset) * 0.02
		figure.position.y = float(figure.get_meta("base_y")) + bob
		var base_yaw: float = figure.get_meta("base_yaw")
		figure.rotation.y = base_yaw + sin(_time * 0.7 + offset) * 0.09
