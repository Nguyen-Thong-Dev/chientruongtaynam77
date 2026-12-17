# ROADMAP & HIẾN CHƯƠNG PHÁT TRIỂN AAA — CHIẾN TRƯỜNG TÂY NAM 77-79: TIỂU ĐỘI XUNG KÍCH

> **Tài liệu sống (Living Master Document):** Mọi phiên bản (`v1.0.0` -> `v3.0.0` -> `v4.0.0+`) của dự án tâm huyết **Chiến Trường Tây Nam 77-79** đều được điều phối, kiểm thử QA độc lập và cập nhật tiến độ trực tiếp dựa trên tệp `ROADMAP.md` này.

---

## 1. Thông Tin Dự Án & Bảng Theo Dõi Phiên Bản (Version Registry)

- **Cấu Trúc Studio (Dedicated Workspace):** `.agents/plugins/taynam77-studio/` (8 agent cố định + 4 SOP skills + hook bảo vệ tự động) và kho SSOT `docs/studio/` (`STUDIO_CHARTER.md`, `GDD.md`, `ART_BIBLE.md`, `TECH_CONTRACTS.md`, `SPRINT_BOARD.md`, `BUG_LEDGER.md`, `DECISIONS/`). Xem quy tắc gốc tại `AGENTS.md`.
- **Thư mục dự án chính thức (Local Workspace):** `C:\ChienTruongTayNam77_FPS`
- **Engine & Nền tảng mục tiêu:** Godot Engine `4.7.2` (Forward Mobile / Native Metal iOS, 60 FPS, 100% Offline)
- **Kho mã nguồn GitHub:** `https://github.com/Nguyen-Thong-Dev/chientruongtaynam77`
- **Link Nguồn SideStore chính thức (Source URL):** `https://raw.githubusercontent.com/Nguyen-Thong-Dev/chientruongtaynam77/main/apps.json`
- **Link Manifest DLC Trong Game (In-Game `.pck` Manifest):** `https://raw.githubusercontent.com/Nguyen-Thong-Dev/chientruongtaynam77/main/dlc_manifest.json`
- **Lưu ý CDN:** Dùng `raw.githubusercontent.com` cho cả `apps.json` và `dlc_manifest.json`; các tệp `.pck` dung lượng lớn lưu trực tiếp trên **GitHub Releases** theo tag `dlc-vX.Y.Z` (không đẩy nhị phân `.pck` vào Git history).

