# HỒ SƠ THỰC ĐỊA TIỀN SẢN XUẤT (SITE DOSSIER — GATE 1): MÀN 01 — ĐÊM XA MÁT (`ch01_xa_mat_1977`)

> **Trạng thái cổng kiểm duyệt:** ĐÃ ĐƯỢC FOUNDER KÝ DUYỆT GATE 1 (`2026-12-18`, phiên bản `v4.0.0` — `ADR-0009` Cổng Chân Thực Lịch Sử Môi Trường 2 Bước)
> **Quy tắc mở khóa:** Gate 1 đã được phê duyệt ngày `2026-12-18`; `art-blender-lead` và `eng-ai-world` chính thức được mở khóa triển khai dựng 3D/DEM cho `pack_ch01_xa_mat.pck` (`v4.0.0`) và chờ thẩm định **Gate 2 (`ADR-0008`)** trên Live Vulkan trước khi đóng gói `.pck`.
> **Phụ trách biên soạn:** `ld-historian` (Phòng Cốt Truyện, Lịch Sử & Thiết Kế Màn Chơi — Tay Nam 77 Game Studio)

| Trường Hồ Sơ | Thông Số Khóa Cứng (Stage B Vertical Slice) |
| :--- | :--- |
| **Mã màn chơi / DLC Asset-Only** | `ch01_xa_mat_1977` / `pack_ch01_xa_mat.pck` (ước tính `40–65 MB` ASTC iOS; trần cứng `< 1.8 GiB`, `0` script `.gd`) |
| **Liên kết mở màn (Bridge)** | Nối trực tiếp từ Chế độ Chiến dịch `ch00_thao_truong` (Prologue `8–10 phút`, nằm sẵn trong Base `.ipa < 150 MB`) |
| **Mốc lịch sử chuẩn hóa** | Đêm `24` rạng sáng `25/09/1977` (`23:45 -> 05:00 ICT`, cao điểm đột kích `00:15 – 00:30`; sát Tết Trung Thu `12–13/08` Âm lịch) |
| **Tọa độ thực địa DEM+OSM** | `11.57 N, 105.87 E` — Cửa khẩu & Chốt biên phòng Xa Mát, xã Tân Lập, huyện Tân Biên, tỉnh Tây Ninh |
| **Thời lượng & Kiến trúc** | `~20 phút` thực chiến; hành lang S-Curve `525m` trục Z (`~555m` đường hành quân), chia **5 Phân khu (`SectorDirector`)**, **5 Checkpoint** |
| **Ngân sách & Bất biến lõi** | Live Vulkan/Metal Draw Calls mục tiêu `190–270` (trần `< 350`), `60 FPS` iPhone, **Zero Parachute Flares**, **Zero TTS**, **Zero-Battle-Music**, **0-Emoji Gate** |

---

## 1. HỒ SƠ THỰC ĐỊA & ĐỊA LÝ VỆ TINH (`11.57 N, 105.87 E`)

### 1.1 Định Hướng Địa Lý & Trục Đường `22B`
- **Vị trí chiến lược:** Khu vực cửa ngõ phía Bắc xã Tân Lập, huyện Tân Biên, tỉnh Tây Ninh — nơi tuyến **Đường `22B`** (nhánh bắc Quốc lộ 22 nối thị xã Tây Ninh qua Tân Biên lên đường biên giới Việt Nam – Campuchia, hướng sang Trapeang Phlong / Kampong Cham) đi qua bìa rừng dầu khộp chuyển tiếp sang trảng trống biên giới.
- **Quy ước trục tọa độ trong Godot 4.7.2:**
  - **Chính Bắc (`0 deg`):** Trục **`-Z`** (hướng tiến công của Tiểu đội 3 từ tuyến phòng ngự phía Nam dọc Đường `22B` lên sân cột cờ biên giới và nhìn sang đồng bằng Campuchia).
  - **Chính Nam (`180 deg`):** Trục **`+Z`** (hướng hậu phương Tân Lập – Tân Biên, nơi xe tải quân sự đổ quân mở màn).
  - **Chính Đông (`90 deg`):** Trục **`+X`** (hướng rẫy bìa rừng Tân Lập và hướng nhìn xa về Núi Bà Đen).
  - **Chính Tây (`270 deg`):** Trục **`-X`** (hướng cánh rừng dầu khộp biên giới phía Tây đường `22B`).
- **Ghi chú đồng bộ tọa độ vệ tinh cho `eng-ai-world`:** Tọa độ **`11.57 N, 105.87 E`** là điểm neo chính thức của Studio (`ROADMAP.md`, `GDD.md`, `ADR-0009`) nằm trên hành lang Tân Lập – Nam Xa Mát (vị trí tổ hợp Cửa khẩu Quốc tế Xa Mát xây hiện đại sau này nằm lệch khoảng `12 km` về Đông Bắc tại `11.665 N, 105.982 E`). Khi rút trích mặt cao độ Copernicus 30m DEM, khóa đúng vùng biên giới Tân Lập – Xa Mát quanh `11.57 N, 105.87 E` để bảo toàn hình thái thềm phù sa cổ bằng phẳng gợn sóng nhẹ đặc trưng Bắc Tây Ninh.

### 1.2 Hồ Sơ Độ Cao Copernicus 30m DEM & Địa Hình Vi Mô
- **Cao độ tuyệt đối thực địa (ASL):** `20m – 34m` so với mực nước biển (cao hơn đồng bằng sông Cửu Long khoảng `18–25m`, thoát nước tự nhiên về phía Tây Nam, không có núi đá hay vách vực cao bên trong hành lang chiến đấu).
- **Độ dốc vĩ mô:** Rất thoải (`1.0% – 2.5%`), địa hình gợn sóng nhẹ dạng bát úp nông xen các vũng trũng đọng nước mưa tháng 9.
- **Biên độ cao độ tương đối trong Engine (`LevelBuilder.gd`):**
  - Tổng khung địa hình: **`240m` (`X: -120..+120`) x `620m` (`Z: -490..+130`)** (gồm hành lang chiến đấu dài `525m` từ `Z = +80m` đến `Z = -445m`, cộng vành rừng đệm `50m` bao quanh chống hở mép bản đồ).
  - Cao độ tương đối `Y`: từ **`-1.20m`** (rãnh thoát nước ngập bùn hai bên Đường `22B` và giao thông hào chữ chi đào tay sâu `0.85–1.10m`) đến **`+3.40m`** (gò đất tôn nền khu trung tâm Chốt Biên phòng và sân Cột cờ phía Bắc).

### 1.3 Tính Toán Trắc Địa Chính Xác Mốc Chân Trời: Núi Bà Đen (`986m`)
Từ điểm neo thực địa **Xa Mát (`11.57 N, 105.87 E`, cao độ nền `26m`)** nhìn về đỉnh **Núi Bà Đen (`11.373 N, 106.174 E`, đỉnh `986m`)**:

| Thông Số Trắc Địa | Giá Trị Tính Toán Chính Xác | Chỉ Dẫn Thi Công Cho `art-blender-lead` & `eng-ai-world` |
| :--- | :--- | :--- |
| **Khoảng cách đại vòng (Great-Circle)** | **`39.72 km`** | Nằm rất xa ở lớp chân trời nền (sky/horizon skirt), luôn mờ qua màn sương mưa gió mùa |
| **Góc phương vị la bàn (True Azimuth)** | **`123.44 deg`** (`2.155 rad` từ chính Bắc) | Hướng **Đông Nam (ESE/SE)** — nằm chếch **phải - sau lưng** khi tiến về hướng Bắc (`-Z`), lộ rõ khi đường `22B` uốn cong hoặc khi quan sát từ sườn Đông |
| **Vector hướng Godot (`N=-Z, E=+X`)** | **`(+0.834, 0.0, +0.551)`** | Dùng trực tiếp làm tâm đặt khối đỉnh Núi Bà Đen trên vành chân trời |
| **Độ cong Trái Đất (khúc xạ `k = 0.13`)** | **`107.7 m`** | Đỉnh hiệu dụng còn `852.3 m` cao hơn mặt phẳng chân trời tiếp tuyến |
| **Góc ngẩng đỉnh biểu kiến thực** | **`1.23 deg`** (mặt phẳng `1.39 deg`) | Góc thực mảnh và thanh; cho phép nâng nhẹ tỷ lệ thị giác di động tối đa **`1.9 – 2.2 deg`** (tức đỉnh cao `17–20m` tại bán kính vành `520m`) để nhận diện rõ chóp núi đơn độc vượt ngọn rừng dầu mà không hóa thành dãy núi cao phi thực tế |
| **Góc mở bề rộng chân núi (~`6.5 km`)** | **`~9.4 deg`** (`0.164 rad`) | Dáng khối núi lửa cổ đơn độc nổi lên giữa đồng bằng phẳng, có hai vai núi phụ bất đối xứng nhẹ (Núi Phụng, Núi Heo) |

