extends Node

const GHOST_SCENE: PackedScene = preload("res://scenes/ghost_car.tscn")
const COURSE_LENGTH: float = 1000.0
const DRIFT_SESSION_SECONDS: float = 120.0
## Rival pace in seconds per 1 km lap, per stage (index 0 is the faster one;
## Dante is the Mountain Rally champion). Rivals are racing drivers, not
## fixed ghosts: they ease off when they are far ahead of you and push when you
## pull away, so the race stays close without being scripted.
const RIVAL_LAP_TIMES_BY_THEME: Dictionary = {
	1: [52.0, 58.0],
	2: [48.0, 54.0],
	3: [44.0, 50.0],
}
const RIVAL_FINISH_TIMES: Array[float] = [48.0, 54.0]
const RIVAL_CATCH_UP: float = 0.35      # extra speed when you are far ahead
const RIVAL_CATCH_UP_RANGE: float = 200.0
const RIVAL_EASE_OFF: float = 0.25      # speed lost when a rival is far ahead
const RIVAL_EASE_OFF_RANGE: float = 120.0
const RIVAL_ACCELERATION: float = 6.0
const RIVAL_LANES: Array[float] = [-3.6, 3.6]
const RIVAL_NAMES_BY_THEME: Dictionary = {
	1: ["MARCO", "LEO"],
	2: ["KIRA", "VEX"],
	3: ["DANTE", "KIRA"],
}
const RECORDS_PATH: String = "user://records.cfg"
const LAP_OPTIONS: Array[int] = [1, 3, 5]

## "The Midnight League" rewards.
const RP_BY_POSITION: Dictionary = {1: 150, 2: 90, 3: 50}
const DRIFT_RP_RATE: float = 0.05
const DRIFT_RP_CAP: int = 150
const BRIEFING_SECONDS: float = 3.0

const ACCENT_GOLD := Color(1.0, 0.77, 0.34)
const ACCENT_CYAN := Color(0.35, 0.82, 1.0)
const ACCENT_RED := Color(1.0, 0.42, 0.36)
const BUSTED_RED := Color(1.0, 0.3, 0.28)

const STATE_TITLE := 0
const STATE_GARAGE := 1
const STATE_TRACK := 2

@onready var track: CurvedTrackBuilder = get_node("../CurvedTrackBuilder")
@onready var player: PlayerCar = get_node("../Vehicle")
@onready var theme_manager: TrackThemeManager = get_node("../TrackThemeManager")
@onready var sound_manager: SoundManager = get_node("../SoundManager")
@onready var timer_label: Label = get_node("../HUD/TimerLabel")
@onready var distance_label: Label = get_node("../HUD/DistanceLabel")
@onready var rivals_label: Label = get_node("../HUD/RivalsLabel")
@onready var rank_label: Label = get_node("../HUD/RankLabel")
@onready var track_label: Label = get_node("../HUD/TrackLabel")

var elapsed_time: float = 0.0
var player_distance: float = 0.0
var selected_car_id: int = 1
var selected_paint_id: int = 0
var quality_mode: bool = true
var master_volume: float = 70.0
var fullscreen: bool = false

# Career profile ("The Midnight League").
var respect_points: int = 0
var wins: int = 0

var _drift_mode: bool = false
var _drift_score: float = 0.0
var _drift_combo: float = 1.0
var _race_started: bool = false
var _race_finished: bool = false
var _countdown_running: bool = false
var _new_record: bool = false
var _menu_state: int = STATE_TITLE
var total_laps: int = 3
var current_lap: int = 1
var lap_times: Array[float] = []
var best_lap: float = -1.0

var _rivals: Array[Dictionary] = []
var _hud_accumulator: float = 0.0
var _records := ConfigFile.new()

var _overlay_layer: CanvasLayer
var _menu_panel: Control
var _ui_root: Control
var _title_scrim: TextureRect
var _dim_overlay: ColorRect
var _footer: ColorRect
var _footer_label: Label
var _back_button: Button

var _title_state: Control
var _title_menu_buttons: Array[Button] = []
var _title_menu_markers: Array[ColorRect] = []
var _title_menu_actions: Array[Callable] = []
var _title_menu_index: int = 1
var _credits_popup: PanelContainer
var _garage_state: Control
var _track_state: Control

var _car_name_label: Label
var _stage_buttons: Array[Button] = []
var _course_buttons: Array[Button] = []
var _paint_buttons: Array[Button] = []
var _quality_buttons: Array[Button] = []
var _kit_buttons: Array[Button] = []
var _lap_buttons: Array[Button] = []
var sport_kit: bool = false
var _best_label: Label
var _next_button: Button
var _lock_label: Label
var _profile_bar: PanelContainer
var _profile_label: Label

var _briefing_panel: PanelContainer
var _briefing_stage_label: Label
var _briefing_mission_label: Label
var _briefing_rivals_label: Label
var _briefing_open: bool = false
var _briefing_generation: int = 0

var _reward_position_rp: int = 0
var _reward_drift_rp: int = 0
var _reward_total_rp: int = 0

var _settings_popup: PanelContainer
var unlock_all_cars: bool = false
var show_controls_hint: bool = false
var _binding_buttons: Dictionary = {}
var _waiting_action: String = ""
var _controls_popup: PanelContainer
## Gameplay actions the player can rebind. Steering, menu and Esc/Enter stay fixed.
const REBINDABLE_ACTIONS := [
	{"action": "drift", "label": "DRIFT", "key": KEY_SPACE},
	{"action": "nitro", "label": "NITRO", "key": KEY_SHIFT},
	{"action": "recover", "label": "RECOVER", "key": KEY_R},
	{"action": "camera", "label": "CAMERA", "key": KEY_C},
	{"action": "lights", "label": "LIGHTS", "key": KEY_L},
	{"action": "theme_1", "label": "THEME 1", "key": KEY_1},
	{"action": "theme_2", "label": "THEME 2", "key": KEY_2},
	{"action": "theme_3", "label": "THEME 3", "key": KEY_3},
]
const RESERVED_KEYS := [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_W, KEY_A, KEY_S, KEY_D]
var _volume_slider: HSlider
var _music_volume_slider: HSlider
var _fullscreen_toggle: CheckButton
var _music_toggle: CheckButton
var music_enabled: bool = true
var pursuit_enabled: bool = true
var pursuit: Pursuit
var traffic: Traffic
var speed_fx: SpeedFx
var race_hud: RaceHud
var _pursuit_buttons: Array[Button] = []
var _busted: bool = false
var _finish_title_label: Label
var _finish_pursuit_rp_label: Label
var _reward_pursuit_rp: int = 0
var music_volume: float = 70.0
var music: MusicPlayer

var _finish_panel: PanelContainer
var _countdown_label: Label
var _finish_time_label: Label
var _finish_rank_label: Label
var _finish_record_label: Label
var _finish_position_rp_label: Label
var _finish_drift_rp_label: Label
var _finish_total_rp_label: Label
var _finish_rank_reward_label: Label

var _pause_layer: CanvasLayer
var _cinematic_layer: CanvasLayer
var _cinematic_menu_active: bool = false


var _road_mirror: Node3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_road_mirror = preload("res://scripts/road_mirror.gd").new()
	_road_mirror.name = "RoadMirror"
	add_child(_road_mirror)
	_road_mirror.setup(track, player)
	_records.load(RECORDS_PATH)
	_setup_key_bindings()
	var profile := Progression.load_profile()
	respect_points = int(profile["respect_points"])
	wins = int(profile["wins"])
	selected_car_id = clampi(int(_records.get_value("garage", "car", 1)), 1, VehicleVisual.get_model_count())
	if not VehicleVisual.is_unlocked(selected_car_id, respect_points):
		selected_car_id = 1
	selected_paint_id = int(_records.get_value("garage", "paint", 0))
	if selected_paint_id < 0 or selected_paint_id >= VehicleVisual.PAINT_COLORS.size():
		selected_paint_id = 0
	quality_mode = bool(_records.get_value("video", "quality", true))
	master_volume = float(_records.get_value("audio", "volume", 70.0))
	music_volume = clampf(float(_records.get_value("audio", "music_volume", 70.0)), 0.0, 100.0)
	fullscreen = bool(_records.get_value("video", "fullscreen", false))
	music_enabled = bool(_records.get_value("audio", "music", true))
	sport_kit = bool(_records.get_value("garage", "sport_kit", false))
	unlock_all_cars = bool(_records.get_value("garage", "unlock_all", false))
	pursuit_enabled = bool(_records.get_value("race", "pursuit", true))
	total_laps = int(_records.get_value("race", "laps", 3))
	show_controls_hint = bool(_records.get_value("hud", "controls", false))
	if not LAP_OPTIONS.has(total_laps):
		total_laps = 3
	music = get_node_or_null("../Music") as MusicPlayer
	_build_ui()
	theme_manager.theme_changed.connect(_on_theme_changed)
	await get_tree().process_frame
	player.set_vehicle_model(selected_car_id)
	player.set_paint(selected_paint_id)
	player.set_sport_kit(sport_kit)
	_apply_quality()
	var rival_model_ids := _get_rival_model_ids()
	var rival_names := _rival_names_for_theme(theme_manager.active_theme_id)
	for index in range(RIVAL_FINISH_TIMES.size()):
		var ghost := GHOST_SCENE.instantiate() as GhostCar
		ghost.name = "GhostRival%d" % (index + 1)
		ghost.model_id = rival_model_ids[index]
		add_child(ghost)
		ghost.set_race_pose(
			track.get_course_transform(0.0, RIVAL_LANES[index]),
			COURSE_LENGTH / RIVAL_FINISH_TIMES[index]
		)
		_rivals.append({
			"car": ghost,
			"lane": RIVAL_LANES[index],
			"finish_time": RIVAL_FINISH_TIMES[index],
			"name": rival_names[index],
			"total": 0.0,
			"done_at": -1.0,
			"speed": COURSE_LENGTH / RIVAL_FINISH_TIMES[index]
		})
	pursuit = Pursuit.new()
	pursuit.name = "Pursuit"
	pursuit.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(pursuit)
	pursuit.setup(self, player, track, sound_manager)
	traffic = Traffic.new()
	traffic.name = "Traffic"
	traffic.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(traffic)
	traffic.setup(player, track)
	pursuit.busted.connect(_on_busted)
	speed_fx = SpeedFx.new()
	add_child(speed_fx)
	speed_fx.process_mode = Node.PROCESS_MODE_PAUSABLE
	speed_fx.setup(player)
	_hide_legacy_hud()
	_apply_controls_hint()
	var hud_layer := get_node_or_null("../HUD") as CanvasLayer
	if hud_layer != null:
		race_hud = RaceHud.new()
		hud_layer.add_child(race_hud)
		race_hud.setup(self, player, track, pursuit)
	player.reset_for_race()
	player.set_race_control(false)
	_on_theme_changed(theme_manager.active_theme_id, theme_manager.get_theme_name())
	_update_hud()
	_play_intro_then_title()


