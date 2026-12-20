class_name Crowd
extends Node3D

## Trackside spectators built from the Quaternius "Animated Human" rig
## (assets/characters/quaternius_human). The FBX has a bound skin and real
## animation, so each figure plays its Idle clip and reads as a person from the
## road. The earlier Kenney model had no usable skin or animation and rendered
## as untextured T-poses. Each spectator is one skinned mesh (one draw call),
## and figures share a few tinted materials so the crowd varies cheaply.

const HUMAN_PATH := "res://assets/characters/quaternius_human/FBX/Animated Human.fbx"
## The FBX is in its own units (about 5.28 m from foot to head); this brings a
## figure to roughly 1.8 m. Its feet sit at y = 0 with no vertical offset.
const HUMAN_SCALE: float = 0.34
## The figure's toes point along -X in its own frame, so this turns the front
## to local +Z, the direction the crowd code expects.
const HUMAN_YAW: float = PI * 0.5
const IDLE_ANIMATION := "Human Armature|Idle"
## The FBX material arrives with no albedo texture, so the figures rendered as
## flat white. These are the pack's clothed colour maps, bound one per variant.
const TEXTURE_DIR := "res://assets/characters/quaternius_human/Textures/"
const CLOTHES_TEXTURES: Array[String] = [
	"ClothedLightSkin.png",
	"ClothedLightSkin1.png",
	"ClothedLightSkin2.png",
	"ClothedDarkSkin.png",
	"ClothedDarkSkin1.png",
	"ClothedDarkSkin2.png",
]

var _human_scene: PackedScene
var _figures: Array[Node3D] = []
var _base_yaws: Array[float] = []
var _variant_materials: Array[StandardMaterial3D] = []
var _time: float = 0.0


func _ready() -> void:
	_human_scene = load(HUMAN_PATH) as PackedScene
	if _human_scene == null:
		push_warning("Crowd: spectator model missing, no spectators spawned")
		return
	_build_variant_materials()
	var track := get_parent().get_node_or_null("CurvedTrackBuilder") as CurvedTrackBuilder
	if track != null:
		_spawn_along_track(track)
	var arena := get_parent().get_node_or_null("DriftArena") as DriftArena
	if arena != null:
		arena.arena_ready.connect(_spawn_in_arena)


## Builds one material per clothing texture, copied from the model's own
## material. Spectators share these, so the crowd adds no materials per figure.
func _build_variant_materials() -> void:
	var template := _human_scene.instantiate()
	var body := _find_mesh(template)
	var base: StandardMaterial3D = null
	if body != null:
		base = body.get_active_material(0) as StandardMaterial3D
	template.free()
	if base == null:
		return
	for file_name in CLOTHES_TEXTURES:
		var texture := load(TEXTURE_DIR + file_name) as Texture2D
		if texture == null:
			continue
		var material := base.duplicate() as StandardMaterial3D
		material.albedo_texture = texture
		material.albedo_color = Color.WHITE
		_variant_materials.append(material)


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
	var figure := Node3D.new()
	figure.name = "Spectator%d" % (index + 1)
	figure.position = position
	var base_yaw := PI if facing_sign > 0.0 else 0.0
	figure.rotation.y = base_yaw
	add_child(figure)

	var human := _human_scene.instantiate() as Node3D
	human.scale = Vector3.ONE * HUMAN_SCALE
	human.rotation.y = HUMAN_YAW
	figure.add_child(human)

	var body := _find_mesh(human)
	if body != null:
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not _variant_materials.is_empty():
			body.material_override = _variant_materials[index % _variant_materials.size()]

	var player := _find_animation_player(human)
	if player != null and player.has_animation(IDLE_ANIMATION):
		player.get_animation(IDLE_ANIMATION).loop_mode = Animation.LOOP_LINEAR
		player.play(IDLE_ANIMATION)
		# Offset each figure's clip so the crowd does not move in lockstep.
		player.seek(float(index) * 0.37, true)

	_figures.append(figure)
	_base_yaws.append(base_yaw)


func _process(delta: float) -> void:
	_time += delta
	for index in range(_figures.size()):
		var offset := float(index) * 1.7
		_figures[index].rotation.y = _base_yaws[index] + sin(_time * 0.7 + offset) * 0.09


static func _find_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node
	for child in node.get_children():
		var found := _find_mesh(child)
		if found != null:
			return found
	return null


static func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null