- **Sửa lỗi địa lý bắt buộc từ bản nền v1–v3 (`world/LevelBuilder.gd` dòng `1619`):**
  1. Bản v1–v3 đang đặt nhầm đỉnh Núi Bà Đen tại `ang = 0.30 rad` (`17.2 deg` Bắc Đông Bắc — ngay trước mặt người chơi!) kèm dãy núi giả phía Tây Bắc (`-0.78 rad`) và bán kính vòng chân trời quá nhỏ (`185–232m`, sẽ cắt xuyên qua hành lang `525m` của Stage B!).
  2. **Chuẩn Stage B bắt buộc:** Mở rộng bán kính vòng chân trời (`HorizonMountainRing`) lên **`480m – 540m`** (neo theo tâm hành lang `Z = -180m` hoặc bám theo vị trí camera, giữ `1` Draw Call); dời chính xác Núi Bà Đen về **`ang = 2.155 rad` (`123.44 deg` SE)**; đồng thời san phẳng hoàn toàn đường chân trời phía Bắc (`-Z`, đồng bằng biên giới Campuchia hướng Trapeang Phlong) và phía Tây xuống dải bóng rừng xa `<= 6m` mờ sương.

---

## 2. BỘ LỌC LÙI THỜI ĐẠI 1977 (`1970s ANTI-ANACHRONISM BLACKLIST`)

Ảnh vệ tinh và bản đồ OSM năm `2025` phản ánh hạ tầng khu kinh tế cửa khẩu hiện đại sau năm `1990`. Bảng dưới đây khóa cứng mọi yếu tố **CẤM XUẤT HIỆN** và cấu kiện **THAY THẾ CHUẨN ĐÊM 24–25/09/1977**:

| STT | Yếu Tố Hiện Đại 2025 / Tạm Bản v1–v3 (PHẢI XÓA SẠCH) | Thành Phần Thay Thế Lịch Sử Đêm 24–25/09/1977 |
| :---: | :--- | :--- |
| **01** | Tổ hợp Tòa nhà Cửa khẩu Quốc tế Xa Mát mái vòm bê tông đồ sộ, trạm kiểm soát hải quan nhiều làn | **Chốt Biên phòng CANDVT dã chiến 1977:** Thanh chắn barie gỗ kẻ sọc đỏ-trắng kéo tay, mái chòi gác cột gỗ lợp tôn cũ/lá tranh, bảng gỗ kẻ sơn tay *"CHỐT BIÊN PHÒNG XA MÁT — ĐƯỜNG 22B"* (`border_gate_1977.glb`) |
| **02** | Quốc lộ 22B trải nhựa phẳng rộng `14–24m`, dải phân cách cứng và vạch kẻ đường phản quang | **Đường `22B` thập niên 1970 rộng `7.5m – 8.5m`:** Mặt đường đá dăm cấp phối lẫn đất đỏ bazan hằn sâu hai vệt bánh xe tải ngập nước mưa, lề bùn lầy không bó vỉa, hai bên có rãnh thoát nước đào tay |
| **03** | Cổng chùa tam quan `pagoda_gate.glb` đang đặt tạm giữa lộ tại `Z = -34m` trong bản JSON v1–v3 | **Xóa tuyệt đối** khỏi Màn 01 (chỉ dùng cổng chùa tại Ba Chúc `ch03`); thay tại điểm nút Phân khu 3/4 bằng `border_gate_1977.glb` + ụ bao cát chắn đường |
| **04** | Trụ điện bê tông ly tâm, đường dây trung thế, đèn đường cao áp LED | **Không điện lưới dọc chốt đêm 1977:** Chỉ dựng vài cột gỗ mộc treo đường dây điện thoại hữu tuyến (đoạn gần chốt bị địch cắt đứt rủ xuống bùn) và đèn bão dầu hỏa ánh vàng mờ dưới mái hiên |
| **05** | Biển quảng cáo khung thép, bảng chỉ đường chữ in vi tính, cột mốc đá hoa cương mới | **Cột mốc biên giới 1970s** khối bê tông thấp phủ rêu cũ (`border_milestone_1977.glb`) và cọc cây số gỗ/xi-măng kẻ tay số *"22B"* mờ tróc sơn |
| **06** | Khu chợ cửa khẩu, nhà ống gạch vữa tô xi-măng, mái tôn lạnh xanh/đỏ sau 1990 | **Cụm nhà sàn gỗ dầu Tân Lập & nhà lính biên phòng** (`indochina_stilt_house_enterable.glb`): vách gỗ xẻ tối màu hoặc phên nứa, mái lá tranh/tôn kẽm sóng nhỏ rỉ sét |
| **07** | Khu Di tích Chứng tích Tội ác Tân Lập & bia tưởng niệm xây sau chiến tranh | **Xóa tuyệt đối** (đêm 24–25/09/1977 chính là thời điểm cuộc tập kích đang xảy ra) |
| **08** | Tường rào bê tông đúc sẵn, cổng sắt hộp hàn | **Công sự biên phòng thực chiến:** Hàng rào kẽm gai bùng nhùng (`barbed_wire.glb`), giao thông hào chữ chi, tường bao cát đay sũng nước, tháp canh gỗ tròn và lô cốt chữ A gỗ đất (`indochina_bunker_aframe_enterable.glb`, `bunker_log.glb`) |
| **09** | Kiến trúc hành lang vòm gạch thuộc địa (`indochina_colonnade_enterable.glb`) | **Không sử dụng tại Xa Mát** (chốt biên phòng rừng Tân Biên không có dãy phố gạch thuộc địa; dành riêng cho `ch03_ba_chuc` và `ch05_phnom_penh`) |
| **10** | Xe máy hiện đại, xe tải container thùng kín | **Xe tải quân sự mui bạt 1970s** (dáng Giải Phóng / Zil-130, đèn pha che băng keo chừa khe hẹp chống lộ sáng — `truck_cargo_1977_static.glb`) tại điểm đổ quân Phân khu 1 |

---

## 3. DNA MÔI TRƯỜNG, KHÍ HẬU & BẢNG MÀU ĐÊM MƯA GIÓ MÙA THÁNG 9 (TÂY NINH)

### 3.1 Thổ Nhưỡng & Vật Liệu Mặt Đất (`terrain_splat.gdshader` + `pack_hd_textures.pck`)
- **Đất đặc trưng Bắc Tây Ninh:** Sự giao thoa giữa **đất đỏ bazan** dọc Đường `22B` và **đất xám phù sa cổ** pha cát mịn trong rừng khộp. Dưới cơn mưa đêm tháng 9, bề mặt đất không khô bụi như mùa khô tháng 12 (`ch02`), mà chuyển sang tông nâu đỏ sậm ẩm ướt:
  - Vệt bánh xe tải & đáy rãnh hào đọng nước mưa: `roughness = 0.20 – 0.36`, phản xạ nhẹ ánh trăng bạc xanh và chớp lửa đầu nòng khi súng nổ.
  - Bờ đất đắp bao cát & nền rừng rụng lá dầu: `roughness = 0.72 – 0.88`, giữ độ nhám chân thực chống bóng nhựa giả.
  - Thảm cỏ tranh ven lộ & sườn rãnh: tông **xanh rêu úa sũng nước** (tuân thủ LUT `v3.10.5`, tuyệt đối không xanh cỏ công viên).

### 3.2 Thảm Thực Vật Bản Địa (Rừng Dầu Khộp Chuyển Tiếp Tân Biên)
- **Cây chủ đạo (`60%` mật độ tầng cao):** Cây dầu / rừng khộp thân cao thẳng tán rộng phía trên (`tree_dipterocarp.glb`), tuân thủ tuyệt đối chuẩn `ART_BIBLE.md` (tán lá `max Y` cao hơn đỉnh thân `> 1.0m`, `alphaMode = "MASK"`, `doubleSided = true`, thân gỗ đặc `LAYER_WORLD_STATIC`, tán lá xuyên đạn `LAYER_FOLIAGE_HIT`).
- **Tầng trung & rào bìa rẫy (`25%`):** Cụm tre gai dẻo chịu gió (`bamboo_cluster.glb`) tập trung dọc hai bên xóm nhà sàn Phân khu 2 và sườn Tây Phân khu 3–4, tạo hành lang che khuất tự nhiên cho các pha bọc sườn.
- **Tầng thấp che phủ chiến thuật (`15%` + phân bổ dày ven lộ):** Bụi dương xỉ rừng & cỏ tranh cao ngang thắt lưng (`fern_grass_clump.glb`), đi xuyên được, cấp hệ số ẩn nấp `stealth_factor <= 0.35` khi ngồi và `<= 0.20` khi nằm.
- **Kỷ luật lọc sinh thái vùng miền:** Giảm mạnh `tree_palm.glb` từ `16` cây (bản v1–v3) xuống tối đa **`0–3` cây dừa vườn** rải sát nhà dân Tân Lập ở Phân khu 2. Tuyệt đối **không** dùng cây thốt nốt (DNA của An Giang `ch03`) hay dừa nước dày (DNA sông Vàm Cỏ Đông `ch04`).