## The intro clip runs once at launch; the title screen (and its music) start
## when it ends or is skipped.
func _play_intro_then_title() -> void:
	var intro := IntroVideo.new()
	add_child(intro)
	intro.finished.connect(func() -> void: _set_state(STATE_TITLE))


func _input(event: InputEvent) -> void:
	if _waiting_action != "":
		if event is InputEventKey and event.pressed and not event.echo:
			get_viewport().set_input_as_handled()
			var key := (event as InputEventKey).keycode
			if key == KEY_ESCAPE:
				_waiting_action = ""
				_refresh_binding_buttons()
			elif not key in RESERVED_KEYS:
				var action := _waiting_action
				_waiting_action = ""
				_rebind(action, key)
		return
	if not _briefing_open:
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		_confirm_briefing()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_ESCAPE:
		_cancel_briefing()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		if _race_started and not _race_finished:
			_set_paused(not get_tree().paused)
		elif _menu_state != STATE_TITLE and not _race_started:
			_set_state(_menu_state - 1)
		return
	if get_tree().paused:
		return
	if _race_started or _countdown_running or _race_finished:
		return
	if _menu_state == STATE_TITLE and event.keycode in [KEY_UP, KEY_DOWN]:
		if _settings_popup.visible or _credits_popup.visible:
			return
		var step := -1 if event.keycode == KEY_UP else 1
		_focus_title_menu(posmod(_title_menu_index + step, _title_menu_buttons.size()))
		return
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		match _menu_state:
			STATE_TITLE:
				_activate_title_menu(_title_menu_index)
			STATE_GARAGE:
				if _car_unlocked(selected_car_id):
					_set_state(STATE_TRACK)
			STATE_TRACK:
				_start_race()


func _process(delta: float) -> void:
	if _road_mirror != null:
		_road_mirror.wanted = quality_mode and theme_manager.active_theme_id == 2 and not _drift_mode and _menu_state != STATE_GARAGE
	if get_tree().paused:
		return
	if _race_started and not _race_finished:
		elapsed_time += delta
		# Drift earns respect in league races too, not only in the arena.
		_update_drift_score(delta)
		if not _drift_mode:
			player_distance = maxf(
				player_distance,
				track.get_nearest_course_distance(player.global_position, player_distance)
			)

	if _race_started and not _race_finished and not _drift_mode:
		_update_rivals(delta)
	_hud_accumulator += delta
	if _hud_accumulator >= 0.1:
		_hud_accumulator = 0.0
		_update_hud()
	if _race_started and not _race_finished:
		if _drift_mode and elapsed_time >= DRIFT_SESSION_SECONDS:
			_finish_race()
		elif not _drift_mode and player_distance >= COURSE_LENGTH - 2.0:
			_complete_lap()


func _update_drift_score(delta: float) -> void:
	var speed_kmh := player.linear_velocity.length() * 3.6
	var slip := absf(player.get_slip_angle())
	if player._is_drifting and slip > 0.09 and speed_kmh > 12.0:
		_drift_combo = minf(_drift_combo + delta * 0.55, 4.0)
		_drift_score += speed_kmh * slip * delta * 2.6 * _drift_combo
	else:
		_drift_combo = move_toward(_drift_combo, 1.0, delta * 1.2)


func _set_state(state: int) -> void:
	_menu_state = clampi(state, STATE_TITLE, STATE_TRACK)
	if pursuit != null:
		pursuit.stop()
	if traffic != null:
		traffic.stop()
	if music != null:
		music.play_menu()
	_menu_panel.visible = true
	_title_state.visible = _menu_state == STATE_TITLE
	_garage_state.visible = _menu_state == STATE_GARAGE
	_track_state.visible = _menu_state == STATE_TRACK
	_title_scrim.visible = _menu_state == STATE_TITLE
	_dim_overlay.visible = _menu_state == STATE_TRACK
	_back_button.visible = _menu_state != STATE_TITLE
	_profile_bar.visible = true
	if _finish_panel != null:
		_finish_panel.visible = false
	_overlay_layer.visible = true
	var hud := get_node_or_null("../HUD") as CanvasLayer
	if hud != null:
		hud.visible = false
	player.set_garage_view(true)
	player.set_garage_stage(_menu_state == STATE_GARAGE)
	match _menu_state:
		STATE_GARAGE:
			player.set_garage_framing(0.0)
		STATE_TRACK:
			player.set_garage_framing(-3.0)
		_:
			# TITLE: car framed center-left, menu column on the right.
			player.set_garage_framing(3.0)
	if _menu_state == STATE_TITLE and not _title_menu_buttons.is_empty():
		_focus_title_menu(_title_menu_index)
	if _cinematic_layer != null:
		_cinematic_menu_active = true
		_update_cinematic_overlay()
	player.set_menu_reflections(true)
	for rival in _rivals:
		var ghost: GhostCar = rival["car"]
		ghost.visible = false
	_refresh_selection()


func _set_menu_visible(value: bool) -> void:
	_overlay_layer.visible = value
	_menu_panel.visible = value
	var hud := get_node_or_null("../HUD") as CanvasLayer
	if hud != null:
		hud.visible = not value
	if player != null:
		player.set_garage_view(value)
	for rival in _rivals:
		var ghost: GhostCar = rival["car"]
		ghost.visible = not value and not _drift_mode


func _start_race() -> void:
	_show_briefing()


func _stage_briefing() -> Dictionary:
	if _drift_mode:
		return {
			"title": "PRACTICE: DRIFT ARENA",
			"mission": "Bank drift points before the next league night.",
		}
	match theme_manager.active_theme_id:
		1:
			return {
				"title": "STAGE 1: SUNSET COAST",
				"mission": "Prove you deserve a seat in the league before the sun drops.",
			}
		3:
			return {
				"title": "STAGE 3: MOUNTAIN RALLY",
				"mission": "Take down Dante, the league champion, on his home mountain asphalt.",
			}
		_:
			return {
				"title": "STAGE 2: MIDNIGHT NEON",
				"mission": "Own the wet streets before the neon fades.",
			}


func _show_briefing() -> void:
	if _briefing_open or _countdown_running or _race_started:
		return
	_briefing_open = true
	_briefing_generation += 1
	var generation := _briefing_generation
	var briefing := _stage_briefing()
	_briefing_stage_label.text = str(briefing["title"])
	_briefing_mission_label.text = str(briefing["mission"])
	var rival_line := "RIVALS  ·  "
	for index in range(_rivals.size()):
		if index > 0:
			rival_line += "   /   "
		rival_line += _rival_display_name(index)
	if pursuit_enabled and not _drift_mode:
		rival_line += "\nPOLICE PURSUIT  ·  HEAT RISES EVERY 18 s  ·  DON'T GET CAUGHT"
	_briefing_rivals_label.text = rival_line
	_briefing_panel.visible = true
	_overlay_layer.visible = true
	_menu_panel.visible = true
	_track_state.visible = false
	_back_button.visible = false
	_settings_popup.visible = false
	_finish_panel.visible = false
	var timer := get_tree().create_timer(BRIEFING_SECONDS)
	timer.timeout.connect(func() -> void:
		if _briefing_open and generation == _briefing_generation:
			_confirm_briefing()
	)


func _confirm_briefing() -> void:
	if not _briefing_open:
		return
	_briefing_open = false
	_briefing_generation += 1
	_briefing_panel.visible = false
	_start_countdown()


func _cancel_briefing() -> void:
	if not _briefing_open:
		return
	_briefing_open = false
	_briefing_generation += 1
	_briefing_panel.visible = false
	_set_state(STATE_TRACK)


