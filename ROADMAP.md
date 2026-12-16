# ROADMAP & HIẾN CHƯƠNG PHÁT TRIỂN AAA — CHIẾN TRƯỜNG TÂY NAM 77-79: TIỂU ĐỘI XUNG KÍCH

> **Tài liệu sống (Living Master Document):** Mọi phiên bản tương lai (`v2.1` -> `v4.0+`) của dự án tâm huyết **Chiến Trường Tây Nam 77-79** đều được điều phối, đối chiếu lịch sử/vệ tinh, kiểm thử QA và cập nhật tiến độ trực tiếp dựa trên tệp `ROADMAP.md` này.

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
| **v2.1.0** | **Vũ Khí Điêu Khắc Chi Tiết, Nhân Vật Xương Mixamo & Mocap** | NEXT | Thay toàn bộ vũ khí FPS + bàn tay giải phẫu + nhân vật `Skeleton3D` & hoạt ảnh người thật (Sketchfab / Meshy-Tripo / MPFB2 / Mixamo), chấm dứt hoàn toàn hình khối thô |
| **v2.5.0** | **Địa Hình Vệ Tinh Thực Địa (DEM/GIS) & Kiến Trúc Đông Dương Sống Động** | PLANNED | Dựng bản đồ đối chiếu ảnh vệ tinh & độ cao thực tế 5 chiến trường, nội-ngoại thất chùa/nhà sàn/phố cổ chiến đấu được, thời tiết động (dông sét, sương mù, bụi xích tăng) |
| **v3.0.0** | **Lồng Tiếng Bộ Đàm Tiếng Việt, Phá Hủy 2.0 & Lái/Bắn Khí Tài** | PLANNED | Thoại chiến đấu tiếng Việt cho Tiểu đội 3, âm thanh vòm định hướng, đục lỗ công sự theo điểm nổ thật, cơ chế leo súng máy 12.7mm / xạ thủ tháp pháo T-54 |
| **v3.5.0** | **Mở Rộng Chiến Dịch Lịch Sử (Chương 6-8) & Chế Độ MilSim Khắc Nghiệt** | PLANNED | Chương 6 Vượt Mê Kông Neak Loeung, Chương 7 Đường 19/Mộc Bài, Chương 8 Hải Quân Đánh Bộ Phú Quốc - Kông-pông Xom; Hardcore MilSim Mode |
| **v4.0.0** | **AAA Master Polish, Ngắm Gyroscope/Tay Cầm & Phòng Thủ Biên Giới** | PLANNED | Hỗ trợ ngắm con quay hồi chuyển iPhone + tay cầm Bluetooth, Metal HDR/DoF khi ADS, chế độ Phòng Thủ Chốt Biên Giới chơi lại vô hạn |

---

## 2. Hiến Chương Làm Việc & Điều Phối Tối Đa 10 Agent Song Song

### 2.1 Vai Trò & Trách Nhiệm Của Antigravity (Kiến Trúc Sư Trưởng & QA Độc Lập)
1. **Kiến Trúc Sư Trưởng (Chief Architect):**
   - Trước mỗi phiên bản mới, đọc `ROADMAP.md`, nghiên cứu ảnh vệ tinh + tư liệu lịch sử thực địa, chốt bản thiết kế kiến trúc (Architecture Blueprint) và phân rã công việc thành các Wave rõ ràng.
   - Trực tiếp chuẩn hóa tài sản 3D/PBR/HDRI trên Blender MCP (hoặc kiểm định tài sản từ Sketchfab / Generator / Mixamo) trước khi giao tích hợp cho Subagent.
2. **Điều Phối Viên Đa Luồng (Up to 10 Parallel Subagents):**
   - Được phép khởi chạy **tối đa 10 Subagent lập trình song song trong cùng một Wave** để tối đa hóa tốc độ và độ sâu chất lượng.
   - **QUY TẮC SẮT — PHÂN CHIA WRITE WHITELIST ĐỘC QUYỀN (STRICT DISJOINT WRITE WHITELIST):** Không bao giờ để 2 Subagent cùng quyền ghi trên cùng một tệp. Mọi Subagent phải nhận danh sách tệp được phép sửa (Write Whitelist) rõ ràng và bị cấm chạm ra ngoài vùng đó.
