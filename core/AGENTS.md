# `core/` Rules — Owner: `eng-platform-devops`

- `core/EventBus.gd` and `core/GameConstants.gd` are **frozen contracts**. Only alter signatures/enums after Producer approval, and immediately sync `docs/studio/TECH_CONTRACTS.md` before starting downstream parallel workers.
- `core/DLCManager.gd` must remain JetSam-safe (`64 KiB` streaming chunks to `user://dlc/<pack_id>.pck.part`, HTTP 302 redirect handling, Range Resume `206`, `256 MiB` free-space margin, `1 MiB` SHA-256 `HashingContext`, atomic rename, `engine_version` guard, 100% offline boot).
- Keep `DataCatalog.gd` aligned with `data/*.json` schemas and `CampaignState.gd` backward-compatible with saved HUD layouts.