### 3.3 Khí Hậu, Thiên Văn & Hệ Thống Ánh Sáng Đêm `v3.10.5` (Chuẩn OLED Di Động — 0 Pháo Sáng)
- **Căn cứ thiên văn thực tế đêm `24–25/09/1977`:** Ngày `25/09/1977` dương lịch ứng với ngày `13/08` Âm lịch (chỉ hai ngày trước rằm Trung Thu `27/09/1977`), mặt trăng ở pha **trăng gần tròn chiếu sáng `~88%`**. Dù mây mưa gió mùa Tây Nam giăng kín, ánh trăng bạc xanh khuếch tán qua tầng mây vẫn cung cấp nguồn sáng tự nhiên đủ để bộ đội đọc rõ dáng người áo bà ba đen trên mặt đường trống ở cự ly tới **`65m`**.
- **Bất biến tuyệt đối — Zero Parachute Flares:** Cấm 100% pháo sáng dù treo trên trời ở mọi phân khu và mọi cảnh cắt.
- **Khóa thông số ánh sáng `v3.10.5` (`world/EnvironmentLighting.gd` — đã đạt `ADR-0008` trên Live Vulkan `1280x720`: `mean 0.346`, `crushed shadow 4.39%`, `clipped 0.02%`):**
  - Bầu trời HDRI: `ch01_night_monsoon.hdr` (`energy_multiplier = 0.94`, `background_energy_multiplier = 0.66`).
  - Nguồn sáng chính (Ánh trăng bạc xanh): `Color(0.608, 0.706, 0.847)`, `energy = 1.15`, `rotation = (-40, -34, 0)`, `shadow_opacity = 0.66` (giữ bóng đổ mềm, không đen kịt che khuất quân phục địch).
  - Đèn bù môi trường (`fill_light`): `Color(0.34, 0.44, 0.62)`, `energy = 0.48`; `ambient_light_energy = 0.58`, `tonemap_exposure = 1.24`, `adjustment_brightness = 1.08`, `contrast = 1.08`, `saturation = 0.78` qua **3D Filmic Wartime LUT `16x16x16`**.
  - Sương mù mưa ẩm: `fog_light_color = Color(0.14, 0.19, 0.27)`, `fog_density = 0.0074`, `fog_height = 4.4`, `fog_height_density = 0.028`.
  - **Hiệu ứng mưa gió mùa:** Mưa xiên mạnh `14–18 deg` từ hướng Tây Nam (`GPUParticles3D` `1` Draw Call), kết hợp gợn nước mưa lăn nhẹ trên bề mặt đất/nhựa gỗ.
- **Bảng màu 3 tầng tương phản ấm - lạnh có tiết chế:**
  1. **Tầng lạnh chủ đạo (75% khung hình):** Bạc xanh ánh trăng & mây bão (`#1D293B` -> `#4D6380` -> `#8BA4C4`), làm nổi bật vệt mưa và viền vai nhân vật.
  2. **Tầng tối nền địa hình (20% khung hình):** Bùn đỏ bazan ướt (`#2F1F18`), thân cây dầu ướt (`#23211E`), lá rừng rêu sẫm (`#1E281F`).
  3. **Tầng ấm kể chuyện (5% điểm nhấn thị giác):** Ánh lửa cam đỏ bập bùng từ 1 ngôi nhà sàn gỗ bị đốt cháy ngoài hàng rào phía Đông Phân khu 2 (`[22, 0, -72]`, nhắc tội ác đốt nhà Tân Lập mà không làm chói lóa), ánh đèn bão dầu hỏa yếu `2100K` treo dưới hiên chốt, tia chớp đầu nòng volumetric và **`3.5s` ánh lửa tự nhiên** khi đánh sập tháp canh gỗ ở Phân khu 3.

### 3.4 Tiểu Cảnh Kể Chuyện Môi Trường 1977 (Gom 1 Atlas `xamat_microprops_atlas.glb`)
Toàn bộ vật phẩm kể chuyện vi mô được đóng vào 1 tệp atlas `MultiMeshInstance3D` (chỉ tốn `1` Draw Call / phân khu, `0` phô diễn bạo lực ghê rợn):
- **Tuyến hào & chốt gác:** Thùng đạn gỗ thông đóng khuôn chữ sơn trắng (`7.62x39`), đèn bão dầu hỏa kính ám khói treo dưới mái hiên, võng bạt Tô Châu mắc vội giữa hai cột nhà sàn, ghế gỗ gác đêm đổ nghiêng, cuộn dây điện thoại hữu tuyến đứt đoạn vắt qua cọc gỗ.
- **Xóm nhà sàn Tân Lập (Phân khu 2):** Nón lá úp nghiêng bên rãnh bùn đỏ, đôi dép lốp rơi bên bậc thang nhà sàn, nồi cơm nhôm bỏ dở trên bếp đất ướt mưa (kể chuyện dân làng phải chạy tháo thân trong đêm mà không cần mô hình thi thể gây sốc).
- **Sân Cột cờ (Phân khu 5):** Cột cờ biên phòng với lá cờ tổ quốc thủng vài vết mảnh đạn, cột mốc biên giới 1977 rêu cũ, vỏ băng đạn AK đồng và bông băng sơ cứu của lực lượng CANDVT bám chốt trước khi Tiểu đội 3 tới tiếp ứng.

---

## 4. QUY HOẠCH BẢN ĐỒ 5 PHÂN KHU — HÀNH LANG CHIẾN DỊCH 20 PHÚT (`~525m` Z / `~555m` S-CURVE)

### 4.1 Sơ Đồ Chiến Thuật Nhìn Từ Trên Xuống (ASCII 7-Bit)

```text
                       HƯỚNG BẮC (-Z): BIÊN GIỚI CAMPUCHIA
                   (Đồng bằng Trapeang Phlong phẳng mờ sương)
                                       ^
                                       |
      X = -60m                         X = 0m                        X = +60m
Z=-445 +------------------------------------------------------------------+
       |  [Rừng dầu]     [Cột Mốc 1977]       (Địch phản kích Bắc)        |
       |                +--------------+                                  |
       |  [Bunker S5]   |   CỘT CỜ     |  [Ổ DShK phụ]   PHÂN KHU 5       |
       |  (Vào được)    |  XA MÁT (*)  |                 Sân Cột Cờ       |
       |                +---[CP-05]----+                 (Peak 3 + Kết)   |
       |                [Hòm đạn] [Hào]                                   |
Z=-350 +====================[OCCLUDER #4 / Tường chốt]====================+
       |  [Bờ hào]      [CP-04] [Breather 2 + Hòm đạn]                    |
       |                                                                  |
       |  [Lô cốt gỗ]     \   Đường 22B   /  [Bunker S4]  [Nhà sàn S4]    |
       |  (Phá hủy)        \  (uốn Tây)  /   (Chữ A vào)  (Vào được)      |
       |  [Kẽm gai]         \           /    [Hào chữ chi]                |
       |                                                 PHÂN KHU 4       |
       |                                                 Nội Đồn Lô Cốt   |
Z=-245 +====================[OCCLUDER #3 / Cổng Barie 22B]================+
       |                        [CP-03]  [Cổng Chốt 1977]                 |
       |               [Ổ DShK]           [THÁP CANH GỖ]  PHÂN KHU 3      |
       |               (Cánh Tây)         (+ Thùng xăng)  Nút Thắt DShK   |
       |                                  (Setpiece 3.5s) & Tháp Canh     |
       |  [Nhà sàn S3]      /  Đường 22B (uốn Đông)  \   (Peak 2A)        |
       |  (Vào được)       /   [Hòm đạn B41/Khói]     \                   |
Z=-130 +====================[OCCLUDER #2 / Ụ Đất & Tre]===================+
       |         [CP-02] [Breather 1 + Hòm đạn]                           |
       |                                             [Góc hở nhìn SE ->]  |
       |                    [Nhà sàn S2 Đông]        [Nhà cháy bìa Đông]  |
       |  [Nhà sàn S2 Tây]  (Vào được)               (Ánh lửa tự nhiên)   |
       |  (Vào được)           \ Đường 22B /             PHÂN KHU 2       |
       |  [Cụm tre gai]         \ (cong)  /              Xóm Nhà Sàn      |
       |                                                 (Peak 1B -> B1)  |
Z=-20  +====================[OCCLUDER #1 / Khúc Cua Rừng]=================+
       |  [Bờ đất / Bụi tre] |  Đường 22B  |   [Trảng cỏ tranh / Dương xỉ]|
       |                     |  (7.5-8.5m) |                              |
       |  [Chòi gác vỡ]    ==+==[CP-01]====+==           PHÂN KHU 1       |
       |                   [Hào chữ chi Nam]             Đổ Quân & Hào    |
       |                   [Bao cát + Hòm đạn]           Chữ Chi Nam 22B  |
       |                        ^ (Chạy 25m dưới đạn 12.7mm)              |
       |                   [Xe tải 1977]  (Mở màn Tầng 1: +-30 deg)       |
Z=+80  +------------------------------------------------------------------+
                                       |                 \
                          HƯỚNG NAM (+Z): TÂN BIÊN        \  Phương vị 123.4 deg SE
                                                           v (39.72 km: NÚI BÀ ĐEN 986m)
```