3. **QA Độc Lập Không Khoan Nhượng (Independent Strict QA):**
   - Kết thúc mỗi Wave, Kiến trúc sư trưởng tự chạy kiểm thử đa tầng (không tin lời báo cáo chay của Subagent):
     1. **Import Gate:** `Godot --headless --import` phải đạt `0` lỗi nạp GLB/texture/HDRI.
     2. **Static Audit & 0-Emoji Gate:** `python tools/ci/static_audit.py --require-assets` đạt `0` lỗi; cấm tuyệt đối ký tự emoji/dingbat trong mã nguồn, JSON, shader, scene.
     3. **Guarded Automated Tests:** Mọi lần chạy Godot PHẢI đi qua `tools/ci/run_godot_guarded.ps1` (có timeout guard + bắt `SCRIPT ERROR`, `Parse Error`, `CrashHandlerException`, `Vulkan device was lost`), chạy đủ toàn bộ bộ test Wave 1 đến Wave hiện tại + Hostile Probe (`0` fail, `0` leak).
     4. **Visual Vulkan Close-Up Inspection:** Chụp và tự mở soi ảnh cận cảnh NVIDIA Vulkan thực tế bằng `read_file` cho: (a) Vũ khí FP Hipfire & ADS, (b) Cận cảnh nhân vật ta & địch, (c) Cận cảnh cơ giới & phá hủy công sự, (d) Toàn cảnh từng chương & màn hình iPhone `19.5:9`.
   - **Vòng Sửa Phẫu Thuật:** Bất kỳ khuyết điểm nào (nhìn giả nhựa/khối hộp, lệch tâm đầu ruồi, chân/vật thể lơ lửng, núi chân trời sai màu, vượt trần Draw Calls, crash/TDR) phải gửi yêu cầu sửa phẫu thuật ngược lại **đúng Subagent sở hữu tệp đó**, rồi chạy QA + chụp soi lại cho đến khi **PASS tuyệt đối 100%** mới sang Wave tiếp theo hoặc phát hành.
   - **Cập Nhật Roadmap:** Sau khi hoàn tất mỗi phiên bản, cập nhật ngay bảng Version Registry và nhật ký thay đổi trong `ROADMAP.md`.

### 2.2 Ma Trận 10 Slot Subagent Song Song Chuẩn (10-Worker Parallel Matrix)

| Slot | Chuyên Môn Subagent | Vùng Quyền Ghi Độc Quyền (Default Write Whitelist) |
| :---: | :--- | :--- |
| **01** | **GIS / Terrain & Satellite Map** | `world/LevelBuilder.gd`, `assets/shaders/terrain_splat.gdshader`, `data/chapters/*` |
| **02** | **Foliage, Destruction & Props** | `assets/shaders/foliage_sway.gdshader`, `gameplay/DestructibleProp.gd` |
| **03** | **FP Weapons, Ballistics & Recoil** | `gameplay/WeaponSystem.gd`, `gameplay/ProjectileBallistics.gd`, `data/weapons.json` |
| **04** | **Character Rig, Skeleton & Mocap** | `gameplay/CharacterRigAnimator.gd` (tương lai), `data/characters.json` |
| **05** | **Combined-Arms Vehicles & Armor** | `gameplay/VehicleController.gd`, `data/vehicles.json` |
| **06** | **Squad & Enemy Tactical AI** | `gameplay/SquadAIController.gd`, `gameplay/EnemyAIController.gd`, `data/squad.json`, `data/enemies.json` |
| **07** | **HDRI Lighting, Weather & VFX** | `world/EnvironmentLighting.gd`, `world/CombatVFXManager.gd`, `assets/shaders/volumetric_smoke.gdshader`, `assets/shaders/river_water.gdshader` |
| **08** | **Studio Audio, Spatial SFX & Voice** | `core/AudioManager.gd`, `tools/audio/*`, `data/dialogue_radio.json` |
| **09** | **Mobile HUD, Touch UX & Cinematics** | `ui/*`, `assets/shaders/screen_feedback.gdshader` |
| **10** | **Mission Director, Core, CI & QA** | `core/GameConstants.gd`, `core/CampaignState.gd`, `core/DataCatalog.gd`, `scenes/*`, `tests/audit/*`, `tools/ci/*`, `.github/workflows/*` |