func _start_countdown() -> void:
	if _countdown_running or _race_started:
		return
	_countdown_running = true
	_busted = false
	if race_hud != null:
		race_hud.rebuild_map()
	_reset_rivals()
	if pursuit != null:
		pursuit.stop()
	if traffic != null:
		traffic.stop()
	if music != null:
		music.play_race()
	if _cinematic_layer != null:
		_cinematic_menu_active = false
		_update_cinematic_overlay()
	player.set_menu_reflections(false)
	_overlay_layer.visible = true
	_menu_panel.visible = false
	_finish_panel.visible = false
	_settings_popup.visible = false
	_new_record = false
	if _drift_mode:
		player.reset_for_drift()
	else:
		player.reset_for_race()
	player.set_race_control(false)
	player.set_garage_view(false)
	var hud := get_node_or_null("../HUD") as CanvasLayer
	if hud != null:
		hud.visible = true
	for rival in _rivals:
		var ghost: GhostCar = rival["car"]
		ghost.visible = not _drift_mode
	for count in ["3", "2", "1"]:
		_countdown_label.text = count
		_countdown_label.visible = true
		sound_manager.play_countdown_beep()
		await get_tree().create_timer(1.0).timeout
	_countdown_label.text = "GO!"
	sound_manager.play_countdown_beep(true)
	await get_tree().create_timer(0.4).timeout
	_countdown_label.visible = false
	_overlay_layer.visible = false
	elapsed_time = 0.0
	player_distance = 0.0
	_drift_score = 0.0
	_drift_combo = 1.0
	current_lap = 1
	lap_times.clear()
	best_lap = -1.0
	_race_finished = false
	_race_started = true
	_countdown_running = false
	player.set_race_control(true)
	if pursuit_enabled and not _drift_mode:
		pursuit.start()
	if not _drift_mode:
		traffic.start()


func _on_busted() -> void:
	if _race_started and not _race_finished:
		_finish_race(true)


func _finish_race(was_busted: bool = false) -> void:
	_busted = was_busted
	_race_finished = true
	_race_started = false
	var escaped_heat := 1
	if pursuit != null:
		escaped_heat = pursuit.peak_heat
		pursuit.stop()
	if traffic != null:
		traffic.stop()
	player.stop_after_finish()
	_set_paused(false)
	var final_rank := _calculate_rank(not _busted and not _drift_mode)
	_overlay_layer.visible = true
	_menu_panel.visible = false
	_settings_popup.visible = false
	if _drift_mode:
		_finish_time_label.text = "DRIFT SCORE   %06d" % roundi(_drift_score)
		_finish_rank_label.text = "SESSION TIME   " + _format_time(elapsed_time)
		_finish_record_label.text = ""
	elif _busted:
		var covered := float(current_lap - 1) * COURSE_LENGTH + minf(player_distance, COURSE_LENGTH)
		_finish_time_label.text = "CAUGHT AT   " + _format_time(elapsed_time)
		_finish_rank_label.text = "DISTANCE   %d m  ·  HEAT %d" % [roundi(covered), escaped_heat]
		_finish_record_label.text = "The police shut you down. Stay ahead and use your nitro."
	else:
		var previous_best := _get_best_time()
		_new_record = previous_best < 0.0 or elapsed_time < previous_best
		if _new_record:
			_save_best_time(elapsed_time)
			_finish_record_label.text = "NEW RECORD  ·  " + _format_time(elapsed_time)
		else:
			_finish_record_label.text = "BEST  ·  " + _format_time(previous_best)
		_finish_time_label.text = "FINAL TIME   " + _format_time(elapsed_time)
		_finish_rank_label.text = "POSITION   " + _ordinal(final_rank)
	if _busted:
		_finish_title_label.text = "BUSTED!"
		_finish_title_label.add_theme_color_override("font_color", BUSTED_RED)
	else:
		_finish_title_label.text = "ESCAPED!  STAGE COMPLETE" if (pursuit_enabled and not _drift_mode) else "STAGE COMPLETE"
		_finish_title_label.add_theme_color_override("font_color", ACCENT_GOLD)
	_award_race_rewards(final_rank)
	_finish_panel.visible = true
	_refresh_selection()
	_update_hud()


func _award_race_rewards(final_rank: int) -> void:
	var rank_before := Progression.rank_name(respect_points)
	_reward_position_rp = 0
	_reward_pursuit_rp = 0
	_finish_pursuit_rp_label.visible = false
	_reward_drift_rp = clampi(roundi(_drift_score * DRIFT_RP_RATE), 0, DRIFT_RP_CAP)
	if _drift_mode:
		_finish_position_rp_label.text = "DRIFT BONUS   +%d RP" % _reward_drift_rp
		_finish_drift_rp_label.text = "SESSION TIME   " + _format_time(elapsed_time)
	elif _busted:
		_finish_position_rp_label.text = "BUSTED   +0 RP"
		_finish_drift_rp_label.text = "DRIFT BONUS   +%d RP" % _reward_drift_rp
	else:
		_reward_position_rp = int(RP_BY_POSITION.get(final_rank, 50))
		if final_rank == 1:
			wins += 1
		_finish_position_rp_label.text = "%s PLACE   +%d RP" % [_ordinal(final_rank).to_upper(), _reward_position_rp]
		_finish_drift_rp_label.text = "DRIFT BONUS   +%d RP" % _reward_drift_rp
		if pursuit_enabled:
			_reward_pursuit_rp = pursuit.escape_bonus_rp()
			_finish_pursuit_rp_label.text = "ESCAPE BONUS  ·  HEAT %d   +%d RP" % [pursuit.peak_heat, _reward_pursuit_rp]
			_finish_pursuit_rp_label.visible = true
	_reward_total_rp = _reward_position_rp + _reward_drift_rp + _reward_pursuit_rp
	respect_points += _reward_total_rp
	Progression.save_profile(respect_points, wins)
	_finish_total_rp_label.text = "TOTAL   +%d RP" % _reward_total_rp
	var rank_after := Progression.rank_name(respect_points)
	if rank_after != rank_before:
		_finish_rank_reward_label.text = "RANK UP!   %s  ·  %d RP" % [rank_after, respect_points]
	else:
		_finish_rank_reward_label.text = "RANK   %s  ·  %d RP" % [rank_after, respect_points]
	_refresh_profile()


func _play_again() -> void:
	_start_race()


func _return_to_menu() -> void:
	_set_paused(false)
	_reset_session_ui()
	_race_started = false
	_race_finished = false
	_countdown_running = false
	elapsed_time = 0.0
	player_distance = 0.0
	_drift_score = 0.0
	_drift_combo = 1.0
	_settings_popup.visible = false
	player.set_race_control(false)
	if _drift_mode:
		player.reset_for_drift()
	else:
		player.reset_for_race()
	# Back to the title screen, as on launch, with the car already on the grid.
	_set_state(STATE_TITLE)


func _continue_to_garage() -> void:
	_set_paused(false)
	_reset_session_ui()
	_race_started = false
	_race_finished = false
	_countdown_running = false
	elapsed_time = 0.0
	player_distance = 0.0
	_drift_score = 0.0
	_drift_combo = 1.0
	_settings_popup.visible = false
	player.set_race_control(false)
	if _drift_mode:
		player.reset_for_drift()
	else:
		player.reset_for_race()
	_set_state(STATE_GARAGE)


func _reset_session_ui() -> void:
	_countdown_label.visible = false
	_briefing_panel.visible = false
	_briefing_open = false
	_briefing_generation += 1
	_finish_panel.visible = false


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	if _pause_layer != null:
		_pause_layer.visible = paused


func _complete_lap() -> void:
	var lap_time := elapsed_time - (0.0 if lap_times.is_empty() else 0.0)
	for previous in lap_times:
		lap_time += 0.0  # Not used, lap_times stores individual splits.
	var current_lap_time := elapsed_time
	if lap_times.size() > 0:
		current_lap_time = elapsed_time - lap_times.reduce(func(a, b): return a + b, 0.0)
	lap_times.append(current_lap_time)
	if best_lap < 0.0 or current_lap_time < best_lap:
		best_lap = current_lap_time

	if current_lap >= total_laps:
		_finish_race()
	else:
		current_lap += 1
		player_distance = 0.0
		# Car is already near the start since the track loops.
		_update_hud()


func _select_theme(theme_id: int) -> void:
	theme_manager.apply_theme(theme_id)
	_refresh_selection()


func _toggle_pursuit() -> void:
	pursuit_enabled = not pursuit_enabled
	_records.set_value("race", "pursuit", pursuit_enabled)
	_records.save(RECORDS_PATH)
	_refresh_selection()


func _select_laps(lap_count: int) -> void:
	total_laps = lap_count
	_records.set_value("race", "laps", total_laps)
	_records.save(RECORDS_PATH)
	_refresh_selection()


func _select_course_mode(use_drift_arena: bool) -> void:
	_drift_mode = use_drift_arena
	theme_manager.set_drift_arena_active(use_drift_arena)
	_on_theme_changed(theme_manager.active_theme_id, theme_manager.get_theme_name())
	for rival in _rivals:
		var ghost: GhostCar = rival["car"]
		ghost.visible = false
	var crowd := get_node_or_null("../Crowd") as Node3D
	if crowd != null:
		crowd.visible = not use_drift_arena
	if use_drift_arena:
		player.reset_for_drift()
	else:
		player.reset_for_race()
	_refresh_selection()


func _select_paint(paint_id: int) -> void:
	selected_paint_id = clampi(paint_id, 0, VehicleVisual.PAINT_COLORS.size() - 1)
	player.set_paint(selected_paint_id)
	_records.set_value("garage", "paint", selected_paint_id)
	_records.save(RECORDS_PATH)
	_refresh_selection()


func _select_sport_kit(enabled: bool) -> void:
	sport_kit = enabled
	player.set_sport_kit(enabled)
	_records.set_value("garage", "sport_kit", enabled)
	_records.save(RECORDS_PATH)
	_refresh_selection()


func _cycle_car(step: int) -> void:
	var count := VehicleVisual.get_model_count()
	selected_car_id = ((selected_car_id - 1 + step + count) % count) + 1
	_apply_selected_car()
	_refresh_selection()


