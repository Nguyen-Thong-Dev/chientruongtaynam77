# ADR-0009: Stage A Sign-Off, Stage B Campaign Blueprint, 2-Tier Hybrid Cinematics & Historical Authenticity Gate

- **Status:** Accepted (`2026-12-18`)
- **Owner:** Founder / Executive Producer / `ld-historian`
- **Supersedes Gate Status Of:** `ADR-0007` (Stage A Core Gate formally **SIGNED OFF** at `v3.10.5`; Stage B formally **OPENED**)

---

## 1. Context & Founder Stage-Gate Sign-Off

On `2026-12-18`, following the Dual QA release of **`v3.10.5`** (completing the Stage A Pure MilSim Core Foundation: anatomical 28-clip HD FP arms + right-hand reloads, ADS-gated fire + tap buffer + CoD 3D iron-sight Auto-ADS, 4-tab FPS Settings + 4-tier Graphics Presets + Gyroscope, Tactical AI 2.0 + HD VN/KR 53-bone rigs, 6-bus 100% pure CC0 real-recording audio + `pack_audio_hq v2.0.2`, 2K PBR/HDRI `pack_hd_textures v1.1.0`, enterable Indochina architecture kit, 3D Filmic Wartime LUT + mobile-readable brightness calibration, `SetpieceDirector` + mid-mission Checkpoint engine, and `ADR-0008` Live In-Game Visual Verification Gate with `0` open `P0/P1`), the Founder officially closed the **Stage A Core Gate** and authorized entry into **Stage B**:

> *"Chốt giai đoạn A, Và chuyển đến giai đoạn B, tôi đồng ý Toàn bộ thiết kế màn chơi và cốt truyện ở giai đoạn 1."*

Because **Phase 1 (1975–22/12/1978)** (`docs/studio/story/giai_doan_1_phong_thu_bien_gioi_1975_1978.md`) is the opening act of the 5-Phase / 20-Mission historical campaign (1975–1989), its level architecture, cinematic pipeline, audio direction, and historical authenticity governance are frozen here as the **master studio standard for all of Stage B (Phases 1–5)**.

---

## 2. Frozen Architectural Pillars for Stage B

### Pillar 1 — 20-Minute Mission Architecture (`SectorDirector`, 5-Sector Segmented Corridor)
Every Stage B campaign mission targets **~20 minutes of gameplay** while staying strictly inside hard mobile budgets (`Live Vulkan/Metal Draw Calls < 350`, target `190–270`, `60 FPS` on iPhone, `0` leaks, Base `.ipa < 150 MB`, DLC `.pck < 1.8 GiB` Asset-Only):
1. **Segmented S/L-Curve Campaign Corridor (`450m–650m`):** Built on Copernicus 30m DEM + historically back-dated OSM geography, routed with natural terrain sightline breaks (forest bends, village alleys, courtyard walls, river bends) capping raw forward sightlines at `90–140m` per sector.
2. **5-Sector Streaming (`SectorDirector`):** Each 20-minute mission divides into **5 tactical sectors** with natural transition thresholds.
   - **Active Entity Cap:** Never spawn an entire 20-minute enemy roster at level load. Keep strictly **`10–14` concurrent live enemies** + `3` VN squadmates (`HUNG-30`, `NAM-32`, `DUNG-33`) active at any time.
   - **Memory & Draw-Call Hygiene:** Retire/pool distant corpses, shell casings, and debris from sectors cleared `>= 2` sectors behind the player; partition foliage/props into sector-scoped `MultiMeshInstance3D` chunks with `VisibilityRange` and place `OccluderInstance3D` blockers on buildings/walls/hills.