### 4.2 Bảng Quy Hoạch Chi Tiết 5 Phân Khu (`SectorDirector`)

| Phân Khu | Biên Độ `Z` & Tâm Lộ `X` | Trần Tầm Nhìn & Occluder | Kiến Trúc Vào Được (`v3.9.0`) & Phá Hủy | Checkpoint & Tiếp Tế | Địch Đồng Thời & Đội Hình | Nhịp Độ (`0–20 Phút`) |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Phân Khu 1**<br>*Bìa Rừng Nam & Hào Chữ Chi 22B* | `Z: +80m -> -20m`<br>(`100m`), `X: +4 -> -6m` | Cap **`95m`**;<br>`Occluder #1` tại `Z = -22m` (khúc cua rừng + bờ đất) | - Vào được: `0` (1 chòi gác vỡ tĩnh)<br>- Phá hủy: `4` `sandbag_wall`, `2` `fuel_barrel` | **`cp_ch01_01`** `[-3, 0, 32]` (*Tuyến Hào Chữ Chi Nam*);<br>Hòm đạn `[3.5, 0, 31]` | **`10–12`** sống đồng thời (`kr_rifleman`, `kr_rpd`, `kr_officer`) | `00:00–02:00` Mở màn 2 Tầng -> `02:00–05:30` **Peak 1A** (chặn đợt xung phong đầu) |
| **Phân Khu 2**<br>*Xóm Nhà Sàn Tân Lập* | `Z: -20m -> -130m`<br>(`110m`), `X: -6 -> -22 -> -10m` | Cap **`105m`**;<br>`Occluder #2` tại `Z = -132m` (ụ đất + rặng tre dày) | - Vào được: **`2x` `indochina_stilt_house_enterable.glb`** (`[-28.5, 0, -56]`, `[-4.5, 0, -88]`)<br>- Phá hủy: `3` `sandbag_wall`, `2` `brick_wall_breached`, `2` `fuel_barrel` | **`cp_ch01_02`** `[-11, 0, -124]` (*Xóm Nhà Sàn 22B*);<br>Hòm đạn `[-13.5, 0, -122]` | **`10–12`** sống đồng thời (`kr_rifleman`, `kr_rpd`, `kr_officer`) | `05:30–07:30` **Peak 1B** (CQB nhà sàn & bọc sườn) -> `07:30–09:00` **Breather 1** (tiếp đạn, radio, thoáng thấy Núi Bà Đen SE) |
| **Phân Khu 3**<br>*Cửa Ngõ Kiểm Soát — DShK & Tháp Canh* | `Z: -130m -> -245m`<br>(`115m`), `X: -10 -> +18m` | Cap **`120m`**;<br>`Occluder #3` tại `Z = -244m` (cổng chốt 1977 + bờ bao cát) | - Vào được: **`1x` `indochina_stilt_house_enterable.glb`** (`[-4, 0, -172]`)<br>- Phá hủy: **`tower_xamat_01`**, **`dshk_xamat_01`**, `3` `fuel_barrel`, `4` `sandbag_wall` | **`cp_ch01_03`** `[12, 0, -238]` (*Ngã Ba Tháp Canh*);<br>Hòm đạn B41/Khói `[1.5, 0, -166]` | **`12–14`** sống đồng thời (`kr_dshk_gunner`, `kr_rpd`, **`kr_b40` xuất hiện lần đầu**, `kr_rifleman`, `kr_officer`). *Thu hồi rác/xác Phân khu 1* | `09:00–12:30` **Peak 2A** (nút thắt DShK + **Setpiece sập Tháp Canh bùng lửa 3.5s**) |
| **Phân Khu 4**<br>*Lô Cốt Chữ A & Giao Thông Hào Nội Đồn* | `Z: -245m -> -350m`<br>(`105m`), `X: +18 -> +2m` | Cap **`110m`**;<br>`Occluder #4` tại `Z = -348m` (tường chắn sân cờ) | - Vào được: **`1x` `indochina_bunker_aframe_enterable.glb`** (`[16, 0, -296]`) + **`1x` `indochina_stilt_house_enterable.glb`** (`[29, 0, -318]`)<br>- Phá hủy: **`bunker_xamat_01`** (`bunker_log` `[-5.5, 0, -305]`), `4` `sandbag_wall`, `2` `fuel_barrel`, `2` `brick_wall_breached` | **`cp_ch01_04`** `[3, 0, -342]` (*Công Sự Nội Đồn*);<br>Hòm đạn `[5, 0, -340]` | **`11–13`** sống đồng thời (`kr_rifleman`, `kr_rpd`, `kr_b40`, `kr_officer`). *Thu hồi rác/xác Phân khu 2* | `12:30–15:00` **Peak 2B** (đột kích lô cốt chữ A & hào nội đồn) -> `15:00–16:00` **Breather 2** (tiếng kêu cứu của chiến sĩ biên phòng từ sân cờ) |
| **Phân Khu 5**<br>*Sân Cột Cờ Xa Mát — Tử Thủ & Cứu Thương* | `Z: -350m -> -445m`<br>(`95m`), `X: +2 -> 0m`, sân rộng `42m x 46m` | Cap **`135m`** (sương đêm mờ rừng biên giới tại `Z = -475m`) | - Vào được: **`1x` `indochina_bunker_aframe_enterable.glb`** (`[-14, 0, -412]`, quay cửa bắn về Bắc cho người chơi chiếm dùng phòng thủ!)<br>- Phá hủy: `1` `dshk_nest` (`[14.5, 0, -408]`), `5` `sandbag_wall`, `2` `fuel_barrel` | **`cp_ch01_05`** `[0, 0, -396]` (*Tử Thủ Cột Cờ Xa Mát*);<br>Hòm đạn `[-2.5, 0, -394]` | **`12–14`** tối đa (Đợt 5A quét sân cờ -> Đợt 5B phản kích `60s` yểm trợ `DUNG-33` băng bó). *Thu hồi rác/xác Phân khu 3* | `16:00–19:15` **Peak 3** (chiếm sân cờ + `60s` tử thủ bảo vệ `DUNG-33`) -> `19:15–20:00` **Kết màn Tầng 1** |

### 4.3 Bố Trí Tác Chiến Chuẩn Nhịp MilSim (`walk 3.1 m/s`, `sprint 4.5 m/s`, `prone 1.1 m/s`)
- **Khoảng cách giữa các vật cản nấp (Cover Spacing):** Không đặt khoảng trống trần vượt quá `14m` dọc tuyến xung phong; mọi nhánh bọc sườn đều có rãnh đất, bụi dương xỉ (`stealth_factor <= 0.20`), thân cây dầu (`WORLD_STATIC`) hoặc tường bao cát cách nhau `8–12m` để người chơi vận động từng bước ngắn, tận dụng **Manual Lean / Auto-Peek** và **ADS-Gated Fire (`v3.10.4`)**.
- **Khai thác âm vang nội thất (`v3.10.2`):** Tổng cộng `4` nhà sàn gỗ (`6.0x5.0m`, sàn cao `Y = 1.40m`, cầu thang phía sau, 3 ô cửa sổ bắn) và `2` lô cốt chữ A (`5.2x4.4m`, cửa sau `X: -0.85..+0.85m`, lỗ châu mai trước `X: -1.65..+1.65m`) tạo ra sự thay đổi tức thì giữa tiếng súng ngoài trời mưa và tiếng súng vang đanh trong gỗ đất (`is_position_indoor()`).
- **Kế thừa trọn vẹn di sản bản v1–v3:** 3 cụm mục tiêu biểu tượng của `ch01_xa_mat_1977.json` (`xamat_night_raid`, `xamat_watchtower_collapse`, `xamat_flagpole_reclaim`) được giữ nguyên linh hồn và giãn nở tự nhiên thành hành trình 5 phân khu có nhịp nghỉ, có chiến hào thật, có kiến trúc vào được và có cao trào phòng ngự cứu thương cuối trận.

---

## 5. KỊCH BẢN PHIM NGẮN 2 TẦNG LAI & ÂM THANH ĐIỆN ẢNH (KHÔNG GIỌNG ĐỌC TTS)