*(Ghi chú: Trong những Wave quy mô nhỏ, Kiến trúc sư trưởng chỉ gọi đúng số Slot cần thiết 3-6 Agent để giữ độ tập trung cao; trong các đại nâng cấp như `v2.5` hay `v3.0`, có thể kích hoạt đồng thời tối đa 10 Slot.)*

---

## 3. Quy Trình Đối Chiếu Ảnh Vệ Tinh & Tư Liệu Lịch Sử Thực Địa (1977-1979)

> **Quy tắc bắt buộc trước khi thiết kế hoặc nâng cấp bất kỳ màn chơi nào:** Không tưởng tượng cảnh chơi chung chung. Mọi chiến trường phải phản ánh đúng **địa lý thực tế trên ảnh vệ tinh**, **độ cao địa hình**, **thực vật bản địa**, **kiến trúc thập niên 1970** và **diễn biến từng giai đoạn lịch sử cuộc chiến bảo vệ biên giới Tây Nam (1977-1979)**.

### 3.1 Hồ Sơ Địa Lý & Vệ Tinh Các Chiến Trường Lịch Sử

| Chiến Trường / Chương | Tọa Độ Thực Địa (Tham Chiếu Vệ Tinh) | Đặc Trưng Địa Hình & Mốc Chân Trời Cần Tái Hiện | Bối Cảnh Lịch Sử & Khí Hậu Thực Tế |
| :--- | :--- | :--- | :--- |
| **Ch01: Xa Mát - Tân Lập (Tân Biên, Tây Ninh)** | `11.57 N, 105.87 E` | Cửa khẩu biên giới đường 22B, đồng trống xen bìa rừng thấp, chốt biên phòng, chiến hào chữ chi, **Núi Bà Đen (`986m`)** thấp thoáng phía Đông Nam | **Đêm 24-25/09/1977:** Khởi đầu chiến tranh biên giới, đợt tập kích đêm dưới mưa gió mùa Tây Nam, pháo sáng dù chiếu sáng bùn đỏ |
| **Ch02: Lò Gò - Xóm Giữa / Trảng Chiên (Tây Ninh)** | `11.61 N, 105.94 E` | Rừng khộp thưa cây dầu cao, đường đất đỏ bazan uốn lượn, trảng cỏ tranh & dương xỉ dày, các cụm tre gai và bưng lầy nhỏ ven đường mòn | **Cuối 1977:** Sư đoàn 302 phản kích phá chốt phục kích Khmer Đỏ bám dọc đường mòn biên giới lúc bình minh vàng sương sớm |
| **Ch03: Thị Trấn Ba Chúc - Núi Tượng (Tri Tôn, An Giang)** | `10.50 N, 104.90 E` | Vùng đồng bằng kênh rạch bao quanh bởi **vòng cung núi đá vôi Thất Sơn (Núi Tượng, Núi Dài, Núi Nước)**, quần thể Chùa Phi Lai / Tam Bửu tường gạch rêu cổ, nhà dân miền Tây | **Tháng 04/1978:** Chiến dịch giải vây & cứu dân Ba Chúc dưới bầu trời mây xám khói lửa, chiến đấu cận chiến qua sân chùa và tường gạch đổ |
| **Ch04: Bến Sỏi - Sông Vàm Cỏ Đông (Châu Thành, Tây Ninh)** | `11.27 N, 106.05 E` | Khúc quanh **Sông Vàm Cỏ Đông rộng 60-90m**, bờ phù sa bùn ướt, cầu phao gỗ công binh, rặng tre & dừa nước ven sông, tầm nhìn thoáng hướng Tây | **Tháng 12/1978:** Giữ vững đầu cầu vượt sông, hiệp đồng bộ binh + xe tăng T-54 + thiết giáp M113 bẻ gãy phản kích địch lúc hoàng hôn đỏ |
| **Ch05: Phnôm Pênh - Đại Lộ & Cửa Ngõ Thủ Đô** | `11.55 N, 104.92 E` | Đồng bằng hợp lưu Mê Kông - Tôn-lê Sáp, đồi thấp mờ sương xa, đại lộ rộng có hàng cây dầu/thốt nốt, nhà phố thuộc địa Đông Dương & kiến trúc mái chùa Khmer | **07/01/1979:** Đòn tổng công kích thần tốc mùa khô nắng gắt, bụi đỏ cuộn sau xích tăng T-54 tiến vào giải phóng thủ đô Phnôm Pênh |
| **Ch06 (Mở rộng v3.5): Bến Phà Neak Loeung (Quốc lộ 1)** | `11.26 N, 105.28 E` | Sông Mê Kông rộng lớn, bến phà dốc bê tông, bờ cát & đê đất chống lũ, công sự phòng ngự dày đặc bên bờ Tây | **04-06/01/1979:** Vượt sông Mê Kông dưới hỏa lực pháo - cối mở cửa trực tiếp vào Phnôm Pênh |
| **Ch07 (Mở rộng v3.5): Mộc Bài - Đường 22 / Snuol** | `11.07 N, 106.17 E` | Đồn điền cao su thẳng tắp xen rừng thưa, giao thông hào liên hoàn và bãi mìn chống tăng | **Cuối 1978:** Bẻ gãy phòng tuyến cứng chủ lực địch trên hướng chiến lược Tây Ninh - Đường 1/7 |
| **Ch08 (Mở rộng v3.5): Hải Quân Đánh Bộ Phú Quốc - Kông-pông Xom** | `10.61 N, 103.52 E` | Bãi biển nhiệt đới, cầu cảng, vách đá ven biển, dừa nghiêng và kho bãi cảng biển | **07/01/1979:** Chiến dịch đổ bộ đường biển thần tốc phối hợp Hải quân đánh bộ |

