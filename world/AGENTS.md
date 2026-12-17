# `world/` Rules — Split Ownership (Disjoint)

- **`eng-ai-world`:** `LevelBuilder.gd` (solid colliders, cover graph, `claim_cover_id()`, foliage MultiMesh & `_is_alpha_foliage_material()`, `clear_level()` cleanup).
- **`eng-ux-av`:** `AudioManager.gd`, `CombatVFXManager.gd`, `EnvironmentLighting.gd`.

## Key Invariants
- **Zero Parachute Flares** in `EnvironmentLighting.gd` across all chapters; Ch01 night uses cool silver-blue moonlight readable to `65m`.
- Keep total Live Vulkan/Metal Draw Calls `< 350` (pool/batch tracers, decals, shell casings, and foliage MultiMeshes).
- Disconnect `EventBus` signals (including `destructible_breached`) and release cached materials/nodes in `clear_level()` / `_exit_tree()`.
