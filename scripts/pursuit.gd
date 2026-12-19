class_name Pursuit
extends Node

## "Heat" police pursuit layered on top of the league time trial.
##
## A non-physical police cruiser (a GhostCar, like the rivals) joins the race
## once the player is a little way down the road. It rubber-bands to the
## player's speed, gets faster as the heat level climbs and closes in whenever
## the player slows down, crashes or scrapes a wall. Staying within bust range
## long enough ends the race with BUSTED; finishing with the police still
## behind awards an ESCAPE bonus that scales with the heat reached.
##
## Everything here is cheap on purpose (GL Compatibility, integrated GPUs):
## one extra ghost car, two unshadowed lights and a handful of Controls.

signal busted
signal heat_changed(level: int)

const GHOST_SCENE: PackedScene = preload("res://scenes/ghost_car.tscn")

const POLICE_MODEL_ID: int = 4  # POLICE CRUISER in VehicleVisual.MODEL_SPECS
const MAX_HEAT: int = 5
const SECONDS_PER_HEAT: float = 25.0
const JOIN_DISTANCE: float = 90.0   # player must be this far down the road
const JOIN_SECONDS: float = 10.0    # placeholder
const SPAWN_GAP: float = 70.0
const BUST_RANGE: float = 6.0
const TAIL_DISTANCE: float = 3.5
const BUST_SECONDS: float = 3.0
const MIN_POLICE_SPEED: float = 16.0   # about 58 km/h: a normal pace, not an instant catch
const MAX_POLICE_SPEED: float = 78.0
const CATCH_UP_GAP: float = 130.0
const FAR_GAP: float = 260.0
const ESCAPE_RP_BASE: int = 60
const ESCAPE_RP_PER_HEAT: int = 25

const COLOR_RED := Color(1.0, 0.16, 0.14)
const COLOR_BLUE := Color(0.2, 0.42, 1.0)
const COLOR_GOLD := Color(1.0, 0.77, 0.34)

var active: bool = false
var joined: bool = false
var heat: int = 1
var peak_heat: int = 1
var gap: float = 9999.0
var bust_timer: float = 0.0

var _race_manager: Node
var _player: PlayerCar
var _track: CurvedTrackBuilder
var _sound: SoundManager

var _police: GhostCar
var _red_light: OmniLight3D
var _blue_light: OmniLight3D
var _police_total: float = 0.0
var _police_speed: float = 0.0
var _smoothed_player_speed: float = 0.0
var _heat_clock: float = 0.0
var _flash_clock: float = 0.0
var _banner_time: float = 0.0
var _spawn_pending: bool = false

var _layer: CanvasLayer
var _panel: PanelContainer
var _heat_label: Label
var _gap_label: Label
var _gap_fill: ColorRect
var _gap_back: ColorRect
var _warning_label: Label
var _banner_label: Label
var _edge_red: TextureRect
var _edge_blue: TextureRect


func setup(race_manager: Node, player: PlayerCar, track: CurvedTrackBuilder, sound: SoundManager) -> void:
	_race_manager = race_manager
	_player = player
	_track = track
	_sound = sound
	_build_police()
	_build_hud()
	stop()


# ------------------------------------------------------------------ lifecycle

func start() -> void:
	## Called when the race clock starts.
	active = true
	joined = false
	_spawn_pending = true
	heat = 1
	peak_heat = 1
	gap = 9999.0
	bust_timer = 0.0
	_heat_clock = 0.0
	_police_speed = 0.0
	_smoothed_player_speed = 0.0
	_police.visible = false
	_layer.visible = true
	_panel.visible = true
	_set_status_idle()
	_show_banner("HEAT 1  ·  KEEP MOVING", COLOR_GOLD)
	heat_changed.emit(heat)


func stop() -> void:
	active = false
	joined = false
	_spawn_pending = false
	bust_timer = 0.0
	if _police != null:
		_police.visible = false
	if _layer != null:
		_layer.visible = false
	if _sound != null:
		_sound.set_siren(0.0)