### 3.2 Quy Trình Tạo Màn Chơi Chuẩn Đối Chiếu Vệ Tinh (Từ v2.5 Trở Đi)
1. **Bước 1 — Tra cứu thực địa:** Dùng tìm kiếm tư liệu + bản đồ vệ tinh/địa hình để ghi lại: (a) Độ cao tương đối và góc nhìn các đỉnh núi thật, (b) Mặt cắt sông/đường/cầu, (c) Đặc trưng kiến trúc & loại cây bản địa.
2. **Bước 2 — Phác thảo sơ đồ chiến thuật (Tactical Greybox + Elevation Profile):** Chốt các tuyến công sự, chiến hào đào lõm, góc bắn chéo (crossfire lanes), tuyến bọc sườn và tuyến cơ giới có thể đi qua.
3. **Bước 3 — Đối chiếu ảnh thực tế với ảnh chụp Vulkan:** So sánh trực quan bảng màu đất, bầu trời theo mùa, mật độ tán cây và đường chân trời cho đến khi mang đúng cảm giác Đông Dương 1977-1979.

---

## 4. Chiến Lược Đồ Họa Tả Thực Siêu Nhẹ & Đề Xuất Công Cụ Chuyên Nghiệp

### 4.1 Nguyên Tắc Cốt Lõi: Chấm Dứt Khối Hình Học Giả (Zero Primitive/Plastic Look)
Ở bản `v2.0.0`, việc ốp PBR thật từ Poly Haven và lá cắt Alpha-Cutout đã nâng chất lượng môi trường và vật liệu vượt bậc. Tuy nhiên, để đạt chuẩn **AAA thực thụ ngang tầm Battlefield / Call of Duty Mobile** cho **vũ khí cận cảnh (chiếm 30% màn hình)**, **khuôn mặt & nếp vải nhân vật**, và **xe tăng T-54 / M113**, chúng ta **KHÔNG nên dựng thủ công bằng các hình hộp/trụ/cầu sơ cấp trong script Python**, mà phải kết hợp nguồn điêu khắc 3D thật + nén tối ưu cho di động.

