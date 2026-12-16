# ROADMAP & HIẾN CHƯƠNG PHÁT TRIỂN AAA — CHIẾN TRƯỜNG TÂY NAM 77-79: TIỂU ĐỘI XUNG KÍCH

> **Tài liệu sống (Living Master Document):** Mọi phiên bản (`v1.0.0` -> `v3.0.0` -> `v4.0.0+`) của dự án tâm huyết **Chiến Trường Tây Nam 77-79** đều được điều phối, kiểm thử QA độc lập và cập nhật tiến độ trực tiếp dựa trên tệp `ROADMAP.md` này.

---

## 1. Thông Tin Dự Án & Bảng Theo Dõi Phiên Bản (Version Registry)

- **Thư mục dự án chính thức (Local Workspace):** `C:\ChienTruongTayNam77_FPS`
- **Engine & Nền tảng mục tiêu:** Godot Engine `4.7.2` (Forward Mobile / Native Metal iOS, 60 FPS, 100% Offline)
- **Kho mã nguồn GitHub:** `https://github.com/Nguyen-Thong-Dev/chientruongtaynam77`
- **Link Nguồn SideStore chính thức (Source URL):** `https://raw.githubusercontent.com/Nguyen-Thong-Dev/chientruongtaynam77/main/apps.json`
- **Lưu ý CDN:** Dùng `raw.githubusercontent.com` làm `sourceURL` (không dùng `cdn.jsdelivr.net` do repo có bộ tài sản PBR > 50 MB).

| Phiên Bản | Tên Gọi & Trọng Tâm Nâng Cấp | Trạng Thái | Ghi Chú Kỹ Thuật / Phát Hành |
| :--- | :--- | :---: | :--- |
| **v1.0.0** | **Nền Tảng FPS Chiến Dịch 5 Chương (1977-1979)** | DONE | 5 chương lịch sử, Kinesthetic FPS, Tiểu đội 3 AI, Kéo cứu đồng đội, Phá hủy công sự, 21 Studio DSP WAV, 116/116 QA PASS, IPA 34.9 MB |
| **v2.0.0** | **Nâng Cấp Đồ Họa Tả Thực PBR & HDRI** | DONE | 5 Sky HDRI Poly Haven thật, 40 bản đồ PBR 512px, 32 GLB chuẩn Godot, lá cây Alpha-Cutout, chiến hào, Núi Bà Đen/Thất Sơn chân trời, mưa gió mùa, Peak 229 Draw Calls (< 350), 111/111 QA PASS, IPA **114.30 MB** đã phát hành SideStore |
| **v3.0.0** | **Tactical Realism Core Foundation (Nền Tảng Tả Thực Chiến Thuật)** | DONE | MPFB2 53-bone Skeletal Rigging & 14 Animations (`soldier_vn_body.glb`, `enemy_kr_body.glb`), 5 vũ khí điêu khắc Sketchfab (`akm`, `rpd`, `b41`, `m79`, `k54`) + 10-Finger Skeletal FP Arms (`fp_arms.glb`, 6 anims) & nạp đạn cơ khí theo từng chi tiết, Đạn đạo vật lý & 9 vật liệu va chạm / 48 vết đạn / 36 vỏ đạn đồng, 100% va chạm địa vật đặc & Cover Graph, Zero Flares toàn chiến dịch, nhịp độ chiến thuật chậm (Nằm bò / Tự nghiêng góc / Ngụy trang bụi rậm / Tự băng bó / Bỏ Slide), AI Tiểu đội tự chủ kiểu CoD + AI Địch tầm nhìn 110 độ công bằng, HUD tối giản hiện đại + sửa chạm đúp iOS + Trình chỉnh sửa HUD kéo-thả, Thao trường `ch00_thao_truong`, 35 Studio DSP WAV, Peak **209 / 350** Live Vulkan Draw Calls, **203/203 Headless + 89/89 Live Vulkan QA PASS**, 0 leak, 0 emoji |
| **v4.0.0+** | **Satellite DEM Terrain & Historical Campaign Story Expansion** | PLANNED | Địa hình vệ tinh DEM/GIS thực địa & kiến trúc Đông Dương vào được bên trong, lồng tiếng bộ đàm tiếng Việt & Spatial Audio 2.0, Phá hủy công sự 2.0, tương tác súng máy 12.7mm DShK / xạ thủ xe tăng T-54, mở rộng chiến dịch lịch sử (Chương 6 Neak Loeung, Chương 7 Mộc Bài, Chương 8 Hải quân đánh bộ Phú Quốc - Kông-pông Xom), Hardcore MilSim, ngắm Gyroscope/Tay cầm & Phòng thủ chốt biên giới |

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
| **09** | **Minimalist HUD, iOS Touch Fix, HUD Layout Editor & Scene Wiring** | `ui/*`, `scenes/Main.gd`, `scenes/BattleLevel.gd`, `assets/shaders/screen_feedback.gdshader` |
| **10** | **Core Constants, State, CI, QA Suite & Roadmap** | `core/GameConstants.gd`, `core/CampaignState.gd`, `core/DataCatalog.gd`, `tests/audit/*`, `tools/ci/*`, `ROADMAP.md` |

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