| Phiên Bản | Tên Gọi & Trọng Tâm Nâng Cấp | Trạng Thái | Ghi Chú Kỹ Thuật / Phát Hành |
| :--- | :--- | :---: | :--- |
| **v1.0.0** | **Nền Tảng FPS Chiến Dịch 5 Chương (1977-1979)** | DONE | 5 chương lịch sử, Kinesthetic FPS, Tiểu đội 3 AI, Kéo cứu đồng đội, Phá hủy công sự, 21 Studio DSP WAV, 116/116 QA PASS, IPA 34.9 MB |
| **v2.0.0** | **Nâng Cấp Đồ Họa Tả Thực PBR & HDRI** | DONE | 5 Sky HDRI Poly Haven thật, 40 bản đồ PBR 512px, 32 GLB chuẩn Godot, lá cây Alpha-Cutout, chiến hào, Núi Bà Đen/Thất Sơn chân trời, mưa gió mùa, Peak 229 Draw Calls (< 350), 111/111 QA PASS, IPA **114.30 MB** đã phát hành SideStore |
| **v3.0.0** | **Tactical Realism Core Foundation (Nền Tảng Tả Thực Chiến Thuật)** | DONE | MPFB2 53-bone Skeletal Rigging & 14 Animations (`soldier_vn_body.glb`, `enemy_kr_body.glb`), 5 vũ khí điêu khắc Sketchfab (`akm`, `rpd`, `b41`, `m79`, `k54`) + 10-Finger Skeletal FP Arms (`fp_arms.glb`, 6 anims) & nạp đạn cơ khí theo từng chi tiết, Đạn đạo vật lý & 9 vật liệu va chạm / 48 vết đạn / 36 vỏ đạn đồng, 100% va chạm địa vật đặc & Cover Graph, Zero Flares toàn chiến dịch, nhịp độ chiến thuật chậm (Nằm bò / Tự nghiêng góc / Ngụy trang bụi rậm / Tự băng bó / Bỏ Slide), AI Tiểu đội tự chủ kiểu CoD + AI Địch tầm nhìn 110 độ công bằng, HUD tối giản hiện đại + sửa chạm đúp iOS + Trình chỉnh sửa HUD kéo-thả, Thao trường `ch00_thao_truong`, 35 Studio DSP WAV, Peak **209 / 350** Live Vulkan Draw Calls, **203/203 Headless + 89/89 Live Vulkan QA PASS**, IPA **127.48 MB** đã phát hành SideStore |
| **v3.5.0** | **In-Game Modular DLC `.pck` Streaming System (Hệ Thống Tải Tài Nguyên Mô-Đun)** | DONE | Tách 2 tầng dung lượng: Base `.ipa` SideStore luôn `< 150 MB` (loại trừ `assets/packs/*` trong `export_presets.cfg` & `build-ios-ipa.yml`), các gói Asset-Only `.pck` (`< 1.8 GB`/file, hỗ trợ Godot 4.7.2 PCK v4 + tự gọt bỏ `project.binary`/`uid_cache.bin`/`global_script_class_cache.cfg`/`app_icon.png` giúp gói mẫu `pack_hd_textures.pck` chỉ **2,064 B**), tải thẳng trong game từ GitHub Releases (`dlc-vX.Y.Z`) qua `dlc_manifest.json`, `core/DLCManager.gd` (stream `64 KB` chống JetSam, Redirect 302 + Range Resume `206`, kiểm tra bộ nhớ trống `+256 MB`, băm SHA-256 theo khối `1 MB`, đổi tên nguyên tử, chống lệch `engine_version`, 100% Offline), `ui/ResourceManagerUI.gd` (0-Emoji, chặn chạm đúp iOS, xác nhận xóa 2 bước, popup chương thiếu) và CI `build-dlc-packs.yml`. **271/271 Headless (Wave 1–7) + 68/68 Live Vulkan Wave 7 PASS**, 0 lỗi, 0 leak, đã phát hành GitHub Releases & SideStore |
| **v3.6.0** | **Tactical Polish, 5-Weapon Animations, Realistic PBR & Cover AI** | DONE | Đã phát hành GitHub Release `v3.6.0` (commit `e26d1a4`) & SideStore (`b674462`), Base IPA **117.86 MB** (`123,582,639` bytes), **374/374** test PASS (Wave 1–8 + CI `[8/8]`), Peak **185 / 350** Draw Calls thực chiến (`233` pause), `0` leak. Sửa 8 hạng mục thực chiến + `P0-2` tạm dừng thế giới thật (`PROCESS_MODE_PAUSABLE`), nút Pause & chống chạm đúp `DEVICE_ID_EMULATION`, xóa chữ `"Trượt"`, Fixed Joystick 100%, giảm giật & lò xo hồi tâm AKM/RPD, `fp_arms.glb` 16 clip riêng 5 vũ khí & chân chống RPD `Bipod` tại chỗ, lá cây `alphaMode=MASK`, PBR `metallicRoughnessTexture` PNG lossless, AI nấp vật cản thông minh (`0` bắn khi chạy `> 1.8 m/s`, `claim_cover_id()`, tiền tố `"squad_"`), biên chế 2 Subagent QA độc lập thường trực (`qa-gameplay-tester`, `qa-code-auditor`) và cổng QA Wave 8 (`[8/8]`) |
| **v3.7.0** | **HQ Combat Audio Engine (16 Domains) & Modular `pack_audio_hq.pck` DLC** | DONE | Đã phát hành GitHub Release `v3.7.0` (commit `3443717`) + `dlc-v3.7.0` (`2b3c0c3`) & SideStore (`2d7fa3f`): Base IPA **118.38 MB** (`124,129,170` bytes), gói Asset-Only **`pack_audio_hq.pck`** **8.11 MB** (`8,506,764` bytes, SHA-256 `c7de769c...10afb`), **474/474** Headless (Wave 1–9) + **214/214** Live Vulkan PASS (`0` leak), Peak **193 / 350** Draw Calls thực chiến (`237` pause), 2 QA độc lập ký `PASS`. Nâng cấp toàn diện 16 miền âm thanh chiến trường: **101 Base Studio DSP WAV** (`36` voice 3D + `14` voice 2D zero-allocation + `12` kênh vòng lặp/VO, bắn súng 3 lớp nổ chính + cơ khí khóa nòng + âm vọng rừng/đô thị đặc biệt AK-47/AKM uy lực & DShK 12.7mm/M113, đạn rít siêu âm near-miss, 9 bề mặt va chạm & vỏ đạn đa bề mặt, nổ/cối rít/mảnh vỡ & ù tai an toàn `<= -14 dB`, bước chân đa địa hình `LevelBuilder.get_surface_material_at()` + trang bị foley, thao tác & 5 tiếng nạp đạn riêng biệt, nhịp thở/bị thương/nhịp tim sinh tồn, rừng rậm 3D/mưa sấm/chiến trường xa theo chương, đóng băng trễ âm khi Pause) cùng gói DLC **44.1 kHz stereo** (`137` HQ WAV + `151` HQ OGG gồm biến thể chống lặp, `105` câu bộ đàm PRC-25 & `36` câu hô tác chiến 3D tiếng Việt Tiểu đội 3 có trọng tài chống nói chồng), nạp nóng trực tiếp cả từ Menu chính lẫn Pause giữa trận và cổng QA Wave 9 (`[9/9]`) |
| **v4.0.0+** | **Satellite DEM Terrain & Historical Campaign Story Expansion (Gói DLC `.pck`)** | PLANNED | Triển khai trực tiếp trên nền tảng `v3.5.0` `.pck`: Địa hình vệ tinh DEM/GIS thực địa & kiến trúc Đông Dương vào được bên trong (`pack_ch01..ch08`), gói PBR 2K & HDRI sắc nét (`pack_hd_textures`), lồng tiếng bộ đàm tiếng Việt & Spatial Audio 2.0 (`pack_audio_hq`), Phá hủy công sự 2.0, tương tác súng máy 12.7mm DShK / xạ thủ xe tăng T-54, mở rộng Chương 6-8 (Neak Loeung, Mộc Bài, Phú Quốc - Kông-pông Xom), Hardcore MilSim, ngắm Gyroscope/Tay cầm & Phòng thủ chốt biên giới |

---

## 2. Hiến Chương Làm Việc & Điều Phối Tối Đa 10 Agent Song Song

### 2.1 Vai Trò & Trách Nhiệm Của Antigravity (Kiến Trúc Sư Trưởng & QA Độc Lập)
1. **Kiến Trúc Sư Trưởng (Chief Architect):**
   - Trước mỗi phiên bản mới, đọc `ROADMAP.md`, chốt bản thiết kế kiến trúc (Architecture Blueprint) và phân rã công việc thành các Wave rõ ràng.
   - Trực tiếp chuẩn hóa tài sản 3D/PBR/HDRI/Skeleton trên Blender MCP (hoặc kiểm định tài sản từ Sketchfab / MPFB2 / Poly Haven) trước khi giao tích hợp cho Subagent.
2. **Điều Phối Viên Đa Luồng (Up to 10 Parallel Subagents):**
   - Được phép khởi chạy **tối đa 10 Subagent lập trình song song trong cùng một Wave** để tối đa hóa tốc độ và độ sâu chất lượng.
   - **QUY TẮC SẮT — PHÂN CHIA WRITE WHITELIST ĐỘC QUYỀN (STRICT DISJOINT WRITE WHITELIST):** Không bao giờ để 2 Subagent cùng quyền ghi trên cùng một tệp. Mọi Subagent phải nhận danh sách tệp được phép sửa (Write Whitelist) rõ ràng và bị cấm chạm ra ngoài vùng đó.
