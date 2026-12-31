extends Node

## Cinematic grade for the 3D world. Runtime only: it edits the Environment of the
## scene's WorldEnvironment (no .tscn changes), so the scene files stay as they are.
##
## Kept inside the project rules (AGENTS.md): GL Compatibility, no SSAO, no SSR,
## no volumetric fog, no dynamic shadows.
##
## Contrast, saturation and glow are not set here: track_theme_manager already
## grades each theme with them, and race_manager owns glow_enabled through the
## GRAPHICS switch. Setting them here would undo those per-theme values.

const TONEMAP_MODE := Environment.TONE_MAPPER_ACES
const TONEMAP_EXPOSURE: float = 1.0
const ADJUSTMENT_BRIGHTNESS: float = 1.0

var _graded_environment: Environment = null


func _ready() -> void:
	get_tree().tree_changed.connect(_on_tree_changed)
	_apply_grade.call_deferred()


func _on_tree_changed() -> void:
	_apply_grade.call_deferred()


func _apply_grade() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var world_environment := _find_world_environment(scene)
	if world_environment == null:
		world_environment = WorldEnvironment.new()
		world_environment.name = "WorldEnvironment"
		scene.add_child(world_environment)
	if world_environment.environment == null:
		world_environment.environment = Environment.new()
	var environment := world_environment.environment
	if environment == _graded_environment:
		return
	_graded_environment = environment

	environment.tonemap_mode = TONEMAP_MODE
	environment.tonemap_exposure = TONEMAP_EXPOSURE
	environment.adjustment_enabled = true
	environment.adjustment_brightness = ADJUSTMENT_BRIGHTNESS
	environment.ssao_enabled = false


func _find_world_environment(node: Node) -> WorldEnvironment:
	if node is WorldEnvironment:
		return node
	for child in node.get_children():
		var found := _find_world_environment(child)
		if found != null:
			return found
	return null