### 4.2 Đề Xuất Công Cụ Tốt Nhất Cho Chủ Dự Án (Theo Mức Ưu Tiên)

#### Nhóm A — Đã Kích Hoạt Trong Blender 5.3 MCP (Sẵn Sàng Cho `v2.1+`)
1. **Sketchfab (`ĐÃ BẬT & XÁC MINH LIVE`):**
   - **Tác dụng:** Kéo thẳng mô hình 3D nghệ nhân điêu khắc sẵn (AKM/AK-47, RPD, RPG-7/B41, M79, K54, T-54/T-55, M113, kiến trúc Đông Dương) qua `search_assets(source="sketchfab")` -> nhập vào Blender 5.3 -> tách `Turret`/`Barrel` -> tối ưu `3.000 - 12.000 tris` -> chạy `tools/pipeline/optimize_glb.ps1` -> xuất `.glb`.
2. **Poly Haven (`ĐÃ BẬT & XÁC MINH LIVE`):**
   - Nguồn 100% CC0 cho Sky HDRI 360 độ thật, PBR Texture đất/đá/gạch/gỗ/vải/kim loại và vật thể quang trắc.
3. **Trình AI 3D Generator (`Tùy Chọn Bổ Sung` — `Meshy` / `Tripo` / `Hyper3D Rodin`):**
   - Khuyến nghị bật thêm 1 nhà cung cấp nếu cần tạo nhanh các công trình đặc thù Việt Nam (Chùa Phi Lai Ba Chúc, Đài Độc Lập Phnôm Pênh, trang bị ba lô con cóc).

#### Nhóm B — Bộ Công Cụ Chuyên Nghiệp Đã Cài Đặt Sẵn Trên Máy (`C:\ChienTruongTayNam77_FPS\tools\pipeline\`)
4. **MPFB2 — MakeHuman Plugin For Blender (`ĐÃ CÀI & BẬT LIVE TRONG BLENDER 5.3`):**
   - Extension chính chủ `bl_ext.blender_org.mpfb` (`HumanService.create_human()` đã kiểm chứng tạo cơ thể giải phẫu 19.158 đỉnh ngay trong Blender 5.3 MCP) để dựng khuôn mặt người Đông Nam Á, cơ thể chiến sĩ và đôi bàn tay FPS thật.
5. **Mixamo Rig + Batch Root Motion + Bulletproof Retarget (`ĐÃ CÀI & BẬT LIVE TRONG BLENDER 5.3`):**
   - Đã cài trọn bộ 3 extension chính chủ: `mixamo_rig`, `import_mixamo_root_motion`, `bulletproof_retarget` kèm script ghép clip hàng loạt [mixamo_to_godot_glb.py](tools/pipeline/mixamo_to_godot_glb.py).
   - *Lưu ý đăng nhập:* Web tự động gắn xương & tải mocap của Adobe tại `https://www.mixamo.com` là dịch vụ web (yêu cầu tài khoản Adobe miễn phí của chủ dự án); tải các file `.fbx` vào `_staging/mixamo/` rồi chạy script để đóng gói 1 tệp `.glb` có đủ `Skeleton3D` + `AnimationPlayer`.
6. **AmbientCG CC0 (`ĐÃ CÀI BLENDER EXTENSION + CLI TỰ ĐỘNG`):**
   - Đã cài `ambientCG` trong Blender 5.3 Asset Browser VÀ script tìm/tải tự động 0 cần đăng nhập [fetch_ambientcg.py](tools/pipeline/fetch_ambientcg.py) (tự chuyển đổi 512/1024px PNG sạch không ICC profile).
7. **Quixel Fab / Megascans (`ĐÃ CÀI TRÌNH NHẬP TỰ ĐỘNG`):**
   - Epic đã gộp Quixel Bridge vào `https://www.fab.com` (đăng nhập tài khoản Epic miễn phí để tải gói Megascans `.zip`). Chỉ cần thả các tệp tải về vào `_staging/fab/` rồi chạy [import_fab_megascans.py](tools/pipeline/import_fab_megascans.py) để tự chuẩn hóa PBR & mesh cho Blender/Godot.