3. **QA Độc Lập Không Khoan Nhượng (Independent Strict QA):**
   - Kết thúc mỗi Wave, Kiến trúc sư trưởng tự chạy kiểm thử đa tầng (không tin lời báo cáo chay của Subagent):
     1. **Import Gate:** `Godot --headless --import` phải đạt `0` lỗi nạp GLB/texture/HDRI.
     2. **Static Audit & 0-Emoji Gate:** `python tools/ci/static_audit.py --require-assets` đạt `0` lỗi; cấm tuyệt đối ký tự emoji/dingbat trong mã nguồn, JSON, shader, scene, test.
     3. **Guarded Automated Tests:** Mọi lần chạy Godot PHẢI đi qua `tools/ci/run_godot_guarded.ps1` (có timeout guard + bắt `SCRIPT ERROR`, `Parse Error`, `CrashHandlerException`, `Vulkan device was lost`), chạy đủ toàn bộ bộ test Wave 1 đến Wave hiện tại + Hostile Probe (`0` fail, `0` leak).
     4. **Visual Vulkan Close-Up Inspection:** Chụp và tự mở soi ảnh cận cảnh NVIDIA Vulkan thực tế bằng `read_file` cho: (a) Vũ khí FP Hipfire, ADS, nạp đạn cơ khí & tư thế nằm bipod, (b) Cận cảnh nhân vật xương `Skeleton3D` ta & địch, (c) Vết đạn, mảnh vỡ & vỏ đạn đồng, (d) Toàn cảnh đêm không pháo sáng & màn hình iPhone `19.5:9` + trình chỉnh HUD.
   - **Vòng Sửa Phẫu Thuật:** Bất kỳ khuyết điểm nào (nhìn giả nhựa/khối hộp, lệch tâm đầu ruồi, xuyên địa vật, pháo sáng sót, lỗi chạm đúp iOS, vượt trần Draw Calls, crash/TDR) phải gửi yêu cầu sửa phẫu thuật ngược lại **đúng Subagent sở hữu tệp đó**, rồi chạy QA + chụp soi lại cho đến khi **PASS tuyệt đối 100%** mới sang Wave tiếp theo hoặc phát hành.
   - **Cập Nhật Roadmap:** Sau khi hoàn tất mỗi phiên bản, cập nhật ngay bảng Version Registry và nhật ký thay đổi trong `ROADMAP.md`.

### 2.2 Ma Trận 10 Slot Subagent Song Song Chuẩn (10-Worker Parallel Matrix)

| Slot | Chuyên Môn Subagent | Vùng Quyền Ghi Độc Quyền (Default Write Whitelist) |
| :---: | :--- | :--- |
| **01** | **Terrain, Solid Collisions, Cover Graph & Sandbox Map** | `world/LevelBuilder.gd`, `assets/shaders/terrain_splat.gdshader`, `data/chapters/*` |
| **02** | **Foliage, Destruction & Props** | `assets/shaders/foliage_sway.gdshader`, `gameplay/DestructibleProp.gd` |
| **03** | **FP Weapons, Ballistics, Sub-Part Reloads & Recoil** | `gameplay/WeaponSystem.gd`, `gameplay/FPViewmodelAnimator.gd`, `gameplay/ProjectileBallistics.gd`, `data/weapons.json` |
| **04** | **Character Rig, 53-Bone Skeleton & 14 Animations** | `gameplay/CharacterRigAnimator.gd`, `gameplay/PlayerController.gd`, `gameplay/MortarDesignator.gd` |
| **05** | **Combined-Arms Vehicles & Armor** | `gameplay/VehicleController.gd`, `data/vehicles.json` |
| **06** | **Autonomous Squad AI & Fair 110-deg Enemy Perception** | `gameplay/SquadAIController.gd`, `gameplay/EnemyAIController.gd`, `data/squad.json`, `data/enemies.json` |
| **07** | **HDRI Lighting (Zero Flares), 9-Material Impacts & VFX** | `world/EnvironmentLighting.gd`, `world/CombatVFXManager.gd`, `assets/shaders/volumetric_smoke.gdshader`, `assets/shaders/river_water.gdshader` |
| **08** | **Studio DSP Spatial Audio & Foley** | `world/AudioManager.gd`, `tools/audio/*`, `data/dialogue_radio.json` |
| **09** | **Minimalist HUD, Touch Fix, HUD Editor, Resource Manager UI & Scene Wiring** | `ui/*`, `scenes/Main.gd`, `scenes/BattleLevel.gd`, `assets/shaders/screen_feedback.gdshader` |
| **10** | **Core Constants, State, DLCManager, CI/Pack Builder, QA Suite & Roadmap** | `core/GameConstants.gd`, `core/CampaignState.gd`, `core/DataCatalog.gd`, `core/DLCManager.gd`, `tests/audit/*`, `tools/ci/*`, `.github/workflows/*`, `ROADMAP.md` |

### 2.3 Hai Subagent QA Chuyên Trách Thường Trực (2 Permanent Dedicated QA Subagents)

Từ `v3.6.0` trở đi, bên cạnh 10 Slot Subagent lập trình song song, dự án chính thức biên chế **2 Subagent QA độc lập thường trực**. Cả 2 hoạt động theo **quy tắc CHỈ ĐỌC tuyệt đối (strictly read-only)** trên toàn bộ mã nguồn/tài sản production (không bao giờ tự sửa tệp `.gd`, `.tscn`, `.json`, `.gdshader`, `.glb`, `.cfg`, `.yml` của sản phẩm) và **BẮT BUỘC ký xác nhận (sign-off) ở mọi cổng phát hành (release gate)** trước khi Kiến trúc sư trưởng đánh dấu `DONE` hoặc gắn tag `vX.Y.Z`:

| Subagent ID | Vai Trò & Phạm Vi Kiểm Định | Quyền Truy Cập & Bắt Buộc Ký Duyệt |
| :--- | :--- | :--- |
| **`qa-gameplay-tester`** *(cũ: `qa_gameplay_tester`)* | **Dedicated Live Gameplay QA Tester:** Khởi chạy bản dựng Godot `4.7.2` Live Vulkan thực tế, mô phỏng thao tác cảm ứng/chuột/tay cầm và giao tranh AI, đo lường telemetry trực tiếp (FPS, Draw Calls, độ giật/hồi tâm, hành vi nấp vật cản, tỷ lệ bắn khi đang chạy), tự soi ảnh chụp màn hình đa góc độ bằng `read_file` và lập phiếu lỗi `P0/P1/P2` kèm bước tái hiện rõ ràng | **Strictly read-only** trên mọi tệp production; lưu cố định tại `.agents/plugins/taynam77-studio/agents/qa-gameplay-tester.md`; bắt buộc ký sign-off ở mọi release gate (0 lỗi `P0`/`P1` mở) |
| **`qa-code-auditor`** *(cũ: `qa_code_auditor`)* | **Dedicated Source Code QA Auditor:** Thực hiện rà soát tĩnh chuyên sâu từng dòng mã (line-by-line) trên GDScript, shader, dữ liệu JSON, preset xuất bản (`export_presets.cfg`) và CI workflow; phát hành phiếu lỗi kèm địa chỉ `file:line` cho định tuyến input, `process_mode`, rò rỉ bộ nhớ/tín hiệu, giới hạn Metal/Forward Mobile và quy trình PBR/texture | **Strictly read-only** trên mọi tệp production; lưu cố định tại `.agents/plugins/taynam77-studio/agents/qa-code-auditor.md`; bắt buộc ký sign-off ở mọi release gate (0 lỗi `P0`/`P1` mở) |

