extends Node

# Global Decoupled Event Bus (Autoload: EventBus)
# Allows Gameplay, World/VFX, Audio, and HUD layers to communicate without circular dependencies.

# --- Player & Weapon Telemetry ---
signal player_health_changed(current_hp: float, max_hp: float, damage_origin: Vector3)
signal player_stamina_changed(current_stamina: float, max_stamina: float)
signal player_stance_changed(new_stance: int, is_mounted: bool)
signal player_suppression_changed(suppression_level: float)
signal player_downed(can_be_revived: bool)
signal player_revived(by_callsign: String)
signal player_lean_changed(lean_ratio: float)
signal player_bandage_changed(active: bool, progress: float, can_bandage: bool)
signal player_stealth_changed(in_foliage: bool, stealth_factor: float)

signal weapon_changed(weapon_id: String, weapon_name: String, mag_ammo: int, mag_size: int, reserve_ammo: int)
signal weapon_ammo_changed(weapon_id: String, mag_ammo: int, mag_size: int, reserve_ammo: int)
signal weapon_fired(weapon_id: String, muzzle_pos: Vector3, direction: Vector3, is_player: bool)
signal weapon_reload_started(weapon_id: String, duration: float)
signal weapon_reload_finished(weapon_id: String)
signal weapon_ads_changed(is_ads: bool, weapon_id: String)
signal weapon_fire_mode_changed(weapon_id: String, fire_mode: int)
signal weapon_inspect_started(weapon_id: String, duration: float)
signal weapon_grenade_selected(grenade_type: int)
signal gadget_counts_changed(frags: int, smokes: int, mortar_ready_ratio: float)

# --- Combat Feedback ---
signal hit_confirmed(is_kill: bool, is_headshot: bool, is_armor: bool, damage: float, world_pos: Vector3)
signal kill_feed_entry(killer_name: String, victim_name: String, weapon_name: String, is_headshot: bool)
signal enemy_killed(enemy_id: String, enemy_role: String, world_pos: Vector3, by_player: bool)
signal bullet_impact(world_pos: Vector3, normal: Vector3, surface_material: int, is_explosive: bool)
signal explosion_occurred(world_pos: Vector3, radius: float, intensity: float, damage_type: int)
signal smoke_cloud_spawned(world_pos: Vector3, radius: float, duration: float)
signal grenade_threat_active(grenade_id: int, world_pos: Vector3, blast_radius: float, faction: String, fuse_remaining: float)
signal grenade_threat_cleared(grenade_id: int)

# --- Tactical Destruction ---
signal destructible_damaged(prop_id: String, stage: int, hp_ratio: float, world_pos: Vector3)
signal destructible_breached(prop_id: String, prop_type: String, world_pos: Vector3)

# --- Squad AI, Tactical Ping & Drag-Revive ---
signal squad_order_issued(order: int, target_pos: Vector3, target_node: Node)
signal squad_member_status_changed(member_id: String, callsign: String, hp: float, max_hp: float, state_name: String, world_pos: Vector3)
signal squad_member_downed(member_id: String, callsign: String, world_pos: Vector3, bleed_ratio: float)
signal squad_member_revived(member_id: String, callsign: String)
signal drag_revive_prompt_changed(visible: bool, target_callsign: String, progress: float, is_dragging: bool)
signal tactical_ping_issued(world_pos: Vector3, target_node: Node, ping_kind: String)
signal tactical_ping_cleared()
signal squad_battle_chatter(category: String, callsign: String, world_pos: Vector3)

# --- Mortar / Artillery Designator ---
signal mortar_designator_toggled(active: bool)
signal mortar_lock_progress(progress: float, target_pos: Vector3, is_valid: bool)
signal mortar_strike_called(target_pos: Vector3, shell_count: int)

# --- Vehicles ---
signal vehicle_status_changed(vehicle_id: String, faction: String, hp_ratio: float, world_pos: Vector3)
signal vehicle_destroyed(vehicle_id: String, faction: String, world_pos: Vector3)