func escape_bonus_rp() -> int:
	return ESCAPE_RP_BASE + ESCAPE_RP_PER_HEAT * (peak_heat - 1)


func police_model_name() -> String:
	return VehicleVisual.get_model_name(POLICE_MODEL_ID)


# ---------------------------------------------------------------------- frame

func _process(delta: float) -> void:
	if not active:
		return
	_flash_clock += delta
	_banner_time = maxf(_banner_time - delta, 0.0)
	_banner_label.visible = _banner_time > 0.0
	if _banner_time > 0.0:
		_banner_label.modulate.a = clampf(_banner_time / 0.6, 0.0, 1.0)

	var player_total := _player_total_distance()
	var speed := Vector2(_player.linear_velocity.x, _player.linear_velocity.z).length()
	_smoothed_player_speed = lerpf(_smoothed_player_speed, speed, clampf(delta * 1.6, 0.0, 1.0))

	_update_heat(delta)

	if not joined:
		# Sitting on the grid must not dodge the police: they join on a timer too.
		if player_total >= JOIN_DISTANCE or _heat_clock >= JOIN_SECONDS:
			_join(player_total)
		else:
			_update_hud(player_total)
			return

	_update_police(delta, player_total)
	_update_hud(player_total)


func _player_total_distance() -> float:
	var lap: int = int(_race_manager.get("current_lap"))
	var distance: float = float(_race_manager.get("player_distance"))
	return float(lap - 1) * CurvedTrackBuilder.COURSE_LENGTH + distance


func _update_heat(delta: float) -> void:
	_heat_clock += delta
	var new_heat := mini(1 + int(_heat_clock / SECONDS_PER_HEAT), MAX_HEAT)
	if new_heat != heat:
		heat = new_heat
		peak_heat = maxi(peak_heat, heat)
		heat_changed.emit(heat)
		_show_banner("HEAT %d  ·  THEY'RE GETTING FASTER" % heat, COLOR_RED)


func _join(player_total: float) -> void:
	joined = true
	_spawn_pending = false
	# The course is a loop, so the cruiser can start SPAWN_GAP behind the player
	# even right at the line; _place_police wraps the distance. Spawning on the
	# bumper (the old clamp at distance 0) busted the player about 3 s after joining.
	_police_total = player_total - SPAWN_GAP
	_police_speed = maxf(_smoothed_player_speed, MIN_POLICE_SPEED)
	_police.visible = true
	_place_police(0.0)
	_show_banner("POLICE ON YOUR TAIL", COLOR_RED)


func _update_police(delta: float, player_total: float) -> void:
	gap = player_total - _police_total

	# Target speed rubber-bands on the player; each heat level adds pressure.
	var pressure := 0.93 + 0.022 * float(heat)
	var target := _smoothed_player_speed * pressure
	if gap > CATCH_UP_GAP:
		target *= 1.0 + clampf((gap - CATCH_UP_GAP) / 260.0, 0.0, 0.25)
	elif gap < 30.0:
		# Close behind: stay just under your speed, so holding speed pulls away
		# and only slowing down lets the cruiser catch up.
		target = maxf(target, _smoothed_player_speed * 0.97)
	target = clampf(target, MIN_POLICE_SPEED + 2.0 * float(heat), MAX_POLICE_SPEED)
	_police_speed = move_toward(_police_speed, target, 16.0 * delta)
	_police_total += _police_speed * delta

	# The cruiser never overtakes: it tucks in on the player's bumper and
	# matches speed, which is what lets the bust meter fill when you stall.
	var tail_limit := player_total - TAIL_DISTANCE
	if _police_total > tail_limit:
		_police_total = tail_limit
		_police_speed = minf(_police_speed, maxf(_smoothed_player_speed, 0.0))
	gap = player_total - _police_total

	_place_police(delta)

	# Bust meter: only fills while the police are on the player's bumper.
	if absf(gap) <= BUST_RANGE:
		bust_timer += delta
		if bust_timer >= BUST_SECONDS:
			active = false
			_sound.set_siren(0.0)
			busted.emit()
			return
	else:
		bust_timer = maxf(bust_timer - delta * 1.5, 0.0)

	var closeness := clampf(1.0 - (gap - BUST_RANGE) / 70.0, 0.0, 1.0)
	# The siren is audible from further away than the screen flash shows.
	_sound.set_siren(clampf(1.0 - (gap - BUST_RANGE) / 140.0, 0.0, 1.0))
	_animate_sirens(closeness)