> **Quy chuẩn cứng (`ADR-0009` Pillar 2 & 3):** Tuyệt đối **KHÔNG** xuất tệp video `.ogv`, **KHÔNG** dùng giọng đọc tổng hợp TTS. Toàn bộ cốt truyện chuyển tải qua: **(1)** Phim Tầng 2 (`MotionBriefingPlayer.gd` — bản đồ động + thẻ ký họa Parallax), **(2)** Phim Tầng 1 (`CinematicSequencer.gd` — cảnh 3D In-Engine), **(3)** Phụ đề điện ảnh mã màu theo nhân vật + sóng vô tuyến `PRC-25` (`PTT 0.12s / -24 dB`) + âm thanh hiện trường thu thật (`pack_audio_hq v2.0.2`), và **(4)** Nhạc nền cắt cảnh ấm trầm tự động hạ về **`0%` (`-80 dB`)** ngay khoảnh khắc trả quyền điều khiển chiến đấu.

### 5.1 Cầu Nối Mở Đầu Từ `ch00_thao_truong` (Prologue Bridge — `8–10 Phút`)
Màn `ch00_thao_truong` giữ nguyên 100% chế độ **Thao Trường Tự Do (Free Firing Range)** để luyện bắn, đồng thời mở thêm chế độ **Khởi Đầu Chiến Dịch (Campaign Prologue)**:
1. **Nhịp 1 — Hồi Ức Điện Ảnh Tầng 2 (`~50s`, `MotionBriefingPlayer`):** 3 thẻ ký họa đen trắng / nâu đỏ Parallax (chỉ dùng phụ đề `HUNG-30` + âm thanh hiện trường thu thật + nhạc nền trầm lắng):
   - *Thẻ P1 (`04–10/05/1975` — Phú Quốc & Thổ Chu):* Tiếng sóng biển đêm rì rào + tiếng súng xa. Hơn `500` dân thường trên đảo Thổ Chu bị sát hại chỉ 10 ngày sau hòa bình.
   - *Thẻ P2 (`03/01/1976` — Làng Xộp, Sa Thầy, Gia Lai – Kon Tum):* Tiếng lửa cháy bập bùng trong đêm rừng Tây Nguyên; `130` dân làng bị bắt đi.
   - *Thẻ P3 (`30/04/1977` — Tuyến biên giới An Giang, Vĩnh Gia – Vĩnh Xương):* Tiếng mưa đêm & pháo xa; địch tiến sâu `10 km` đánh `13` đồn công an vũ trang và `14/16` xã, đốt `552` mái nhà dân; Sư đoàn `330` xuất kích phản công trong đêm.
2. **Nhịp 2 — Kiểm Tra Thực Địa Tầng 1 (`~7 phút`, ánh nắng ban ngày `11.41 N, 106.08 E`):** Cắt mượt vào bãi tập `ch00_thao_truong`. `HUNG-30` vỗ thùng đạn gỗ kiểm tra kỹ năng thực chiến của tân binh `QUAN-31` (bắn bia `15m–80m`, nghiêng góc/bụi dương xỉ, 1-Tap Ping & B41/cối 82mm đánh sập lô cốt tuyến Bắc).
3. **Nhịp 3 — Chuyển Cảnh Báo Động Doanh Trại (`~25s`, `CinematicSequencer`):** Chiều muộn, cả Tiểu đội 3 tựa thùng đạn chia ca trà đặc -> bất ngờ kẻng báo động đánh dồn dập -> tiếng phanh xe tải quân sự rít bụi đỏ trước hầm chỉ huy -> `HUNG-30` nhận lệnh hỏa tốc cơ động ngay trong đêm hướng Đường `22B` — **Xa Mát** -> chuyển thẳng sang Mở màn Tầng 2 của Màn 01.

### 5.2 Màn 01 — Mở Màn Tầng 2: Bản Đồ Chiến Dịch Động (`MotionBriefingPlayer`, `~45s`)
- **Hình ảnh & Đồ họa bản đồ (`VectorIconDrawer` + Shader hạt phim `35mm` + hạt mưa 2D):**
  - `00:00 – 00:14`: Toàn cảnh bản đồ biên giới Tây Nam thập niên 1970 (tông giấy quân sự ngả vàng + mực đỏ/đen). 9 mũi tên đỏ (`9 sư đoàn chủ lực Khmer Đỏ`) đồng loạt vượt biên đánh vào 5 tỉnh: An Giang, Kiên Giang, Long An, Đồng Tháp và Tây Ninh.
  - `00:14 – 00:26`: Zoom mạnh vào hướng **Tây Ninh** (`4 sư đoàn` tràn vào Tân Biên, Bến Cầu, Châu Thành); máy đánh chữ quân sự gõ dòng telemetry góc trên trái:
    `24/09/1977 // 23:45 ICT // 11.57 N, 105.87 E // XA MAT - TAN BIEN - TAY NINH`
  - `00:26 – 00:44`: Lần lượt lướt mượt (Ken Burns pan/zoom) qua **3 Tấm Tranh Ký Họa Parallax** (`1920x1080`, ~`1 MB`/tấm trong `pack_ch01_xa_mat.pck`):
    - **`m01_plate_01_border_dusk.jpg`:** Đường `22B` đất đỏ hẹp ướt mưa lao vào màn mây tối, thanh barie chốt Xa Mát và cột mốc biên giới cô độc giữa rừng dầu.
    - **`m01_plate_02_outpost_siege.jpg`:** Bóng `39` cán bộ, chiến sĩ Đồn Biên phòng Xa Mát (CANDVT) bám tuyến hào bao cát giữa mưa đạn trong khi rìa đông xã Tân Lập rực lửa mái nhà sàn cháy.
    - **`m01_plate_03_convoy_mobilize.jpg`:** Chiếc xe tải quân sự che khe đèn pha xé bùn đỏ Đường `22B`; phía sau thùng bạt, 4 bóng mũ cối Tiểu đội 3 lên đạn AKM và RPD trong tĩnh lặng.
- **Chuyển giao âm thanh bắt buộc:** Nhạc nền trầm căng thẳng + tiếng gõ telex + tiếng mưa rào lớn dần -> **nhạc nền tự hạ mượt về `0%` (`-80 dB`) đúng tại `t = 44.0s`**, chỉ còn tiếng động cơ xe tải và mưa quất mui bạt dẫn liền vào Tầng 1.

### 5.3 Màn 01 — Mở Màn Tầng 1: Đổ Quân Giữa Mưa Đêm (`CinematicSequencer`, `~35s`, Không Màn Hình Chờ)
- **Tích hợp trực tiếp trong bản đồ 3D `ch01_xa_mat_1977` (Phân khu 1, `Z = +80m -> +32m`):**
  - `00:00 – 00:18`: Góc nhìn thứ nhất của `QUAN-31` ngồi sau thùng xe tải mui bạt (`truck_cargo_1977_static.glb`, đặt tại `[-1.8, 0.0, 78.0]`), mở khóa **Semi-Free Look (`+-30 deg` ngang, `+-15 deg` dọc)** để người chơi cảm nhận mưa quất ràn rạt lên mui bạt, nhìn thấy `HUNG-30` đang áp ống nghe PRC-25, `NAM-32` vỗ hộp đạn RPD, `DUNG-33` siết dây ba lô quân y, và qua khe bạt sau là ánh chớp đầu nòng cùng tiếng DShK 12.7mm vọng nặng từ phía Bắc.
  - `00:18 – 00:24`: Tiếng phanh rít trong bùn đỏ, `HUNG-30` đập mạnh thành gỗ thùng xe ra hiệu đổ quân; camera rời sàn xe đạp xuống vũng bùn ướt (nghe rõ tiếng giày lội bùn).
  - `00:24 – 00:35`: Chạy nước rút `25m` theo sát Tiểu đội 3 (`Z = +75m -> +32m`) dưới vài đường đạn vạch đường 12.7mm bay cao qua đầu trong mưa -> nhảy xuống tuyến hào chữ chi phía Nam (`cp_ch01_01`). Thanh đen điện ảnh `2.39:1` trượt mở mượt, HUD hiện lên, quyền điều khiển sống 100% (có nút **Nhấn giữ để Bỏ qua / Hold-to-Skip** cho lần chơi lại).

### 5.4 Cao Trào Giữa Màn — Setpiece Sập Tháp Canh (`sp_ch01_tower_collapse`, Phân Khu 3)
- Khi người chơi dùng `B41` (hoặc bắn nổ thùng nhiên liệu `barrel_tower_01`) đánh sập `tower_xamat_01` tại `[27.5, 0.0, -212.0]`:
  - Khung gỗ tháp canh gãy nghiêng về hướng Tây Bắc trong tiếng gỗ vỡ & vụ nổ 5 tầng (`CombatVFXManager`), rung chấn camera nhẹ `0.28`.
  - **Ánh lửa tự nhiên `3.5s` (0 Pháo Sáng):** Một nguồn sáng `OmniLight3D` màu lửa gỗ cháy (`2300K`, `RGB(1.0, 0.48, 0.16)`, bán kính `38m`, dao động nhẹ theo lửa bùng) thắp sáng toàn bộ khu vực cổng chốt trong `3.5 giây` rồi lụi nhanh thành ánh than hồng bán kính `10m` — vừa đủ soi rõ toán quân Khmer Đỏ áo đen đang hốt hoảng tháo chạy qua thanh barie `border_gate_1977.glb` rút về Phân khu 4.

