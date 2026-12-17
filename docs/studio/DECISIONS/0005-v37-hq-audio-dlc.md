# ADR-0005: v3.7.0 Studio HQ Combat Audio Engine & Modular `pack_audio_hq.pck` DLC

- **Status:** Accepted (`v3.7.0`)
- **Owner:** `eng-ux-av` (Audio Engine & Assets) / `eng-platform-devops` (DLC Routing & Packaging)

## Context
Players on iPhone (SideStore) require a Base `.ipa` strictly `< 150 MB` that works 100% offline, while demanding Battlefield/Insurgency-grade combat audio across all 16 tactical domains: multi-layered weapon reports (especially punchy AK-47/AKM main blast + stamped-steel bolt mechanics + outdoor distance echo tail), supersonic bullet whiz, 9-material bullet impacts, multi-surface shell casings, explosions + incoming mortar whistle + falling debris, multi-surface footsteps, gear rattle, weapon handling & multi-stage reloads, stamina breathing & injury grunts, layered tropical jungle soundscape (wind, leaves, insects, 3D birds), dynamic weather (monsoon rain & thunder), distant war soundscape, PRC-25 military radio with Vietnamese VO, 3D squad battle chatter, 4-tier hitmarkers, and low-health heartbeat + blast tinnitus.

## Decision
1. **Two-Tier Audio Architecture:**
   - **Base `.ipa` (`res://assets/audio/*.wav`, 22,050 Hz mono PCM):** Upgraded AK-47/AKM punch + compact fallback cues covering all 16 audio domains so the game ships with full audio functionality offline while keeping Base `.ipa` around `~120 MB` (`< 150 MB`).
   - **HQ Audio DLC (`res://assets/packs/pack_audio_hq/`, exported to `pack_audio_hq.pck` under `dlc-v3.7.0`):** Strictly **Asset-Only** (`.wav`, `.ogg`, `pack_meta.json`, `audio_hq_manifest.json`). Uses **44,100 Hz 16-bit PCM WAV** for zero-latency combat transients (multi-take round-robin weapon blasts, bolt mechanics, tails, whiz, impacts, casings, footsteps, gear, reloads, hitmarkers, debris, thunder) and **44,100 Hz Ogg Vorbis (`.ogg`)** for lush stereo ambient beds (jungle wind/leaves, insects, monsoon rain, distant war, heartbeat/tinnitus, adaptive music) plus authentic **Vietnamese PRC-25 Radio VO & 3D Squad Battle Chatter** (`HUNG-30`, `NAM-32`, `DUNG-33`).
2. **Transparent `.wav`/`.ogg` Override & Live Hot-Reload:**
   - `DLCManager.resolve_audio_path(base_res_path)` maps `res://assets/audio/<name>.wav` to `res://assets/packs/pack_audio_hq/<name>.wav` or `<name>.ogg` whenever `pack_audio_hq` is mounted and `CampaignState.enable_hq_audio == true`.
   - `DLCManager.resolve_hq_audio_path(rel_path)` resolves pack-exclusive stems (multi-take variants, separate weapon mech/tail layers, weather/distant-war stems, and Vietnamese VO clips).
   - `AudioManager` connects to `EventBus.dlc_pack_installed`, `EventBus.dlc_pack_deleted`, and `EventBus.dlc_audio_hq_toggled` to hot-reload streams seamlessly with zero restart and zero leaks.
3. **Pause & Performance Invariants:**
   - Gameplay delayed cues (weapon bolt layers, falling debris, wildlife/thunder/distant-war schedulers, physiological loops) freeze cleanly when `get_tree().paused == true`.
   - Voice pools expand safely to `36` 3D voices + `14` 2D voices (still zero runtime node allocations during firefights) with full teardown in `_shutdown_all_audio()`.

## Consequences
- Base `.ipa` remains `< 150 MB` because `export_presets.cfg` excludes `assets/packs/*`.
- `pack_audio_hq.pck` is built via `build-dlc-packs.yml` (`dlc-v3.7.0`) and downloaded in-game via `ResourceManagerUI`.
- Players can toggle HQ Audio ON/OFF live from both `ResourceManagerUI` and `PauseAndSettingsUI`.