func _select_car_model(model_id: int) -> void:
	selected_car_id = clampi(model_id, 1, VehicleVisual.get_model_count())
	_apply_selected_car()
	_refresh_selection()


func _apply_selected_car() -> void:
	player.set_vehicle_model(selected_car_id)
	player.set_paint(selected_paint_id)
	if _car_unlocked(selected_car_id):
		_records.set_value("garage", "car", selected_car_id)
		_records.save(RECORDS_PATH)
	_on_car_changed()


func _car_unlocked(model_id: int) -> bool:
	if unlock_all_cars:
		return true
	return VehicleVisual.is_unlocked(model_id, respect_points)


func _on_car_changed() -> void:
	# Rivals always drive the two models the player is not using.
	var rival_model_ids := _get_rival_model_ids()
	for index in range(_rivals.size()):
		var ghost: GhostCar = _rivals[index]["car"]
		ghost.set_vehicle_model(rival_model_ids[index])


func _get_rival_model_ids() -> Array[int]:
	var result: Array[int] = []
	for model_id in range(1, VehicleVisual.get_model_count() + 1):
		if model_id != selected_car_id:
			result.append(model_id)
	return result


func _on_theme_changed(theme_id: int, theme_name: String) -> void:
	var stage_prefix := "DRIFT ARENA  ·  " if _drift_mode else ""
	track_label.text = stage_prefix + "[%d] %s" % [theme_id, theme_name]
	_apply_rival_names(_rival_names_for_theme(theme_id))
	_apply_rival_pace(theme_id)
	_apply_quality()
	_refresh_selection()


func _rival_names_for_theme(theme_id: int) -> Array[String]:
	var names: Array = RIVAL_NAMES_BY_THEME.get(theme_id, RIVAL_NAMES_BY_THEME[2])
	var result: Array[String] = [str(names[0]), str(names[1])]
	return result


func _apply_rival_names(names: Array[String]) -> void:
	for index in range(_rivals.size()):
		if index < names.size():
			_rivals[index]["name"] = names[index]


func _rival_display_name(index: int) -> String:
	if index < 0 or index >= _rivals.size():
		return ""
	var rival_name := str(_rivals[index]["name"])
	if theme_manager.active_theme_id == 3 and index == 0:
		rival_name += " (CHAMPION)"
	return rival_name


func _select_quality(use_quality: bool) -> void:
	quality_mode = use_quality
	_records.set_value("video", "quality", quality_mode)
	_records.save(RECORDS_PATH)
	_apply_quality()
	_refresh_selection()


func _update_cinematic_overlay() -> void:
	if _cinematic_layer == null:
		return
	# The GRAPHICS switch owns the grain/vignette pass, same as glow and rain.
	_cinematic_layer.visible = _cinematic_menu_active and quality_mode


func _apply_quality() -> void:
	var world: WorldEnvironment = get_node_or_null("../WorldEnvironment")
	if world == null:
		return
	var weather: Weather = get_node_or_null("../Weather")
	var environment := world.environment
	var is_night := theme_manager.active_theme_id == 2
	environment.glow_enabled = quality_mode and is_night
	if weather != null:
		weather.set_rain(quality_mode and is_night and not _drift_mode and not _race_started)
	track.set_real_reflections(false)
	if speed_fx != null:
		speed_fx.enabled = quality_mode
	get_tree().root.scaling_3d_scale = 1.0
	_update_cinematic_overlay()


func _race_length() -> float:
	return float(total_laps) * COURSE_LENGTH


func _reset_rivals() -> void:
	for index in range(_rivals.size()):
		var rival: Dictionary = _rivals[index]
		var speed := COURSE_LENGTH / float(rival["finish_time"])
		rival["total"] = 0.0
		rival["done_at"] = -1.0
		rival["speed"] = speed
		var ghost: GhostCar = rival["car"]
		ghost.set_race_pose(track.get_course_transform(0.0, float(rival["lane"])), 0.0)


func _apply_rival_pace(theme_id: int) -> void:
	var lap_times: Array = RIVAL_LAP_TIMES_BY_THEME.get(theme_id, RIVAL_LAP_TIMES_BY_THEME[2])
	for index in range(_rivals.size()):
		if index < lap_times.size():
			_rivals[index]["finish_time"] = float(lap_times[index])


func _update_rivals(delta: float) -> void:
	var race_length := _race_length()
	var player_total := _player_total_distance()
	for rival in _rivals:
		var ghost: GhostCar = rival["car"]
		if float(rival["done_at"]) >= 0.0:
			continue
		var base_speed := COURSE_LENGTH / float(rival["finish_time"])
		var ahead_by := float(rival["total"]) - player_total  # + = rival is ahead
		var factor := 1.0
		if ahead_by < 0.0:
			factor += clampf(-ahead_by / RIVAL_CATCH_UP_RANGE, 0.0, 1.0) * RIVAL_CATCH_UP
		else:
			factor -= clampf(ahead_by / RIVAL_EASE_OFF_RANGE, 0.0, 1.0) * RIVAL_EASE_OFF
		var speed := move_toward(float(rival["speed"]), base_speed * factor, RIVAL_ACCELERATION * delta)
		rival["speed"] = speed
		var total := minf(float(rival["total"]) + speed * delta, race_length)
		rival["total"] = total
		if total >= race_length:
			rival["done_at"] = elapsed_time
			speed = 0.0
		ghost.set_race_pose(
			track.get_course_transform(fposmod(total, COURSE_LENGTH), float(rival["lane"])),
			speed
		)


func _player_total_distance() -> float:
	return float(current_lap - 1) * COURSE_LENGTH + minf(player_distance, COURSE_LENGTH)


func _rival_total_distance(rival: Dictionary) -> float:
	return float(rival["total"])


func _calculate_rank(player_finished: bool = false) -> int:
	# Whole-race distances (a per-lap player distance used to drop the position
	# from lap 2 onwards). Once the player has crossed the line, only rivals
	# that finished before them are ahead.
	var rank := 1
	var player_total := _player_total_distance()
	for rival in _rivals:
		if player_finished:
			if float(rival["done_at"]) >= 0.0:
				rank += 1
		elif float(rival["total"]) > player_total:
			rank += 1
	return rank


## Live standings for the HUD, best first. Each entry: name, total, player.
func get_standings() -> Array[Dictionary]:
	var entries: Array[Dictionary] = [
		{"name": "YOU", "total": _player_total_distance(), "player": true}
	]
	for rival in _rivals:
		entries.append({
			"name": str(rival["name"]).to_upper(),
			"total": _rival_total_distance(rival),
			"player": false
		})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if is_equal_approx(float(a["total"]), float(b["total"])):
			return bool(a["player"]) and not bool(b["player"])
		return float(a["total"]) > float(b["total"])
	)
	return entries


func get_drift_seconds_left() -> int:
	return maxi(0, ceili(DRIFT_SESSION_SECONDS - elapsed_time))


func _update_hud() -> void:
	timer_label.text = ("FINISH " if _race_finished else "TIME ") + _format_time(elapsed_time)
	if not _drift_mode and lap_times.size() > 0:
		timer_label.text += "  LAP " + _format_time(lap_times[lap_times.size() - 1])
	if _drift_mode:
		distance_label.text = "DRIFT SCORE  %06d" % roundi(_drift_score)
		rank_label.text = "COMBO  x%.1f" % _drift_combo
		rivals_label.text = "DRIFT ARENA  ·  %d s LEFT" % maxi(0, ceili(DRIFT_SESSION_SECONDS - elapsed_time))
		return
	distance_label.text = "LAP %d/%d  ·  %04d m" % [
		current_lap,
		total_laps,
		roundi(minf(player_distance, COURSE_LENGTH))
	]
	rank_label.text = "POSITION  " + _ordinal(_calculate_rank())
	var rival_text := "RIVALS "
	for index in range(_rivals.size()):
		var rival: Dictionary = _rivals[index]
		var progress := clampf(float(rival["total"]) / _race_length(), 0.0, 1.0)
		if index > 0:
			rival_text += "  "
		rival_text += "%s %02d%%" % [rival["name"], roundi(progress * 100.0)]
	rivals_label.text = rival_text


func _record_key() -> String:
	return "%d_%s_%d" % [
		theme_manager.active_theme_id,
		"drift" if _drift_mode else "race",
		selected_car_id
	]


func _get_best_time() -> float:
	if not _records.has_section_key("best", _record_key()):
		return -1.0
	return float(_records.get_value("best", _record_key(), -1.0))


func _save_best_time(seconds: float) -> void:
	_records.set_value("best", _record_key(), seconds)
	_records.save(RECORDS_PATH)


func _refresh_selection() -> void:
	var theme_id := theme_manager.active_theme_id
	for index in range(_stage_buttons.size()):
		_apply_button_style(_stage_buttons[index], ACCENT_CYAN, index + 1 == theme_id)
	for index in range(_course_buttons.size()):
		_apply_button_style(_course_buttons[index], ACCENT_GOLD, (index == 1) == _drift_mode)
	for index in range(_paint_buttons.size()):
		_apply_button_style(_paint_buttons[index], ACCENT_CYAN, index == selected_paint_id)
	for index in range(_quality_buttons.size()):
		_apply_button_style(_quality_buttons[index], ACCENT_GOLD, (index == 0) == quality_mode)
	for index in range(_kit_buttons.size()):
		_apply_button_style(_kit_buttons[index], ACCENT_GOLD, (index == 1) == sport_kit)
	for index in range(_lap_buttons.size()):
		_apply_button_style(_lap_buttons[index], ACCENT_CYAN, LAP_OPTIONS[index] == total_laps)
	for button in _pursuit_buttons:
		_apply_button_style(button, ACCENT_RED, pursuit_enabled and not _drift_mode)
		button.text = "POLICE: " + ("ON" if pursuit_enabled else "OFF")
		button.disabled = _drift_mode
	if _car_name_label != null:
		_car_name_label.text = VehicleVisual.get_model_name(selected_car_id)
	var unlocked := _car_unlocked(selected_car_id)
	if _lock_label != null:
		_lock_label.visible = not unlocked
		if not unlocked:
			_lock_label.text = "LOCKED  —  REQUIRES %d RP" % VehicleVisual.get_unlock_rp(selected_car_id)
	if _next_button != null:
		_next_button.disabled = not unlocked
	if _best_label != null:
		var best := _get_best_time()
		_best_label.text = "BEST  ·  --:--.-" if best < 0.0 else "BEST  ·  " + _format_time(best)
	_refresh_profile()