### 4.2 Ngân Sách Kỹ Thuật Cứng (Cấm Vượt Ở Mọi Version)
- **Live Vulkan / Metal Draw Calls:** `< 350` (mục tiêu thực tế `160 - 280` trên cả 6 bản đồ `ch00`..`ch05`).
- **Khung hình mục tiêu iPhone:** **60 FPS** ổn định (`Forward Mobile` / Native Metal).
- **Dung lượng gói `.ipa` SideStore:** **`< 150 MB`** (CI hard-guard `< 160 MB`).
- **Chất lượng mã nguồn:** **0-Emoji Gate**, **0 Memory/Resource/ObjectDB Leaks**, **0 Import/Parse/Vulkan Errors**, luôn có warm-cache tài nguyên chống TDR/giật khi chuyển màn.

---

## 5. Lộ Trình Chi Tiết Các Phiên Bản (`v3.0.0` -> `v4.0.0+`)

### Phiên Bản `v3.0.0` — Tactical Realism Core Foundation (`IN_PROGRESS` — Ưu Tiên Hiện Tại)
> **Quyết định kiến trúc cốt lõi #1:** Dựng vững tuyệt đối nền tảng gameplay tả thực chiến thuật, nhân vật xương, vũ khí cơ khí, đạn đạo vật lý, va chạm địa vật đặc, AI công bằng và UX di động trước khi mở rộng địa hình vệ tinh & nội dung chiến dịch ở `v4.0.0+`.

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

### Phiên Bản `v4.0.0+` — Satellite DEM Terrain & Historical Campaign Story Expansion (`PLANNED`)
> Sau khi hoàn tất và chốt nền tảng `v3.0.0`, toàn bộ hạng mục mở rộng địa hình vệ tinh & cốt truyện lịch sử sẽ được triển khai trên nền tảng tả thực đã vững chắc:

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
   - `tools/ci/run_godot_guarded.ps1` chạy lần lượt `--import`, `test_wave1`..`test_wave6`, và live Vulkan audit (`< 350` Draw Calls trên mọi bản đồ, `0` leak, `0` crash).
   - Tự soi toàn bộ ảnh cận cảnh Vulkan bằng `read_file` và nghiệm thu đạt 100%.
2. **Bước 2 — Cập nhật `ROADMAP.md`:** Kiến trúc sư trưởng đánh dấu trạng thái `DONE` + ghi nhận thông số Draw Calls, số test PASS và dung lượng `.ipa`.
3. **Bước 3 — Phát hành GitHub & SideStore:**
   - Đẩy `git push origin main` và tag `vX.Y.Z`.
   - GitHub Actions (`build-ios-ipa.yml` + `qa-headless.yml`) tự biên dịch `.ipa`, kiểm tra `< 160 MB`, tạo GitHub Release và tự động cập nhật `apps.json` (`raw.githubusercontent.com`).
   - Kiểm tra trực tiếp HTTP 200 của `apps.json`, `iconURL`, và link tải `.ipa`, sau đó kéo `git pull --ff-only origin main` để đồng bộ máy cục bộ.