8. **Pipeline Nén Siêu Nhẹ (`ĐÃ CÀI & XÁC MINH LIVE`):**
   - Đã cài toàn cục `@gltf-transform/cli v4.5.1` (`meshoptimizer`, `draco3dgltf`, `sharp`) + Khronos `KTX-Software v4.4.2` (`C:\Tools\KTX-Software\bin\ktx.exe`, `toktx.exe`) + script tối ưu [optimize_glb.ps1](tools/pipeline/optimize_glb.ps1) (hỗ trợ các chế độ `godot_safe`, `webp`, `ktx2`, `meshopt`, `draco` và `--SimplifyRatio`).
   - *Quy chuẩn Godot 4.7.2 iOS:* Mặc định dùng `-Mode godot_safe` (hoặc `webp` + `SimplifyRatio`) để Godot 4.7.2 nhập 0 lỗi và nén VRAM trực tiếp sang Apple Metal ASTC trong `.pck` mà không cần GDExtension Draco.

### 4.3 Quy Tắc An Toàn Bắt Buộc Với Blender MCP & Ngân Sách Kỹ Thuật Cứng
- **Blender MCP:** Luôn gọi `get_addon_status` trước mỗi phiên; **TUYỆT ĐỐI KHÔNG** gọi `bpy.ops.wm.read_factory_settings()` (sẽ làm rớt kết nối addon); luôn dọn scene bằng cách xóa từng object `MESH`/`EMPTY`; mọi JPEG nhúng trong GLB phải loại bỏ ICC profile (baseline RGB) để Godot `libjpeg_turbo` nạp **0 lỗi**.
- **Ngân sách hiệu năng Mobile (Cấm vượt ở mọi version):**
  - **Live Vulkan / Metal Draw Calls:** `< 350` (mục tiêu thực tế `180 - 280`).
  - **Khung hình mục tiêu iPhone:** **60 FPS** ổn định (`Forward Mobile` / Native Metal).
  - **Dung lượng gói `.ipa` SideStore:** **`< 150 MB`** (CI hard-guard `< 160 MB`).
  - **Chất lượng mã nguồn:** **0-Emoji Gate**, **0 Memory/Resource/ObjectDB Leaks**, **0 Import/Parse/Vulkan Errors**, luôn có bộ nhớ đệm warm-cache tài nguyên chống TDR/giật khi chuyển màn.

---

## 5. Lộ Trình Chi Tiết Các Phiên Bản Tương Lai (`v2.1` -> `v4.0`)

### Phiên Bản `v2.1.0` — Sculpted Hero Weapons, Mixamo Skeletal Soldiers & Mocap Overhaul (Ưu Tiên Kế Tiếp)
- **Mục tiêu cốt lõi:** Xóa bỏ hoàn toàn mọi dấu vết hình khối hình học trên nhân vật, súng góc nhìn thứ nhất và cơ giới; chuyển nhân vật sang hoạt ảnh xương thật (`Skeleton3D` + `AnimationPlayer`/`AnimationTree`).
- **Hạng mục chi tiết:**
  1. **Vũ khí FP AAA (Sketchfab / Meshy + PBR 1024px):** Nâng cấp AKM, RPD, B41/RPG-7, M79, K54 với chi tiết rãnh tản nhiệt, khóa an toàn, băng đạn cong dập gân, thước ngắm có khe chữ U thật, và hoạt ảnh **nạp đạn thay băng thật** (tay trái tháo băng cũ, lắp băng mới, kéo khóa nòng!).
  2. **Đôi tay cầm súng giải phẫu thật (MPFB2 / Sculpt):** Khớp ngón tay tự nhiên bám sát cò súng và ốp lót tay gỗ, tay áo Tô-châu có nếp gấp vải thật.
  3. **Nhân vật có xương `Skeleton3D` & Mocap (Mixamo + Meshy/MPFB2):** Chiến sĩ QĐNDVN (3 khuôn mặt/trang bị riêng cho `HÙNG-30`, `NAM-32`, `DŨNG-33`) và 6 chủng loại Khmer Đỏ có hoạt ảnh chạy, cúi nấp, ngắm bắn, bị áp chế gục đầu, kéo cứu đồng đội và ngã gục vật lý tự nhiên.
  4. **Cơ giới T-54 & M113 chi tiết thật:** Bổ sung tháp pháo đúc chi tiết, xích lăn quay theo tốc độ di chuyển, khói ống xả động cơ diesel và vết xích lằn trên đường đất đỏ.