func _refresh_profile() -> void:
	if _profile_label == null:
		return
	_profile_label.text = "RANK: %s   |   RP: %d   |   WINS: %d" % [
		Progression.rank_name(respect_points),
		respect_points,
		wins
	]


func _format_time(time_seconds: float) -> String:
	var minutes := int(time_seconds / 60.0)
	var seconds := fmod(time_seconds, 60.0)
	return "%02d:%04.1f" % [minutes, seconds]


# ---------------------------------------------------------------- UI building

func _hide_legacy_hud() -> void:
	## RaceHud replaces the old label stack. The nodes stay in main.tscn
	## because PlayerCar and this script still write to them, but they are hidden.
	var hud := get_node_or_null("../HUD") as CanvasLayer
	if hud == null:
		return
	for node_name in [
		"SpeedPanel", "SpeedLabel", "TimerLabel", "DistanceLabel", "RivalsLabel",
		"RankLabel", "NitroTitle", "NitroBar", "TrackLabel"
	]:
		var item := hud.get_node_or_null(node_name) as CanvasItem
		if item != null:
			item.visible = false


func _build_ui() -> void:
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.name = "RaceOverlays"
	_overlay_layer.layer = 20
	add_child(_overlay_layer)

	_ui_root = Control.new()
	_ui_root.name = "MenuRoot"
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_layer.add_child(_ui_root)
	_menu_panel = _ui_root

	_title_scrim = TextureRect.new()
	_title_scrim.name = "TitleScrim"
	_title_scrim.anchor_left = 0.42
	_title_scrim.anchor_right = 1.0
	_title_scrim.anchor_bottom = 1.0
	_title_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var scrim_gradient := Gradient.new()
	scrim_gradient.set_offset(0, 0.0)
	scrim_gradient.set_color(0, Color(0.012, 0.016, 0.03, 0.0))
	scrim_gradient.set_offset(1, 1.0)
	scrim_gradient.set_color(1, Color(0.012, 0.016, 0.03, 0.78))
	var scrim_texture := GradientTexture2D.new()
	scrim_texture.gradient = scrim_gradient
	scrim_texture.fill_from = Vector2(0.0, 0.0)
	scrim_texture.fill_to = Vector2(1.0, 0.0)
	_title_scrim.texture = scrim_texture
	_title_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_title_scrim.stretch_mode = TextureRect.STRETCH_SCALE
	_ui_root.add_child(_title_scrim)

	_dim_overlay = ColorRect.new()
	_dim_overlay.color = Color(0.012, 0.016, 0.03, 0.42)
	_dim_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_dim_overlay)

	# Menu screens live in their own container so the briefing and finish
	# panels can hide them without hiding the whole overlay layer.
	var menu_content := Control.new()
	menu_content.name = "MenuContent"
	menu_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(menu_content)
	_menu_panel = menu_content

	_build_title_state()
	_build_garage_state()
	_build_track_state()
	_build_profile_bar()
	_build_footer()
	_build_back_button()
	_build_settings_popup()
	_build_controls_popup()
	_build_credits_panel()
	_build_finish_panel()
	_build_briefing_panel()
	_build_pause_overlay()
	_build_cinematic_overlay()

	_countdown_label = _make_overlay_label("", 84, ACCENT_GOLD)
	_countdown_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_countdown_label.offset_left = -200
	_countdown_label.offset_top = -90
	_countdown_label.offset_right = 200
	_countdown_label.offset_bottom = 90
	_countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_countdown_label.visible = false
	_countdown_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_countdown_label)
	_apply_audio_settings()


func _build_title_state() -> void:
	_title_state = Control.new()
	_title_state.name = "TitleState"
	_title_state.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_panel.add_child(_title_state)

	# Small brand mark top-left; the night street behind is the hero now.
	var logo := TextureRect.new()
	logo.texture = load("res://assets/ui/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.position = Vector2(28.0, 16.0)
	logo.size = Vector2(320.0, 180.0)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_state.add_child(logo)

	# Vertical menu column on the right, over the gradient scrim.
	var box := VBoxContainer.new()
	box.anchor_left = 1.0
	box.anchor_right = 1.0
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.offset_left = -452.0
	box.offset_right = -120.0
	box.offset_top = -186.0
	box.offset_bottom = 186.0
	box.add_theme_constant_override("separation", 14)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_state.add_child(box)

	var labels: Array[String] = ["GARAGE", "START RACE", "SETTINGS", "CREDITS", "QUIT"]
	_title_menu_actions = [
		func() -> void: _set_state(STATE_GARAGE),
		func() -> void: _set_state(STATE_TRACK),
		func() -> void: _open_settings(),
		func() -> void: _open_credits(),
		func() -> void: get_tree().quit(),
	]
	for index in range(labels.size()):
		box.add_child(_make_title_menu_item(labels[index], index))
	_focus_title_menu(_title_menu_index)


func _make_title_menu_item(label_text: String, index: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var marker := ColorRect.new()
	marker.custom_minimum_size = Vector2(5.0, 38.0)
	marker.color = ACCENT_GOLD
	marker.visible = false
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(marker)
	_title_menu_markers.append(marker)

	var button := Button.new()
	button.text = label_text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(300.0, 52.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 30)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var flat := StyleBoxEmpty.new()
	button.add_theme_stylebox_override("normal", flat)
	button.add_theme_stylebox_override("hover", flat)
	button.add_theme_stylebox_override("pressed", flat)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.pressed.connect(_activate_title_menu.bind(index))
	button.mouse_entered.connect(_focus_title_menu.bind(index))
	row.add_child(button)
	_title_menu_buttons.append(button)
	return row


func _focus_title_menu(index: int) -> void:
	if _title_menu_buttons.is_empty():
		return
	_title_menu_index = clampi(index, 0, _title_menu_buttons.size() - 1)
	for item in range(_title_menu_buttons.size()):
		var focused := item == _title_menu_index
		_title_menu_markers[item].visible = focused
		_title_menu_buttons[item].add_theme_color_override(
			"font_color",
			Color.WHITE if focused else Color(0.78, 0.84, 0.95, 0.55)
		)
		_title_menu_buttons[item].add_theme_color_override("font_hover_color", Color.WHITE)
		_title_menu_buttons[item].add_theme_color_override("font_pressed_color", Color.WHITE)


func _activate_title_menu(index: int) -> void:
	if index < 0 or index >= _title_menu_actions.size():
		return
	if _settings_popup.visible or _credits_popup.visible:
		return
	var action: Callable = _title_menu_actions[index]
	action.call()


func _build_credits_panel() -> void:
	_credits_popup = _make_center_panel("CreditsPopup", Vector2(520, 370))
	_credits_popup.visible = false
	_ui_root.add_child(_credits_popup)

	var contents := VBoxContainer.new()
	contents.add_theme_constant_override("separation", 10)
	_credits_popup.add_child(contents)
	contents.add_child(_make_overlay_label("NIGHTLINE PURSUIT", 28, ACCENT_GOLD))
	contents.add_child(_make_overlay_label("A midnight street racing time trial", 14, Color(0.9, 0.94, 1.0)))
	contents.add_child(_make_overlay_label("THE MIDNIGHT LEAGUE", 12, ACCENT_CYAN))
	contents.add_child(_make_overlay_label(
		"Nine imported cars  ·  three night stages  ·  two rivals per race",
		12, Color(0.72, 0.78, 0.9)
	))
	contents.add_child(_make_overlay_label(
		"Engine, tire and countdown audio synthesized at runtime",
		12, Color(0.72, 0.78, 0.9)
	))
	contents.add_child(_make_overlay_label(
		"Soundtrack: menu.ogg / race.ogg",
		12, Color(0.72, 0.78, 0.9)
	))
	contents.add_child(_make_overlay_label(
		"Mountain trees: Jagobo (Sketchfab), CC BY 4.0",
		12, Color(0.72, 0.78, 0.9)
	))
	contents.add_child(_make_overlay_label("Made with Godot 4", 12, Color(0.72, 0.78, 0.9)))
	var close := _make_menu_button("CLOSE", ACCENT_CYAN, 40)
	close.pressed.connect(_close_credits)
	contents.add_child(close)


func _open_credits() -> void:
	_credits_popup.visible = true


func _close_credits() -> void:
	_credits_popup.visible = false


func _build_garage_state() -> void:
	_garage_state = Control.new()
	_garage_state.name = "GarageState"
	_garage_state.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_garage_state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_panel.add_child(_garage_state)

	var heading := _make_overlay_label("GARAGE", 22, ACCENT_GOLD)
	heading.anchor_left = 0.5
	heading.anchor_right = 0.5
	heading.offset_left = -200.0
	heading.offset_right = 200.0
	heading.offset_top = 26.0
	heading.offset_bottom = 58.0
	_garage_state.add_child(heading)

	var left_arrow := _make_arrow_button("<")
	left_arrow.anchor_top = 0.5
	left_arrow.anchor_bottom = 0.5
	left_arrow.offset_left = 40.0
	left_arrow.offset_right = 116.0
	left_arrow.offset_top = -60.0
	left_arrow.offset_bottom = 60.0
	left_arrow.pressed.connect(_cycle_car.bind(-1))
	_garage_state.add_child(left_arrow)

	var right_arrow := _make_arrow_button(">")
	right_arrow.anchor_left = 1.0
	right_arrow.anchor_right = 1.0
	right_arrow.anchor_top = 0.5
	right_arrow.anchor_bottom = 0.5
	right_arrow.offset_left = -116.0
	right_arrow.offset_right = -40.0
	right_arrow.offset_top = -60.0
	right_arrow.offset_bottom = 60.0
	right_arrow.pressed.connect(_cycle_car.bind(1))
	_garage_state.add_child(right_arrow)

	_car_name_label = _make_overlay_label(VehicleVisual.get_model_name(selected_car_id), 30, Color(0.95, 0.97, 1.0))
	_car_name_label.anchor_left = 0.5
	_car_name_label.anchor_right = 0.5
	_car_name_label.anchor_top = 1.0
	_car_name_label.anchor_bottom = 1.0
	_car_name_label.offset_left = -260.0
	_car_name_label.offset_right = 260.0
	_car_name_label.offset_top = -96.0
	_car_name_label.offset_bottom = -60.0
	_car_name_label.add_theme_constant_override("outline_size", 8)
	_car_name_label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 1.0))
	_garage_state.add_child(_car_name_label)

	var paint_row := HBoxContainer.new()
	paint_row.anchor_left = 0.5
	paint_row.anchor_right = 0.5
	paint_row.anchor_top = 1.0
	paint_row.anchor_bottom = 1.0
	paint_row.offset_left = -260.0
	paint_row.offset_right = 260.0
	paint_row.offset_top = -132.0
	paint_row.offset_bottom = -96.0
	paint_row.add_theme_constant_override("separation", 8)
	_garage_state.add_child(paint_row)

	var kit_row := HBoxContainer.new()
	kit_row.anchor_left = 0.5
	kit_row.anchor_right = 0.5
	kit_row.anchor_top = 1.0
	kit_row.anchor_bottom = 1.0
	kit_row.offset_left = -220.0
	kit_row.offset_right = 220.0
	kit_row.offset_top = -182.0
	kit_row.offset_bottom = -146.0
	kit_row.add_theme_constant_override("separation", 8)
	_garage_state.add_child(kit_row)

	var stock_kit := _make_menu_button("STOCK KIT", ACCENT_CYAN, 32)
	stock_kit.pressed.connect(_select_sport_kit.bind(false))
	kit_row.add_child(stock_kit)
	_kit_buttons.append(stock_kit)
	var sport_kit_button := _make_menu_button("SPORT KIT", ACCENT_GOLD, 32)
	sport_kit_button.pressed.connect(_select_sport_kit.bind(true))
	kit_row.add_child(sport_kit_button)
	_kit_buttons.append(sport_kit_button)

	var paint_names: Array[String] = ["STOCK", "RED", "BLUE", "GOLD", "GREEN", "BLACK"]
	for paint_id in range(paint_names.size()):
		var paint_button := _make_menu_button(paint_names[paint_id], ACCENT_CYAN, 34)
		paint_button.add_theme_font_size_override("font_size", 12)
		paint_button.pressed.connect(_select_paint.bind(paint_id))
		paint_row.add_child(paint_button)
		_paint_buttons.append(paint_button)

	var next_button := _make_menu_button("NEXT  ›", ACCENT_GOLD, 52)
	next_button.anchor_left = 1.0
	next_button.anchor_right = 1.0
	next_button.anchor_top = 1.0
	next_button.anchor_bottom = 1.0
	next_button.offset_left = -300.0
	next_button.offset_right = -56.0
	next_button.offset_top = -190.0
	next_button.offset_bottom = -124.0
	next_button.pressed.connect(_set_state.bind(STATE_TRACK))
	_garage_state.add_child(next_button)
	_next_button = next_button

	_lock_label = _make_overlay_label("", 20, ACCENT_RED)
	_lock_label.anchor_left = 0.5
	_lock_label.anchor_right = 0.5
	_lock_label.anchor_top = 0.5
	_lock_label.anchor_bottom = 0.5
	_lock_label.offset_left = -300.0
	_lock_label.offset_right = 300.0
	_lock_label.offset_top = -92.0
	_lock_label.offset_bottom = -50.0
	_lock_label.add_theme_constant_override("outline_size", 8)
	_lock_label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 1.0))
	_lock_label.visible = false
	_garage_state.add_child(_lock_label)