3. **Call of Duty Pacing Curve (3 Peaks + 2 Breathers):** To prevent thumb fatigue and emotional saturation on iPhone, every 20-minute mission follows:
   - `0–2 min`: Opening 2-tier cinematic (animated tactical map / motion-comic + seamless In-Engine 3D drop-in).
   - `2–6 min` (**Peak 1 — Sector 1–2**, Checkpoint 1): Initial combat immersion establishing terrain/weather rules.
   - `6–8 min` (**Breather 1**): Tactical resupply crate, PRC-25 narrative radio beat, binocular recon.
   - `8–14 min` (**Peak 2 — Sector 3–4**, Checkpoints 2–3): Major tactical bottleneck, fortification breach / CQB / armor duel, signature mid-mission setpiece.
   - `14–15 min` (**Breather 2**): Emotional pivot before final assault (e.g., before Tam Buu Pagoda gate or pontoon bridge launch).
   - `15–19 min` (**Peak 3 — Sector 5**, Checkpoint 4): Climactic finale.
   - `19–20 min`: Grounded In-Engine epilogue vignette + After-Action Report.
4. **Mid-Mission Saveability:** Every 20-minute mission places **4–5 automatic checkpoints** (`~4 min` cadence) persisted via `user://cttn77_checkpoint.json` so mobile players can cleanly resume mid-mission across sessions.