### Phiên Bản `v2.5.0` — Real Satellite DEM Battlefields & Living Indochina World
- **Mục tiêu cốt lõi:** Biến 5 chương chiến dịch thành không gian Đông Dương sống động đối chiếu đúng ảnh vệ tinh & độ cao thực tế 1977-1979.
- **Hạng mục chi tiết:**
  1. **Địa hình DEM đối chiếu vệ tinh thật:** Nâng cấp lưới địa hình + đổ bóng độ cao thực cho Xa Mát (đường 22B & Núi Bà Đen), Lò Gò (rừng khộp & bưng lầy), Ba Chúc (vòng cung Thất Sơn & Chùa Phi Lai), Bến Sỏi (khúc quanh Vàm Cỏ Đông rộng 70m), Phnôm Pênh (đại lộ & công trình thuộc địa).
  2. **Kiến trúc vào được bên trong (Enterable Interiors):** Nhà sàn gỗ có cầu thang lên bắn từ cửa sổ, Chùa Ba Chúc có hành lang cột đá che đạn, công sự hầm chữ A có lỗ châu mai thực thụ.
  3. **Thời tiết động & Vật lý môi trường:** Mưa dông kèm chớp sấm chiếu sáng bầu trời đêm Ch01, mặt nước sông Vàm Cỏ Đông phản chiếu hoàng hôn & bắn nước khi đạn rơi xuống sông, bụi đỏ mù mịt khi xe tăng T-54 tăng tốc trên Ch04/Ch05.
  4. **Phân lớp mật độ rừng nhiệt đới (LOD + Wind Sway):** Bụi cỏ voi, dương xỉ, dây leo, cây dầu cao vút đung đưa theo gió thực bằng shader tối ưu `MultiMeshInstance3D` (giữ chặt `< 350` Draw Calls).

### Phiên Bản `v3.0.0` — Battlefield 6 Soundscape, Vietnamese Voice Radio & Destruction 2.0
- **Mục tiêu cốt lõi:** Đẩy trải nghiệm nhập vai chiến trường lên đỉnh cao nghe-nhìn-cảm giác bắn.
- **Hạng mục chi tiết:**
  1. **Lồng tiếng bộ đàm tiếng Việt sống động:** Giọng hô lệnh, báo địch, kêu cứu, báo pháo cối và cổ vũ tinh thần riêng biệt cho từng thành viên Tiểu đội 3 (`HÙNG-30`, `NAM-32`, `DŨNG-33`) kèm bộ lọc sóng vô tuyến PRC-25/P-105 thực tế.
  2. **Âm thanh vòm chiến trường (Spatial Audio 2.0):** Tiếng đạn rít siêu thanh khi bay sát tai, tiếng nổ có độ trễ tốc độ âm thanh theo khoảng cách, tiếng vang khác nhau giữa rừng rậm (Ch02) và đại lộ đô thị (Ch05).
  3. **Phá hủy công sự 2.0:** Tường gạch, nhà gỗ và lô cốt vỡ mảnh đúng vị trí trúng đạn B41/M79/đại bác 100mm, tạo hố đạn và khói lửa cháy âm ỉ ngay trên chiến trường.
  4. **Tương tác khí tài trực tiếp:** Cho phép người chơi bấm nút tương tác để **bắn súng máy 12.7mm DShK cố định** tại chốt phòng ngự hoặc **vào vị trí xạ thủ trên xe tăng T-54** trong Chương 4 & Chương 5!

