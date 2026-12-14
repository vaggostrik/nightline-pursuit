# Arcade Racer — project guidelines

## Performance and rendering

- Target Godot 4.x **GL Compatibility** and integrated GPUs such as Intel HD Graphics 630.
- Measured on the dev Intel HD 630: Forward+ with shadows + SSAO + SSR runs 22–30 FPS and, without textured assets, looks darker/worse than Compatibility. Stay on GL Compatibility; the 60 FPS cap is met there (p99 ~17 ms).
- The in-game GRAPHICS switch toggles glow/rain/neon reflections only; renderer changes need a project restart.
- Default to 1280×720 and cap the game at 60 FPS; verify on the target machine before promising a fixed frame rate.
- Keep SSAO, SSR, volumetric fog, and dynamic shadows disabled. The neon stage may use restrained glow; use distance fog only where it helps visibility.
- Prefer low-poly meshes, shared materials, thick road slabs with terrain/bridge support, primitive/segmented static collision, and MultiMesh for repeated scenery.
- Menu-only cinematic pass (GL Compatibility safe): a baked-once `ReflectionProbe` on the player (`PlayerCar.set_menu_reflections(true)` in `_set_state`, off in `_start_countdown`) so the car paint catches the neon, plus a grain+vignette fullscreen shader (`shaders/menu_grain.gdshader`) on a CanvasLayer at layer 10, visible only while menus are open and gated by the GRAPHICS switch (`quality_mode`, like glow/rain). Gameplay never pays for either; the probe is free after its bake, the overlay costs ~2 FPS on the HD 630 and turns off in PERFORMANCE mode.
- Keep procedural textures small and generated at runtime. Keep particle counts/lifetimes low and emit only during drift/boost.
- Use simple lights with shadows disabled; avoid per-frame allocations, heavy shaders, and external audio assets.
- The player's soft fill light is restricted to its own light layer (`CAR_FILL_LIGHT_LAYER`), so it lights the car body without burning a white pool into the asphalt.

## Gameplay and controls

