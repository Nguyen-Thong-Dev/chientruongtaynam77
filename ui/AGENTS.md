# `ui/` Rules — Owner: `eng-ux-av`

- **iOS Double-Tap Guard:** Ignore `InputEventMouseButton` / `InputEventMouseMotion` with `event.device == InputEvent.DEVICE_ID_EMULATION`.
- **Pause Routing:** `TouchControlsOverlay.mouse_filter = Control.MOUSE_FILTER_IGNORE` and respect `_excluded_rect_provider`. Keep `PauseAndSettingsUI` at `PROCESS_MODE_ALWAYS` while `BattleLevel` stays `PROCESS_MODE_PAUSABLE`. Call `TacticalHUD.reset_pause_input()` on pause.
- **Fixed Joystick:** Keep `_joystick_center` locked to `_joystick_home` — never float/re-center to outside touches.
- **0-Emoji Gate:** Draw icons via `ui/VectorIconDrawer.gd`; never insert emoji Unicode glyphs. Support `19.5:9` iPhone landscape safe areas.
- **Compass Pings:** Ignore `weapon_fired` events prefixed with `"vn_"`, `"ally_"`, or `"squad_"`.