func _build_track_state() -> void:
	_track_state = Control.new()
	_track_state.name = "TrackState"
	_track_state.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_track_state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_panel.add_child(_track_state)

	var heading := _make_overlay_label("SELECT STAGE", 24, ACCENT_GOLD)
	heading.anchor_left = 0.5
	heading.anchor_right = 0.5
	heading.offset_left = -220.0
	heading.offset_right = 220.0
	heading.offset_top = 24.0
	heading.offset_bottom = 58.0
	_track_state.add_child(heading)

	var cards := HBoxContainer.new()
	cards.anchor_left = 0.5
	cards.anchor_right = 0.5
	cards.anchor_top = 0.5
	cards.anchor_bottom = 0.5
	cards.offset_left = -384.0
	cards.offset_right = 384.0
	cards.offset_top = -180.0
	cards.offset_bottom = 60.0
	cards.add_theme_constant_override("separation", 16)
	_track_state.add_child(cards)

	var stage_names: Array[String] = ["SUNSET COAST", "MIDNIGHT NEON", "MOUNTAIN RALLY"]
	var stage_notes: Array[String] = ["BEACH · GOLDEN HOUR", "CITY · NEON RAIN", "ALPINE · ASPHALT"]
	var stage_colors: Array[Color] = [
		Color(1.0, 0.55, 0.25),
		Color(0.4, 0.85, 1.0),
		Color(0.75, 0.85, 0.6)
	]
	for index in range(stage_names.size()):
		var card := _make_menu_button(stage_names[index] + "\n\n" + stage_notes[index], stage_colors[index], 236)
		card.add_theme_font_size_override("font_size", 16)
		card.pressed.connect(_select_theme.bind(index + 1))
		cards.add_child(card)
		_stage_buttons.append(card)

	var course_row := HBoxContainer.new()
	course_row.anchor_left = 0.5
	course_row.anchor_right = 0.5
	course_row.anchor_top = 0.5
	course_row.anchor_bottom = 0.5
	course_row.offset_left = -300.0
	course_row.offset_right = 300.0
	course_row.offset_top = 76.0
	course_row.offset_bottom = 126.0
	course_row.add_theme_constant_override("separation", 12)
	_track_state.add_child(course_row)

	var race_button := _make_menu_button("1 KM RACE", ACCENT_GOLD, 48)
	race_button.pressed.connect(_select_course_mode.bind(false))
	course_row.add_child(race_button)
	_course_buttons.append(race_button)

	var drift_button := _make_menu_button("DRIFT ARENA", ACCENT_CYAN, 48)
	drift_button.pressed.connect(_select_course_mode.bind(true))
	course_row.add_child(drift_button)
	_course_buttons.append(drift_button)

	# Lap selection row.
	var lap_row := HBoxContainer.new()
	lap_row.anchor_left = 0.5
	lap_row.anchor_right = 0.5
	lap_row.anchor_top = 0.5
	lap_row.anchor_bottom = 0.5
	lap_row.offset_left = -330.0
	lap_row.offset_right = 330.0
	lap_row.offset_top = 136.0
	lap_row.offset_bottom = 176.0
	lap_row.add_theme_constant_override("separation", 8)
	_track_state.add_child(lap_row)
	for lap_option in LAP_OPTIONS:
		var lap_button := _make_menu_button("%d LAP%s" % [lap_option, "S" if lap_option > 1 else ""], ACCENT_CYAN, 38)
		lap_button.add_theme_font_size_override("font_size", 13)
		lap_button.pressed.connect(_select_laps.bind(lap_option))
		lap_row.add_child(lap_button)
		_lap_buttons.append(lap_button)
	var pursuit_button := _make_menu_button("POLICE: ON", ACCENT_RED, 38)
	pursuit_button.add_theme_font_size_override("font_size", 13)
	pursuit_button.tooltip_text = "Police pursuit: a cruiser chases you and the heat rises. Get caught and the race is over."
	pursuit_button.pressed.connect(_toggle_pursuit)
	lap_row.add_child(pursuit_button)
	_pursuit_buttons.append(pursuit_button)

	_best_label = _make_overlay_label("BEST  ·  --:--.-", 17, Color(0.72, 0.9, 0.74))
	var best_label_y := 186.0
	_best_label.anchor_left = 0.5
	_best_label.anchor_right = 0.5
	_best_label.anchor_top = 0.5
	_best_label.anchor_bottom = 0.5
	_best_label.offset_left = -220.0
	_best_label.offset_right = 220.0
	_best_label.offset_top = 186.0
	_best_label.offset_bottom = 216.0
	_track_state.add_child(_best_label)

	var start_button := _make_menu_button("START RACE", ACCENT_GOLD, 62)
	start_button.add_theme_font_size_override("font_size", 22)
	start_button.anchor_left = 1.0
	start_button.anchor_right = 1.0
	start_button.anchor_top = 1.0
	start_button.anchor_bottom = 1.0
	start_button.offset_left = -360.0
	start_button.offset_right = -56.0
	start_button.offset_top = -196.0
	start_button.offset_bottom = -126.0
	start_button.pressed.connect(_start_race)
	_track_state.add_child(start_button)