### Pillar 2 — 2-Tier Hybrid Call of Duty Cinematics (Zero Bloated `.ogv` Videos)
Godot `4.7.2` natively decodes only Ogg Theora (`.ogv`) on CPU (3–5x larger than H.264, heavy thermal load, banding in dark rain). Stage B therefore **permanently rejects pre-rendered `.ogv` video cutscenes** in favor of the **2-Tier Hybrid Cinematic Architecture**:
1. **Tier 1 — In-Engine Real-Time 3D Vignettes (`CinematicSequencer.gd`, extending `SetpieceDirector.gd`):**
   - Runs directly inside the live 3D battlefield (`~0 MB` video overhead; automatically inherits `pack_hd_textures.pck` 2K PBR & `v3.10.5` wartime LUT).
   - Supports **First-Person Semi-Free Look (`+-30 deg`)** (e.g., sitting in truck bed in monsoon rain, beside ammo crates, or overlooking the pontoon bridge), smooth **Establishing Camera Splines**, **2.39:1 Letterbox bars**, HUD hiding, scripted squadmate acting clips (`sit_ammo_crate`, `write_notebook`, `radio_check`, `treat_wounded`), and a **Hold-to-Skip** control for replays.
   - **Mobile Facial-Rig Framing Rule:** Never linger on static close-ups of character mouths. Frame scenes cinematically via **close-ups on hands & story props** (`DUNG-33`'s plastic-wrapped medic notebook, `NAM-32` loading RPD drum, `QUAN-31` flipping AKM safety), **over-the-shoulder shots**, **backlit dusk/rain silhouettes**, and **expressive body language**.
2. **Tier 2 — 2.5D Parallax Motion-Comic & Animated Indochina Tactical Map (`MotionBriefingPlayer.gd`, extending `BriefingCinematicUI.gd`):**
   - Used for off-map historical montages (1975–1977 Phu Quoc / Tho Chu / Lang Xop / An Giang Prologue; 1978 diplomatic telegram sequence between Ch02 and Ch03) and CoD-style pre-mission tactical map briefings.
   - Built 100% natively in Godot UI + Shaders: multi-layer Parallax monochrome/sepia illustration cards (Ken Burns pan/zoom), `VectorIconDrawer` animated operational arrows/coordinates on an Indochina map, `35mm` film grain shader, 2D smoke/rain particles, and military typewriter-stamped date/location/GPS telemetry (`~3–6 MB` per 60s sequence inside Asset-Only `.pck`).

### Pillar 3 — Stage B Launch Audio Standard (Subtitles + PRC-25 + Real SFX + Cutscene-Only Music)
1. **Zero Robotic TTS:** Never re-introduce synthetic Vietnamese TTS voices. Keep `pack_audio_hq` schema slots (`radio_vo_by_id`, `battle_chatter_by_category`) intact so authentic human voice acting can be mounted as an optional drop-in upgrade later without code refactoring.
2. **Cinematic Subtitles + Radio Signatures:** Deliver all dialogue through high-readability, color-coded Vietnamese cinematic subtitles paired with authentic PRC-25 military push-to-talk squelch/static cues, telex typewriter ticks during briefings, and rich environmental storytelling SFX (Tho Chu waves, monsoon rain on tin roofs, silent jungle before ambush, wind through empty pagoda courtyard, T-54 treads on wooden pontoon planks).
3. **Pure MilSim Zero-Battle-Music Preserved (`v3.10.1` Invariant):** Atmospheric tactical music plays **strictly during Menu, Tier-2 Motion Briefings, and Tier-1 Cutscenes**, fading out cleanly to **0% battle music** the instant active gameplay control begins so authentic real-recording gunfire and battlefield acoustics dominate combat.

### Pillar 4 — Phase 1 Story-Driven Level & Gameplay Design (Prologue + 4 Missions)
All Phase 1 content follows `docs/studio/story/giai_doan_1_phong_thu_bien_gioi_1975_1978.md` (with historical date sync: `ch02` `19/12/1977 - 05/01/1978`, `ch04` `13 - 22/12/1978`):
- **Prologue (`ch00_thao_truong`, Base `.ipa`):** Dual-mode map retaining Free Firing Range (`v3.8.0+`) alongside a scripted **8–10 min Campaign Prologue** bridging the 1975–1977 Tier-2 flashback montage -> `HUNG-30` field inspection -> sudden camp alarm & urgent deployment to Route `22B`.
- **Mission 01 — Dem Xa Mat (`ch01_xa_mat_1977` / `pack_ch01_xa_mat.pck`, ~20 min, 5 Sectors):** Monsoon night truck drop-in -> zig-zag southern trenches (`22B`) -> flanking through enterable stilt houses -> DShK & watchtower collapse illumination -> A-frame bunker breach -> final defense covering `DUNG-33` bandaging a wounded border guard beneath the bullet-torn flagpole -> medic notebook vignette.
- **Mission 02 — Lua Rung Lo Go (`ch02_lo_go_1977` / `pack_ch02_lo_go.pck`, ~20 min, 5 Sectors):** Eerie silent dawn march -> sudden dual-flank bamboo ambush (prone RPD bipod + `LAYER_FOLIAGE_HIT`) -> marsh/abandoned stilt outpost push -> fortified Lo Go bunker complex requiring stealth binocular `82mm` mortar strike + `B41` breach -> uphill assault under enemy mortar displacement pressure -> playable binocular vista of the 8-division counter-strike (`31/12/1977 - 05/01/1978`) -> Tier-2 1978 diplomatic crisis montage.
- **Mission 03 — Binh Minh Ba Chuc (`ch03_ba_chuc_1978` / `pack_ch03_ba_chuc.pck`, ~20 min, 5 Sectors):** Overcast smoky town approach (`NAM-32` recognizing Nui Tuong) -> `M79 40mm` brick-wall breach flanking DShK -> CQB through enterable Indochina colonnades (`Manual Lean` + indoor weapon tail acoustics) -> dual `82mm` mortar courtyard -> **Humanitarian Rules of Engagement (`ROE Sanctuary Zone`) at Tam Buu Pagoda** prohibiting explosives (`M79`/`F1`/mortar) into the civilian shelter sanctuary, demanding disciplined `AKM` burst precision + smoke cover -> restrained, dignified epilogue (`DUNG-33`'s notebook, `NAM-32`'s permanent emotional shift, 3,157 civilian memorial).
- **Mission 04 — Phong Tuyen Ben Soi (`ch04_ben_soi_1978` / `pack_ch04_ben_soi.pck`, ~20 min, 5 Sectors):** Crimson dusk Vam Co Dong south bank -> **Armored Escort (`T-54` + `M113`) with genuine hull/track vulnerability** against `kr_b40` ambushers -> cross-river (`35–40m`) ballistic `B41` + `T-54 100mm` duel against enemy `M113` -> rattling wooden pontoon assault using `T-54` steel hull as mobile cover through smoke -> north-bank A-frame bunker & watchtower capture -> `22/12/1978` night vignette with Corps 4 armor rolling up toward Phase 2.

### Pillar 5 — Mandatory 2-Step Historical Environment Authenticity Gate
Satellite GPS & DEM elevation alone are NOT sufficient because modern satellite maps reflect 2025 infrastructure. Every Stage B mission MUST pass this 2-step Founder-verified authenticity pipeline:
1. **1970s Anti-Anachronism Filter:** Extract immutable macro geography (elevation, river bends, horizon mountain azimuths, historic pagoda sites) from DEM/OSM, and strictly purge all post-1979 features (modern asphalt highways, concrete border complexes, concrete bridges, modern memorial structures, modern typography/signage).
2. **Regional Biome & Horizon Azimuth DNA (Zero Generic Reuse):**
   - *Xa Mat & Lo Go (North Tay Ninh):* Red basalt laterite / grey old-alluvium soil (wet reflective mud in Sep monsoon; dry red dust in Dec), tall straight dipterocarp jungle (`tree_dipterocarp`) + dense bamboo clusters + cogon grass, **Nui Ba Den (`986m`)** at accurate SE horizon azimuth.
   - *Ba Chuc (Tri Ton, An Giang — Bay Nui):* Strictly NO Tay Ninh red laterite; dry April grey alluvial soil, iconic **sugar palm silhouettes (thot not)**, banana/coconut village yards, weathered yellow-lime mossy brick walls, red terracotta tile courtyards, and **Nui Tuong** towering directly behind Tam Buu / Phi Lai pagodas.
   - *Ben Soi (Vam Co Dong River):* Silty brown-green river water (never tropical turquoise), eroded muddy banks, dense **nipa palms (dua nuoc)**, bamboo groves, wooden ferry bollards, and engineer timber/drum pontoon bridge.
3. **1977–1978 Living Environmental Storytelling:** Lightweight atlas/MultiMesh period micro-props (stenciled wood ammo boxes, canvas hammocks, hand-painted 1970s border signs, clay/cement water jars, abandoned cooking pots, fallen conical hats/sandals, scorched plaster) conveying lived reality without gore exploitation or Draw Call bloat.
4. **Two Hard Founder Approval Gates per Mission:**
   - **Gate 1 — Pre-Production `Site Dossier` Sign-Off (`docs/studio/dossiers/<chapter>_site_dossier.md`):** Authored by `ld-historian` and explicitly approved by the Founder **BEFORE** `art-blender-lead` or `eng-ai-world` begin 3D/DEM construction.
   - **Gate 2 — Live Vulkan Visual Authenticity Review (integrating `ADR-0008`):** Player-POV `1280x720` captures across all 5 sectors + horizon landmarks reviewed directly by Founder, `qa-gameplay-tester`, and Executive Producer before `.pck` packaging and release.

---

## 3. Staged Vertical Slice Production Plan

Stage B executes strictly in vertical slices so every architectural assumption is proven live on iPhone before scaling across all 20 missions:
1. **Stage B Wave 0 — Reusable Campaign Core (Base `.ipa`):** Freeze contracts in `TECH_CONTRACTS.md` and build `SectorDirector`, `CinematicSequencer` (Tier 1), `MotionBriefingPlayer` (Tier 2), `ROE Sanctuary Zone`, and `Vehicle Escort Health/Mobility` once for all 20 missions.
2. **Stage B Vertical Slice — Prologue (`ch00`) + Mission 01 (`pack_ch01_xa_mat.pck`):** Complete Gate 1 (`ch01_xa_mat_site_dossier.md`) -> 3D/DEM/cinematics/audio production -> Gate 2 (`ADR-0008` Live Vulkan + Dual QA + Founder iPhone playtest).
3. **Stage B Phase 1 Completion:** Replicate the proven pipeline sequentially across Mission 02 (`pack_ch02_lo_go.pck`) -> Mission 03 (`pack_ch03_ba_chuc.pck`) -> Mission 04 (`pack_ch04_ben_soi.pck`).
4. **Stage B Phases 2–5:** Scale the locked blueprint across Phases 2–5 (`docs/studio/story/giai_doan_2..5*.md`).

---

## 4. Consequences
- All 8 permanent studio agents share one canonical, auditable Stage B blueprint and cannot improvise ahistorical environments or bloat Base `.ipa` with `.ogv` videos.
- The 20-minute 5-sector streaming architecture preserves `< 350` Draw Calls and `60 FPS` on iOS Metal even as battlefield scale triples.
- Founder maintains direct creative control over historical fidelity at both Pre-Production (`Site Dossier`) and Live Visual Verification (`ADR-0008`) without slowing parallel engineering waves.
