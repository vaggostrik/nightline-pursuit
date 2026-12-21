class_name IntroVideo
extends CanvasLayer

## Plays the Nightline Pursuit intro clip once, before the title screen. Any
## key press or mouse click skips it. Emits `finished` exactly once.

signal finished

const INTRO_PATH := "res://assets/intro/nightline_intro.ogv"

var _player: VideoStreamPlayer
var _done := false


func _init() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var background := ColorRect.new()
	background.color = Color.BLACK
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	_player = VideoStreamPlayer.new()
	_player.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_player.expand = true
	_player.stream = load(INTRO_PATH) as VideoStream
	_player.finished.connect(_finish)
	add_child(_player)

	if _player.stream == null:
		_finish.call_deferred()
		return
	_player.play()


func _unhandled_input(event: InputEvent) -> void:
	var key_down: bool = event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo
	var clicked: bool = event is InputEventMouseButton and (event as InputEventMouseButton).pressed
	if key_down or clicked:
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()
	queue_free()