func _build_profile_bar() -> void:
	_profile_bar = PanelContainer.new()
	_profile_bar.name = "ProfileBar"
	_profile_bar.anchor_left = 1.0
	_profile_bar.anchor_right = 1.0
	_profile_bar.offset_left = -400.0
	_profile_bar.offset_right = -28.0
	_profile_bar.offset_top = 18.0
	_profile_bar.offset_bottom = 56.0
	_profile_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.04, 0.075, 0.82)
	style.border_color = Color(0.35, 0.82, 1.0, 0.45)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	_profile_bar.add_theme_stylebox_override("panel", style)
	_profile_label = _make_overlay_label("", 14, Color(0.9, 0.94, 1.0))
	_profile_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_profile_bar.add_child(_profile_label)
	_ui_root.add_child(_profile_bar)
	_refresh_profile()


func _build_briefing_panel() -> void:
	_briefing_panel = _make_center_panel("BriefingPanel", Vector2(690, 220), 0.82)
	_briefing_panel.visible = false
	_ui_root.add_child(_briefing_panel)

	var contents := VBoxContainer.new()
	contents.add_theme_constant_override("separation", 12)
	_briefing_panel.add_child(contents)
	_briefing_stage_label = _make_overlay_label("", 28, ACCENT_GOLD)
	contents.add_child(_briefing_stage_label)
	_briefing_mission_label = _make_overlay_label("", 16, Color(0.9, 0.94, 1.0))
	_briefing_mission_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_briefing_mission_label.custom_minimum_size = Vector2(600, 0)
	contents.add_child(_briefing_mission_label)
	_briefing_rivals_label = _make_overlay_label("", 13, ACCENT_CYAN)
	contents.add_child(_briefing_rivals_label)
	contents.add_child(_make_overlay_label("PRESS SPACE  ·  OR WAIT 3 s", 11, Color(0.6, 0.68, 0.8)))


func _build_footer() -> void:
	_footer = ColorRect.new()
	_footer.name = "Footer"
	_footer.color = Color(0.01, 0.015, 0.03, 0.8)
	_footer.anchor_top = 1.0
	_footer.anchor_bottom = 1.0
	_footer.offset_top = -52.0
	_footer.offset_bottom = 0.0
	_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_panel.add_child(_footer)

	_footer_label = _make_overlay_label(
		"WASD  DRIVE     SPACE  DRIFT     SHIFT  NITRO     C  CAMERA     L  LIGHTS     R  RECOVER     ESC  PAUSE",
		13,
		Color(0.92, 0.95, 1.0)
	)
	_footer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_footer_label.anchor_bottom = 1.0
	_footer_label.offset_left = 28.0
	_footer_label.offset_right = -28.0
	_footer_label.offset_top = 4.0
	_footer_label.offset_bottom = -4.0
	_footer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_footer_label.add_theme_constant_override("outline_size", 4)
	_footer_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	_footer.add_child(_footer_label)


func _build_back_button() -> void:
	_back_button = _make_menu_button("‹  BACK", ACCENT_CYAN, 36)
	_back_button.add_theme_font_size_override("font_size", 13)
	_back_button.offset_left = 24.0
	_back_button.offset_right = 128.0
	_back_button.offset_top = 20.0
	_back_button.offset_bottom = 56.0
	_back_button.pressed.connect(func() -> void: _set_state(_menu_state - 1))
	_menu_panel.add_child(_back_button)


func _build_settings_popup() -> void:
	_settings_popup = _make_center_panel("SettingsPopup", Vector2(480, 530))
	_settings_popup.visible = false
	_ui_root.add_child(_settings_popup)

	var contents := VBoxContainer.new()
	contents.add_theme_constant_override("separation", 12)
	_settings_popup.add_child(contents)
	contents.add_child(_make_overlay_label("SETTINGS", 26, ACCENT_GOLD))
	var unlock_toggle := CheckButton.new()
	unlock_toggle.text = "UNLOCK ALL CARS (TEST)"
	unlock_toggle.button_pressed = unlock_all_cars
	unlock_toggle.toggled.connect(_on_unlock_all_toggled)
	contents.add_child(unlock_toggle)

	contents.add_child(_make_overlay_label("MASTER VOLUME", 12, Color(0.68, 0.74, 0.86)))
	_volume_slider = HSlider.new()
	_volume_slider.min_value = 0.0
	_volume_slider.max_value = 100.0
	_volume_slider.step = 5.0
	_volume_slider.value = master_volume
	_volume_slider.custom_minimum_size = Vector2(0, 24)
	_volume_slider.value_changed.connect(_on_volume_changed)
	contents.add_child(_volume_slider)

	contents.add_child(_make_overlay_label("MUSIC VOLUME", 12, Color(0.68, 0.74, 0.86)))
	_music_volume_slider = HSlider.new()
	_music_volume_slider.min_value = 0.0
	_music_volume_slider.max_value = 100.0
	_music_volume_slider.step = 5.0
	_music_volume_slider.value = music_volume
	_music_volume_slider.custom_minimum_size = Vector2(0, 24)
	_music_volume_slider.value_changed.connect(_on_music_volume_changed)
	contents.add_child(_music_volume_slider)

	_fullscreen_toggle = CheckButton.new()
	_fullscreen_toggle.text = "FULLSCREEN"
	_fullscreen_toggle.button_pressed = fullscreen
	_fullscreen_toggle.toggled.connect(_on_fullscreen_toggled)
	contents.add_child(_fullscreen_toggle)

	_music_toggle = CheckButton.new()
	_music_toggle.text = "MUSIC"
	_music_toggle.button_pressed = music_enabled
	_music_toggle.toggled.connect(_on_music_toggled)
	contents.add_child(_music_toggle)

	contents.add_child(_make_overlay_label("GRAPHICS", 12, Color(0.68, 0.74, 0.86)))
	var quality_row := HBoxContainer.new()
	quality_row.add_theme_constant_override("separation", 8)
	contents.add_child(quality_row)
	var quality_button := _make_menu_button("QUALITY", ACCENT_GOLD, 34)
	quality_button.pressed.connect(_select_quality.bind(true))
	quality_row.add_child(quality_button)
	_quality_buttons.append(quality_button)
	var performance_button := _make_menu_button("PERFORMANCE", ACCENT_CYAN, 34)
	performance_button.pressed.connect(_select_quality.bind(false))
	quality_row.add_child(performance_button)
	_quality_buttons.append(performance_button)

	var controls_button := _make_menu_button("CONTROLS", ACCENT_CYAN, 34)
	controls_button.pressed.connect(_open_controls)
	contents.add_child(controls_button)
	var reset_button := _make_menu_button("RESET BEST TIMES", ACCENT_RED, 34)
	reset_button.pressed.connect(_reset_records)
	contents.add_child(reset_button)

	var close_button := _make_menu_button("CLOSE", ACCENT_CYAN, 40)
	close_button.pressed.connect(_close_settings)
	contents.add_child(close_button)


func _build_finish_panel() -> void:
	_finish_panel = _make_center_panel("FinishScreen", Vector2(620, 470))
	_finish_panel.visible = false
	_ui_root.add_child(_finish_panel)

	var contents := VBoxContainer.new()
	contents.add_theme_constant_override("separation", 10)
	_finish_panel.add_child(contents)
	_finish_title_label = _make_overlay_label("STAGE COMPLETE", 32, ACCENT_GOLD)
	contents.add_child(_finish_title_label)
	_finish_time_label = _make_overlay_label("FINAL TIME  00:00.0", 22, Color(0.93, 0.96, 1.0))
	contents.add_child(_finish_time_label)
	_finish_rank_label = _make_overlay_label("POSITION  1st", 20, ACCENT_CYAN)
	contents.add_child(_finish_rank_label)
	_finish_record_label = _make_overlay_label("", 16, Color(0.72, 0.9, 0.74))
	contents.add_child(_finish_record_label)

	var divider := ColorRect.new()
	divider.color = Color(0.35, 0.82, 1.0, 0.25)
	divider.custom_minimum_size = Vector2(0, 1)
	contents.add_child(divider)
	contents.add_child(_make_overlay_label("REWARDS", 12, Color(0.62, 0.72, 0.9)))

	_finish_position_rp_label = _make_overlay_label("", 17, Color(0.93, 0.96, 1.0))
	contents.add_child(_finish_position_rp_label)
	_finish_drift_rp_label = _make_overlay_label("", 17, Color(0.93, 0.96, 1.0))
	contents.add_child(_finish_drift_rp_label)
	_finish_pursuit_rp_label = _make_overlay_label("", 17, ACCENT_RED)
	_finish_pursuit_rp_label.visible = false
	contents.add_child(_finish_pursuit_rp_label)
	_finish_total_rp_label = _make_overlay_label("", 24, ACCENT_GOLD)
	contents.add_child(_finish_total_rp_label)
	_finish_rank_reward_label = _make_overlay_label("", 15, ACCENT_CYAN)
	contents.add_child(_finish_rank_reward_label)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	contents.add_child(row)
	var garage := _make_menu_button("CONTINUE TO GARAGE", ACCENT_GOLD, 46)
	garage.pressed.connect(_continue_to_garage)
	row.add_child(garage)
	var again := _make_menu_button("PLAY AGAIN", ACCENT_CYAN, 46)
	again.pressed.connect(_play_again)
	row.add_child(again)