func _place_police(_delta: float) -> void:
	var distance := fposmod(_police_total, CurvedTrackBuilder.COURSE_LENGTH)
	var base := _track.get_course_transform(distance, 0.0)
	# Slide toward the player's lane as the gap closes.
	var local_player := base.affine_inverse() * _player.global_position
	var weave := sin(_flash_clock * 0.7) * 2.2
	var chase_weight := clampf(1.0 - gap / 90.0, 0.0, 1.0)
	var lane := clampf(lerpf(weave, local_player.x, chase_weight), -4.8, 4.8)
	_police.set_race_pose(_track.get_course_transform(distance, lane), _police_speed)


# ------------------------------------------------------------------- police

func _build_police() -> void:
	_police = GHOST_SCENE.instantiate() as GhostCar
	_police.name = "PolicePursuer"
	_police.model_id = POLICE_MODEL_ID
	add_child(_police)
	_police.visible = false

	_red_light = _make_siren_light(Vector3(-0.45, 1.55, 0.0), COLOR_RED)
	_blue_light = _make_siren_light(Vector3(0.45, 1.55, 0.0), COLOR_BLUE)
	_police.add_child(_red_light)
	_police.add_child(_blue_light)


func _make_siren_light(offset: Vector3, color: Color) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = offset
	light.light_color = color
	light.light_energy = 0.0
	light.omni_range = 11.0
	light.shadow_enabled = false
	return light


func _animate_sirens(closeness: float) -> void:
	var phase := fmod(_flash_clock * 5.0, 2.0)
	var red_on := phase < 1.0
	var strength := 0.9 + closeness * 2.6
	_red_light.light_energy = strength if red_on else 0.0
	_blue_light.light_energy = 0.0 if red_on else strength
	# The ghost's own underglow disc follows the siren colour.
	var glow := _police.get_node_or_null("GhostUnderglow") as OmniLight3D
	if glow != null:
		glow.light_color = COLOR_RED if red_on else COLOR_BLUE
		glow.light_energy = 0.9
	_edge_red.modulate.a = (closeness * 0.8) if red_on else closeness * 0.08
	_edge_blue.modulate.a = closeness * 0.08 if red_on else (closeness * 0.8)


# ---------------------------------------------------------------------- HUD

func _build_hud() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "PursuitHUD"
	_layer.layer = 6
	add_child(_layer)

	# Screen-edge siren wash (cheap: two gradient textures, alpha animated).
	_edge_red = _make_edge(true, COLOR_RED)
	_edge_blue = _make_edge(false, COLOR_BLUE)
	_layer.add_child(_edge_red)
	_layer.add_child(_edge_blue)

	_panel = PanelContainer.new()
	_panel.name = "HeatPanel"
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.offset_left = -190.0
	_panel.offset_right = 190.0
	_panel.offset_top = 12.0
	_panel.offset_bottom = 104.0
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.035, 0.07, 0.82)
	style.border_color = Color(1.0, 0.3, 0.28, 0.7)
	style.border_width_bottom = 3
	style.set_corner_radius_all(10)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 10.0
	_panel.add_theme_stylebox_override("panel", style)
	_layer.add_child(_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(box)

	_heat_label = _make_label("HEAT  ★☆☆☆☆", 20, COLOR_GOLD)
	box.add_child(_heat_label)
	_gap_label = _make_label("POLICE  --", 14, Color(0.85, 0.9, 1.0))
	box.add_child(_gap_label)

	_gap_back = ColorRect.new()
	_gap_back.color = Color(1.0, 1.0, 1.0, 0.12)
	_gap_back.custom_minimum_size = Vector2(0, 8)
	_gap_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_gap_back)
	_gap_fill = ColorRect.new()
	_gap_fill.color = Color(0.3, 0.9, 0.6)
	_gap_fill.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_gap_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gap_back.add_child(_gap_fill)

	_warning_label = _make_label("", 22, COLOR_RED)
	_warning_label.anchor_left = 0.5
	_warning_label.anchor_right = 0.5
	_warning_label.offset_left = -260.0
	_warning_label.offset_right = 260.0
	_warning_label.offset_top = 118.0
	_warning_label.offset_bottom = 152.0
	_layer.add_child(_warning_label)

	_banner_label = _make_label("", 30, COLOR_GOLD)
	_banner_label.anchor_left = 0.5
	_banner_label.anchor_right = 0.5
	_banner_label.anchor_top = 0.3
	_banner_label.anchor_bottom = 0.3
	_banner_label.offset_left = -400.0
	_banner_label.offset_right = 400.0
	_banner_label.offset_top = -24.0
	_banner_label.offset_bottom = 24.0
	_banner_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_banner_label.add_theme_constant_override("outline_size", 8)
	_layer.add_child(_banner_label)