### 5.5 Màn 01 — Kết Màn Tầng 1: Hừng Đông Dưới Lá Cờ Thủng Mảnh Đạn (`CinematicSequencer`, `~40s`)
- Kích hoạt ngay khi bẻ gãy đợt phản kích 60 giây cuối Phân khu 5. Hệ thống `EnvironmentLighting` nội suy mượt trong `12s` từ đêm xanh bạc sang **rạng đông xám nhạt (`04:50 ICT`)**, mật độ hạt mưa giảm từ `100% -> 28%` (mưa phùn ngớt hạt).
- **Tuân thủ nghiêm Quy Tắc Khung Hình Di Động (`ADR-0009` — tuyệt đối KHÔNG quay cận miệng nhân vật):**
  1. **Cảnh 1 (`00:00 – 00:10`, Spline góc thấp nhìn lên):** Cột cờ biên giới (`flagpole_xamat_1977.glb`) đứng thẳng giữa làn khói gỗ ẩm; lá cờ tổ quốc thủng vài lỗ mảnh đạn bay phần phật trong gió sớm. Nhạc cắt cảnh dây trầm êm nhẹ bắt đầu vang lên (chỉ phát trong cắt cảnh).
  2. **Cảnh 2 (`00:10 – 00:20`, Cận cảnh đôi bàn tay 1P):** `QUAN-31` ngồi tựa bờ bao cát phía Bắc; khung hình tập trung cận đôi bàn tay dính bùn đỏ ướt mưa (`fp_arms.glb`) hơi run nhẹ khi tra lại băng đạn AKM đầy vào thân súng (lần đầu tiên người lính trẻ 20 tuổi bước ra khỏi lằn ranh sinh tử ngay trên quê nhà Tây Ninh).
  3. **Cảnh 3 (`00:20 – 00:32`, Qua vai & Cận vật phẩm):** Máy quay đặt qua vai `DUNG-33` khi anh quỳ xuống băng bó vết thương cánh tay cho một chiến sĩ Công an vũ trang Đồn Xa Mát (`treat_wounded_kneel`), rồi rút **cuốn sổ tay quân y bọc ni-lông (`prop_medic_notebook.glb`)** mở trang đầu tiên, dùng cây bút chì cụt ghi nắn nót dòng tên đầu tiên (`write_notebook` — khung hình khóa chặt vào đôi tay và cuốn sổ).
  4. **Cảnh 4 (`00:32 – 00:40`, Toàn cảnh bóng ngược sáng + Điện đài PRC-25):** Bốn bóng dáng Tiểu đội 3 đứng lặng bên bờ bao cát nhìn về phía Bắc biên giới mờ sương khi sóng PRC-25 từ Trung đoàn truyền về thống kê thương tâm toàn tỉnh Tây Ninh đêm `25/09/1977`: **`471` ngôi nhà bị đốt cháy, gần `800` người dân thương vong và mất tích**. Màn hình tối dần sang bảng Tổng kết Trận đánh.

### 5.6 Quy Chuẩn Màu Phụ Đề & Kịch Bản Bộ Đàm PRC-25 Xuyên Suốt (`Cue Sheet`)

#### Bảng Mã Màu Phụ Đề Điện Ảnh (Tương phản cao trên đêm mưa & `iPhone 19.5:9`)
| Đầu Mối Thoại | Vai Trò | Mã Màu Hex | Khung Nền & Âm Hiệu Đi Kèm |
| :--- | :--- | :---: | :--- |
| **`QUAN-31`** | Binh nhất Trần Minh Quân (Người chơi) | `#E8E4D8` | Nền đen mờ `rgba(12,16,20,0.62)`; không tiếng PTT khi tự thoại gần, có PTT khi báo qua máy |
| **`HUNG-30`** | Trung sĩ Lê Văn Hùng (Tiểu đội trưởng) | `#E5C16C` | Nền mờ chuẩn; tín hiệu `PRC-25 PTT` (`0.12s / -24 dB`) mở và đóng câu |
| **`NAM-32`** | Binh nhất Nguyễn Hoàng Nam (Xạ thủ RPD) | `#8CC4A2` | Nền mờ chuẩn; tiếng PTT bộ đàm khi tác chiến xa |
| **`DUNG-33`** | Binh nhất Phạm Đức Dũng (Công binh / Quân y) | `#89B9D8` | Nền mờ chuẩn; tiếng PTT bộ đàm khi báo công sự / thương binh |
| **`TRỰC BAN` / `XA MÁT`** | Trực ban Trung đoàn / Chiến sĩ Đồn Xa Mát | `#D9936A` | Nền mờ chuẩn + ký hiệu `[PRC-25]` đầu dòng; tiếng nhiễu tĩnh vô tuyến rõ hơn |