---

## 3. Quy Trình Đối Chiếu Ảnh Vệ Tinh & Tư Liệu Lịch Sử Thực Địa (1977-1979)

> **Quy tắc bắt buộc khi mở rộng chiến trường lịch sử (`v4.0.0+`):** Không tưởng tượng cảnh chơi chung chung. Mọi chiến trường phải phản ánh đúng **địa lý thực tế trên ảnh vệ tinh**, **độ cao địa hình**, **thực vật bản địa**, **kiến trúc thập niên 1970** và **diễn biến từng giai đoạn lịch sử cuộc chiến bảo vệ biên giới Tây Nam (1977-1979)**.

### 3.1 Hồ Sơ Địa Lý & Vệ Tinh Các Chiến Trường & Thao Trường

| Chiến Trường / Chương | Tọa Độ Thực Địa (Tham Chiếu Vệ Tinh) | Đặc Trưng Địa Hình & Mốc Chân Trời Cần Tái Hiện | Bối Cảnh Lịch Sử & Khí Hậu Thực Tế |
| :--- | :--- | :--- | :--- |
| **Ch00 (v3.0.0): Thao Trường Thực Địa (Tây Ninh)** | Khu huấn luyện rừng khộp Tây Ninh | Thao trường hỗn hợp bao cát, tường gạch, lô cốt gỗ đất, ổ DShK, rừng dầu khộp, bụi dương xỉ ngụy trang & nhánh sông diễn tập | **Thao trường 1977 (Sandbox):** Kiểm thử vũ khí, đạn đạo vật lý, 9 vật liệu va chạm, ngụy trang bụi rậm và AI Tiểu đội 3 dưới nắng ban ngày rõ nét |
| **Ch01: Xa Mát - Tân Lập (Tân Biên, Tây Ninh)** | `11.57 N, 105.87 E` | Cửa khẩu biên giới đường 22B, đồng trống xen bìa rừng thấp, chốt biên phòng, chiến hào chữ chi, **Núi Bà Đen (`986m`)** thấp thoáng phía Đông Nam | **Đêm 24-25/09/1977:** Khởi đầu chiến tranh biên giới, đợt tập kích đêm dưới mưa gió mùa Tây Nam, ánh trăng bạc xanh xuyên mây (không pháo sáng gây rối tầm nhìn) |
| **Ch02: Lò Gò - Xóm Giữa / Trảng Chiên (Tây Ninh)** | `11.61 N, 105.94 E` | Rừng khộp thưa cây dầu cao, đường đất đỏ bazan uốn lượn, trảng cỏ tranh & dương xỉ dày, các cụm tre gai và bưng lầy nhỏ ven đường mòn | **Cuối 1977:** Sư đoàn 302 phản kích phá chốt phục kích Khmer Đỏ bám dọc đường mòn biên giới lúc bình minh vàng sương sớm |
| **Ch03: Thị Trấn Ba Chúc - Núi Tượng (Tri Tôn, An Giang)** | `10.50 N, 104.90 E` | Vùng đồng bằng kênh rạch bao quanh bởi **vòng cung núi đá vôi Thất Sơn (Núi Tượng, Núi Dài, Núi Nước)**, quần thể Chùa Phi Lai / Tam Bửu tường gạch rêu cổ, nhà dân miền Tây | **Tháng 04/1978:** Chiến dịch giải vây & cứu dân Ba Chúc dưới bầu trời mây xám khói lửa, chiến đấu cận chiến qua sân chùa và tường gạch đổ |
| **Ch04: Bến Sỏi - Sông Vàm Cỏ Đông (Châu Thành, Tây Ninh)** | `11.27 N, 106.05 E` | Khúc quanh **Sông Vàm Cỏ Đông rộng 60-90m**, bờ phù sa bùn ướt, cầu phao gỗ công binh, rặng tre & dừa nước ven sông, tầm nhìn thoáng hướng Tây | **Tháng 12/1978:** Giữ vững đầu cầu vượt sông, hiệp đồng bộ binh + xe tăng T-54 + thiết giáp M113 bẻ gãy phản kích địch lúc hoàng hôn đỏ |
| **Ch05: Phnôm Pênh - Đại Lộ & Cửa Ngõ Thủ Đô** | `11.55 N, 104.92 E` | Đồng bằng hợp lưu Mê Kông - Tôn-lê Sáp, đồi thấp mờ sương xa, đại lộ rộng có hàng cây dầu/thốt nốt, nhà phố thuộc địa Đông Dương & kiến trúc mái chùa Khmer | **07/01/1979:** Đòn tổng công kích thần tốc mùa khô nắng gắt, bụi đỏ cuộn sau xích tăng T-54 tiến vào giải phóng thủ đô Phnôm Pênh |
| **Ch06 (Mở rộng v4.0+): Bến Phà Neak Loeung (Quốc lộ 1)** | `11.26 N, 105.28 E` | Sông Mê Kông rộng lớn, bến phà dốc bê tông, bờ cát & đê đất chống lũ, công sự phòng ngự dày đặc bên bờ Tây | **04-06/01/1979:** Vượt sông Mê Kông dưới hỏa lực pháo - cối mở cửa trực tiếp vào Phnôm Pênh |
| **Ch07 (Mở rộng v4.0+): Mộc Bài - Đường 22 / Snuol** | `11.07 N, 106.17 E` | Đồn điền cao su thẳng tắp xen rừng thưa, giao thông hào liên hoàn và bãi mìn chống tăng | **Cuối 1978:** Bẻ gãy phòng tuyến cứng chủ lực địch trên hướng chiến lược Tây Ninh - Đường 1/7 |
| **Ch08 (Mở rộng v4.0+): Hải Quân Đánh Bộ Phú Quốc - Kông-pông Xom** | `10.61 N, 103.52 E` | Bãi biển nhiệt đới, cầu cảng, vách đá ven biển, dừa nghiêng và kho bãi cảng biển | **07/01/1979:** Chiến dịch đổ bộ đường biển thần tốc phối hợp Hải quân đánh bộ |

---

## 4. Chiến Lược Đồ Họa Tả Thực Siêu Nhẹ & Ngân Sách Kỹ Thuật Cứng