# --- Campaign Objectives, Radio & Mission Flow ---
signal objective_updated(objective_id: String, title: String, subtitle: String, world_pos: Vector3, progress: float, is_completed: bool)
signal radio_message(speaker: String, callsign: String, text: String, duration: float, priority: int)
signal combat_intensity_changed(intensity: float) # 0.0 stealth/calm -> 1.0 full firefight/climax
signal setpiece_triggered(setpiece_id: String, description: String)
signal checkpoint_reached(checkpoint_id: String, objective_index: int, label_vi: String)
signal request_reload_checkpoint()
signal cinematic_banner_shown(title: String, subtitle: String, duration: float)
signal mission_completed(chapter_id: String, stats: Dictionary)
signal mission_failed(chapter_id: String, reason: String)
signal request_pause_toggle()
signal request_return_to_menu()
signal request_restart_chapter()
signal request_next_chapter(next_chapter_id: String)

# --- Touch Controls Bridge (from TouchControlsOverlay -> Player/Weapon/HUD) ---
signal touch_move_vector(move_vec: Vector2, is_sprinting: bool)
signal touch_look_delta(delta: Vector2)
signal touch_fire_state(is_firing: bool)
signal touch_ads_toggled()
signal touch_reload_pressed()
signal touch_crouch_pressed()
signal touch_jump_vault_pressed()
signal touch_weapon_slot_pressed(slot_index: int)
signal touch_frag_pressed()
signal touch_smoke_pressed()
signal touch_interact_state(is_holding: bool)
signal touch_mortar_pressed()
signal touch_squad_wheel_toggled(open: bool)
signal touch_prone_pressed()
signal touch_fire_mode_pressed()
signal touch_grenade_throw_pressed()
signal touch_grenade_cycle_pressed()
signal touch_ping_pressed()
signal touch_bandage_pressed()
signal touch_ads_state(is_holding: bool)
signal touch_lean_left_state(is_active: bool)
signal touch_lean_right_state(is_active: bool)
signal touch_lean_toggled(direction: int)
signal touch_inspect_pressed()

# --- HUD Customization & Runtime Settings (v3.8.0) ---
signal hud_layout_changed()
signal request_open_hud_editor()
signal graphics_settings_changed(preset: String)
signal display_settings_changed()
signal difficulty_changed(difficulty: int)

# --- Firing Range Sandbox (ch00_thao_truong, v3.8.0) ---
signal range_weapon_swap_requested(weapon_id: String)
signal range_target_hit(target_id: String, distance_m: float, damage: float, is_headshot: bool, is_moving: bool)

# --- Modular In-Game DLC (.pck) ---
signal dlc_manifest_updated(online_ok: bool)
signal dlc_pack_status_changed(pack_id: String, status: int)
signal dlc_download_progress(pack_id: String, bytes_done: int, bytes_total: int, speed_bps: float)
signal dlc_verify_progress(pack_id: String, ratio: float)
signal dlc_pack_installed(pack_id: String)
signal dlc_pack_deleted(pack_id: String, freed_bytes: int)
signal dlc_pack_error(pack_id: String, error_code: String, message_vi: String)
signal dlc_audio_hq_toggled(enabled: bool)
signal dlc_hd_textures_toggled(enabled: bool)
signal request_open_resource_manager(focus_pack_id: String, auto_start_download: bool)

# --- Stage B Campaign Core: Sectors, 2-Tier Hybrid Cinematics, ROE, Escort & Prologue (v4.0.0) ---
signal sector_changed(sector_index: int, sector_id: String, title_vi: String)
signal sector_retired(sector_index: int, sector_id: String)
signal cinematic_started(sequence_id: String, tier: int)
signal cinematic_finished(sequence_id: String, skipped: bool)
signal cinematic_subtitle_shown(callsign: String, speaker: String, text: String, color_hex: String, duration: float)
signal motion_briefing_started(briefing_id: String)
signal motion_briefing_finished(briefing_id: String, skipped: bool)
signal roe_sanctuary_entered(zone_id: String, label_vi: String)
signal roe_sanctuary_exited(zone_id: String)
signal roe_violation_triggered(zone_id: String, weapon_id: String, reason_vi: String)
signal vehicle_mobility_changed(vehicle_id: String, is_immobilized: bool, repair_progress: float)
signal prologue_mode_requested(enabled: bool)