- Preserve the 3 lap / 3,000 m race, the player car, and both rivals (they are racing opponents: see `RIVAL_*` constants and `_update_rivals()` in `race_manager.gd`; per-stage lap times in `RIVAL_LAP_TIMES_BY_THEME`, rubber-banded on the player's distance). Rival names follow the stage theme: Sunset Coast = Marco/Leo, Midnight Neon = Kira/Vex, Mountain Rally = Dante (champion)/Kira.
- `WASD` / arrows drive, `Space` drifts, `Shift` spends Nitro, `L` toggles headlights, `C` cycles chase/close/hood cameras, and `R` recovers the car.
- The menu is a three-state flow built in `race_manager.gd`: `TITLE` (vertical right-hand column: GARAGE / START RACE / SETTINGS / CREDITS / QUIT; UP/DOWN + ENTER or mouse, with the selected item marked by a gold bar) -> `GARAGE` (orbiting car, arrows, paint swatches, NEXT) -> `TRACK` (stage cards, course, best time, START RACE). ESC/BACK steps back one state. START RACE on the title jumps straight to the TRACK screen.
- `GARAGE` uses a fixed front-right 3/4 camera and slowly spins the imported car on a dark circular stage that hides the track and markings; `TRACK` orbits the car via `PlayerCar.set_garage_framing(h_offset)` with the car pushed right, while `TITLE` pushes the car center-left so the night street stays the backdrop and the menu column owns the right side. The 3D car stays lit by the garage key light.
- Track themes are `1` Sunset Coast, `2` Midnight Neon, and `3` Mountain Rally. `Midnight Neon` is the default, styled like Need for Speed Underground: wet glossy asphalt, teal depth fog (`fog_density` 0.0035), neon edge/reflection ribbons, dense city with lit windows and neon signs, streetlight pools, and car underglow.
- Theme changes must not reset race progress.
- "Heat" police pursuit lives in `scripts/pursuit.gd` (child of `RaceManager`, `PROCESS_MODE_PAUSABLE`): a non-physical `GhostCar` using the Police Cruiser (`POLICE_MODEL_ID = 4`) that rubber-bands on the player's speed, gains pressure per heat level (`SECONDS_PER_HEAT`), never overtakes (it tails at `TAIL_DISTANCE`) and emits `busted` after `BUST_SECONDS` inside `BUST_RANGE`. It joins after `JOIN_DISTANCE` m or `JOIN_SECONDS` s so idling on the grid is not safe. `race_manager.gd` owns the `pursuit_enabled` toggle (`POLICE: ON/OFF` on the TRACK screen, saved as `race/pursuit`), the BUSTED finish path (`_finish_race(true)`: no best time, no win, no position RP) and the ESCAPE bonus RP. Pursuit never runs in the Drift Arena. The siren is synthesized in `SoundManager.set_siren()`.
- `scripts/race_hud.gd` (`RaceHud`) is the in-race HUD, a Control added under the `HUD` CanvasLayer by `race_manager.gd`: `Dial` (speed arc, rev arc, gear, nitro ring), standings from `RaceManager.get_standings()`, time/lap panel, `MiniMap` (course sampled once by `rebuild_map()` at countdown) and a Drift Arena score panel. The old label stack in `main.tscn` is kept (PlayerCar and RaceManager still write to it) but hidden by `_hide_legacy_hud()`. Rank and standings compare whole-race distances (`_player_total_distance()` vs `_rival_total_distance()`), not per-lap distance.
- `scripts/speed_fx.gd` + `shaders/speed_lines.gdshader`: gameplay-only speed/nitro streaks on a CanvasLayer below the HUD, gated by the GRAPHICS switch (`quality_mode`).
- The optional imported Drift Arena is a separate practice mode; keep the standard 3 km time trial and its two rivals intact.
- "The Midnight League" career layer lives in `scripts/progression.gd` and `user://savegame.cfg`: respect points, wins, and the ranks `Rookie` (0), `Street Racer` (500), `Apex Chaser` (1500), `Night King` (3000). The profile bar `RANK: … | RP: … | WINS: …` sits top-right on every menu screen (TITLE/GARAGE/TRACK); it hides during gameplay.
- Cars are RP-gated in `VehicleVisual.UNLOCK_RP` (Fiat Punto GT 0, Suzuki Swift 500, GMC Sierra 1500; every other model is a starter car). A locked car still previews in the garage with a `LOCKED — REQUIRES N RP` label and a disabled NEXT button.
- START RACE opens a 3 second mission briefing panel (stage title, mission line, rivals); SPACE/ENTER skips it, ESC cancels back to TRACK. Finishing a race awards position RP plus a drift bonus, updates the rank, and shows the rewards breakdown with CONTINUE TO GARAGE.
- Player and rival models come from `assets/models/`; preserve their per-model scale, ground offset, and forward-axis correction (`yaw` in `MODEL_SPECS`, 0 or 180 per GLB). The chassis must point down the road with its rear toward the chase camera and its front toward the garage camera. Verify orientation from the race chase camera (the rear must face it); the garage orbit spins and can mislead.
- Keep each GLB's own wheels and wheel arches. Do not replace them with primitive cylinders — the stock wheels are the only ones that line up with the body. Only baked shadow/ground planes (`Plane001`, `gt_shadow`) are hidden.
- Procedural audio belongs in `scripts/sound_manager.gd`; the only streamed audio assets are the two soundtrack OGGs in `music/` (`menu.ogg`, `race.ogg`).

## Project structure

- `project.godot`: GL Compatibility settings, 60 FPS cap, and main-scene entry point.
- `main.tscn`: race scene, player vehicle, lights, and HUD.
- `scripts/car.gd`: vehicle handling with speed-sensitive steering, Drift/Nitro, `get_slip_angle()`, lighting, particles, soft blob contact shadow, camera modes, and speed display.
- `scripts/mesh_merge.gd`: merges imported GLB car surfaces by material to cut draw calls on integrated GPUs. Visibility tests use each node's own `visible` flag, because ghost rivals are rebuilt while hidden in the garage.
- `scripts/curved_track.gd`: the 1 km closed circuit (a rounded rectangle whose west edge is the start straight at x = 0; `_loop_curve(width)` is bisected to exactly `COURSE_LENGTH`, so the end of a lap is the start line: never reintroduce a second road that crosses or merges with the straight). There is no finish runoff and no separate finish gate: `GrandPrixGate` in `main.tscn` ("START / FINISH", z = 10) marks the line. The legacy `Road`/edge lines/centre dashes in `main.tscn` only cover z in [-90, 10]. Terrain extends to `TERRAIN_MAX_Z` for the south leg. Also: road, a route-following heightmap terrain (`get_ground_height`), exact trimesh road collision, the road cut into the mountain (no bridges), finish runoff, curbs, and base scenery. Place all roadside scenery with `get_ground_height`, never a fixed y.
- `scripts/track_theme_manager.gd`: the three stage atmospheres and theme-specific scenery.
- `scripts/race_manager.gd`: start/menu flow, countdown, clock, ranks, timed rivals, best-time records in `user://records.cfg`, the league briefing/rewards UI, Esc pause menu, and finish/replay UI.
- `scripts/progression.gd`: "The Midnight League" save profile (`user://savegame.cfg`), rank table, and load/save helpers. Keep career data out of `records.cfg` so either file can be reset independently.
- Road collision is an exact static trimesh. Guardrails use dense 6 m collision segments that follow the curve: long 18 m boxes snagged the car, but no collision at all let it leave the road and get stuck on terrain.
- `scripts/ghost_car.gd` and `scenes/ghost_car.tscn`: non-physical rival visuals using the selected imported vehicle model.
- `scripts/vehicle_visual.gd`: imported car selection, scale/orientation, paint tint, and ghost styling. Paint and car choice persist in `user://records.cfg`. Paint covers every matching body material with the same stock colour (the Swift's shell is split across `body_color0..7`); styling parts with a different stock colour (Mustang stripes) keep their own.
- `scripts/drift_arena.gd`: lazy-loaded, material-batched drift GLB and its static asphalt collision.
- `scripts/weather.gd`: camera-following rain particles, enabled on the Midnight Neon stage.
- `scripts/music_player.gd`: soundtrack manager. Streams `music/menu.ogg` (TITLE/GARAGE/TRACK) and `music/race.ogg` (from countdown to the finish screen), both forced to loop in code; `race_manager.gd` switches tracks through `play_menu()`/`play_race()`. SETTINGS holds a MUSIC toggle and a MUSIC VOLUME slider, persisted as `audio/music` and `audio/music_volume` in `user://records.cfg`.
- `scripts/crowd.gd`: trackside spectators merged to one draw call each, animated with a procedural sway. The separate idle FBX cannot be retargeted onto the model (verified), so do not attempt binding it again without re-exporting the model with animations embedded.
- `scripts/sound_manager.gd`: real-time synthesized engine, tire, countdown, and turbo audio.
- `assets/models/`: nine selectable vehicles (Fiat Punto GT, Mustang 1965, BMW M3 E30, Police Cruiser, Lamborghini Aventador, Tesla Model 3, Suzuki Swift, Crown Victoria Taxi, GMC Sierra). Add new cars to `VehicleVisual.MODEL_SPECS` with probed bounds, never guess the scale.
- `assets/ui/logo.png`: Nightline Pursuit logo used on the title screen.
- `assets/tracks/`: optional imported drift circuit.
- `scenes/`: reusable low-poly scenery and vehicle scenes.