### 4.1 Công Cụ Sản Xuất Tài Sản Đã Xác Minh Live (`C:\ChienTruongTayNam77_FPS\tools\pipeline\`)
1. **Sketchfab & Poly Haven trong Blender 5.3 MCP:** Mô hình vũ khí điêu khắc thật + HDRI 360 độ thật + bản đồ PBR CC0 chuẩn hóa.
2. **MPFB2 (MakeHuman Plugin For Blender):** Sinh cơ thể giải phẫu chuẩn 53 xương (`Skeleton3D`) cho chiến sĩ QĐNDVN, lính Khmer Đỏ và đôi bàn tay 10 ngón góc nhìn thứ nhất (`fp_arms.glb`).
3. **Mixamo Rig / Retarget & AmbientCG / Fab Pipeline:** Chuẩn hóa hoạt ảnh xương, nén tối ưu `@gltf-transform/cli` (`-Mode godot_safe`) và kiểm định sạch ICC profile cho Godot 4.7.2 iOS Metal ASTC.

### 4.2 Ngân Sách Kỹ Thuật Cứng 2 Tầng (Cấm Vượt Ở Mọi Version)

- **Tầng 1 — Base `.ipa` (Cài qua SideStore):**
  - **Dung lượng tối đa:** Luôn giữ chặt **`< 150 MB`** (mục tiêu **`60 - 120 MB`**, CI hard-guard `< 160 MB`).
  - **Thành phần bắt buộc trong Base `.ipa`:** Toàn bộ mã nguồn `.gd` (Asset-Only `.pck` tuyệt đối không chứa script `.gd`), UI/UX, lõi gameplay, vũ khí/nhân vật nền 512px và màn `ch00_thao_truong` (chơi được **100% offline** ngay lập tức sau khi cài SideStore).
  - **Loại trừ tự động:** Preset xuất iOS & `build-ios-ipa.yml` luôn loại trừ hoàn toàn `assets/packs/*` khỏi Base `.ipa`.
- **Tầng 2 — Các Gói Tài Nguyên Mở Rộng Mô-Đun (`.pck` tải trong game qua GitHub Releases):**
  - **Tổng dung lượng mở rộng:** **Không giới hạn** (hỗ trợ mở rộng `2 - 5+ GB` tài sản PBR 2K, địa hình vệ tinh DEM, kiến trúc chi tiết, âm thanh HQ & lồng tiếng Việt).
  - **Giới hạn từng tệp `.pck`:** Mỗi gói `.pck` tách gọn chặt **`< 1.8 GB`** (an toàn dưới ngưỡng cứng `2 GB/file` của GitHub Releases), đóng gói sẵn nén VRAM **ASTC** cho Apple Metal bằng `godot --headless --export-pack` trên preset iOS.
  - **Bộ nhớ & Lưu trữ iOS:** Stream thẳng ra `user://dlc/<pack_id>.pck.part` (không đệm vào RAM chống iOS JetSam), hỗ trợ HTTP Redirect 302 + HTTP Range Resume, kiểm toàn vẹn SHA-256 theo khối 1 MB, lưu bền qua chu kỳ refresh SideStore 7 ngày và nâng cấp `.ipa`.
- **Ngân Sách Hiệu Năng & Chất Lượng Chung (Kể Cả Khi Nạp Gói 2K HD):**
  - **Live Vulkan / Metal Draw Calls:** **`< 350`** (mục tiêu thực tế `160 - 280` ngay cả khi bật `pack_hd_textures.pck` & các gói DEM chiến dịch).
  - **Khung hình mục tiêu iPhone:** **60 FPS** ổn định (`Forward Mobile` / Native Metal).
  - **Chất lượng mã nguồn:** **0-Emoji Gate**, **0 Memory/Resource/ObjectDB Leaks**, **0 Import/Parse/Vulkan Errors**, tương thích 100% chế độ Offline khi mất mạng.

---

## 5. Lộ Trình Chi Tiết Các Phiên Bản (`v3.0.0` -> `v3.5.0` -> `v3.6.0` -> `v4.0.0+`)

### Phiên Bản `v3.0.0` — Tactical Realism Core Foundation (`DONE` — Đã Phát Hành SideStore `127.48 MB`)
> **Quyết định kiến trúc cốt lõi #1:** Dựng vững tuyệt đối nền tảng gameplay tả thực chiến thuật, nhân vật xương, vũ khí cơ khí, đạn đạo vật lý, va chạm địa vật đặc, AI công bằng và UX di động trước khi mở rộng địa hình vệ tinh & nội dung chiến dịch. *(Đã hoàn tất 100%: 203/203 Headless + 89/89 Live Vulkan PASS, Peak 209/350 Draw Calls, IPA 127.48 MB trên SideStore).*