func _make_label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _make_edge(left_side: bool, color: Color) -> TextureRect:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(color, 0.85), Color(color, 0.0)])
	gradient.offsets = PackedFloat32Array([0.0, 1.0])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 4
	texture.fill = GradientTexture2D.FILL_LINEAR
	texture.fill_from = Vector2(0.0, 0.5) if left_side else Vector2(1.0, 0.5)
	texture.fill_to = Vector2(1.0, 0.5) if left_side else Vector2(0.0, 0.5)
	var rect := TextureRect.new()
	rect.texture = texture
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.anchor_top = 0.0
	rect.anchor_bottom = 1.0
	if left_side:
		rect.anchor_left = 0.0
		rect.anchor_right = 0.22
	else:
		rect.anchor_left = 0.78
		rect.anchor_right = 1.0
	rect.modulate.a = 0.0
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _set_status_idle() -> void:
	_heat_label.text = "HEAT  ★☆☆☆☆"
	_gap_label.text = "POLICE  ·  NOT YET ON YOUR TAIL"
	_gap_fill.anchor_right = 0.0
	_warning_label.text = ""
	_edge_red.modulate.a = 0.0
	_edge_blue.modulate.a = 0.0


func _show_banner(text: String, color: Color) -> void:
	_banner_label.text = text
	_banner_label.add_theme_color_override("font_color", color)
	_banner_time = 2.4
	_banner_label.visible = true
	_banner_label.modulate.a = 1.0


func _update_hud(_player_total: float) -> void:
	var stars := ""
	for index in range(MAX_HEAT):
		stars += "★" if index < heat else "☆"
	_heat_label.text = "HEAT  " + stars
	_heat_label.add_theme_color_override("font_color", COLOR_RED if heat >= 4 else COLOR_GOLD)
	if not joined:
		_gap_label.text = "POLICE  ·  NOT YET ON YOUR TAIL"
		_gap_fill.anchor_right = 0.0
		_warning_label.text = ""
		return
	var shown_gap := maxf(gap, 0.0)
	_gap_label.text = "POLICE  ·  %d m BEHIND" % roundi(shown_gap)
	# The bar is "safety": full = far away, empty = about to be busted.
	var safety := clampf((shown_gap - BUST_RANGE) / 90.0, 0.0, 1.0)
	_gap_fill.anchor_right = safety
	_gap_fill.color = Color(1.0, 0.25, 0.22).lerp(Color(0.3, 0.9, 0.6), safety)
	if bust_timer > 0.05:
		var remaining := maxf(BUST_SECONDS - bust_timer, 0.0)
		var blink := int(_flash_clock * 8.0) % 2 == 0
		_warning_label.text = "BUSTED IN %.1f" % remaining if blink else ""
	elif gap < 28.0:
		_warning_label.text = "POLICE CLOSING IN — HIT THE NITRO"
	else:
		_warning_label.text = ""
