# Architecture Decision Records (ADRs)

Record **why** major architectural, visual, or process choices were made so future agents never revert a deliberate decision out of missing context.

| ADR | Date | Status | Title |
| :--- | :--- | :---: | :--- |
| [0001](./0001-tactical-realism-and-zero-flares.md) | 2026-12 | Accepted | Tactical Realism Pacing & Zero Parachute Flares |
| [0002](./0002-modular-asset-only-dlc-pck.md) | 2026-12 | Accepted | Two-Tier Budget & Asset-Only Modular `.pck` DLC |
| [0003](./0003-raw-github-sidestore-and-pbr-pipeline.md) | 2026-12 | Accepted | `raw.githubusercontent.com` Feeds & Lossless PNG Non-Color PBR |
| [0004](./0004-taynam77-studio-operating-model.md) | 2026-12-17 | Accepted | Dedicated `taynam77-studio` Workspace & Plugin Operating Model |
| [0005](./0005-v37-hq-audio-dlc.md) | 2026-12-17 | Accepted | v3.7.0 Studio HQ Combat Audio Engine & Modular `pack_audio_hq.pck` DLC |
| [0006](./0006-anti-hang-watchdog-guard.md) | 2026-12-17 | Accepted | 3-Tier Anti-Hang Guard & Watchdog Self-Rescue Architecture (`TN-STD-002`) |
| [0007](./0007-core-first-then-story-world-dlc.md) | 2026-12-17 | Accepted | Core-First Pure MilSim AAA Foundation Before Deferred Story & World DLCs |
| [0008](./0008-live-ingame-visual-inspection-gate.md) | 2026-12-18 | Accepted | Mandatory Live In-Game Playtest & Visual Screenshot Verification Gate (`TN-STD-003`) |
| [0009](./0009-stage-b-campaign-cinematics-and-authenticity.md) | 2026-12-18 | Accepted | Stage A Sign-Off, Stage B Campaign Blueprint, 2-Tier Hybrid Cinematics & Historical Authenticity Gate |

## When to Add a New ADR
- Changing `core/EventBus.gd` or physics layers/masks in a breaking way.
- Changing rendering backend, texture compression, or hard budgets.
- Adopting a new asset toolchain, DLC hosting scheme, or AI architecture.