- **Hạng mục cốt lõi của `v3.0.0`:**
  1. **Nhân vật xương MPFB2 53-Bone & 14 Hoạt ảnh (`soldier_vn_body.glb`, `enemy_kr_body.glb`, `CharacterRigAnimator`):** Bộ xương `Skeleton3D` >= 50 xương, 14 clip hoàn chỉnh (`idle_ready`, `walk_tactical`, `run_combat`, `crouch_idle`, `crouch_walk`, `prone_idle`, `prone_crawl`, `aim_fire`, `reload`, `suppressed_duck`, `hit_flinch`, `downed_idle`, `death_front`, `death_back`), gắn vũ khí vào xương `hand_r` qua `BoneAttachment3D` và bám hitbox đầu sống theo xương `head`.
  2. **5 Vũ khí điêu khắc Sketchfab + Đôi tay 10 ngón `fp_arms.glb` & Nạp đạn cơ khí (`WeaponSystem`, `FPViewmodelAnimator`):**
     - `fp_arms.glb` >= 50 xương + 6 clip (`idle_hold`, `fire_recoil`, `reload_rifle`, `grenade_throw`, `bandage_wrap`, `sprint_low`).
     - Chuyển động chi tiết cơ khí từng khẩu: **AKM** (`Magazine`, `BoltCarrier`, `SelectorSwitch` chuyển `AUTO <-> SEMI`), **RPD** (`DrumMag`, `TopCover`, `Bipod` tự mở khi nằm/tì chốt), **B41** (`PG7_Warhead` ẩn khi phóng + luồng phụt phản lực `backblast`), **M79** (`HingedBarrel` bẻ nòng + `Shell40mm` + cơ chế an toàn chưa kích nổ dưới `6m`), **K54** (`Slide` khóa lùi khi hết đạn).
     - Giữ nguyên lựa chọn trang bị từ Menu chính (`RPD + M79`, v.v.) xuyên suốt khi vào chương chiến đấu.
  3. **Đạn đạo vật lý & Ma trận va chạm 9 vật liệu (`ProjectileBallistics`, `CombatVFXManager`):** Viên đạn bay vật lý có trọng lực & đường vạch đạn gom 1 draw call, xuyên qua tán lá (`LAYER_FOLIAGE_HIT`) làm bung mảnh lá mà không chặn đạn, tạo vết đạn bền (`MAX_DECALS`), tia lửa/mảnh vỡ theo 9 bề mặt (`DIRT`, `WOOD`, `BRICK`, `SANDBAG`, `METAL`, `FLESH`, `WATER`, `ROCK`, `FOLIAGE`) và hất vỏ đạn đồng văng có âm thanh chạm đất.
  4. **100% Va chạm địa vật đặc & Đồ thị vật cản chiến thuật (`LevelBuilder`):** Thân cây dầu/thốt nốt/tre (`WOOD`), đá tảng (`ROCK`), hàng rào kẽm gai (`METAL`) đều có collider vật lý đặc chặn đi xuyên; tán lá trên cao dùng `LAYER_FOLIAGE_HIT`; bụi dương xỉ & cỏ tranh đi xuyên được và cấp vùng ẩn nấp O(1) kết hợp Cover Graph `>= 120` điểm nấp cho AI.
  5. **Zero Parachute Flares toàn chiến dịch (`EnvironmentLighting`):** Loại bỏ hoàn toàn pháo sáng dù trên cả 6 bản đồ (`ch00`..`ch05`); Ch01 Xa Mát dùng ánh trăng bạc xanh gió mùa trong trẻo đọc rõ bóng địch tới 65m.
  6. **Nhịp độ chiến thuật chậm (`PlayerController`, `MortarDesignator`):** Đi bộ `<= 3.3 m/s`, chạy nước rút `<= 5.4 m/s`, nằm bò `<= 1.1 m/s`, loại bỏ hoàn toàn Slide arcade; bổ sung Tự nghiêng góc vật cản (Auto-Peek), ẩn nấp bụi rậm giảm `stealth_factor` (`<= 0.35` ngồi, `<= 0.20` nằm), Tự băng bó 2.5s khi `< 75%` máu (hồi phục thụ động giới hạn `<= 45%`), 1-Tap Tactical Ping và khóa cò súng tuyệt đối khi bật ống nhòm chỉ thị cối 82mm.
  7. **AI Tiểu đội tự chủ kiểu CoD & AI Địch tầm nhìn 110 độ công bằng (`SquadAIController`, `EnemyAIController`):** Tiểu đội 3 mặc định `AUTONOMOUS` tự chiếm vật cản, bọc sườn, yểm trợ theo cặp, tự cứu người chơi và phản ứng ngay với `tactical_ping_issued` (vẫn nhận lệnh trực tiếp); lính địch tuân thủ nón tầm nhìn phía trước `110 deg`, hoàn toàn mù sau lưng (`180 deg`) và sau tường/đá/khói, dùng thanh phát hiện lũy tiến `detection_meter` + độ trễ ngắm bắn công bằng `0.35s`.
  8. **HUD Tối giản hiện đại + Sửa lỗi chạm đúp iOS + Trình chỉnh bố cục HUD (`TacticalHUD`, `TouchControlsOverlay`, `HUDLayoutEditorUI`, `CampaignState`):** Gỡ bỏ minimap cồng kềnh, chặn tuyệt đối sự kiện chuột giả lập `DEVICE_ID_EMULATION` của iOS để không bao giờ bị bật-tắt đúp (ADS/Ngồi/Nằm/Tạm dừng), tích hợp Trình chỉnh sửa bố cục HUD kéo thả 15 nút kèm kích thước/độ mờ/ẩn-hiện và 3 mẫu 2/3/4 ngón lưu bền vào JSON.
  9. **Thao Trường Thực Địa (`ch00_thao_truong.json`) & 35+ Âm thanh Studio DSP WAV (`AudioManager`):** Bản đồ kiểm thử ban ngày mở khóa sẵn kèm đầy đủ âm thanh va chạm từng vật liệu, sột soạt lá, vỏ đạn rơi, chốt lẫy chọn chế độ bắn, băng bó, rút chốt lựu đạn và ping chiến thuật.

### Phiên Bản `v3.5.0` — In-Game Modular DLC `.pck` Streaming System (`DONE` — Đã Phát Hành)
> **Quyết định kiến trúc mở rộng dung lượng:** Giữ Base `.ipa` SideStore mãi mãi siêu nhẹ (`< 150 MB`, không bao giờ gặp lỗi timeout cài đặt SideStore), đồng thời mở khóa khả năng nạp hàng GB tài sản 2K PBR, địa hình vệ tinh DEM từng chương và lồng tiếng HQ ngay trong game hoàn toàn miễn phí qua GitHub Releases.

