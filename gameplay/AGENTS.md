# `gameplay/` Rules — Split Ownership (Disjoint)

Never let two concurrent workers edit the same file here:
- **`eng-gameplay`:** `PlayerController.gd`, `WeaponSystem.gd`, `FPViewmodelAnimator.gd`, `ProjectileBallistics.gd`, `CharacterRigAnimator.gd`, `DamageableComponent.gd`, `MortarDesignator.gd`, `VehicleController.gd`.
- **`eng-ai-world`:** `SquadAIController.gd`, `EnemyAIController.gd`, `MissionDirector.gd`, `DestructibleProp.gd`.

## Key Invariants
- Keep `WeaponSystem.gd` fallback dict 100% synced with `data/weapons.json`.
- Pacing: walk `<= 3.3 m/s`, sprint `<= 5.4 m/s`, prone `<= 1.1 m/s`, no arcade slide, trigger locked when `MortarDesignator` is active.
- AI cover: `0` shots while running (`h_spd > 1.8 m/s`), non-mutating cover probe + `LevelBuilder.claim_cover_id()`, release cover on `PATROL`/death/`_exit_tree()`/`configure_*()`, prefix squad `weapon_fired` with `"squad_"`, and wire `enemy.set_level_builder(_level_builder)` on every spawn.
- Guard tree calls with `is_inside_tree()` / `is_instance_valid()`; `0` orphan leaks.