func _build_pause_overlay() -> void:
	_pause_layer = CanvasLayer.new()
	_pause_layer.name = "PauseOverlay"
	_pause_layer.layer = 30
	_pause_layer.visible = false
	add_child(_pause_layer)

	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.01, 0.012, 0.028, 0.72)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_layer.add_child(shade)

	var panel := _make_center_panel("PausePanel", Vector2(400, 250))
	shade.add_child(panel)
	var contents := VBoxContainer.new()
	contents.add_theme_constant_override("separation", 14)
	panel.add_child(contents)
	contents.add_child(_make_overlay_label("PAUSED", 34, ACCENT_GOLD))
	contents.add_child(_make_overlay_label("ESC to resume", 13, Color(0.68, 0.74, 0.86)))
	var resume := _make_menu_button("RESUME", ACCENT_GOLD, 44)
	resume.pressed.connect(func() -> void: _set_paused(false))
	contents.add_child(resume)
	var to_menu := _make_menu_button("QUIT TO MENU", ACCENT_CYAN, 44)
	to_menu.pressed.connect(_return_to_menu)
	contents.add_child(to_menu)


func _build_cinematic_overlay() -> void:
	# Sits between the 3D scene (layer -1) and the menu UI (layer 20): the
	# menus get film grain + vignette, gameplay stays clean.
	_cinematic_layer = CanvasLayer.new()
	_cinematic_layer.name = "CinematicOverlay"
	_cinematic_layer.layer = 10
	add_child(_cinematic_layer)

	var overlay := ColorRect.new()
	overlay.name = "GrainVignette"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/menu_grain.gdshader")
	overlay.material = material
	_cinematic_layer.add_child(overlay)


func _make_arrow_button(glyph: String) -> Button:
	var button := Button.new()
	button.text = glyph
	button.add_theme_font_size_override("font_size", 44)
	button.add_theme_color_override("font_color", Color(0.9, 0.94, 1.0))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.03, 0.04, 0.07, 0.6)
	normal.border_color = Color(0.4, 0.7, 0.9, 0.6)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(10)
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.1, 0.3, 0.45, 0.85)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("focus", normal)
	return button


func _make_menu_button(button_text: String, accent: Color, height: float) -> Button:
	var button := Button.new()
	button.text = button_text
	button.custom_minimum_size = Vector2(0, height)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	_apply_button_style(button, accent, false)
	return button


func _apply_button_style(button: Button, accent: Color, selected: bool) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = accent.darkened(0.74) if selected else Color(0.055, 0.07, 0.11, 0.9)
	normal.border_color = accent if selected else Color(accent, 0.3)
	normal.set_border_width_all(2 if selected else 1)
	normal.set_corner_radius_all(8)
	normal.content_margin_left = 10
	normal.content_margin_right = 10
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = accent.darkened(0.5)
	hover.border_color = accent

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = accent.darkened(0.3)

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", hover)
	button.add_theme_color_override(
		"font_color",
		Color(1.0, 0.95, 0.8) if selected else Color(0.84, 0.88, 0.96)
	)


func _make_center_panel(panel_name: String, panel_size: Vector2, bg_alpha: float = 0.97) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = panel_name
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -panel_size.x * 0.5
	panel.offset_top = -panel_size.y * 0.5
	panel.offset_right = panel_size.x * 0.5
	panel.offset_bottom = panel_size.y * 0.5
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.038, 0.07, bg_alpha)
	style.border_color = Color(0.3, 0.55, 0.75, 0.55)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _make_overlay_label(label_text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = label_text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _open_settings() -> void:
	_settings_popup.visible = true


func _close_settings() -> void:
	_settings_popup.visible = false


func _on_volume_changed(value: float) -> void:
	master_volume = value
	_records.set_value("audio", "volume", value)
	_records.save(RECORDS_PATH)
	_apply_audio_settings()


func _on_music_volume_changed(value: float) -> void:
	music_volume = value
	_records.set_value("audio", "music_volume", value)
	_records.save(RECORDS_PATH)
	if music != null:
		music.set_music_volume(value)


func _on_fullscreen_toggled(enabled: bool) -> void:
	fullscreen = enabled
	_records.set_value("video", "fullscreen", enabled)
	_records.save(RECORDS_PATH)
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED
	)


func _apply_audio_settings() -> void:
	sound_manager.set_master_volume(master_volume)
	if music == null:
		return
	music.set_music_volume(music_volume)
	music.set_music_enabled(music_enabled)


func _on_music_toggled(enabled: bool) -> void:
	music_enabled = enabled
	_records.set_value("audio", "music", enabled)
	_records.save(RECORDS_PATH)
	_apply_audio_settings()


func _on_unlock_all_toggled(enabled: bool) -> void:
	unlock_all_cars = enabled
	_records.set_value("garage", "unlock_all", enabled)
	_records.save(RECORDS_PATH)
	_refresh_selection()

func _on_controls_hint_toggled(enabled: bool) -> void:
	show_controls_hint = enabled
	_records.set_value("hud", "controls", enabled)
	_records.save(RECORDS_PATH)
	_apply_controls_hint()


func _apply_controls_hint() -> void:
	var hint := get_node_or_null("../HUD/ControlsLabel") as Label
	if hint != null:
		var parts: Array[String] = []
		for entry in REBINDABLE_ACTIONS:
			parts.append("%s %s" % [OS.get_keycode_string(_current_key(entry["action"])), entry["label"]])
		parts.append("ARROWS / WASD STEER")
		hint.text = "   |   ".join(parts)
	for node_name in ["ControlsBackground", "ControlsLabel"]:
		var item := get_node_or_null("../HUD/" + node_name) as CanvasItem
		if item != null:
			item.visible = show_controls_hint


func _setup_key_bindings() -> void:
	for entry in REBINDABLE_ACTIONS:
		var action: String = entry["action"]
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		_bind_key(action, int(_records.get_value("controls", action, entry["key"])))


func _bind_key(action: String, keycode: int) -> void:
	InputMap.action_erase_events(action)
	var event := InputEventKey.new()
	event.keycode = keycode
	InputMap.action_add_event(action, event)


func _current_key(action: String) -> int:
	var events := InputMap.action_get_events(action)
	if events.is_empty():
		return KEY_NONE
	return (events[0] as InputEventKey).keycode


func _store_key(action: String, keycode: int) -> void:
	_records.set_value("controls", action, keycode)
	_bind_key(action, keycode)


func _rebind(action: String, keycode: int) -> void:
	# Taking a key that another action uses swaps the two.
	var previous := _current_key(action)
	for entry in REBINDABLE_ACTIONS:
		var other: String = entry["action"]
		if other != action and _current_key(other) == keycode:
			_store_key(other, previous)
	_store_key(action, keycode)
	_records.save(RECORDS_PATH)
	_refresh_binding_buttons()
	_apply_controls_hint()


func _reset_controls() -> void:
	_waiting_action = ""
	for entry in REBINDABLE_ACTIONS:
		_store_key(entry["action"], int(entry["key"]))
	_records.save(RECORDS_PATH)
	_refresh_binding_buttons()
	_apply_controls_hint()


func _begin_rebind(action: String) -> void:
	_waiting_action = action
	_refresh_binding_buttons()


func _refresh_binding_buttons() -> void:
	for entry in REBINDABLE_ACTIONS:
		var action: String = entry["action"]
		var button := _binding_buttons.get(action) as Button
		if button == null:
			continue
		button.text = "PRESS KEY" if _waiting_action == action else OS.get_keycode_string(_current_key(action))


func _open_controls() -> void:
	_settings_popup.visible = false
	_controls_popup.visible = true


func _close_controls() -> void:
	_waiting_action = ""
	_controls_popup.visible = false
	_settings_popup.visible = true
	_refresh_binding_buttons()


func _build_controls_popup() -> void:
	_controls_popup = _make_center_panel("ControlsPopup", Vector2(520, 500))
	_controls_popup.visible = false
	_ui_root.add_child(_controls_popup)

	var contents := VBoxContainer.new()
	contents.add_theme_constant_override("separation", 12)
	_controls_popup.add_child(contents)
	contents.add_child(_make_overlay_label("CONTROLS", 26, ACCENT_GOLD))

	var controls_toggle := CheckButton.new()
	controls_toggle.text = "SHOW CONTROLS IN RACE"
	controls_toggle.button_pressed = show_controls_hint
	controls_toggle.toggled.connect(_on_controls_hint_toggled)
	contents.add_child(controls_toggle)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	contents.add_child(grid)
	for entry in REBINDABLE_ACTIONS:
		var action: String = entry["action"]
		var name_label := _make_overlay_label(String(entry["label"]), 12, Color(0.68, 0.74, 0.86))
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		grid.add_child(name_label)
		var button := _make_menu_button("", ACCENT_CYAN, 32)
		button.custom_minimum_size = Vector2(120, 32)
		button.pressed.connect(_begin_rebind.bind(action))
		grid.add_child(button)
		_binding_buttons[action] = button

	var reset_button := _make_menu_button("RESET CONTROLS", ACCENT_GOLD, 34)
	reset_button.pressed.connect(_reset_controls)
	contents.add_child(reset_button)

	var close_button := _make_menu_button("BACK", ACCENT_CYAN, 40)
	close_button.pressed.connect(_close_controls)
	contents.add_child(close_button)
	_refresh_binding_buttons()


func _reset_records() -> void:
	if _records.has_section("best"):
		_records.erase_section("best")
		_records.save(RECORDS_PATH)
	_refresh_selection()


func _ordinal(position: int) -> String:
	match position:
		1:
			return "1st"
		2:
			return "2nd"
		_:
			return "3rd"