#### Bảng Kịch Bản Chi Tiết 5 Phân Khu & Cầu Nối (`24 Cues`)
| Mã Cue | Giai Đoạn / Điều Kiện Kích Hoạt | Nhân Vật | Nội Dung Phụ Đề Tiếng Việt Chuẩn 1977 | Âm Thanh Thực Đi Kèm (0 TTS) |
| :--- | :--- | :--- | :--- | :--- |
| `cue_p0_01` | Prologue T2 (`05/1975` Phú Quốc/Thổ Chu) | `HUNG-30` | "Bốn ngày sau giải phóng Sài Gòn, súng đã nổ ngoài Phú Quốc. Sáu ngày sau, hơn năm trăm dân thường đảo Thổ Chu bị sát hại." | Sóng biển đêm + nhạc cắt cảnh trầm |
| `cue_p0_02` | Prologue T2 (`01/1976` Làng Xộp) | `HUNG-30` | "Đêm mồng ba Tết dương lịch bảy sáu, chúng đốt sạch làng Xộp ở Sa Thầy, bắt đi một trăm ba mươi dân làng." | Lửa rừng cháy + gió Tây Nguyên |
| `cue_p0_03` | Prologue T2 (`04/1977` An Giang) | `HUNG-30` | "Đêm ba mươi tháng Tư bảy bảy, chúng tràn sâu mười cây số vào An Giang. Năm trăm năm mươi hai mái nhà cháy rụi trước khi Sư đoàn 330 kịp chặn lại." | Mưa đêm + tiếng pháo vọng xa |
| `cue_p0_04` | Prologue Kết (`ch00` Báo động) | `HUNG-30` | "Báo động chiến đấu! Toàn Tiểu đội 3 nhận đủ cơ số đạn lên xe ngay — có lệnh hỏa tốc cơ động đường 22B lên chốt Xa Mát!" | Kẻng báo động + phanh xe tải bụi đỏ |
| `cue_m01_b1` | M01 Mở màn T2 (`00:05`) | `TRỰC BAN` | "[PRC-25] Báo cáo khẩn lúc 0 giờ 15 ngày 25 tháng 9: Chín sư đoàn Khmer Đỏ đồng loạt đánh sang năm tỉnh biên giới!" | Telex gõ nhanh + nhạc briefing |
| `cue_m01_b2` | M01 Mở màn T2 (`00:20`) | `TRỰC BAN` | "[PRC-25] Riêng Tây Ninh có bốn sư đoàn tràn vào Tân Biên, Bến Cầu, Châu Thành. Đồn biên phòng Xa Mát đã đứt dây hữu tuyến, đang bị ép sát phía nam!" | Mưa rào dâng mạnh + PTT tĩnh |
| `cue_m01_o1` | M01 Mở màn T1 (Trên thùng xe tải) | `HUNG-30` | "Mở khóa an toàn súng! Xe sắp dừng ở bìa rừng nam Xa Mát — nhảy xuống là lao ngay vào tuyến hào chữ chi phía trước, không dừng lại giữa lộ!" | Mưa quất mui bạt + DShK nổ đục xa |
| `cue_m01_o2` | M01 Mở màn T1 (Thùng xe dừng) | `NAM-32` | "Quân, đừng căng quá! Cứ giữ thấp đầu sau bờ bao cát, để tôi với khẩu RPD lo cánh trái cho!" | Phanh xe + lội bùn đỏ + vạch đường 12.7mm |
| `cue_m01_s1a` | Phân khu 1 — Vào hào (`cp_ch01_01`) | `HUNG-30` | "Báo động toàn chốt! Địch vượt biên tập kích trong màn mưa đêm! Bám chặt tuyến bao cát phía nam, không để chúng chọc thủng trục đường 22B!" | PTT `0.12s` + nhạc đã tắt `0%` |
| `cue_m01_s1b` | Phân khu 1 — Đợt xung phong giữa | `QUAN-31` | "Mưa dày quá anh Hùng ơi, phía trái có chớp lửa trung liên! Bóng áo đen đang bò sát hàng cỏ tranh!" | Tiếng mưa + đạn rít near-miss |
| `cue_m01_s1c` | Phân khu 1 — Hoàn tất Phân khu 1 | `HUNG-30` | "Đợt xung phong đầu gãy rồi! Chúng rút lên xóm nhà sàn Tân Lập phía trước — tiến bám hai bên rãnh đường, coi chừng địch phục trong nhà sàn!" | PTT `0.12s` |
| `cue_m01_s2a` | Phân khu 2 — Tiến vào xóm nhà sàn | `DUNG-33` | "Nhà sàn bên đông đang bốc cháy rồi... Dân làng vừa chạy khỏi đây không lâu. Nghiêng góc kiểm tra từng ô cửa sổ trước khi băng qua lộ!" | Tiếng gỗ cháy xa + mưa trên mái tôn |
| `cue_m01_s2b` | Phân khu 2 — Breather 1 (`cp_ch01_02`) | `NAM-32` | "Sạch xóm nhà sàn rồi! Nạp đầy băng đạn ở thùng tiếp tế bên hiên đi Quân. Phía đông nam kìa — bóng Núi Bà Đen vẫn còn rõ sau màn mây..." | Gió mưa lùa qua vách gỗ |
| `cue_m01_s2c` | Phân khu 2 — Chuẩn bị sang Phân khu 3 | `HUNG-30` | "Trinh sát báo phía trước là ngã ba cổng chốt: địch đã chiếm tháp canh gỗ cánh phải và dựng ổ đại liên 12 ly 7 cánh trái khóa cứng mặt đường 22B!" | PTT `0.12s` + loạt 12.7mm xa |
| `cue_m01_s3a` | Phân khu 3 — Chạm hỏa lực DShK | `HUNG-30` | "Nằm rạp xuống! Tuyệt đối không chạy thẳng giữa đường! Luồn qua nhà sàn cánh trái, ném lựu đạn khói che mắt xạ thủ 12 ly 7!" | Tiếng DShK quét ván gỗ & bùn |
| `cue_m01_s3b` | Phân khu 3 — Phát hiện thùng xăng/B41 | `DUNG-33` | "QUAN-31! Dưới chân tháp canh gỗ có thùng nhiên liệu! Hoặc bắn nổ thùng xăng, hoặc dùng B41 quật đổ thẳng tháp canh xuống đi!" | PTT `0.12s` |
| `cue_m01_s3c` | Phân khu 3 — Setpiece tháp canh sập | `NAM-32` | "Tháp canh đổ sập rồi! Lửa soi rõ cả đám chúng đang tháo chạy qua barie! Tranh thủ khói lửa còn mù, vượt cổng chốt đánh thẳng vào nội đồn!" | Gỗ đổ rầm + tiếng lửa bùng `3.5s` |
| `cue_m01_s4a` | Phân khu 4 — Chạm lô cốt chữ A | `HUNG-30` | "Cẩn thận lô cốt gỗ đất chữ A án ngữ ngay khúc cua! Đạn súng trường không xuyên nổi gỗ dầu — vòng ra cửa sau ném lựu đạn F1 hoặc gọi B41!" | Tiếng đạn găm gỗ + mưa lộp độp |
| `cue_m01_s4b` | Phân khu 4 — Cảnh báo B40 địch | `QUAN-31` | "Phát hiện lính B40 địch sau góc nhà sàn cánh phải! Tôi đã đánh dấu tọa độ, ghìm đầu nó lại!" | Tiếng phóng B40 rít gió |
| `cue_m01_s4c` | Phân khu 4 — Breather 2 (`cp_ch01_04`) | `XA MÁT` | "[PRC-25] ...Còn ai nghe thấy không?! Đây là chốt cột cờ Xa Mát! Chúng tôi chỉ còn vài người, có đồng chí bị thương nặng sau bờ bao cát, địch đang ép vào sân cờ!" | Sóng PRC-25 rè chập chờn mạnh |
| `cue_m01_s5a` | Phân khu 5 — Xung phong sân Cột cờ | `HUNG-30` | "Giữ vững nhé đồng chí! Tiểu đội 3 tới ngay đây! Quét sạch quân địch trên sân cột cờ để DUNG-33 lao lên cứu thương!" | PTT `0.12s` |
| `cue_m01_s5b` | Phân khu 5B — Phòng thủ 60s (`cp_ch01_05`) | `DUNG-33` | "Tôi tiếp cận được thương binh biên phòng dưới chân cột cờ rồi! Cho tôi sáu mươi giây cầm máu — anh em bám lô cốt phía bắc chặn đợt phản kích của chúng!" | Tiếng xé băng vải + tiếng hô địch xa |
| `cue_m01_s5c` | Phân khu 5 — Phá vỡ đợt phản kích | `HUNG-30` | "Địch rút qua đường biên rồi! Chốt Xa Mát đã trở về tay ta! QUAN-31 cảnh giới hướng bắc, báo về Trung đoàn: cửa khẩu Tân Biên vẫn đứng vững!" | PTT `0.12s` + tiếng mưa ngớt dần |
| `cue_m01_end` | M01 Kết màn T1 (`00:32` — Rạng đông) | `TRỰC BAN` | "[PRC-25] Trung đoàn đã nhận tin giữ được Xa Mát... Nhưng toàn tỉnh Tây Ninh đêm qua chịu tổn thất rất nặng: 471 ngôi nhà bị đốt cháy, gần 800 đồng bào thương vong và mất tích. Toàn tuyến chuyển trạng thái chiến đấu dài ngày." | Sóng tĩnh PRC-25 + gió sớm + nhạc kết trầm |

---

## 6. DANH MỤC ĐẶT HÀNG TÀI SẢN CHO WAVE 1 & BẢNG KÝ DUYỆT GATE 1

### 6.1 Đặt Hàng `art-blender-lead` (Chuẩn PBR Anti-Toy, `metallicRoughness` PNG Lossless, `alphaMode = "MASK"`, Target `< 280` Draw Calls)
- **Tài sản tái sử dụng 100% từ Base (`0` công làm mới):** `indochina_stilt_house_enterable.glb` (4 cái), `indochina_bunker_aframe_enterable.glb` (2 cái), `bunker_log.glb` / `breached`, `watchtower_wood.glb`, `dshk_nest.glb`, `sandbag_wall_intact.glb` / `breached`, `fuel_barrel.glb`, `brick_wall_breached.glb`, `barbed_wire.glb`, `artillery_crater.glb`, `crate_ammo.glb`, `stilt_house.glb`, `tree_dipterocarp.glb`, `bamboo_cluster.glb`, `fern_grass_clump.glb`, `soldier_vn_body.glb`, `enemy_kr_body.glb`, `fp_arms.glb`.
- **Danh mục đặt hàng mới siêu gọn cho Vertical Slice (`assets/packs/pack_ch01_xa_mat/` + prop cốt truyện dùng chung):**

| STT | Mã Tài Sản | Đặc Tả Kỹ Thuật & Ngân Sách | Mục Đích Sử Dụng |
| :---: | :--- | :--- | :--- |
| **A1** | `flagpole_xamat_1977.glb` | Cột cờ thép/gỗ trên bệ xi-măng sứt mẻ + lá cờ vải thủng mảnh đạn (`alphaMode=MASK`), `<= 1,800` tris, `<= 2` mat | Mục tiêu biểu tượng Phân khu 5 & Kết màn T1 |
| **A2** | `border_gate_1977.glb` | Chốt gác gỗ/vôi đơn sơ + thanh barie sọc đỏ-trắng + bảng gỗ kẻ tay *"CHỐT BIÊN PHÒNG XA MÁT — ĐƯỜNG 22B"*, `<= 2,500` tris, `<= 2` mat | Thay thế `pagoda_gate.glb` tại nút thắt Phân khu 3/4 |
| **A3** | `border_milestone_1977.glb` | Cột mốc biên giới 1970s phủ rêu + cọc cây số *"22B"*, `<= 900` tris, `1` mat | Kể chuyện thực địa Phân khu 1 & 5 |
| **A4** | `truck_cargo_1977_static.glb` | Xe tải quân sự mui bạt 1970s (đèn pha che khe hẹp, mở bạt sau ngồi được trong thùng), tĩnh không vật lý xe, `<= 4,500` tris, `<= 3` mat | Mở màn T1 Semi-Free Look Phân khu 1 |
| **A5** | `xamat_microprops_atlas.glb` | Bộ 7 vật phẩm kể chuyện 1977 (thùng đạn stenciled, đèn bão, võng bạt, nón lá/dép lốp, ghế gác, cọc dây điện thoại đứt, chòi tre) chung **1 texture atlas `1024px`** (`1` DC / phân khu) | Environmental Storytelling toàn 5 phân khu |
| **A6** | `prop_medic_notebook.glb` | Cuốn sổ tay quân y bọc ni-lông nhăn trong mờ + bút chì cụt, `<= 600` tris, `<= 2` mat (tái sử dụng xuyên suốt Giai đoạn 1–5) | Cận cảnh tay `DUNG-33` Kết màn M01 (và M03/GĐ4–5) |
| **A7** | `4` Clip diễn xuất nhân vật | `sit_truck_ride`, `radio_check`, `treat_wounded_kneel`, `write_notebook` (gắn chuẩn bộ xương `53` xương `soldier_vn_body.glb`) | Diễn xuất Tầng 1 của `HUNG-30`, `NAM-32`, `DUNG-33` & chiến sĩ biên phòng |
| **A8** | `6` Tấm tranh Parallax 2D | `3` tấm Prologue (`1975–1977`) + `3` tấm M01 (`m01_plate_01..03`), `1920x1080` đơn sắc/nâu đỏ tách lớp chiều sâu, JPEG không ICC `~1 MB`/tấm | Phim mở màn Tầng 2 (`MotionBriefingPlayer`) |