### Phiên Bản `v3.5.0` — Chiến Dịch Mở Rộng (Chương 6-8) & Hardcore MilSim Mode
- **Mục tiêu cốt lõi:** Hoàn chỉnh trọn vẹn biên niên sử cuộc chiến bảo vệ biên giới Tây Nam 1977-1979.
- **Hạng mục chi tiết:**
  1. **Chương 6 — Vượt Sông Mê Kông (Bến Phà Neak Loeung, 01/1979):** Đổ bộ vượt sông rộng dưới hỏa lực pháo binh địch.
  2. **Chương 7 — Rừng Cao Su & Chiến Hào Biên Giới (Mộc Bài / Đường 19):** Chiến đấu trong rừng cao su thẳng tắp, gỡ/tránh bãi mìn và đánh thọc sâu.
  3. **Chương 8 — Đổ Bộ Hải Quân Đánh Bộ (Phú Quốc - Kông-pông Xom, 07/01/1979):** Tấn công từ xuồng đổ bộ lên bãi biển & cầu cảng.
  4. **Chế độ Tả Thực Khắc Nghiệt (Hardcore MilSim):** Tắt tâm ngắm ảo & bản đồ nhỏ (chỉ dùng đầu ruồi thật & la bàn), sát thương thật 1-2 viên, cơ chế tự băng bó cầm máu khi bị thương nặng.

### Phiên Bản `v4.0.0` — AAA Master Polish, Gyro/Controller & Phòng Thủ Chốt Biên Giới
- **Mục tiêu cốt lõi:** Hoàn thiện trải nghiệm chơi dài lâu trên iPhone ngang tầm game thương mại App Store.
- **Hạng mục chi tiết:**
  1. **Ngắm Con Quay Hồi Chuyển (iPhone Gyroscope Aiming)** + **Hỗ trợ tay cầm Bluetooth (DualSense / Xbox / Backbone)** tự động ẩn nút cảm ứng.
  2. **Tối ưu hiệu ứng Native Metal iOS:** Tinh chỉnh Depth-of-Field mượt khi ngắm đầu ruồi (ADS), hiệu ứng hạt mưa bám kính mắt / máu mờ khi bị áp chế.
  3. **Chế độ Phòng Thủ Chốt Biên Giới (Endless Border Defense):** Chế độ chơi lại vô hạn bảo vệ chốt Xa Mát / Bến Sỏi trước các đợt xung phong có tăng thiết giáp, gọi cối 82mm và tiếp tế đạn giữa các đợt.

---

## 6. Quy Trình Chốt Bản & Phát Hành SideStore Chuẩn Cho Mọi Version

1. **Bước 1 — Chạy QA Gate đầy đủ tại `C:\ChienTruongTayNam77_FPS`:**
   - `python tools/ci/static_audit.py --require-assets` (`0` lỗi).
   - `tools/ci/run_godot_guarded.ps1` chạy lần lượt `--import`, `test_wave1`..`test_waveN`, và live Vulkan audit (`< 350` Draw Calls, `0` leak, `0` crash).
   - Tự soi toàn bộ ảnh cận cảnh Vulkan bằng `read_file` và nghiệm thu đạt 100%.
2. **Bước 2 — Cập nhật `ROADMAP.md`:** Đánh dấu trạng thái `DONE` + ghi nhận thông số Draw Calls, số test PASS và dung lượng `.ipa`.
3. **Bước 3 — Phát hành GitHub & SideStore:**
   - Đẩy `git push origin main` và tag `vX.Y.Z`.
   - GitHub Actions (`build-ios-ipa.yml` + `qa-headless.yml`) tự biên dịch `.ipa`, kiểm tra `< 160 MB`, tạo GitHub Release và tự động cập nhật `apps.json` (`raw.githubusercontent.com`).
   - Kiểm tra trực tiếp HTTP 200 của `apps.json`, `iconURL`, và link tải `.ipa`, sau đó kéo `git pull --ff-only origin main` để đồng bộ máy cục bộ.