- **Hạng mục cốt lõi của `v3.5.0`:**
  1. **Phân vùng tài sản Asset-Only `.pck` (`assets/packs/<pack_id>/...`):** 100% mã `.gd` nằm trong Base `.ipa`; tách gọn các nhóm gói:
     - `pack_hd_textures.pck`: Đồ họa cao cấp PBR 2K + HDRI sắc nét (nạp đè/định tuyến từ texture nền 512px khi người chơi bật chất lượng cao).
     - `pack_ch01_xa_mat.pck` .. `pack_ch08_*.pck`: Tài sản bản đồ DEM vệ tinh & kiến trúc riêng lẻ từng chương (tải theo nhu cầu, xóa chương đã chơi xong để giải phóng bộ nhớ iPhone).
     - `pack_audio_hq.pck`: Âm thanh không gian & lồng tiếng bộ đàm tiếng Việt chất lượng cao.
  2. **Điều phối Manifest & Lưu trữ GitHub Releases (`dlc_manifest.json` + tag `dlc-vX.Y.Z`):** Tệp `dlc_manifest.json` tại nhánh `main` chứa `manifest_version`, `engine_version` (`4.7.2`), `min_app_version`, và danh sách `packs[]` (`id`, `title_vi`, `description_vi`, `category`, `version`, `size_bytes`, `sha256`, `download_url`, `replace_files`, `required_for_chapters`).
  3. **Autoload `core/DLCManager.gd` (Chống tràn RAM iOS JetSam & Bền bỉ mạng yếu):** Stream trực tiếp xuống `user://dlc/<pack_id>.pck.part` (không đệm RAM), xử lý Redirect 302 của GitHub Releases + HTTP Range Resume (`Range: bytes=<offset>-`), kiểm tra dung lượng trống trước khi tải, băm SHA-256 theo khối 1 MB (`HashingContext.HASH_SHA256`) rồi đổi tên nguyên tử sang `.pck`, nạp qua `ProjectSettings.load_resource_pack()`, tự bảo vệ lệch `engine_version`, và vận hành 100% Offline không treo khi mất mạng.
  4. **Giao diện `ui/ResourceManagerUI.gd` (0-Emoji, chuẩn cảm ứng iOS):** Mở từ nút **"QUẢN LÝ TÀI NGUYÊN"** ở Main Menu và tự bật hộp thoại tải khi chọn chương chưa có gói; hiển thị dung lượng đã dùng trên iPhone, thanh % + tốc độ MB/s, nút **Tải / Tạm dừng / Tiếp tục / Hủy / Xóa gói**; miễn nhiễm hoàn toàn chạm đúp `DEVICE_ID_EMULATION`.
  5. **CI/CD Tự động hóa 2 luồng (`.github/workflows/`):** Cập nhật `build-ios-ipa.yml` loại trừ `assets/packs/*` giữ Base `.ipa < 150 MB`; thêm `build-dlc-packs.yml` tự chạy `godot --headless --export-pack` chuẩn ASTC iOS, kiểm tra cứng `< 1.8 GB / file`, tính SHA-256, phát hành GitHub Release `dlc-vX.Y.Z` và cập nhật `dlc_manifest.json` lên `main`.

### Phiên Bản `v3.6.0` — Tactical Polish, 5-Weapon Animations, Realistic PBR & Cover AI (`DONE`)
> **Mục tiêu chất lượng thực chiến:** Xử lý dứt điểm toàn bộ 8 điểm nghẽn trải nghiệm phát hiện sau đợt nghiệm thu `v3.5.0` cùng lỗi ẩn `P0-2` (thế giới không dừng thật khi tạm dừng), đồng thời thiết lập 2 Subagent QA chuyên trách thường trực (`qa-gameplay-tester`, `qa-code-auditor`) và cổng kiểm thử tự động Wave 8 (`[8/8]`). *(Đã hoàn tất 100%: **374/374** test PASS, Peak **185/350** Draw Calls thực chiến, IPA **117.86 MB** phát hành SideStore ngày 2026-12-17, commit `e26d1a4` / `b674462`.)*

- **Hạng mục cốt lõi của `v3.6.0` (8 bản sửa chính + `P0-2` + 2 QA Subagents):**
  1. **Định tuyến nút Tạm dừng/Menu & Chống chạm đúp (`P0-1`, `P1-2`, `BUG-13`):** Đặt `TouchControlsOverlay.mouse_filter = Control.MOUSE_FILTER_IGNORE` để không nuốt click/chạm chuột thật (`device = 0`) xuống `TacticalHUD`; cặp `ScreenTouch + MouseButton(DEVICE_ID_EMULATION)` chỉ mở pause đúng 1 lần; nút `"VỀ MENU CHÍNH"` thoát sạch về `MainMenuScene` (`paused == false`); xóa hoàn toàn chữ `"Trượt"` thừa khỏi bảng hướng dẫn điều khiển trong `PauseAndSettingsUI`.
  2. **Sửa lỗi ẩn Tạm dừng thế giới thật (`P0-2`):** Chuyển `BattleLevel.process_mode = Node.PROCESS_MODE_PAUSABLE` (trong khi `OverlayModalsLayer` / `PauseAndSettingsUI` giữ `PROCESS_MODE_ALWAYS`), đảm bảo khi `paused == true` thì `BattleLevel`, `PlayerController`, toàn bộ AI Tiểu đội và AI địch đều `can_process() == false` và người chơi dịch chuyển `< 0.01m` khi giữ phím tiến.
  3. **Cần di chuyển cố định 100% (`P1-1` — Fixed Joystick):** Neo cứng `_joystick_center` tại `_joystick_home` khi chạm bên trong vùng cần (phản hồi vector di chuyển ngay lập tức); bỏ qua hoàn toàn các cú chạm ngoài vòng (ví dụ góc trên trái) để không kéo trôi cần ảo.
  4. **Cân bằng độ giật & Lò xo hồi tâm AKM/RPD (`P0-3`):** Tinh chỉnh `data/weapons.json` (`akm.recoil_pitch <= 1.0`, `rpd.recoil_pitch <= 1.1`, `kick_z <= 0.025`) kết hợp cơ chế lò xo hồi tâm trên `PlayerController` (đỉnh giật AKM 10 viên `< 12.0 deg` thay vì `24.5 deg`, RPD 15 viên `< 16.0 deg` thay vì `42.75 deg`, hồi `>= 45%` sau `0.85s`).
  5. **Bộ 16 clip `fp_arms.glb`, Hoạt ảnh riêng 5 vũ khí & Chân chống RPD (`P1-3`, `P2-2`):** Mở rộng `fp_arms.glb` đủ 16 clip (`hold_*` & `reload_*` riêng cho `akm`, `rpd`, `b41`, `m79`, `k54` cùng 6 clip nền), cập nhật `FPViewmodelAnimator` với `get_active_clip_key()` và tư thế `hand_l`/`hand_r` phân biệt rõ giữa súng trường và súng lục; sửa vị trí nghỉ `rpd_lmg.glb` `Bipod` (`y > -0.15`) và xoay tại chỗ khi bung (`< 0.05m` dịch chuyển).
  6. **Tán lá cây Alpha-Mask & Giới hạn chiều cao (`P1-4` / `BUG-07`):** Chuẩn hóa toàn bộ vật liệu lá trong `tree_dipterocarp.glb`, `tree_palm.glb`, `bamboo_cluster.glb` sang `alphaMode == "MASK"` và `doubleSided == true` (loại bỏ `BLEND`), đảm bảo tán lá `tree_dipterocarp.glb` cao hơn thân/cành `> 1.0m`, và mở rộng `LevelBuilder._is_alpha_foliage_material` nhận diện thêm `leaves`, `canopy`, `crown`, `branch`.
  7. **Chuẩn hóa PBR Vũ khí chống cảm giác súng nhựa (`P1-5` / `BUG-06`):** Chuyển toàn bộ `metallicRoughnessTexture` của 5 vũ khí (`akm`, `rpd`, `b41`, `m79`, `k54`) sang `image/png` lossless (loại bỏ nhòe kênh JPEG 4:2:0) và cân chỉnh `rpd_lmg` (`RPD_Gunmetal` `metallicFactor <= 0.70`, `RPD_DrumOlive` `metallicFactor <= 0.40`).
  8. **AI Nấp vật cản chiến thuật & Gắn nhãn hỏa lực đồng đội (`P0-4`, `P0-5`, `P1-6`, `P1-7`):** Cấm bắn khi đang chạy (`> 1.9 m/s`) trên cả Tiểu đội QĐNDVN lẫn địch Khmer Đỏ; gắn `_level_builder` cho mọi địch mới sinh qua `set_level_builder()`; tăng mạnh hysteresis giữ chốt trong `LevelBuilder.find_best_cover_near` và bảo đảm có điểm nấp quanh cây/đá; gắn tiền tố `"squad_"` cho mọi phát bắn `EventBus.weapon_fired` của Tiểu đội để `TacticalHUD` không tạo chấm ping đỏ nhầm trên la bàn.
  9. **Biên chế 2 Subagent QA thường trực & Cổng kiểm thử Wave 8 (`[8/8]`):** Thêm `qa_gameplay_tester` và `qa_code_auditor` (chỉ đọc, bắt buộc sign-off ở mọi release gate); bổ sung `tests/audit/test_wave8_v36_fixes.gd` (8 suite kiểm định tự động + kiểm tra version `3.6.0` & `0` orphan leak) và bước `[8/8]` trong `.github/workflows/qa-headless.yml`.