### 6.2 Đặt Hàng `eng-ai-world`
1. **Địa hình DEM + S-Curve 22B:** Dựng nền cao độ `240m x 620m` theo hồ sơ Copernicus 30m DEM quanh `11.57 N, 105.87 E` (`Y = -1.20m..+3.40m`), thu hẹp Đường `22B` về **`7.5–8.5m`** uốn S-Curve theo bảng Mục 4.2 kèm hào chữ chi đào tay thật ở Phân khu 1 & 4.
2. **Sửa mốc chân trời Núi Bà Đen (`LevelBuilder.gd`):** Nâng bán kính `HorizonMountainRing` lên `480–540m`, dời chính xác khối Núi Bà Đen về **`ang = 2.155 rad` (`123.44 deg` SE)** với đỉnh cao thị giác `1.9–2.2 deg`, san phẳng đường chân trời Bắc/Tây (`<= 6m`), giữ đúng `1` Draw Call.
3. **Tích hợp `SectorDirector` & Occlusion Culling:** Chia 5 phân khu, đặt `4` khối `OccluderInstance3D` tại `Z = -22, -132, -244, -348`, khóa cứng trần **`10–14` địch đồng thời**, tự động thu hồi xác/vỏ đạn/mảnh vỡ ở phân khu cách `>= 2` phân khu phía sau, và phân vùng `MultiMeshInstance3D` tán rừng theo phân khu để giữ Live Draw Calls `< 280`.
4. **Hiệu ứng ánh sáng kịch bản:** Gắn đèn lửa `3.5s` (`2300K`, bán kính `38m`, `0` pháo sáng dù) vào sự kiện `sp_ch01_tower_collapse` và hàm nội suy ánh sáng bình minh `12s` (`04:50 ICT`) + giảm mật độ mưa `100% -> 28%` cho Kết màn Tầng 1.

### 6.3 Đặt Hàng `eng-ux-av`
1. **Phim Tầng 2 (`MotionBriefingPlayer.gd`):** Bản đồ Đông Dương hoạt hình `VectorIconDrawer`, hiệu ứng chữ máy đánh chữ telemetry, Ken Burns 2.5D Parallax cho `6` tấm tranh, lớp hạt phim `35mm` & mưa 2D, bảo đảm nhạc briefing tự hạ về **`0%` (`-80 dB`)** trước khi vào trận.
2. **Phim Tầng 1 (`CinematicSequencer.gd`) & Phụ Đề Mã Màu:** Hỗ trợ thanh letterbox `2.39:1`, camera Semi-Free Look `+-30 deg` trên thùng xe tải, nút **Hold-to-Skip**, và thanh phụ đề mã màu 5 nhân vật theo Bảng 5.6 đặt chuẩn vùng an toàn `iPhone 19.5:9` (không đè lên nút cảm ứng hay vùng Xung Kích).
3. **Âm thanh thực hiện trường (6 Bus `pack_audio_hq` mở rộng — `0` TTS):** Bổ sung lớp âm mưa rơi trên mui bạt xe tải, mưa gõ mái tôn/lá nhà sàn, tiếng kẻng báo động doanh trại, tiếng telex/sóng PRC-25 rè chập chờn cho Đồn Xa Mát, và nhạc cắt cảnh ấm trầm (ngắt sạch `0%` khi thực chiến).

### 6.4 Đặt Hàng `eng-gameplay`
1. **Chuyển giao liền mạch Cắt cảnh -> Thực chiến:** Khóa nhẹ input di chuyển trong `35s` Mở màn Tầng 1 (vẫn giữ xoay đầu `+-30 deg`), trả quyền điều khiển `PlayerController` tức thì khi nhảy xuống hào Phân khu 1 (bảo toàn 100% bất biến Stage A: `ADS-Gated Fire`, `4.5 m/s` sprint, `0` rung máy, `0` Auto-Fire).
2. **Kịch bản bảo vệ `DUNG-33` ở Phân khu 5B:** Lập trình trạng thái `DUNG-33` chạy lên chân cột cờ thực hiện hoạt ảnh băng bó `60s` cho NPC chiến sĩ biên phòng bị thương, kết hợp bộ đếm thời gian tử thủ và luồng lưu **5 Checkpoint (`cp_ch01_01..05`)** vào `user://cttn77_checkpoint.json`.
3. **Đồng bộ dữ liệu JSON:** Phối hợp `ld-historian` mở rộng schema `ch01_xa_mat_1977.json` (hỗ trợ `sectors[]`, `checkpoints[]`, `cinematics{}`) mà vẫn tương thích ngược an toàn với các màn chưa nâng cấp.

---

### 6.5 BẢNG KÝ DUYỆT GATE 1 CỦA FOUNDER (FOUNDER SIGN-OFF CHECKLIST)

| Hạng Mục Kiểm Định Gate 1 (`ADR-0009`) | Tiêu Chuẩn Đã Khóa Trong Hồ Sơ | Trạng Thái |
| :--- | :--- | :---: |
| **1. Địa lý vệ tinh & phương vị Núi Bà Đen** | `11.57 N, 105.87 E`, cao độ `20–34m`, Núi Bà Đen chuẩn **`123.44 deg` SE** (`39.72 km`, xóa núi giả phía Bắc/Tây) | `[x] Da duyet (Founder 2026-12-18)` |
| **2. Bộ lọc lùi thời đại 1977** | Xóa cửa khẩu bê tông 2025, xóa `pagoda_gate.glb`, thu Đường `22B` về `7.5–8.5m` đá dăm/bùn đỏ, thay bằng barie chốt 1977 | `[x] Da duyet (Founder 2026-12-18)` |
| **3. Khí hậu, ánh trăng & 0 Pháo sáng** | Mưa gió mùa Tây Nam + trăng gần tròn `~88%` (`24–25/09/1977`), sáng dễ nhìn chuẩn OLED `v3.10.5` tới `65m`, `0` pháo sáng dù | `[x] Da duyet (Founder 2026-12-18)` |
| **4. Quy hoạch 5 Phân khu 20 phút** | Hành lang S-Curve `~555m`, `4` Occluder, `6` công trình vào được, `5` Checkpoint, trần `10–14` địch đồng thời | `[x] Da duyet (Founder 2026-12-18)` |
| **5. Phim 2 Tầng lai & 0 TTS / 0 Nhạc trận** | Cầu nối Prologue `ch00`, Mở màn T2 (`45s`) + T1 thùng xe tải (`35s`), Setpiece lửa `3.5s`, Kết màn tay & sổ quân y (`40s`), phụ đề mã màu | `[x] Da duyet (Founder 2026-12-18)` |
| **6. Danh mục đặt hàng Wave 1 tinh gọn** | Tái sử dụng 100% khung cốt lõi `v3.9–v3.10.5`, chỉ sản xuất mới `6` GLB + `4` clip + `6` tranh Parallax, giữ `< 280` Draw Calls | `[x] Da duyet (Founder 2026-12-18)` |

> **Xác nhận mở khóa Wave 0 / Wave 1 3D/DEM (`v4.0.0`):** Founder đã ký duyệt Gate 1 cho hồ sơ này ngày `2026-12-18`. Executive Producer chính thức mở khóa Wave 0 Core & Wave 1 sản xuất cho `pack_ch01_xa_mat.pck`, tiếp tục thẩm định trực quan trên Live Forward Mobile Vulkan ở **Gate 2 (`ADR-0008`)** trước khi đóng gói `.pck`.