### Phiên Bản `v4.0.0+` — Satellite DEM Terrain & Historical Campaign Story Expansion (`PLANNED`)
> Sau khi hoàn tất hạ tầng mô-đun `.pck` ở `v3.5.0`, toàn bộ các bản đồ vệ tinh DEM nặng, gói texture 2K và âm thanh lồng tiếng HQ sẽ được phát hành dưới dạng các gói `.pck` mở rộng mà không làm phình Base `.ipa`:

- **Hạng mục hoạch định cho `v4.0.0+`:**
  1. **Địa hình vệ tinh thực địa (DEM/GIS) & Kiến trúc Đông Dương vào được bên trong:** Nâng cấp địa hình độ cao đối chiếu vệ tinh cho Xa Mát, Lò Gò, Ba Chúc, Bến Sỏi, Phnôm Pênh; nhà sàn gỗ có cầu thang bắn từ cửa sổ, hành lang cột đá Chùa Phi Lai Ba Chúc, hầm chữ A có lỗ châu mai thực thụ; thời tiết dông sét & bụi xích xe tăng động.
  2. **Lồng tiếng bộ đàm tiếng Việt & Spatial Audio 2.0:** Giọng hô lệnh, báo địch, kêu cứu và báo cối riêng cho từng chiến sĩ Tiểu đội 3 (`HÙNG-30`, `NAM-32`, `DŨNG-33`) qua bộ lọc vô tuyến PRC-25/P-105; độ trễ âm thanh theo khoảng cách và tiếng vang riêng cho rừng rậm / đô thị.
  3. **Phá hủy công sự 2.0 & Tương tác khí tài trực tiếp:** Đục lỗ tường gạch / lô cốt theo đúng vị trí nổ B41/M79/pháo 100mm; tương tác leo bắn súng máy 12.7mm DShK cố định và vị trí xạ thủ tháp pháo xe tăng T-54.
  4. **Mở rộng Chiến dịch Lịch sử (Chương 6-8) & Chế độ Hardcore MilSim:** Chương 6 Bến Phà Neak Loeung (vượt Mê Kông), Chương 7 Rừng Cao Su Mộc Bài - Đường 22, Chương 8 Hải Quân Đánh Bộ Phú Quốc - Kông-pông Xom; chế độ Hardcore MilSim tắt tâm ngắm ảo.
  5. **AAA Master Polish, Ngắm Gyroscope / Tay cầm & Phòng Thủ Chốt Biên Giới:** Hỗ trợ con quay hồi chuyển iPhone + tay cầm Bluetooth (DualSense / Xbox / Backbone), Metal DoF khi ADS và chế độ Phòng Thủ Chốt Biên Giới chơi lại vô hạn.

---

## 6. Quy Trình Chốt Bản & Phát Hành SideStore Chuẩn Cho Mọi Version

1. **Bước 1 — Chạy QA Gate đầy đủ tại `C:\ChienTruongTayNam77_FPS`:**
   - `python tools/ci/static_audit.py --require-assets` (`0` lỗi).
   - `tools/ci/run_godot_guarded.ps1` chạy lần lượt `--import`, `test_wave1`..`test_wave8`, và live Vulkan audit (`< 350` Draw Calls trên mọi bản đồ, `0` leak, `0` crash).
   - Tự soi toàn bộ ảnh cận cảnh Vulkan bằng `read_file` và nghiệm thu đạt 100%.
2. **Bước 2 — Cập nhật `ROADMAP.md`:** Kiến trúc sư trưởng đánh dấu trạng thái `DONE` + ghi nhận thông số Draw Calls, số test PASS và dung lượng `.ipa`.
3. **Bước 3 — Phát hành GitHub, SideStore & Gói DLC `.pck`:**
   - **Phát hành Base `.ipa`:** Đẩy `git push origin main` và tag `vX.Y.Z` -> `build-ios-ipa.yml` tự loại trừ `assets/packs/*`, biên dịch `.ipa < 150 MB` (hard-guard `< 160 MB`), tạo GitHub Release và cập nhật `apps.json` (`raw.githubusercontent.com`).
   - **Phát hành Gói Mở Rộng `.pck`:** Đẩy tag `dlc-vX.Y.Z` (hoặc kích hoạt `workflow_dispatch`) -> `build-dlc-packs.yml` đóng gói từng `.pck` chuẩn ASTC iOS (`< 1.8 GB / file`), tính SHA-256, tải lên GitHub Release `dlc-vX.Y.Z` và tự cập nhật `dlc_manifest.json` lên nhánh `main`.
   - Kiểm tra trực tiếp HTTP 200 của `apps.json`, `dlc_manifest.json`, `iconURL`, link `.ipa` và các link `.pck`, sau đó kéo `git pull --ff-only origin main` để đồng bộ máy cục bộ.
