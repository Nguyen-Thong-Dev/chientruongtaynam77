# GIAI ĐOẠN 2 (23/12/1978 – 05/1979): TỔNG PHẢN CÔNG THẦN TỐC, GIẢI PHÓNG PHNÔM PÊNH & TRUY QUÉT TÂY NAM

> **Tài liệu Thiết kế Cốt truyện AAA (Narrative Bible — Phase 2 of 5)**
> **Dự án:** *Chiến Trường Tây Nam 77-79: Tiểu Đội Xung Kích* (`C:\ChienTruongTayNam77_FPS`)
> **Bộ phận phụ trách:** Department 1 (`ld-historian` — Senior Narrative Designer & Historical Military Consultant)
> **Nền tảng mục tiêu:** Godot Engine `4.7.2` (Forward Mobile / iOS Metal, Pure MilSim Realism, Zero Parachute Flares)

---

## 1. Hồ Sơ Tổng Quan Giai Đoạn 2

| Hạng Mục | Chi Tiết Thiết Kế |
| :--- | :--- |
| **Mốc thời gian** | **23/12/1978 – 05/1979** (từ đêm sau trận giữ đầu cầu Bến Sỏi đến khi thành lập 4 Mặt trận bình định sau trận Leach) |
| **Vị trí trong 5 Giai đoạn** | **Hồi II — Phản Công & Giải Phóng:** Bước chuyển vĩ đại từ thế phòng ngự đẫm máu bảo vệ biên giới (Giai đoạn 1) sang chiến dịch tổng tiến công hiệp đồng binh chủng thần tốc, đánh sập chế độ diệt chủng Pol Pot, rồi đối diện thực tế nghiệt ngã của truy quét rừng sâu trước khi bước vào cuộc chiến biên giới dài hơi (Giai đoạn 3) |
| **Chủ đề cảm xúc cốt lõi** | **Khí thế sấm sét đi cùng cái giá bằng xương máu — Tình đồng đội xuyên biên giới — Sự trưởng thành khắc nghiệt của người cầm súng** |
| **Phạm vi địa lý** | Tỉnh lộ 13 Tây Ninh (Năm Căn, Hòa Hội) -> Svay Rieng & Cầu Don So -> Bến phà Neak Luong (sông Mê Kông) -> Thủ đô Phnôm Pênh -> Duyên hải chân núi Bokor, Kampot, quân cảng Ream & Kampong Som -> Quốc lộ 4 Kampong Speu -> Rừng núi Amleang, Tasanh & thung lũng Phnum Kravanh (Leach) |
| **Số màn chơi chính** | **4 Màn chơi chính:** Màn 05 (`pack_ch06_neak_loeung`), Màn 06 (`ch05_phnom_penh_1979`), Màn 07 (`pack_ch08_phu_quoc`), Màn 08 (`pack_ch09_leach_1979`) |
| **Đội hình Tiểu đội 3** | `QUAN-31` (Player), `HUNG-30` (Tiểu đội trưởng đến cuối Màn 08), `NAM-32` (RPD), `DUNG-33` (Công binh/Quân y), và **`SOKHA`** (chiến sĩ UFNSK Campuchia — gia nhập từ Màn 06) |
| **Cầu nối từ Giai đoạn 1** | Tiếp nối trực tiếp cảnh kết tối **22/12/1978** bên cầu phao Bến Sỏi (sông Vàm Cỏ Đông): sau khi chặn đứng 3 trong 19 sư đoàn Khmer Đỏ, Tiểu đội 3 lau súng dưới ánh đèn dầu hầm chữ A, nhận lệnh phối thuộc mũi xung kích Quân đoàn 4 chuẩn bị xuất kích rạng sáng 23/12/1978 |
| **Cầu nối sang Giai đoạn 3** | Tháng **05/1979**, sau khi `HUNG-30` bị thương nặng ở Leach và chuyển về tuyến sau, Trung sĩ `QUAN-31` lần đầu mang trọng trách Tiểu đội trưởng dẫn anh em bước vào đội hình **Mặt trận 479**, hành quân ngược lên hướng Tây Bắc sát biên giới Thái Lan |

### Tông điệu kể chuyện (Narrative Voice)
Giai đoạn 2 không được viết như một cuộc diễu hành chiến thắng dễ dàng. Phim trường cảm xúc được xây dựng theo độ tương phản mạnh mẽ kiểu *Battlefield 1* và *Call of Duty: World at War*:
- **Nửa đầu (Màn 05 – Màn 06):** Sức mạnh áp đảo của chiến tranh hiệp đồng binh chủng (xe tăng T-54, thiết giáp M113, pháo 105mm/155mm, không quân Đoàn 901, công binh vượt sông) đập tan tuyến biên giới và giải phóng Phnôm Pênh chỉ trong hai tuần — nhưng ngay giữa thành phố vừa giải phóng, người lính đối diện một thủ đô bỏ trống rợn người, cỏ mọc ngập đường nhựa, những thường dân Khmer tiều tụy kẹt lại sau hơn ba năm diệt chủng.
- **Nửa sau (Màn 07 – Màn 08):** Men say chiến thắng tan rất nhanh khi tàn quân Khmer Đỏ không chịu tan rã hoàn toàn mà co cụm phản công ở Kampong Som, Kampong Speu rồi rút sâu vào rừng núi Amleang – Leach dùng mìn, bắn tỉa và đốt rừng. Cùng lúc đó, tin chiến sự biên giới phía Bắc nổ ra tháng 02/1979, Quân đoàn 2 rồi Quân đoàn 3 phải rút về bảo vệ Hà Nội và miền Bắc, Tư lệnh Quân đoàn 3 — Thiếu tướng Nguyễn Kim Tuấn — hy sinh ngày 17/03/1979, và chính người anh cả `HUNG-30` gục xuống dưới mưa đạn cối ngay trong trận lớn cuối cùng ở Leach. Giai đoạn 2 khép lại bằng một thắng lợi quân sự vang dội nhưng trĩu nặng trách nhiệm: đánh sập Pol Pot mới chỉ là khởi đầu của hành trình hồi sinh Campuchia.

---

## 2. Bối Cảnh Lịch Sử Chuẩn Hóa (Đối Chiếu Wikipedia)

> **Nguyên tắc biên soạn:** Toàn bộ mốc thời gian, phiên hiệu đơn vị, quân số, khí tài, tổn thất và sự kiện ngoại giao trong mục này đối chiếu trực tiếp với nguồn tư liệu Wikipedia *Chiến tranh biên giới Việt Nam – Campuchia* và *Xung đột Thái Lan – Việt Nam (1979–1989)*.

### 2.1 Tương Quan Lực Lượng Hai Bên (Tháng 12/1978 – 01/1979)

| Lực Lượng | Chỉ Huy & Biên Chế Chủ Lực (Theo Tư Liệu Lịch Sử) | Hướng Tiến Công / Nhiệm Vụ Chính |
| :--- | :--- | :--- |
| **Bộ Chỉ huy Chiến dịch Việt Nam** | **Trung tướng Lê Trọng Tấn** trực tiếp chỉ huy. Tổng lực lượng ước tính **250.000 quân** (18 sư đoàn bộ binh, nhiều trung/lữ đoàn binh chủng), **600 tăng thiết giáp**, **> 400 pháo cỡ lớn**, **139 máy bay**, **10.000 xe ô tô**; có thanh niên xung phong Nam Bộ tải đạn/tản thương và tái sử dụng một số khí tài Mỹ thu được (M113, A-37, UH-1) | Tổ chức tổng phản công đồng loạt trên toàn tuyến từ Đông Bắc xuống Tây Nam, chia cắt và tiêu diệt các sư đoàn chủ lực Khmer Đỏ, giải phóng Phnôm Pênh và các tỉnh lỵ |
| **Quân khu 5** | **Thiếu tướng Đoàn Khuê**: Sư đoàn 307, Sư đoàn 309, Lữ đoàn đặc công 198 | Từ căn cứ Ou Ya Dav (Ratanakiri) theo QL78, QL64, QL62 vượt sông Srepok & Mê Kông đánh chiếm Ratanakiri, bắc Mondolkiri, Stung Treng (03/01) tiến sang Tây Bắc |
| **Quân khu 7** | **Trung tướng Lê Đức Anh**: Sư đoàn 5, 302, 303, Trung đoàn đặc công 117, tăng cường Lữ đoàn 12 thiết giáp (QĐ3), Trung đoàn 262 pháo binh, Trung đoàn 26 thiết giáp, Trung đoàn công binh 25 (Tiểu đoàn 739, 278, 98, 741), trung đoàn địa phương Tây Ninh/Long An/Sông Bé & 3 tiểu đoàn UFNSK | Từ bắc Tây Ninh và Snuol theo QL13/QL7 đánh chiếm Kratié (29/12), Chhloung (04/01), vượt Mê Kông ở Sambour vu hồi Kampong Cham -> Kampong Thom -> Siem Reap -> Battambang |
| **Quân đoàn 3** | **Thiếu tướng Nguyễn Kim Tuấn**: Sư đoàn 10, 31, 320, bổ sung Sư đoàn 302 | Từ Tây Ninh phá vỡ tuyến Kampong Cham, chiếm Prey Veng, vượt sông Mê Kông chiếm thị trấn Kampong Cham (06/01), tạo gọng kìm phía Bắc đánh vào Phnôm Pênh rồi truy kích thần tốc Siem Reap, Sisophon, Battambang |
| **Quân đoàn 4** *(Hướng chính Tiểu đội 3)* | **Thiếu tướng Hoàng Cầm**: Sư đoàn 7, 9, 341, bổ sung Sư đoàn 2 (QK5), Lữ đoàn 22 thiết giáp, Lữ đoàn 24 pháo binh, Lữ đoàn 25 công binh và 3 tiểu đoàn Khmer UFNSK | Từ tây/tây nam Tây Ninh tái chiếm tỉnh lộ 13 (Năm Căn, Hòa Hội), theo QL1 qua Svay Rieng đột phá cầu Don So, vượt phà Neak Luong tạo gọng kìm chủ công phía Đông Nam giải phóng Phnôm Pênh |
| **Quân đoàn 2 & Quân khu 9** | **QĐ2 (Thiếu tướng Nguyễn Hữu An — Tư lệnh, Thiếu tướng Lê Linh — Chính ủy):** Sư đoàn 304 (dự bị đánh Phnôm Pênh, sau giải vây Bokor/Sihanoukville), 325, Trung đoàn 8, Lữ đoàn công binh 219, Lữ đoàn xe tăng 203. **QK9 (Thiếu tướng Nguyễn Chánh):** Sư đoàn 4, 330, 339 | Giải tỏa bờ tây kênh Vĩnh Tế (31/12–01/01), chia hai mũi: QL2 qua Takéo lên Phnôm Pênh và hướng duyên hải qua Tuk Meas/Chhuk/Kampong Trach chiếm Kampot, Ream, Kampong Som |
| **Hải quân Đánh bộ & Không quân** | **Lữ đoàn HQĐB 126 & 101** (từ Phú Quốc, 2 phân đội Hải quân gồm tàu tuần tiễu lớn của Mỹ, 2 tàu khu trục Petya của Liên Xô, pháo 130mm mũi đảo Phú Quốc); **Đoàn 901 Không quân** (Sư đoàn KQ 372: F-5, A-37, UH-1, Mi-24, C-130, C-119, C-47 và 1 phân đội MiG-21 Trung đoàn 921) | Đặc công (87 người) và HQĐB đổ bộ chân núi Bokor (06–07/01) đánh chiếm duyên hải, xóa sổ hải quân Khmer Đỏ; Không quân đánh sân bay T-28, chi viện mặt trận và đổ bộ |
| **Mặt trận UFNSK (Campuchia)** | Theo phía Việt Nam có 10.000–15.000 quân; theo phân tích viên quốc tế khoảng vài trăm quân trực tiếp chiến đấu, đại bộ phận làm công tác liên lạc, hậu cần, phiên dịch, vận động quần chúng | Phối hợp dẫn đường, dịch thuật, kêu gọi tan rã, tiếp quản vùng giải phóng và thành lập chính quyền mới |
| **Lực lượng Khmer Đỏ (Campuchia Dân Chủ)** | Phía VN ước tính 23 sư đoàn (Steven Heder ước tính ~15 sư đoàn), quân số mỗi sư đoàn còn 3.000–5.000 người do hao tổn trước đó (các sư đoàn nổi bật: 164, 170, 290, 310, 450, 703, 801, 902, cùng 221, 230, 260, 304, 340, 603...). Trang bị tốt bằng vũ khí Trung Quốc, có xe tăng, pháo 105/122/155mm, máy bay T-28 và 1 phân đội MiG-19 (không có phi công nên bị thu giữ tại Phnôm Pênh); các sư đoàn hải quân/không quân/TQLC phần lớn đánh như bộ binh | Ban đầu cố thủ tuyến biên giới và các trục QL1/7/2 bằng đánh quy ước; sau khi tuyến biên giới tan vỡ nhanh chóng thì tháo chạy về tây bắc và rừng núi tây nam chuyển sang du kích, gài mìn, đốt rừng |

### 2.2 Bảng Mốc Thời Gian Lịch Sử Chính Xác (23/12/1978 – 05/1979)

| Thời Gian | Địa Điểm / Mặt Trận | Diễn Biến Lịch Sử Thực Tế (Đối Chiếu Wikipedia) |
| :--- | :--- | :--- |
| **23/12/1978** | Toàn tuyến biên giới Tây Nam (tỉnh lộ 13 Tây Ninh) | Với 80.000 quân tăng viện bước đầu, QĐNDVN mở phản công trên toàn mặt trận. Sư đoàn 2 cùng trung đoàn chủ lực Tây Ninh đánh bật Trung đoàn 23 (Sư đoàn 304 Khmer Đỏ) và Trung đoàn 13 (Sư đoàn 221 Khmer Đỏ) khỏi các vị trí dọc tỉnh lộ 13 |
| **25–29/12/1978** | Đông Bắc Campuchia, Tây Ninh, Kênh Vĩnh Tế | Ngày 25/12 mở cuộc tổng tiến công trên toàn mặt trận. QĐ4 đánh bật địch khỏi Năm Căn, Hòa Hội; địch rút về Svay Rieng/cầu Don So. QK5 tiến dọc đường 19 quét Ratanakiri. QK7 (Sư đoàn 5 & 303) kịch chiến giành Kratié ngày 29/12 (hai tiểu đoàn 1 và 2 Trung đoàn 316 Sư đoàn 303 chịu tổn thất nặng vì bị tập kích bất ngờ). Ngày 28/12, Khmer Đỏ đánh lấn chiếm một vùng bờ tây kênh Vĩnh Tế gây khó khăn cho đầu cầu QĐ2/QK9 |
| **31/12/1978 – 03/01/1979** | Kampong Cham, Kênh Vĩnh Tế, Svay Rieng (Cầu Don So), Stung Treng | Ngày 31/12: QĐ3 đánh tan 5 sư đoàn Khmer Đỏ dọc biên giới Kampong Cham, sáng 01/01 chiếm sở chỉ huy địch, 03/01 Sư đoàn 320 tới bờ đông phà Kampong Cham và đánh chiếm Prey Veng. Cùng ngày 31/12: Sư đoàn 4 (QK9) + Trung đoàn 9 (Sư đoàn 304) sau 24 giờ đẩy lui địch khỏi kênh Vĩnh Tế; chiều 01/01 Lữ đoàn 219 bắc cầu phao, Sư đoàn 304 & Lữ đoàn 203 tiến vào Campuchia. Tại cầu Don So: sau 2 ngày tiến công chịu tổn thất với 15 tăng/thiết giáp, đêm 01/01 Tướng Hoàng Cầm tung toàn bộ dự bị Sư đoàn 7, chọc thủng tuyến Svay Rieng ngày 02/01 và chiếm cầu Don So chiều 03/01. QK5 chiếm thị xã Stung Treng ngày 03/01 |
| **04–06/01/1979** | Chhloung, Neak Luong, Kampong Cham, Mimot, Duyên hải Phú Quốc | Ngày 04/01: Sư đoàn 302 & 303 chiếm Chhloung (làm chủ toàn bộ đông sông Mê Kông); ngày 05/01 Sư đoàn 7 tới Neak Luong. Tại Mimot (05/01): 66 đại biểu Campuchia họp tái lập Đảng Nhân dân Cách mạng Campuchia (Pen Sovann làm Chủ tịch; thường vụ có Hun Sen, Bou Thang, Chan Kiri, Heng Samrin, Chia Soth). Đêm 05 – sáng 06/01: QĐ3 tung hỏa lực áp đảo & màn khói vượt sông Mê Kông chiếm thị trấn Kampong Cham (08:30), 120 xe quân sự Trung đoàn 28 Sư đoàn 10 thần tốc tới sông Tonlé Sap. Đêm 06/01: Sư đoàn 7 + 1 tiểu đoàn UFNSK chiếm bờ đông Neak Luong; Trung đoàn 113 & 14 đổ bộ cách phà 2 km về phía nam chiếm bờ tây. Sẩm tối 06/01: 87 đặc công hải quân đổ bộ chiếm pháo bờ biển Khmer Đỏ, pháo 130mm Phú Quốc khai hỏa, nổ ra hải chiến Ream |
| **07–08/01/1979** | **Phnôm Pênh**, Kampong Chhnang, Chân núi Bokor | **07/01/1979:** Toàn bộ QĐ4 vượt phà Neak Luong cùng cánh bắc QĐ3 giải phóng thủ đô Phnôm Pênh gần như bỏ trống (Pol Pot, Nuon Chea, Khieu Samphan chạy Jeep về Pursat; Ieng Sary đi tàu hỏa về Battambang; Son Sen chạy về hướng đông; ~40.000 dân và lính Khmer Đỏ bị bỏ mặc). Chiếm sân bay Kampong Chhnang thu 10 A-37, 3 C-123K, 6 C-47, 3 Alouette III, một số T-28 cùng hàng trăm xe tăng/bọc thép. Tối 07/01: Lữ đoàn HQĐB 126 đổ bộ chân núi Bokor; 1 tiểu đoàn nóng vội tiến sớm với 12 xe tăng/bọc thép bị bao vây thiệt hại gần hết. **08/01/1979:** Đài Phnôm Pênh tuyên bố giải phóng; thành lập **Hội đồng Nhân dân Cách mạng Campuchia** do Heng Samrin làm Chủ tịch |
| **08–17/01/1979** | Siem Reap, Sisophon, Battambang, Kampot, Ream, Kampong Som, Koh Kong | Ngày 08–10/01: Trung đoàn 66 (Sư đoàn 10, QĐ3) dùng 36 xe tải chạy 100 km trong 2 giờ, chạm trán đêm diệt/thu gọn đoàn 23 xe tải địch tự nhập nhầm vào đội hình, sáng 10/01 giải phóng Siem Reap; ngày 11/01 Trung đoàn 24 chiếm Sisophon; ngày 12/01 chiếm Battambang. Ngày 09/01: Trung đoàn 66 (Sư đoàn 304) giải vây HQĐB, đánh chiếm các cao điểm rồi hạ Sư đoàn 230 địch chiếm Kampot; Trung đoàn 9 + Lữ đoàn 203 cùng pháo hải quân chiếm quân cảng Ream & cảng Kampong Som (địch phản công chiếm lại ngày 14/01, VN tái chiếm ngày 15/01). Ngày 16/01: tiêu diệt gần hết số tàu phóng lôi Khmer Đỏ còn lại trên vịnh Thái Lan. Ngày 17/01: giải phóng thị xã cuối cùng **Koh Kong** |
| **11–12/01/1979** | Hội đồng Bảo an Liên Hợp Quốc & Ngoại giao khu vực | Đại sứ Việt Nam Hà Văn Lâu thông báo HĐBA theo Điều 51 Hiến chương LHQ (tự vệ chính đáng & chấm dứt tội ác diệt chủng). Ngày 12/01, Hoàng tử Sihanouk đề nghị nghị quyết đòi VN rút quân nhưng Liên Xô và Tiệp Khắc bác bỏ. Khoảng 10 ngày sau 08/01, Hội đồng Cách mạng Campuchia ký hiệp ước hợp thức hóa sự hiện diện của quân đội VN. Sau đó Đặng Tiểu Bình cử Cảnh Biểu và Hàn Niệm Long gặp Thủ tướng Thái Kriangsak tại Utapao mở tuyến tiếp tế qua đất Thái; Mỹ chuyển 11,3 triệu USD đạn dược tồn kho và tăng bán vũ khí cho Thái từ 30 lên 50 triệu USD/năm |
| **21/01 – 07/02/1979** | Thị xã Kampong Speu (Quốc lộ 4) | Tàn quân Sư đoàn 703, 340, 221 Khmer Đỏ từ Svay Rieng chạy về tập hợp phản công thị xã do Trung đoàn 10 (Sư đoàn 339) đóng giữ. QĐ4 tăng cường Sư đoàn 341. Sau 18 ngày chiến đấu dữ dội, VN chịu tổn thất nặng nhưng giữ vững Kampong Speu và mạch máu QL4; 3 sư đoàn địch tan rã |
| **02/1979 – 03/1979** | Biên giới phía Bắc Việt Nam, Amleang, Battambang, Tasanh | Chiến tranh biên giới Việt–Trung bùng nổ tháng 02/1979 -> **Quân đoàn 2** rút gấp về bảo vệ Hà Nội; VN tổng động viên, nâng cấp các trung đoàn Gia Định 1 & 2, Quyết Thắng 1 & 2 thành Sư đoàn 317, 318 sang tăng cường Campuchia. 4 sư đoàn QĐ4 (2, 7, 9, 341) + Sư đoàn 5 (QK7) tiến đánh **Amleang** (cách Phnôm Pênh ~100 km về tây nam); địch bỏ căn cứ nhưng phục kích, bắn tỉa, gài mìn, đốt rừng dữ dội. Ngày 16/03: Liên Xô phủ quyết nghị quyết ASEAN tại HĐBA. **Ngày 17/03/1979:** Thiếu tướng **Nguyễn Kim Tuấn** (Tư lệnh QĐ3) hy sinh do bị phục kích trúng đạn M79 ngày 16/03 trên đường Battambang đi Siem Reap (cách bắc Battambang ~40 km). **Ngày 28/03/1979:** Đánh chiếm mật khu **Tasanh** (nam Pailin), "đại sứ quán" Trung Quốc sơ tán lên núi, thu 3.000 tấn đạn dược |
| **04/1979 – 29/04/1979** | **Căn cứ Leach (Phnum Kravanh)** | Trận đánh quy mô lớn cuối cùng trên đất Campuchia nhằm vào 6 sư đoàn tàn quân Khmer Đỏ (104, 210, 260, 264, 460, 502) có pháo 105mm và thiết giáp cố thủ tại Leach (cách biên giới Thái Lan ~80 km). Hợp vây 4 hướng: Sư đoàn 341 (từ Pursat — Bắc), Sư đoàn 9 (từ Amleang — Đông), QK9 (từ Koh Kong — Nam), Sư đoàn 31 QĐ3 (từ biên giới theo tỉnh lộ 56 — Tây). Sau hơn 1 tháng kịch chiến chịu nhiều thương vong, **ngày 29/04/1979 Sư đoàn 9 chiếm hoàn toàn Leach** |
| **04–05/1979** | Tổ chức lại toàn chiến trường Campuchia | Quân đội Việt Nam chuyển trạng thái sang bình định lãnh thổ: lực lượng ở lại gồm QK5, QK7, QĐ4, QK9 tổ chức thành **4 Mặt trận 579, 779, 479 và 979** (Quân đoàn 3 rút về bảo vệ biên giới phía Bắc vào tháng 06/1979). Khoảng 30.000 tàn quân Khmer Đỏ thoát sang biên giới Thái Lan hoặc lẩn sâu vào rừng bắt đầu cuộc chiến tranh du kích kéo dài |

### 2.3 Số Liệu Kết Quả & Cái Giá Xương Máu Lịch Sử (Theo Wikipedia)
- **Kết quả chiến dịch phản công (23/12/1978 – 17/01/1979):** Tiêu diệt và làm tan rã **18 sư đoàn Khmer Đỏ** (diệt **12.000**, bắt **8.800**, gọi hàng **3.200**, làm tan rã tại chỗ **44.000**); giải phóng trên **4 triệu dân Campuchia**; đập tan bộ máy chế độ diệt chủng từ trung ương đến cơ sở. Sau trận Leach (29/04/1979), Khmer Đỏ mất khoảng **3/4 tổng lực lượng**.
- **Tổn thất của Quân đội Nhân dân Việt Nam:** Tính đến cuối tháng 01/1979 đã có tới **8.000 thương vong**. Riêng **Quân đoàn 4** trong 18 tháng chiến đấu (giữa 1977 đến tháng 01/1979) thực hiện 5 chiến dịch cấp quân đoàn, 13 trận cấp sư đoàn, 68 trận cấp trung đoàn và gần 700 trận cấp tiểu đoàn, chịu **3.446 hy sinh** và **12.464 bị thương**. Riêng **Quân chủng Hải quân** trong chiến dịch Tà Lơn chịu **373 hy sinh**, **661 bị thương** và **65 mất tích**.

---

## 3. Cung Bậc Phát Triển Nhân Vật Tiểu Đội 3 & Đồng Đội

> **Ràng buộc liên tục nhân vật (Master Story Bible):** Chỉ sử dụng đúng 5 nhân vật dưới đây trong toàn bộ Giai đoạn 2; giữ nguyên lộ trình biên chế nhân sự Tiểu đội 3 trước khi tiếp nhận bổ sung tân binh ở giai đoạn tiếp theo.

| Nhân Vật | Trạng Thái Đầu Giai Đoạn (Tối 22/12/1978) | Bước Ngoặt Tâm Lý & Hành Động Trong Giai Đoạn 2 | Trạng Thái Cuối Giai Đoạn (Tháng 05/1979) |
| :--- | :--- | :--- | :--- |
| **`QUAN-31` — Trần Minh Quân (PLAYER)** *(1957, Tây Ninh)* | **Hạ sĩ**, 21 tuổi. Đã tôi luyện qua đêm mưa Xa Mát, rừng Lò Gò, nỗi đau Ba Chúc và trận giữ cầu Bến Sỏi, nhưng vẫn quen chiến đấu dưới sự che chở và mệnh lệnh trực tiếp của anh cả `HUNG-30` | Vượt qua áp lực hỏa lực cực đại ở cầu Don So và đêm đổ bộ Neak Luong; lần đầu nhìn thấy sự trống rỗng ghê rợn của một thủ đô vừa thoát họa diệt chủng ở Phnôm Pênh; học cách phối hợp bộ binh cơ giới ở Bokor – Kampong Speu. Đỉnh điểm tại trận Leach (29/04/1979): khi `HUNG-30` ngã xuống chắn mảnh cối cho mình và mẹ con dân thường Khmer, `QUAN-31` buộc phải tự kéo đàn anh khỏi vùng lửa, dứt khoát tiếp quản quyền chỉ huy gọi cối 82mm đập tan hỏa điểm địch | **Trung sĩ, Tiểu đội trưởng Tiểu đội 3 - Bão Lửa.** Không còn là cậu lính xung kích trẻ chỉ nhìn theo bóng lưng tiểu đội trưởng — nay trên vai anh là sinh mạng của `NAM-32`, `DUNG-33` và lời hứa với `HUNG-30` cùng nhân dân Campuchia khi dẫn tiểu đội lên Mặt trận 479 |
| **`HUNG-30` — Lê Văn Hùng** *(1953, Nghệ An)* | **Trung sĩ**, 25 tuổi, cựu binh mùa xuân 1975. Là điểm tựa tinh thần vững chắc nhất của Tiểu đội 3, luôn đi mũi nhọn (pointman) với khẩu AKM và giữ cái đầu lạnh giữa hỏa lực dày đặc | Thăng cấp **Thượng sĩ** sau chiến dịch giải phóng Phnôm Pênh. Luôn nhắc nhở tiểu đội không được chủ quan sau ngày 07/01, trực tiếp dạy `QUAN-31` cách đọc địa hình, hiệp đồng T-54/M113 và giữ kỷ luật với thường dân Campuchia. **Biến cố cao trào cuối Màn 08 (29/04/1979):** Tại thung lũng Leach, anh lao ra đẩy `QUAN-31` cùng hai mẹ con người Khmer xuống rãnh đất khi loạt cối 82mm rơi trúng đường mòn, bị mảnh đạn đánh nát chân trái | **Thương binh nặng, chuyển về tuyến sau điều trị.** Trước khi lên cáng, anh trao lại chiếc la bàn chỉ huy và quyền Tiểu đội trưởng cho `QUAN-31`. Dù tạm rời đội hình chiến đấu trực tiếp (sẽ trở lại làm sĩ quan tác chiến Mặt trận 479 ở Giai đoạn 3), tinh thần kỷ luật và nhân ái của anh trở thành kim chỉ nam của `QUAN-31` |
| **`NAM-32` — Nguyễn Hoàng Nam** *(1956, An Giang)* | **Hạ sĩ**, 22 tuổi, xạ thủ RPD. Từ một anh lính miền Tây hay pha trò ở Xa Mát, sau khi tận mắt chứng kiến thảm sát Ba Chúc ngay quê hương An Giang (Giai đoạn 1), Nam trở nên trầm lặng, gan lì và bắn cực kỳ quyết liệt | Cầm khẩu RPD băng 100 viên làm bức tường hỏa lực chế áp không biết mệt từ cầu Don So, đại lộ Phnôm Pênh đến phòng tuyến Kampong Speu. Ban đầu mang thái độ dè chừng khi gặp `SOKHA` vì nỗi ám ảnh Ba Chúc vẫn còn nguyên, nhưng khi thấy chính `SOKHA` suýt chết để bảo vệ trẻ em Khmer khỏi lính Pol Pot và biết cả gia đình `SOKHA` cũng bị diệt chủng, Nam chủ động chia gói thuốc lá và lương khô — gỡ bỏ hoàn toàn rào cản nghi kỵ | **Hạ sĩ kỳ cựu (chuẩn bị lên Trung sĩ)**, cánh tay phải đáng tin cậy nhất của Tân Tiểu đội trưởng `QUAN-31`. Nỗi giận dữ cá nhân đã chuyển hóa thành bản lĩnh trầm tĩnh: biết phân biệt rạch ròi kẻ gây tội ác với nhân dân Campuchia vô tội |
| **`DUNG-33` — Phạm Đức Dũng** *(1957, Đồng Nai)* | **Hạ sĩ**, 21 tuổi, công binh kiêm quân y (AKM + B41). Trầm tĩnh, tỉ mỉ, mang bên ngực **cuốn sổ tay quân y** ghi tên đồng đội và thường dân mình đã cứu từ Ba Chúc | Vừa là mũi phá công sự đáng sợ (bắn cháy M113 trên đại lộ Phnôm Pênh, thổi bay lô cốt ở Don So và Bokor), vừa là đôi tay dịu dàng giữa địa ngục: sơ cứu vai cho `SOKHA` tại Phnôm Pênh, băng bó cho bà con Khmer bị bỏ đói, rồi chính tay ga-rô giữ mạng cho `HUNG-30` giữa khói lửa rừng cháy ở Leach. Cuốn sổ tay quân y dày thêm từng trang tên cả người Việt lẫn người Khmer | **Hạ sĩ công binh/quân y nòng cốt.** Trưởng thành hơn nhiều trước cái giá máu của trận Leach; nhận ra cuộc chiến sắp bước sang giai đoạn mìn bẫy âm thầm nên bắt đầu mày mò học sâu kỹ thuật dò gỡ mìn để bảo vệ anh em |
| **`SOKHA` — Chan Sokha** *(1958, Kampong Cham)* | *(Chưa gặp Tiểu đội 3 ở Màn 05; là chiến sĩ trẻ 21 tuổi thuộc tiểu đoàn UFNSK tập hợp ở vùng căn cứ Mimot – Snuol sau khi cả gia đình bị Khmer Đỏ sát hại)* | **XUẤT HIỆN LẦN ĐẦU TẠI MÀN 06 (07/01/1979 Phnôm Pênh):** Một mình cầm khẩu AK cũ ghìm chân toán lính cản hậu Pol Pot để cứu đoàn thường dân bị kẹt gần Quảng trường, được Tiểu đội 3 ứng cứu và `DUNG-33` băng vết thương vai. Xin đi theo làm liên lạc viên và phiên dịch cho Tiểu đội 3 trong chiến dịch Bokor – Kampong Speu (Màn 07) và Amleang – Leach (Màn 08): dùng loa tiếng Khmer gọi hàng và dẫn dân thoát khỏi vùng cháy rừng | **Chiến sĩ liên lạc/trinh sát trẻ trưởng thành bên cạnh Tiểu đội 3.** Nói tiếng Việt sõi hơn, thuộc lòng mật ngữ PRC-25 của Tiểu đội, sẵn sàng bước vào giai đoạn xây dựng lực lượng vũ trang cách mạng Campuchia (KPRAF) cùng `QUAN-31` ở Mặt trận 479 |

---

## 4. Chi Tiết Từng Màn Chơi (4 Màn Chơi Chính)

---

### MÀN 05: CỬA MỞ CẦU DON SO & BẾN PHÀ NEAK LUONG

#### 4.1 Hồ Sơ Màn Chơi
- **Mã màn / DLC `.pck`:** `ch06_neak_loeung` / `pack_ch06_neak_loeung.pck`
- **Thời gian lịch sử:** **23/12/1978 – Đêm 06/01/1979** *(trọng tâm playable: đêm 01–03/01 tại cầu Don So và đêm 06/01 đổ bộ bờ tây bến phà Neak Luong)*
- **Tọa độ thực địa (DEM + OSM):**
  - *Phân khu A (Cầu Don So / trục QL1 Svay Rieng):* `11.08 N, 105.79 E`
  - *Phân khu B (Bến phà Neak Luong, sông Mê Kông):* `11.26 N, 105.28 E`
- **Địa hình & Mốc chân trời:**
  - *Don So:* Đồng bằng ngập nước mùa khô xen ruộng lúa gặt dở, đường Quốc lộ 1 đắp cao bằng đất đỏ rải nhựa bong tróc dẫn thẳng tới cây cầu sắt – bê tông bắc qua sông Waiko; hai bên đầu cầu có đê đất, bụi tre gai, hầm chữ A và chiến hào đào vội của tàn quân Sư đoàn 703/340/221 Khmer Đỏ.
  - *Neak Luong:* Mặt sông Mê Kông rộng mênh mông (hơn 1 km ngoài thực tế, nén chiến thuật còn dải bờ đổ bộ dài và mặt sông cuộn phù sa phía chân trời), bến dốc phà bê tông dốc đứng, đê chống lũ ven sông, rặng thốt nốt in bóng trên đường chân trời phía tây về hướng Phnôm Pênh.
- **Thời tiết & Ánh sáng (Tuyệt đối Zero Parachute Flares):**
  - *Don So (Đêm 01–02/01):* Trời khô hanh không mưa, trăng khuyết đầu tháng âm lịch mờ nhẹ, tầm nhìn 55–65m nhờ ánh trăng kết hợp ánh lửa bốc cháy từ xác xe vận tải địch và đạn vạch đường. **Không pháo sáng dù.**
  - *Neak Luong (Đêm 06/01):* Đêm trăng mùa khô trên sông lớn trong trẻo, sương mặt nước mỏng là là bờ cát, ánh chớp pháo tầm xa phía Kampong Cham rền vang trên nền trời phía bắc. **Không pháo sáng dù.**
- **Trang bị đề xuất & Khí tài:** `AKM` hoặc `RPD` + `B41` (bắn lô cốt cầu Don So) / `M79` (dập ổ súng sau đê đất Neak Luong), lựu đạn khói, ống nhòm chỉ thị cối 82mm; khí tài phối hợp: xe tăng `T-54`, thiết giáp `M113` (QĐ4), tàu đổ bộ vượt sông (Trung đoàn 113 & 14, Sư đoàn 7), pháo 105mm/155mm ngoài bản đồ.

#### 4.2 Cảnh Mở Màn (Opening Cutscene / Briefing Bộ Đàm)
Màn hình tối dần từ tiếng dòng chảy sông Vàm Cỏ Đông đêm 22/12/1978, chuyển sang bản đồ quân sự trải trên thùng gỗ đạn với mũi tên đỏ của 5 hướng chiến dịch (QK5, QK7, QĐ3, QĐ4, QĐ2/QK9) đồng loạt xé toang đường biên giới.
Giọng thuyết minh trầm hùng xen tiếng máy nổ xe tăng T-54 gầm rung mặt đất và tiếng radio PRC-25 rè rè:
> *"Ngày 23 tháng 12 năm 1978, lệnh tổng phản công ban ra trên toàn tuyến. Sau ba ngày quét sạch tuyến Năm Căn, Hòa Hội dọc tỉnh lộ 13, Quân đoàn 4 của chúng ta đổ ra Quốc lộ 1. Nhưng tại cây cầu Don So trước cửa ngõ Svay Rieng, tàn quân ba sư đoàn địch đã đào hầm cố thủ. Hai ngày tiến công rồi, nhiều đồng đội Sư đoàn 7 đã nằm lại trước đầu cầu. Đêm nay, 1 tháng 1 năm 1979, Tư lệnh Hoàng Cầm tung toàn bộ dự bị vào trận. Phải xé bằng được cửa mở Don So để tiến ra bến phà Neak Luong!"*

Camera nhập góc nhìn thứ nhất của `QUAN-31` đang nép sát thành thép ấm nóng của chiếc `T-54` dừng sau dải bụi dầu ven Quốc lộ 1. Trước mặt 180m là cây cầu Don So chìm trong ánh lửa cháy hắt từ hai thùng phuy dầu, tiếng đại liên DShK 12.7mm của địch nổ từng tràng khô khốc.

#### 4.3 Nhịp Chơi Chiến Thuật (4 Phân Đoạn Gameplay Beats)
1. **Beat 1 — Bóc Dỡ Hỏa Điểm B40 Bảo Vệ Mũi Tăng T-54 (Cầu Don So):**
   - Chiếc `T-54` dẫn đầu cùng `M113` tiến chậm dọc mặt đường nhựa cao (`<= 3.3 m/s` bộ binh đi bộ bám sườn giáp thép). Địch bố trí 2 tổ B40 nấp trong rãnh thoát nước và bụi tre hai bên đường chực bắn vào sườn tăng.
   - Người chơi dùng **1-Tap Tactical Ping** đánh dấu ổ B40 cho `NAM-32` ghìm đầu bằng `RPD` (tự bật bipod khi nằm sau ụ đất), còn `QUAN-31` lợi dụng **Auto-Peek / Manual Lean** từ sau thân cây dầu tỉa gọn xạ thủ chống tăng, đồng thời giữ cự ly an toàn tránh **luồng phụt `backblast`** của `DUNG-33` khi anh bắn phát `B41` phá sập ụ bao cát chắn mặt cầu.
2. **Beat 2 — Cửa Mở Sinh Tử Giữa Cầu Don So:**
   - Khi tới giữa nhịp cầu, hai ổ `DShK 12.7mm` và một hầm gỗ chữ A ở bờ tây cầu nổ rát ghim chặt cả đội hình (đạn va vào thanh sắt cầu bật tia lửa `METAL` và vỏ đạn văng lanh canh). Không thể chạy thẳng qua cầu vì tốc độ chạy thực tế (`<= 5.4 m/s`, không Slide arcade) sẽ làm người chơi gục ngay.
   - Chiến thuật bắt buộc: ra lệnh Tiểu đội 3 tung **lựu đạn khói** (`LAYER_SMOKE_OCCLUDER` che kín tầm nhìn `110 deg` của xạ thủ DShK), bám gờ bê tông thấp tiến lên nửa cầu, rút **ống nhòm chỉ thị cối 82mm** (cò súng tự khóa an toàn trong `1.6s` khóa mục tiêu) gọi loạt cối trùm lên bờ tây cầu. Khi khói bụi mù mịt, `QUAN-31` cùng `HUNG-30` băng qua làn khói đánh cận chiến dọn sạch chiến hào đầu cầu.
3. **Beat 3 — Đêm Đổ Bộ Bờ Tây Mê Kông (Cách Phà Neak Luong 2 km Về Phía Nam, Đêm 06/01):**
   - Cảnh chuyển nhanh qua điện báo: tuyến Svay Rieng vỡ ngày 02/01, cầu Don So sạch bóng địch chiều 03/01, Sư đoàn 7 cùng 1 tiểu đoàn UFNSK áp sát bờ đông Neak Luong ngày 06/01. Đêm 06/01, Tiểu đội 3 phối thuộc mũi tiên phong Trung đoàn 14 & 113 ngồi trên tàu đổ bộ lặng lẽ cắt ngang dòng Mê Kông tối sẫm cách bến phà 2 km về phía nam.
   - Bửng tàu hạ xuống bãi cát ướt (`WATER` / `DIRT` footsteps). Ánh trăng mùa khô soi rõ dải đê đất phía trước. Người chơi **nằm bò (`<= 1.1 m/s`) len qua bụi cỏ lau và dương xỉ** (`stealth_factor <= 0.20`), tận dụng góc mù sau lưng của lính gác Khmer Đỏ để áp sát không bị thanh `detection_meter` báo động, âm thầm áp sát chiếm một đoạn hào ven đê trước khi nổ súng bất ngờ hạ tổ cối 82mm địch đang quay nòng về phía bến phà.
4. **Beat 4 — Đánh Chiếm Bến Dốc Phà Neak Luong & Giữ Đầu Cầu:**
   - Sau khi tiêu diệt trận địa cối, báo động nổ ra từ khu nhà tôn cạnh bến phà Neak Luong. Tiểu đội 3 đánh ngược lên phía bắc dọc bờ đê 2 km (nén thành hành lang chiến đấu 220m dày đặc vật che), đập tan chốt DShK khóa dốc phà.
   - Địch tung một toán phản kích bất ngờ từ vườn thốt nốt; `NAM-32` hoặc chiến sĩ đi cạnh có thể bị thương nằm gục — kích hoạt thao tác **kéo cứu đồng đội (Drag-Revive `2.6s`)** sau mô đất và tự băng bó (`2.5s` nếu `< 75% HP`). Khi dốc phà sạch địch, đèn pin hiệu chớp xanh báo về bờ đông: hàng đoàn tàu phà chở xe tăng `T-54` của Quân đoàn 4 bắt đầu rời bờ.

#### 4.4 Kịch Bản Thoại Bộ Đàm Tiêu Biểu
- **`HUNG-30`:** *"Chú ý toàn Tiểu đội 3! Hai ngày nay anh em Sư đoàn 7 đổ máu trước cầu Don So nhiều lắm rồi. Đêm nay bám sát sườn chiếc T-54 số 204, tuyệt đối không để B40 địch lọt ra mép ruộng!"*
- **`NAM-32`:** *"RPD tôi đã gác chân chống lên bờ đê. QUAN-31 cứ chỉ điểm ổ DShK trên đầu cầu đi, tôi ghìm đầu chúng xuống cho anh em tung khói!"*
- **`DUNG-33`:** *"Đứng dạt ra khỏi đuôi súng! Luồng phụt B41 đấy — tôi thổi tung cái hầm chữ A bên trái mố cầu ngay bây giờ!"*
- **`HUNG-30` (tin chiến sự sáng 06/01 trên đường ra Neak Luong):** *"Sở chỉ huy vừa báo về: cánh bắc Quân đoàn 3 của Tướng Kim Tuấn vừa vượt sông hạ Kampong Cham sáng nay lúc tám giờ rưỡi. Quân khu 7 cũng sạch Chhloung rồi. Đêm nay tới lượt mình vượt Mê Kông ở Neak Luong!"*
- **`QUAN-31` (khi tàu đổ bộ chạm bãi cát bờ tây đêm 06/01):** *"Bờ tây yên ắng quá... anh Hùng, chúng rút vội nên chưa kịp rào kẽm gai, nhưng trên mặt đê kia có bóng nòng cối 82 ly. Bò sát mép lau mà áp vào!"*
- **`DUNG-33`:** *"Ổ cối địch tắt thở rồi! Dốc phà bê tông ngay trước mặt hai trăm mét, đánh thốc lên mở bến cho xe tăng qua sông!"*
- **`HUNG-30`:** *"Bến tây Neak Luong đã thuộc về ta! Phà tăng bắt đầu sang sông rồi anh em ơi — sáng mai là Phnôm Pênh!"*

#### 4.5 Cảnh Kết Màn & Dư Âm Cảm Xúc
Rạng sáng 07/01/1979, sương trắng tan dần trên dòng Mê Kông rộng lớn. Từ bến dốc bê tông đầy vết xích, hàng chục chiếc `T-54` và `M113` nối đuôi nhau rầm rập đổ lên Quốc lộ 1 hướng về phía Tây Bắc. `QUAN-31` ngồi trên thành một chiếc `M113` đầy bụi đất đỏ, lau lớp mồ hôi pha thuốc súng trên mặt, nhìn qua `NAM-32` đang thay băng đạn tròn RPD và `DUNG-33` đang băng lại vết xước cổ tay. Chỉ còn hơn 60 cây số nữa là tới thủ đô Phnôm Pênh.

---

### MÀN 06: THẦN TỐC PHNÔM PÊNH

#### 4.1 Hồ Sơ Màn Chơi
- **Mã màn / DLC `.pck`:** `ch05_phnom_penh_1979` *(đã có trong Base IPA; nâng cấp kịch bản & DEM ở Giai đoạn B với `pack_ch05_phnom_penh.pck`)*
- **Thời gian lịch sử:** **Sáng – Trưa ngày 07/01/1979**
- **Tọa độ thực địa (DEM + OSM):** `11.55 N, 104.92 E` (Cửa ngõ Đông Nam thủ đô Phnôm Pênh — trục đại lộ tiến vào khu vực Quảng trường Giải phóng / hợp lưu Mê Kông – Tonlé Sap)
- **Địa hình & Mốc chân trời:** Đại lộ đô thị rộng 20m (`biome: urban_boulevard` khớp `ch05_phnom_penh_1979.json`), hai bên là dãy nhà sàn, dãy nhà phố thuộc địa Đông Dương tường gạch rêu loang lổ, cổng chùa mái cong Khmer (`pagoda_gate.glb`), hàng cây dầu và thốt nốt xen kẽ các chiến lũy bao cát, tường gạch vỡ và thùng nhiên liệu bị bỏ lại. Chân trời là vùng đồng bằng hợp lưu sông nước và những cột khói đen bốc cao từ khu kho bãi Khmer Đỏ đốt vội trước khi tháo chạy.
- **Thời tiết & Ánh sáng (Zero Parachute Flares):** Nắng gắt mùa khô trong xanh (`ch05_clear_morning.hdr`), bụi đỏ cuộn mù sau xích tăng T-54. *(Ghi chú tương thích bản shipped: giữ nguyên 3 objective cơ học trong `ch05_phnom_penh_1979.json`, nhưng trong bản nâng cấp cốt truyện Giai đoạn B đổi hành động kết màn từ pháo sáng sang **tung khói màu tín hiệu ban ngày & thượng cờ chiến thắng** trên Quảng trường để giữ 100% tính nhất quán Zero Flares.)*
- **Trang bị đề xuất & Khí tài:** `RPD` + `B41` (khớp `default_loadout` của `ch05_phnom_penh_1979.json`) hoặc `AKM` + `B41`; khí tài phối hợp: xe tăng ta `vn_t54_01`, thiết giáp ta `vn_m113_01` đối đầu thiết giáp địch `kr_m113_02`, hầm chỉ huy `bunker_command_01`, tháp canh `watchtower_pp_01`, ổ cối `mortar_pp_01` và 2 ụ `DShK 12.7mm`.

#### 4.2 Cảnh Mở Màn (Opening Cutscene / Briefing Bộ Đàm)
Đoàn cơ giới Quân đoàn 4 bám đường Quốc lộ 1 lao thẳng qua ngoại ô Phnôm Pênh. Không khí khác hẳn mọi tưởng tượng: những dãy phố vắng tanh đến rợn người, cửa sắt han gỉ mở toang, cỏ dại mọc cao ngang gối giữa vỉa hè nhựa, xe đạp và bàn ghế vứt ngổn ngang từ năm 1975. Qua loa bộ đàm PRC-25, giọng trinh sát sư đoàn báo gấp:
> *"Bộ máy Pol Pot đã bỏ chạy tán loạn về hướng Pursat và Battambang trên xe Jeep và tàu hỏa! Nhưng khoảng bốn vạn dân và lính bị bỏ lại phía sau đang tắc nghẽn. Một đơn vị cản hậu ngoan cố của địch vừa đẩy thiết giáp M113 và lập hầm chỉ huy chắn ngay đại lộ cửa ngõ, chặn đường vào Quảng trường — có tin chúng đang dồn thường dân vào khu cổng chùa bên cánh trái!"*

`HUNG-30` đập mạnh tay vào thành xe tăng `vn_t54_01`, ra hiệu cho `QUAN-31`, `NAM-32` và `DUNG-33` nhảy xuống chiếm hai dãy bao cát hai bên đại lộ (`sb_pp_01`, `sb_pp_02`).

#### 4.3 Nhịp Chơi Chiến Thuật (4 Phân Đoạn Gameplay Beats — Khớp `ch05_phnom_penh_1979.json`)
1. **Beat 1 — Đấu Thiết Giáp Trên Đại Lộ Bỏ Trống (`obj_ch05_01` — `destroy_vehicle`):**
   - Xe thiết giáp địch `kr_m113_02` cơ động lùi-tiến giữa lòng đường rộng 20m, được yểm trợ bởi ổ `dshk_pp_01` bên phải và hai xạ thủ `kr_b40` sau dãy tường gạch (`wall_pp_01`, `wall_pp_02`).
   - Người chơi phải phối hợp cùng `vn_t54_01` và `vn_m113_01`: ưu tiên hạ hai tay B40 địch trước để giữ nguyên vẹn hỏa lực pháo 100mm của T-54, bắn nổ thùng nhiên liệu `barrel_pp_01` thổi bay đội hình bộ binh hộ tống, rồi dùng `B41` (hoặc ping để `DUNG-33` khai hỏa) đánh gục hoàn toàn `kr_m113_02`.
2. **Beat 2 — Phá Hủy Hầm Chỉ Huy Cửa Ngõ (`obj_ch05_02` — `destroy_prop`):**
   - Đằng sau xác thiết giáp cháy là tuyến phòng ngự cố thủ dày đặc nhất: hầm chỉ huy gỗ đất `bunker_command_01` án ngữ chính giữa đại lộ, hai bên có ụ đại liên `dshk_pp_02`, tháp canh `watchtower_pp_01` và tổ cối 82mm `mortar_pp_01` đặt sau tường gạch trái.
   - `QUAN-31` dẫn tiểu đội vận động bám dãy nhà sàn (`stilt_house.glb`) hai bên lề đường, dùng gạch vỡ làm điểm **Auto-Peek** bắn hạ xạ thủ tháp canh, vòng qua cổng chùa bên trái tiêu diệt tổ cối 82mm để giải phóng áp lực cho bộ binh, sau đó kết hợp ống nhòm gọi **cối 82mm** cùng `B41` và thùng dầu `barrel_pp_03`/`04` đánh sập hoàn toàn `bunker_command_01`.
3. **Beat 3 — Giải Cứu Thường Dân & Cuộc Gặp Định Mệnh Với `SOKHA` (Setpiece Cốt Truyện Mở Rộng Bên Cổng Chùa):**
   - Ngay khi hầm chỉ huy sụp đổ, tiếng súng AK lẻ tẻ và tiếng kêu cứu bằng tiếng Khmer vang lên từ sân cổng đá phía bên trái (`pagoda_gate.glb`). Một nhóm tàn quân Khmer Đỏ bị bỏ rơi đang cố lùa hơn ba mươi thường dân Khmer (người già, phụ nữ gầy gò mặc áo đen rách rưới) vào làm lá chắn rút chạy.
   - Đứng chắn ngang lối cổng gạch là một chiến sĩ trẻ Campuchia đeo băng nhận diện Mặt trận UFNSK — **`SOKHA`** — vai trái đang rỉ máu, khẩu AK chỉ còn vài viên đạn cuối cùng nhưng nhất quyết không lùi bước.
   - Người chơi phải bắn chính xác (tuyệt đối không bắn bừa vào nhóm dân đang nấp sau chân tường, ưu tiên chế độ bắn điểm xạ `SEMI` trên AKM) hạ 4 tên lính cản hậu trong 15 giây. `DUNG-33` lập tức chạy vào sơ cứu vai cho `SOKHA`, trong khi `SOKHA` hét lớn bằng tiếng Khmer báo tin bộ đội Việt Nam đã tới giải cứu và chỉ đường hông dẫn thẳng vào sườn Quảng trường.
4. **Beat 4 — Quét Sạch Quảng Trường Giải Phóng (`obj_ch05_03` — `capture_zone`):**
   - Có `SOKHA` dẫn đường báo vị trí 2 khẩu `kr_rpd` và 2 sĩ quan chỉ huy địch cố thủ sau vòng bao cát `sb_pp_03`, Tiểu đội 3 tràn qua cổng đá chính vào Quảng trường.
   - Sau trận đánh cận chiến khốc liệt cuối cùng quét sạch 7 mục tiêu địch, Tiểu đội 3 chiếm giữ trung tâm Quảng trường trong 10 giây, tung tín hiệu khói đỏ ban ngày và giương cao lá cờ chiến thắng giữa tiếng reo hò từ các mũi T-54 của Quân đoàn 4 và cánh bắc Quân đoàn 3 vừa hợp quân.

#### 4.4 Kịch Bản Thoại Bộ Đàm Tiêu Biểu
- **`HUNG-30`:** *"Thần tốc tiến vào Phnôm Pênh! Thiết giáp M113 địch đang chặn giữa đại lộ, phối hợp T-54 thổi tung nó ngay — coi chừng B40 hai bên tường gạch!"*
- **`NAM-32`:** *"Thiết giáp địch thành đống sắt vụn rồi! Trời đất ơi, nhìn hai bên phố kìa... cả một thủ đô mà vắng tanh như nghĩa địa, cỏ mọc lút cả vỉa hè!"*
- **`DUNG-33`:** *"Hầm chỉ huy địch nằm ngay giữa đại lộ, có đại liên và tháp canh yểm trợ! Gọi pháo cối 82 ly hoặc bắn B41 thẳng vào công sự!"*
- **`SOKHA` (lần đầu xuất hiện, giọng tiếng Việt lơ lớ, gấp gáp):** *"Anh bộ đội Việt Nam ơi! Đừng bắn hướng cổng chùa! Trong đó có bà con Khmer, toàn người già với trẻ con thôi! Lũ áo đen ở bên góc tường phải!"*
- **`QUAN-31`:** *"Rõ rồi! Toàn tiểu đội chuyển điểm xạ, chỉ nhắm vào bọn lính góc tường phải! NAM-32 kéo lửa sang sườn kia, DUNG-33 chuẩn bị túi quân y!"*
- **`DUNG-33` (khi băng vai cho `SOKHA`):** *"Ngồi yên nào bạn trẻ, đạn sượt phần mềm thôi, không gãy xương đâu. Bạn tên gì? Từ đơn vị Mặt trận nào tới?"*
- **`SOKHA`:** *"Tôi là Chan Sokha, quê Kampong Cham... ba má với hai em tôi chết hết trong trại của Angkar rồi. Cho tôi đi theo tiểu đội các anh, tôi biết đường, tôi nói chuyện với bà con được!"*
- **`HUNG-30` (trên Quảng trường Giải phóng):** *"Cờ chiến thắng đã lên trên bầu trời Phnôm Pênh! Ngày 7 tháng 1 năm 1979 — hoàn thành xuất sắc nhiệm vụ, Tiểu đội 3 Bão Lửa!"*

#### 4.5 Cảnh Kết Màn & Dư Âm Cảm Xúc
Chiều 07/01/1979, tiếng súng trên đại lộ lắng xuống, nhường chỗ cho âm thanh xé lòng và xúc động: từng dòng người Campuchia hốc hác bắt đầu bước ra từ các hẻm vắng, chắp tay cúi đầu trước những người lính áo xanh đầy bụi đường. `NAM-32` — người từng lặng câm từ ngày thấy hầm xương Ba Chúc — bỗng quỳ xuống trao chiếc bi-đông nước và thanh lương khô cuối cùng cho một bé gái Khmer run rẩy, dưới ánh mắt đầy biết ơn của `SOKHA`. `DUNG-33` mở cuốn sổ tay quân y, nắn nót viết thêm dòng chữ: *"07/01/1979 — Phnôm Pênh: Chan Sokha (bị thương vai), cùng 34 bà con tại cổng chùa."*
Sáng hôm sau, **08/01/1979**, chiếc đài bán dẫn nhỏ của `HUNG-30` vang lên bản tin Đài phát thanh Phnôm Pênh tuyên bố giải phóng thủ đô và thành lập **Hội đồng Nhân dân Cách mạng Campuchia** do Heng Samrin làm Chủ tịch. Nhưng niềm vui chỉ kéo dài vài giờ: điện khẩn từ hướng Nam truyền về — Lữ đoàn Hải quân đánh bộ 126 đổ bộ chân núi Bokor đang bị bao vây dữ dội.

---

### MÀN 07: BỜ BIỂN LỬA BOKOR – KAMPONG SOM & ĐƯỜNG 4 KAMPONG SPEU

#### 4.1 Hồ Sơ Màn Chơi
- **Mã màn / DLC `.pck`:** `ch08_phu_quoc_kpx` / `pack_ch08_phu_quoc.pck`
- **Thời gian lịch sử:** **09/01/1979 – 07/02/1979** *(nối tiếp cuộc đổ bộ tối 07/01 của Lữ đoàn HQĐB 126 tại chân núi Bokor; trọng tâm playable gồm 2 chiến địa: Giải vây Bokor – chiếm Kampot/Kampong Som 09–15/01 và Trận giữ chốt Kampong Speu trên QL4 21/01–07/02)*
- **Tọa độ thực địa (DEM + OSM):**
  - *Phân khu A (Chân núi Bokor – Kampot / Cầu cảng Kampong Som – Ream):* `10.61 N, 104.14 E` & `10.61 N, 103.52 E` *(khớp `ROADMAP.md` Ch08)*
  - *Phân khu B (Thị xã Kampong Speu trên Quốc lộ 4, cách Phnôm Pênh ~50 km):* `11.45 N, 104.52 E`
- **Địa hình & Mốc chân trời:**
  - *Bokor – Kampong Som:* Bãi biển nhiệt đới cát trắng xen vách đá dốc chân núi Bokor (dãy Tà Lơn sừng sững trong mây mù phía bắc), hàng dừa nghiêng, cầu cảng bê tông, kho bãi hải cảng và những thân tàu tuần tiễu bốc cháy ngoài khơi vịnh Thái Lan (phía xa thấp thoáng bóng đảo Phú Quốc nơi đặt pháo 130mm chi viện).
  - *Kampong Speu (QL4):* Thị xã ngã tư huyết mạch trên Quốc lộ 4, những ngôi nhà gạch một tầng vỡ ngói, giao thông hào chữ chi đắp vội bằng bao cát và bao gạo, cầu gỗ bắc qua suối cạn, phía tây là rừng thưa tối sẫm nơi tàn quân 3 sư đoàn Khmer Đỏ tràn ra phản kích.
- **Thời tiết & Ánh sáng (Zero Parachute Flares):**
  - *Bokor – Kampong Som:* Bình minh sương muối ven biển tan dần sang nắng chói chang, khói dầu đen cuộn từ cầu cảng.
  - *Kampong Speu:* Chiều muộn bụi đỏ chuyển sang đêm khô gió mạnh, tầm nhìn chiến hào dựa vào ánh trăng mờ, lửa cháy từ nhà kho thị xã và đạn vạch đường. **Không pháo sáng dù.**
- **Trang bị đề xuất & Khí tài:** `AKM` / `RPD` + `M79` (đánh hầm đá sườn cao điểm Kampot và đẩy lùi bộ binh tràn chốt Kampong Speu) + `B41` (phá lô cốt cầu cảng); khí tài phối hợp: xe thiết giáp `M113` (Trung đoàn 66 Sư đoàn 304), pháo hải quân bắn chi viện từ ngoài vịnh (ngoài bản đồ), và cối 82mm phòng ngự chốt.

#### 4.2 Cảnh Mở Màn (Opening Cutscene / Briefing Bộ Đàm)
Đêm 09/01/1979, đoàn xe `M113` của Trung đoàn 66 (Sư đoàn 304, Quân đoàn 2) gầm rú hành quân xuyên đêm xuống vùng duyên hải. Do Phnôm Pênh đã giải phóng sớm hơn dự kiến, Sư đoàn 304 lập tức được Tướng Nguyễn Hữu An điều xuống giải vây cho Lữ đoàn Hải quân đánh bộ 126. Tiểu đội 3 cùng liên lạc viên `SOKHA` được tăng cường đi mũi trinh sát mở đường nhờ kinh nghiệm địa bàn và khả năng thông dịch.
Giọng `HUNG-30` nghiêm trọng trên bộ đàm giữa tiếng xích xe gào rít:
> *"Nghe rõ tình hình dưới bãi biển! Sẩm tối mùng 6, 87 đặc công ta đã chiếm pháo bờ biển địch và Hải quân đánh tan tàu Khmer Đỏ từ Ream. Nhưng đêm mùng 7 khi Lữ đoàn 126 đổ bộ chân núi Bokor, thủy triều lên quá cao làm xe tải kẹt lại; một tiểu đoàn nôn nóng đánh sớm bằng 12 xe tăng về Sihanoukville đã lọt ổ phục kích chịu tổn thất cực nặng. Mệnh lệnh của Trung đoàn 66: tuyệt đối không lặp lại sai lầm cũ! Phải đánh chiếm bằng được các cao điểm đá quanh Kampot trước, rồi mới hợp vây cùng anh em Hải quân đánh bộ!"*

#### 4.3 Nhịp Chơi Chiến Thuật (4 Phân Đoạn Gameplay Beats)
1. **Beat 1 — Chiếm Cao Điểm Chân Núi Bokor & Giải Vây Hải Quân Đánh Bộ (Sáng 09/01):**
   - Tiểu đội 3 rời xe `M113` dưới chân sườn đồi đá phủ rừng thưa nhìn xuống vịnh Kampot. Sư đoàn 230 Khmer Đỏ bố trí các ổ súng máy trên mỏm đá tảng (`ROCK` collider đặc) đang bắn áp chế xuống bãi biển nơi toán lính áo sọc xanh Hải quân đánh bộ 126 bị ghim chân.
   - Người chơi tận dụng góc dốc địa hình, bám từng tảng đá lớn kết hợp **ngụy trang bụi dương xỉ** luồn sang cánh sườn thay vì leo thẳng mặt dốc. Sử dụng **súng phóng lựu `M79`** (chú ý cự ly an toàn kích nổ `>= 6m`) bắn cầu vồng qua gờ đá triệt hạ ổ trung liên địch, mở đường cho `M113` lên chốt cao điểm và bắt tay được với các chiến sĩ Hải quân đánh bộ 126 đang kiệt sức.
2. **Beat 2 — Tái Chiếm Cầu Cảng Kampong Som Dưới Pháo Hải Quân (15/01):**
   - Sau khi giải phóng Kampot (09/01), Trung đoàn 9 và Lữ đoàn xe tăng 203 cùng pháo hải quân đã chiếm quân cảng Ream và hải cảng Kampong Som. Nhưng ngày 14/01, địch bất ngờ phản công cướp lại khu cầu cảng. Rạng sáng 15/01, Tiểu đội 3 phối hợp mũi bộ binh tiến vào khu kho bãi container/nhà tôn ven cảng đánh tái chiếm.
   - Chiến đấu tầm gần (CQB) cực căng giữa các khối nhà kho thép (`METAL`), thùng hàng gỗ (`WOOD`) và dãy công sự bao cát ven cầu tàu: đạn văng bật tia lửa trên vách tôn, tiếng pháo tàu hải quân từ ngoài vịnh gầm vang làm rung màn hình. Người chơi phải vượt làn đạn chéo của hai lô cốt đầu cầu cảng, dùng ống nhòm gọi loạt **pháo chi viện** (mô phỏng pháo tàu/cối hạng nặng qua cơ chế `MortarDesignator`) đánh sập tháp canh cảng và diệt gọn toán chỉ huy Khmer Đỏ ngoan cố.
3. **Beat 3 — Bản Tin Chiến Sự Đường 6 & Hành Quân Khẩn Về Kampong Speu (Chuyển Cảnh Tương Tác Ngắn):**
   - Trên thùng xe tải quân sự chạy ngược Quốc lộ 4 lên phía bắc (sau ngày 17/01 khi thị xã cuối cùng Koh Kong đã giải phóng), `HUNG-30` xoay núm dò đài PRC-25 và đọc cho cả tiểu đội nghe chiến công chấn động của cánh bắc Quân đoàn 3: *Trung đoàn 66 Sư đoàn 10 chạy 36 xe tải 100 km trong 2 giờ, diệt gọn 23 xe tải địch tự nhập nhầm vào đội hình giữa đêm tối, sáng 10/01 giải phóng Siem Reap; rồi Trung đoàn 24 tiến tiếp chiếm Sisophon ngày 11/01 và Battambang ngày 12/01.*
   - Chưa kịp mừng trọn vẹn thì điện khẩn reo dồn dập: tàn quân 3 sư đoàn Khmer Đỏ (`703`, `340`, `221` — chính những đơn vị vừa thua ở Svay Rieng/Don So) đang kéo hàng nghìn quân đánh úp thị xã **Kampong Speu** trên Quốc lộ 4 hòng cắt đứt đường tiếp tế từ cảng Kampong Som về Phnôm Pênh! Tiểu đội 3 lập tức hợp đội hình Sư đoàn 341 (QĐ4) tăng viện cho Trung đoàn 10 (Sư đoàn 339).
4. **Beat 4 — Phòng Ngự Huyết Mạch Quốc Lộ 4 Tại Kampong Speu (21/01 – 07/02/1979):**
   - Chuyển sang nhịp độ **phòng ngự chốt quyết tử vào chạng vạng chuyển đêm** (tương phản hoàn toàn với 3 beat tấn công trước đó). Tiểu đội 3 cùng đại đội bạn bám dãy chiến hào bao cát và tường gạch đổ án ngữ ngã tư thị xã Kampong Speu.
   - Địch mở 3 đợt phản kích biển người cực kỳ hung hãn xen lẫn đạn cối 82mm và `B40` bắn vỡ từng mảng tường gạch (`DestructibleProp`). Người chơi phải điều phối Tiểu đội 3 bằng lệnh **`order_hold`** và **`order_suppress`**, linh hoạt thay đổi vị trí bắn giữa hai cánh hào khi vật che bị B40 phá nát, tự băng bó kịp thời (`2.5s`), dùng hỏa lực chéo cùng `RPD` của `NAM-32` và loạt cối 82mm bẻ gãy mũi xung kích cuối cùng của địch trước khi bình minh ló rạng trên Quốc lộ 4.

#### 4.4 Kịch Bản Thoại Bộ Đàm Tiêu Biểu
- **`HUNG-30` (chân núi Bokor 09/01):** *"Đừng có đâm đầu xuống bãi trống! Chiếm bằng được mỏm đá phía trên trước! Anh em Hải quân đánh bộ 126 đang bị chúng ghìm sát mép nước kia kìa!"*
- **`SOKHA`:** *"Bên trái bụi dừa có đường mòn dân đánh cá đi lên đỉnh đá! Đi lối đó vòng sau lưng ổ súng máy địch được, tôi dẫn đầu cho!"*
- **`NAM-32` (khi bắt tay lính Hải quân đánh bộ):** *"Anh em 126 ổn cả không? Đưa băng đạn dự trữ đây tôi chia cho! M113 của Trung đoàn 66 sắp tràn vào Kampot rồi!"*
- **`DUNG-33` (trên cầu cảng Kampong Som 15/01):** *"Bọn này liều mạng thật, chiếm lại cảng hôm qua hôm nay vẫn cố chết giữ kho đạn! QUAN-31 chấm tọa độ tháp canh bê tông đi, xin pháo hải quân dập cho một loạt!"*
- **`HUNG-30` (trên xe tải đi Kampong Speu):** *"Nghe tin cánh bắc chưa anh em? Trung đoàn 66 Sư đoàn 10 làm một trận để đời: chạy đêm trăm cây số vô Siem Reap, 23 xe tải lính Pol Pot tưởng nhầm quân mình tự chui vô giữa đội hình, bị quét sạch không còn một mống! Battambang cũng giải phóng hôm 12 rồi!"*
- **`QUAN-31` (trong chiến hào Kampong Speu):** *"Đừng chủ quan! Bọn 703, 340 từ Svay Rieng chạy về đang dồn hết vào đây đấy! Tường gạch cánh trái vừa vỡ rồi, NAM-32 kéo RPD sang bọc góc cầu, đừng để chúng cắt đứt Đường 4!"*
- **`SOKHA`:** *"Lính địch đang bò sát bờ suối bên phải! Chúng mang B40 nhiều lắm, tôi ném khói che cho anh Dũng chạy qua tiếp đạn!"*

#### 4.5 Cảnh Kết Màn & Dư Âm Cảm Xúc
Ngày **07/02/1979**, sau 18 ngày đêm ròng rã giữ chốt Kampong Speu, tiếng súng cuối cùng cũng tắt trên Quốc lộ 4. Chiến hào ngập vỏ đạn đồng và gạch vụn, nhiều đồng đội Trung đoàn 10 và Sư đoàn 341 đã ngã xuống để giữ thông huyết mạch về thủ đô. Những đoàn xe tải chở gạo, thuốc men từ cảng Kampong Som bắt đầu lăn bánh an toàn qua ngã tư đổ nát tiến về Phnôm Pênh.
Nhưng chỉ mười ngày sau đó, không khí tại trạm dừng quân bỗng lặng đi như tờ: bản tin khẩn từ trong nước truyền sang — **chiến tranh biên giới phía Bắc bùng nổ tháng 02/1979**. Từ xa trên Quốc lộ 4, Tiểu đội 3 đứng nghiêm giơ tay chào những đoàn xe chở các đơn vị **Quân đoàn 2** gấp rút hành quân quay đầu ra hướng cảng và sân bay để về bảo vệ Hà Nội. Ở lại Campuchia, gánh nặng trên vai Quân đoàn 4 nay nặng gấp đôi.

---

### MÀN 08: BỐN GỌNG KÌM RỪNG NÚI LEACH

#### 4.1 Hồ Sơ Màn Chơi
- **Mã màn / DLC `.pck`:** `pack_ch09_leach_1979` (`pack_ch09_leach_1979.pck`)
- **Thời gian lịch sử:** **Cuối tháng 03/1979 – 29/04/1979** *(nối liền bước tiến từ căn cứ rừng núi Amleang & tin chiến thắng mật khu Tasanh 28/03 đến cao trào trận hợp vây 4 hướng giải phóng căn cứ Leach ngày 29/04/1979)*
- **Tọa độ thực địa (DEM + OSM):**
  - *Bước đệm hành quân (Rừng núi Amleang):* `11.79 N, 104.35 E`
  - *Trận địa chính (Thị trấn Leach / huyện Phnum Kravanh, tỉnh Pursat, gần QL5, cách biên giới Thái Lan ~80 km):* `12.35 N, 103.75 E`
- **Địa hình & Mốc chân trời:** Thung lũng rừng núi hiểm trở thuộc rìa dãy Cardamom (Phnum Kravanh), rừng khộp và rừng rậm lá rộng nhiều tầng bị địch **đốt cháy từng vạt** tạo nên khung cảnh thân cây cháy đen, tàn tro bay mù mịt và khói quẩn sát mặt đất. Đường mòn đất đỏ uốn quanh vách taluy, xen kẽ bãi mìn cài vội (mìn vướng nổ / mìn lá hiển thị dây vướng tinh tế cho người chơi quan sát), công sự hầm kèo sâu, trận địa pháo 105mm và kho tiếp liệu lớn của Khmer Đỏ. Chân trời phía tây là dãy núi đá vôi sừng sững hướng về Pailin và biên giới Thái Lan.
- **Thời tiết & Ánh sáng (Zero Parachute Flares):** Nắng vàng đục cuối mùa khô lọc qua tầng khói rừng cháy và mây giông chuyển mùa đầu tháng 5 (tông màu ám khói đồng đỏ – xám tro nặng nề, bi tráng). Khi trận đánh chuyển sang chạng vạng, ánh lửa từ vạt rừng cháy soi hắt bóng thân cây đổ, tuyệt đối không có pháo sáng dù.
- **Trang bị đề xuất & Khí tài:** `AKM` (bắn tỉa/điểm xạ cự ly trung bình trong rừng rậm) + `B41` hoặc `M79` (diệt xe thiết giáp bọc sắt và pháo 105mm địch cố thủ), ống nhòm gọi cối 82mm, lựu đạn khói (tối quan trọng ở phân đoạn cứu `HUNG-30`); khí tài địch xuất hiện: xe thiết giáp cố thủ, ụ `DShK`, pháo 105mm và trận địa cối 82mm đặt trên sườn đồi.

#### 4.2 Cảnh Mở Màn (Opening Cutscene / Briefing Bộ Đàm)
Màn mở đầu bằng bầu không khí trầm lắng chưa từng có trong cả chiến dịch. Dưới tán rừng khộp đầy khói ở vùng căn cứ **Amleang** (nơi 4 sư đoàn của Quân đoàn 4 gồm Sư đoàn 2, 7, 9, 341 cùng Sư đoàn 5 QK7 vừa đẩy bật bộ chỉ huy Pol Pot), cả Tiểu đội 3 ngồi quanh chiếc đài PRC-25.
Tin buồn từ cánh Quân đoàn 3 làm tất cả lặng người:
> *"Thông báo toàn mặt trận: Ngày 16 tháng 3, trên đường từ Battambang đi Siem Reap, đoàn xe của Thiếu tướng Nguyễn Kim Tuấn — Tư lệnh Quân đoàn 3 — đã lọt ổ phục kích. Đồng chí Tư lệnh bị thương nặng vì đạn M79 và đã hy sinh ngày 17 tháng 3 năm 1979..."*

`HUNG-30` lặng lẽ tháo chiếc mũ cối đặt lên đầu gối, ánh mắt đỏ hoe nhưng giọng nói vẫn trầm ổn như sắt nguội:
> *"Tướng Tư lệnh Quân đoàn cũng đã nằm lại trên đất này. Phía Bắc tổ quốc đang đổ máu, Quân đoàn 2 đã rút về, rồi Quân đoàn 3 cũng sẽ phải ra Bắc. Đằng trước mặt chúng ta, ngày 28 tháng 3 ta vừa đánh sập mật khu Tasanh thu ba nghìn tấn đạn dược. Giờ gần như toàn bộ tàn quân sáu sư đoàn địch — 104, 210, 260, 264, 460 và 502 — đã dồn hết về căn cứ Leach. Sư đoàn 9 ta đảm nhiệm gọng kìm phía Đông, phối hợp Sư đoàn 341 từ Pursat đánh xuống, Quân khu 9 từ Koh Kong đánh lên và Sư đoàn 31 từ biên giới đánh ngược lại. Đây là trận đánh lớn cuối cùng. Cẩn thận từng bước chân — bọn nó bắt đầu gài mìn và đốt rừng rồi đấy!"*

#### 4.3 Nhịp Chơi Chiến Thuật (4 Phân Đoạn Gameplay Beats — Bao Gồm Biến Cố `HUNG-30`)
1. **Beat 1 — Xuyên Qua Rừng Cháy & Đường Mòn Mìn Từ Amleang Tiến Vào Leach:**
   - Rừng khộp phía đông Leach mịt mù khói và tàn lửa. Không còn đường nhựa rộng như Phnôm Pênh — địch phân tán thành các tổ **bắn tỉa trên chạc cây/ụ đá** và **gài bẫy mìn vướng dây** dọc đường mòn chính.
   - Nhịp chơi chậm, căng thẳng tột độ (`walk <= 3.3 m/s`, đi lom khom kiểm tra mặt đất): `DUNG-33` cảnh báo các sợi dây kẽm mảnh ngang mắt cá chân (người chơi có thể bắn kích nổ từ xa hoặc vòng qua bìa cỏ rậm). Phải lắng nghe tiếng nổ vang từ rừng sâu để xác định vị trí xạ thủ bắn tỉa địch, dùng khói cháy và tán lá (`LAYER_FOLIAGE_HIT` xuyên đạn) di chuyển từ gốc cây cháy này sang gốc cây khác.
2. **Beat 2 — Phá Trận Địa Pháo 105mm & Xe Thiết Giáp Cố Thủ Cửa Ngõ Leach:**
   - Ra khỏi bìa rừng cháy là khu kho tiếp liệu và cửa ngõ thị trấn Leach, nơi tàn quân 6 sư đoàn địch đặt 2 khẩu **pháo 105mm** bắn thẳng và một **xe thiết giáp** chôn nửa thân sau tường đất bao cát, ngăn bước tiến của gọng kìm Sư đoàn 9.
   - `QUAN-31` phải chia mũi cùng `HUNG-30` (bọc trái) và `NAM-32` (đặt `RPD` chế áp từ gờ đất cao), dùng **1-Tap Tactical Ping** điều phối anh em dọn dẹp lính hộ tống, áp sát bắn `B41` phá hủy xe thiết giáp địch rồi đánh bọc hậu tiêu diệt hai khẩu đội pháo 105mm.
3. **Beat 3 — Khúc Cua Tử Thần: Giải Cứu Dân Thường & Biến Cố `HUNG-30` Bị Thương Nặng (Cao Trào Cảm Xúc Giai Đoạn 2):**
   - Ngay phía sau cụm kho tiếp liệu, hơn hai mươi thường dân Campuchia bị Khmer Đỏ cưỡng bức tải đạn đang mắc kẹt giữa vạt rừng cháy và đường mòn taluy. `SOKHA` chạy lên mép đá hét lớn bằng tiếng Khmer gọi họ bỏ thùng đạn chạy về phía bộ đội Việt Nam.
   - Đúng lúc đoàn dân và mũi đi đầu Tiểu đội 3 vừa áp sát nhau ở khúc cua đường mòn, **tiếng rít xé gió của đạn cối 82mm** dội xuống từ trận địa cản hậu địch trên sườn đồi tây! Loạt đạn đầu rơi cách 20m tung mù đất đỏ. Quả đạn thứ hai lao thẳng xuống vị trí `QUAN-31` đang dìu một bà mẹ ôm con nhỏ.
   - Trong khoảnh khắc điện ảnh bán tương tác (slow-motion chân thực, không giả tạo): **`HUNG-30`** gào lên *"Nằm xuống!"*, lao thẳng người hất `QUAN-31` và hai mẹ con người Khmer lăn xuống rãnh taluy. Một tiếng nổ đinh tai làm màn hình chao đảo, tiếng ù tai âm thanh (`<= -14 dB` theo chuẩn Audio v3.7.0) trùm lấy không gian. Khi khói tan, `QUAN-31` thấy `HUNG-30` nằm gục ngay mép rãnh, quần Tô Châu chân trái đẫm máu vì chùm mảnh cối.
   - **Gameplay tương tác trực tiếp:** Đạn địch từ sườn đồi bắt đầu quét xuống. `QUAN-31` phải tự tung **lựu đạn khói** che tầm nhìn địch, chạy tới thực hiện thao tác **kéo cứu đồng đội (`Drag-Revive`)** lôi `HUNG-30` vào hốc đá sâu, trong khi `NAM-32` xả liên thanh RPD che lưng và `DUNG-33` nhào vào siết dây ga-rô cầm máu.
4. **Beat 4 — Mệnh Lệnh Đầu Tiên Của Tân Tiểu Đội Trưởng `QUAN-31` (Đánh Sập Sở Chỉ Huy Leach — 29/04/1979):**
   - `HUNG-30` cắn chặt môi chịu đau, túm cổ áo `QUAN-31` ấn chiếc la bàn và ống nhòm chỉ thị vào tay anh: *"Quân... em cầm chỉ huy Tiểu đội 3 ngay bây giờ! Dập tắt ổ cối trên đồi kia đi, rồi tràn vào trung tâm Leach với Sư đoàn 9! Không được dừng lại!"*
   - Kể từ giây phút này, **giọng ra lệnh trên HUD/Radio hoàn toàn chuyển sang quyền của `QUAN-31`**. Với `DUNG-33` ở lại 10 giây bàn giao `HUNG-30` cho tổ tải thương đại đội rồi chạy lên nhập đội hình, `QUAN-31` dẫn `NAM-32`, `DUNG-33` và `SOKHA` vượt lên gờ đồi khói lửa, tự tay dùng **ống nhòm khóa tọa độ cối 82mm** nghiền nát trận địa cối cản hậu địch, rồi xung phong quét sạch sở chỉ huy trung tâm căn cứ Leach đúng ngày **29/04/1979**, bắt tay với mũi tiến công của Sư đoàn 341 từ phía Bắc và Sư đoàn 31 từ phía Tây.

#### 4.4 Kịch Bản Thoại Bộ Đàm Tiêu Biểu
- **`HUNG-30` (đầu rừng Amleang – Leach):** *"Đi chậm lại, bám dấu chân người trước! Bọn nó đốt rừng cho khói mù mắt rồi cài mìn dọc lối mòn. Dũng, chú ý dây vướng thấp ngang cỏ tranh!"*
- **`DUNG-33`:** *"Thấy rồi! Một quả mìn vướng ngay gốc dầu cháy bên phải! Tất cả lùi lại mười mét, để tôi bắn phá từ xa!"*
- **`SOKHA` (khúc cua dân thường):** *"Dân mình bị chúng bắt gùi đạn kìa! Đừng bắn! — (hô tiếng Khmer rồi dịch gấp) — Tôi bảo họ vứt hết hòm đạn chạy qua phía ta rồi! Coi chừng, nghe tiếng cối đề-pa trên sườn đồi không?!"*
- **`HUNG-30` (giây phút định mệnh):** *"Cối rơi thẳng đầu mình rồi! Quân, nằm xuống — ôm lấy đứa bé!"*
- **`QUAN-31` (giọng vỡ òa nhưng gượng tỉnh táo ngay):** *"Anh Hùng! Anh Hùng bị mảnh cối nát chân rồi! NAM-32 bắn ghìm sườn đồi gấp! Tung khói ra, tôi đang kéo anh ấy vào hốc đá!"*
- **`DUNG-33` (tay run run siết ga-rô):** *"Động mạch chưa đứt hẳn, nhưng xương ống chân gãy nát rồi... phải cáng về trạm phẫu thuật sư đoàn ngay! Anh Hùng, ráng giữ tỉnh táo nhé!"*
- **`HUNG-30` (trao la bàn cho `QUAN-31`):** *"Anh không sao đâu... lính 75 gan lì lắm. Từ giờ em là Tiểu đội trưởng Tiểu đội 3. Dẫn Nam, Dũng với Sokha đánh dứt điểm cái sào huyệt Leach này đi. Đừng để ai nằm lại nữa..."*
- **`QUAN-31` (bấm tổ hợp PRC-25, giọng đanh thép lần đầu tiên):** *"Tiểu đội 3 nghe lệnh tôi! NAM-32 mở hết tốc lực RPD bên cánh phải! DUNG-33 nạp B41 theo sát tôi! SOKHA báo dân bám sau tuyến tải thương! Tiến lên — lấy căn cứ Leach về cho anh Hùng!"*

#### 4.5 Cảnh Kết Màn & Dư Âm Cảm Xúc
Hoàng hôn ngày **29/04/1979** buông xuống thung lũng Leach đầy khói tàn. Những cột cờ nhỏ của bốn gọng kìm (Sư đoàn 9, Sư đoàn 341, Quân khu 9, Sư đoàn 31) lần lượt dựng lên giữa bãi kho đạn và xác pháo 105mm tan hoang. Trận đánh quy mô lớn cuối cùng trên đất Campuchia đã kết thúc thắng lợi.
Tại bãi trực thăng tải thương dã chiến bên rìa Leach, chiếc `UH-1` (hoặc xe cứu thương quân y) chuẩn bị đưa Thượng sĩ Lê Văn Hùng (`HUNG-30`) về tuyến sau. `QUAN-31`, `NAM-32`, `DUNG-33` và `SOKHA` đứng lặng bên cáng. `HUNG-30` mỉm cười mệt mỏi, giơ tay vỗ nhẹ lên vai `QUAN-31` rồi quay sang dặn `SOKHA`: *"Giữ giùm đất nước của cậu nhé, Sokha."*
Khi bụi gió từ cáng thương binh lắng xuống, chiếc máy bộ đàm PRC-25 đeo trên lưng `QUAN-31` vang lên tiếng gọi gọi đúng mật danh chỉ huy mới của anh. Không còn ai đi trước chắn gió cho anh nữa.

---

## 5. Đấu Pháp, Hệ Thống Kẻ Địch Mới & Cơ Chế Đặc Trưng Của Giai Đoạn 2

Nếu Giai đoạn 1 (1977–1978) mang đặc trưng **phòng ngự biên giới cận chiến trong mưa rừng và làng mạc**, thì Giai đoạn 2 mở rộng toàn diện chiến trường sang **Chiến tranh hiệp đồng binh chủng thần tốc -> Chuyển hóa sang tác chiến truy quét chống du kích rừng sâu**:

### 5.1 Đấu Pháp & Cơ Chế Đặc Trưng (Tận Dụng Tối Đa Godot 4.7.2)
1. **Hiệp Đồng Bộ Binh – Tăng Thiết Giáp (`T-54` / `M113` Escort — Màn 05, 06, 07):**
   - Khác với FPS arcade nơi xe tăng bất tử, xe tăng `T-54` và `M113` đồng minh trong Giai đoạn 2 di chuyển theo tốc độ hành quân thực tế và dễ bị hư hại bởi xạ thủ `B40` địch nấp hai bên sườn.
   - Người chơi phải đi song song ở cự ly chiến thuật (tận dụng giáp thép làm vật che di động nhưng tránh quá sát vùng nổ văng mảnh), ưu tiên diệt tổ B40 bằng `AKM` / `RPD` để giữ nguyên hỏa lực pháo 100mm dọn hầm địch phía trước.
2. **Vượt Sông & Đổ Bộ Bãi Cát Đêm Không Pháo Sáng (Màn 05 & Màn 07):**
   - Kết hợp cơ chế **ngụy trang bụi rậm (`stealth_factor <= 0.20` khi nằm bò `<= 1.1 m/s`)** và **tầm nhìn địch `110 deg` công bằng** (`EnemyAIController`): cho phép người chơi áp sát triệt hạ ổ cối bờ tây Neak Luong hoặc leo sườn đá Bokor theo lối đánh bí mật bất ngờ thay vì đâm đầu trực diện vào lưới lửa DShK.
3. **Chiến Đấu Đô Thị Bỏ Trống & Kỷ Luật Bảo Vệ Thường Dân (Màn 06 & Màn 08):**
   - Trong Màn 06 (cổng chùa Phnôm Pênh) và Màn 08 (khúc cua Leach), sự xuất hiện của thường dân Campuchia buộc người chơi bỏ thói quen xả đạn bừa bãi: chuyển `SelectorSwitch` AKM sang chế độ điểm xạ `SEMI`, dùng khói che đường rút cho dân thay vì ném lựu đạn nổ `F1` bừa bãi vào khu vực có dân.
4. **Rừng Cháy, Khói Mù & Mối Đe Dọa Mìn Bẫy Sơ Khai (Màn 08):**
   - Giới thiệu sớm cơ chế **bẫy mìn vướng dây (tripwire)** và **xạ thủ bắn tỉa ẩn trong tán lá** — tiền đề trực tiếp để chuyển mượt sang cuộc chiến tranh mìn khốc liệt suốt Giai đoạn 3 (1979–1983).
   - Khói rừng cháy tạo vùng suy giảm tầm nhìn tự nhiên đồng thời làm nổi bật âm thanh rít đạn và tiếng bước chân giẫm cành khô (`WOOD` / `DIRT`).
5. **Trải Nghiệm Kéo Cứu & Chuyển Giao Quyền Chỉ Huy (Màn 08):**
   - Tận dụng cơ chế `Drag-Revive` sẵn có cho kịch bản cảm xúc nhất giai đoạn (kéo `HUNG-30` dưới màn khói); ngay sau phân đoạn này, hệ thống thoại phản hồi khi người chơi phát lệnh (`order_advance`, `order_suppress`, `order_hold`, `order_smoke`, `order_breach`) cập nhật bộ câu thoại mới gọi `QUAN-31` là Tiểu đội trưởng.

### 5.2 Hệ Thống Kẻ Địch Mới Xuất Hiện Trong Giai Đoạn 2

| Archetype Địch Mới | Màn Xuất Hiện | Trang Bị & Hành Vi Chiến Thuật | Cách Khắc Chế Chuẩn MilSim |
| :--- | :--- | :--- | :--- |
| **Kíp Thiết Giáp Địch (`kr_m113_apc`)** | Màn 06 (shipped), Màn 08 | Xe thiết giáp M113 chiến lợi phẩm địch sử dụng, gắn đại liên 12.7mm trên tháp, cơ động theo waypoint giữa đại lộ hoặc chôn nửa thân làm lô cốt thép ở Leach | Ping mục tiêu phối hợp pháo T-54 ta hoặc dùng `B41` bắn ngang sườn/đuôi xe; dùng khói cắt góc ngắm đại liên 12.7mm |
| **Khẩu Đội Cối 82mm & Pháo 105mm Cản Hậu (`kr_mortar_crew`, `kr_artillery_crew`)** | Màn 05, 06, 08 | Đặt sau đê đất, tường gạch hoặc sườn đồi khuất tầm nhìn trực tiếp; có thời gian nạp đạn và âm thanh đề-pa cảnh báo rõ ràng trước khi đạn rít xuống | Đọc tiếng đề-pa để chạy vào rãnh đất/vật che cứng; tổ chức vòng sườn áp sát hoặc gọi phản pháo bằng ống nhòm cối 82mm |
| **Xạ Thủ Bắn Tỉa Rừng Cháy (`kr_forest_marksman`)** | Màn 08 | Ẩn nấp sau gốc cây dầu cháy và ụ đá trên cao tại Amleang – Leach, mặc áo bà ba đen lẫn vào màu tro than, bắn phát một độ sát thương cao rồi đổi vị trí | Không đứng yên ở bãi trống; dùng `RPD` của `NAM-32` bắn chế áp tán cây/vị trí chớp lửa đầu nòng rồi dùng `M79` hoặc di chuyển bọc sườn |
| **Tổ Gài Mìn & Đốt Rừng Cản Hậu (`kr_sapper_ambusher`)** | Màn 07 (Kampong Speu), Màn 08 (Leach) | Xuất hiện khi địch thất thế rút lui: đặt dây vướng nổ dọc lối mòn hẹp, ném mồi lửa và đánh úp bằng `B40` tầm gần | Giảm tốc độ hành quân ở địa hình hẹp, lắng nghe cảnh báo của `DUNG-33` và `SOKHA`, bắn kích nổ dây vướng từ cự ly an toàn `> 10m` |
| **Đồng Minh Phối Hợp Mới (`ufnsk_scout_sokha`, `vn_naval_infantry_126`)** | Màn 06 (`SOKHA`), Màn 07 (HQĐB 126 + `SOKHA`), Màn 08 (`SOKHA`) | `SOKHA` hỗ trợ trinh sát, đánh dấu địch/dân thường và tung khói cứu nguy; lính HQĐB 126 mặc áo sọc thủy thủ phối hợp đánh chốt ven biển Bokor – Kampot | Giữ an toàn cho đồng minh để mở tuyến vòng sườn và nghe lời gọi cảnh báo địa hình bằng tiếng Khmer |

---

## 6. Ghi Chú Kỹ Thuật Cho Studio `taynam77-studio`

> Toàn bộ thiết kế 4 màn chơi Giai đoạn 2 tuân thủ nghiêm ngặt `ADR-0007`, `ART_BIBLE.md` và ngân sách hiệu năng cứng của Godot `4.7.2` (Forward Mobile / iOS Metal, **60 FPS**, Peak **`< 350` Draw Calls**, Base `.ipa < 150 MB`, mỗi gói DLC Asset-Only `.pck < 1.8 GB` đóng gói nén VRAM ASTC).

### 6.1 Dữ Liệu Địa Hình Vệ Tinh DEM + OSM Lọc Lịch Sử (Thập Niên 1970)
- **Màn 05 (`pack_ch06_neak_loeung.pck` — `11.08 N, 105.79 E` & `11.26 N, 105.28 E`):**
  - Lấy Copernicus DEM 30m vùng hạ lưu Mê Kông: chú ý **bỏ toàn bộ cây cầu dây văng Tsubasa (Neak Luong xây năm 2015)** khỏi dữ liệu OSM! Năm 1979 chỉ có **bến phà bê tông dốc và mặt sông Mê Kông thoáng hoàn toàn**.
  - Lọc bỏ khu đô thị mới hai bên bến phà, chỉ giữ đường QL1 đất đỏ rải nhựa hẹp, nhà sàn gỗ lợp lá/tôn cũ và đê đất chống lũ.
- **Màn 06 (`ch05_phnom_penh_1979` / `pack_ch05_phnom_penh.pck` — `11.55 N, 104.92 E`):**
  - Giữ tương thích ngược 100% với tệp `data/chapters/ch05_phnom_penh_1979.json` hiện có (`vn_t54_01`, `vn_m113_01`, `kr_m113_02`, `bunker_command_01`, 3 objective tuần tự).
  - **Hành động đồng bộ Zero Flares khi nâng cấp Giai đoạn B:** Thay hiệu ứng `phnompenh_victory_flare` từ pháo sáng bay lên thành **cột khói đỏ tín hiệu mặt đất + cờ chiến thắng dựng tại tâm Quảng trường**, vừa tôn trọng cấu trúc JSON vừa giữ vững tuyệt đối luật Zero Parachute Flares.
  - Lọc sạch mọi cao ốc hiện đại hậu 2000 trên OSM Phnôm Pênh; tái hiện dãy nhà phố thuộc địa Đông Dương 2–3 tầng bỏ hoang, tường rêu loang lổ và cỏ mọc xuyên vết nứt nhựa đường.
- **Màn 07 (`pack_ch08_phu_quoc.pck` — `10.61 N, 103.52 E` & `11.45 N, 104.52 E`):**
  - Lấy dải DEM chân núi Bokor đổ thẳng xuống bờ biển Kampot – vịnh Thái Lan (tạo độ dốc tự nhiên cho Beat 1) và bãi cảng công nghiệp thô sơ thập niên 1970 tại Kampong Som (loại bỏ cần cẩu container hiện đại và khu nghỉ dưỡng mới).
  - Khu Kampong Speu lọc bỏ quốc lộ 4 làn mới, giữ mặt đường nhựa 2 làn rải đá dăm, ngã tư thị xã cũ và chiến hào chữ chi.
- **Màn 08 (`pack_ch09_leach_1979.pck` — `12.35 N, 103.75 E`):**
  - Dùng Copernicus DEM vùng chân dãy Phnum Kravanh (độ cao địa hình biến thiên mạnh `height_amp` cao hơn các màn đồng bằng, tạo thung lũng lòng chảo và sườn đồi cối rõ ràng).
  - Dùng `MultiMeshInstance3D` gộp thân cây dầu cháy đen + tán lá khô (`alphaMode="MASK"`, `doubleSided=true`) để giữ **Draw Calls `< 280`** ngay cả khi có nhiều hạt tàn tro và màn khói cháy rừng nhẹ.

### 6.2 Danh Mục Tài Sản Cần Sản Xuất Cho Giai Đoạn B

| Bộ Phận Phụ Trách | Hạng Mục Tài Sản Mới / Mở Rộng | Tiêu Chuẩn Kỹ Thuật Bắt Buộc |
| :--- | :--- | :--- |
| **`art-blender-lead`** | 1. Biến thể nhân vật `ufnsk_sokha_body.glb` (áo quân phục xanh nhạt/krama hoặc băng nhận diện UFNSK, cùng rig 53 xương MPFB2)<br>2. Biến thể `vn_naval_infantry_126.glb` (áo sọc thủy thủ dưới áo dã chiến, mũ sắt/mũ cối)<br>3. Thường dân Campuchia `civ_khmer_refugee.glb` (2–3 biến thể tuổi/giới tính, phục vụ setpiece cứu dân Màn 06 & Màn 08)<br>4. Tài sản môi trường: cầu sắt Don So bán phá hủy, dốc bến phà bê tông + tàu đổ bộ sông, nhà kho tôn cảng Kampong Som, thân cây dầu cháy đen, pháo 105mm cố định, dây mìn vướng nổ | Chuẩn hóa trục `-Z forward`, PNG lossless cho toàn bộ `normal/roughness/metallic`, albedo JPEG `q=88` không ICC profile, `roughness >= 0.84` cho vải quân phục, không dùng `alphaMode=BLEND` cho tán lá; tổng Draw Calls thực chiến `< 350` |
| **`eng-ux-av`** | 1. Bộ thoại lồng tiếng HQ tiếng Việt bổ sung vào `pack_audio_hq.pck` (44.1 kHz stereo): giọng `SOKHA` tiếng Việt pha âm sắc Khmer chân thành + vài câu hô kêu gọi bà con bằng tiếng Khmer chuẩn bản địa<br>2. Bộ câu thoại **chuyển giao chỉ huy** sau Màn 08 (`NAM-32` & `DUNG-33` gọi `QUAN-31` là Tiểu đội trưởng, không còn giọng `HUNG-30` trong đội hình tác chiến)<br>3. Hiệu ứng âm thanh môi trường đặc trưng: sóng vỗ sông Mê Kông đêm + máy tàu đổ bộ (Màn 05), tiếng gió rít qua phố hoang Phnôm Pênh (Màn 06), tiếng sóng biển + tiếng nổ trầm pháo tàu 130mm từ xa (Màn 07), tiếng lửa rừng lép bép + tiếng rít cối 82mm sát đầu + hiệu ứng ù tai an toàn `<= -14 dB` khi `HUNG-30` bị thương (Màn 08) | Giữ nguyên ngân sách zero-allocation voice pool của Audio Engine v3.7.0 (`36` 3D + `14` 2D + `12` loop/VO), có trọng tài chống nói chồng và đóng băng trễ âm khi Pause (`PROCESS_MODE_PAUSABLE`) |
| **`eng-ai-world` & `eng-gameplay`** | 1. Tích hợp `Setpiece Director` + `Mid-Mission Checkpoint` (được xây sẵn ở `v3.9.0`) cho chuỗi chuyển cảnh dài (Don So -> Neak Luong; Bokor -> Kampong Som -> Kampong Speu; Amleang -> Leach)<br>2. Cơ chế bẫy mìn vướng dây nhẹ (cảnh báo thoại AI + bắn phá từ xa) và điểm bảo vệ thường dân (chặn bắn nhầm/cảnh báo kỷ luật)<br>3. Sự kiện chuyển quyền chỉ huy Tiểu đội trưởng cho `QUAN-31` lưu bền trong `CampaignState.gd` từ cuối Màn 08 trở về sau | 100% logic `.gd` nằm trong Base `.ipa` (Asset-Only `.pck` tuyệt đối không chứa script); giữ `0` leak, `0` script error, khóa cò súng khi mở ống nhòm cối 82mm |

---

## 7. Điểm Nối Sang Giai Đoạn 3 & Nguồn Tư Liệu Lịch Sử Đối Chiếu

### 7.1 Điểm Chuyển Giao Sang Giai Đoạn 3 (Tháng 05/1979 — Lên Mặt Trận 479)
Đầu tháng **05/1979**, cơn mưa đầu mùa bất chợt đổ xuống vùng chân núi Pursat, gội sạch mùi khói cháy rừng trên dãy Phnum Kravanh. Trên tấm bản đồ hành quân vừa được ban tác chiến giao xuống, toàn bộ chiến trường Campuchia đã bước sang một trang mới hoàn toàn:
- Quân đoàn 2 đã về bảo vệ Hà Nội; Quân đoàn 3 đang chuẩn bị bàn giao địa bàn để rút về biên giới phía Bắc vào tháng 06/1979.
- Bốn lực lượng ở lại Campuchia — Quân khu 5, Quân khu 7, Quân đoàn 4 và Quân khu 9 — chính thức tổ chức lại thành **4 Mặt trận: 579, 779, 479 và 979** nhằm vừa truy quét khoảng 30.000 tàn quân Khmer Đỏ ẩn náu dọc biên giới Thái Lan, vừa thực hiện nhiệm vụ giúp nhân dân Campuchia hồi sinh từ con số không theo phương châm giai đoạn đầu: **"Việt Nam làm giúp Campuchia"**.

Trong cơn mưa rừng lất phất bên trục Quốc lộ 5, **Trung sĩ Trần Minh Quân (`QUAN-31`)** lần đầu tiên kiểm tra quân số và cơ số đạn của Tiểu đội 3 với tư cách **Tiểu đội trưởng**. Trước mặt anh chỉ còn ba gương mặt quen thuộc: `NAM-32` vác khẩu RPD khoác tấm ni-lông đi mưa, `DUNG-33` ôm chặt túi quân y chứa cuốn sổ ghi tên đồng đội, và `SOKHA` đứng nghiêm với khẩu AK đã lau sạch bùn đất Leach. Thiếu đi dáng đứng vững chãi của anh cả `HUNG-30`, đội hình bốn người chợt thấy trống trải lạ thường — và lệnh điều động vừa về: **Tiểu đội 3 chuyển thuộc đội hình Mặt trận 479, hành quân lên hướng Tây Bắc sát biên giới Thái Lan**, nơi tiểu đội sẽ tiếp nhận quân số bổ sung mới và bước vào cuộc chiến mìn rừng, trại biên giới đầy cam go suốt nhiều năm tiếp theo (mở đầu **Giai đoạn 3: 06/1979 – 12/1983**).

### 7.2 Nguồn Tư Liệu Lịch Sử Đối Chiếu & Phân Tách Hư Cấu Nghệ Thuật

**Tài liệu lịch sử đối chiếu trực tiếp:**
1. Wikipedia tiếng Việt: *Chiến tranh biên giới Việt Nam – Campuchia* (các mục: *Lực lượng hai bên*, *Chiến dịch phản công tháng 12/1978 – tháng 1/1979*, *Đánh chiếm bờ đông sông Mekong*, *Đánh chiếm Phnôm Pênh*, *Hướng nam Sihanoukville*, *Kết quả*, *Truy quét tàn quân Khmer Đỏ tháng 1/1979 – tháng 5/1979*, *Đánh Siem Reap và Battambang*, *Khu vực Tây Nam*, *Thành lập chính quyền mới tại Campuchia*, *Căng thẳng biên giới với Thái Lan*, *Phản ứng quốc tế*, *Hoạt động hỗ trợ tại Campuchia của quân tình nguyện Việt Nam*).
2. Wikipedia tiếng Việt: *Xung đột Thái Lan – Việt Nam (1979–1989)* (phần bối cảnh năm 1979 sau khi Khmer Đỏ rút về biên giới Thái Lan).

**Bảng phân tách minh bạch giữa Lịch sử thực tế & Hư cấu nghệ thuật:**

| Thành Phần | Lịch Sử Thực Tế (Xác Thực Từ Tư Liệu Wikipedia) | Hư Cấu Nghệ Thuật (Phục Vụ Cốt Truyện Tiểu Đội 3) |
| :--- | :--- | :--- |
| **Chiến dịch & Mốc ngày** | Toàn bộ mốc thời gian (`23/12/1978`, `25/12`, `01–03/01` Don So, `06/01` Neak Luong & Kampong Cham, `07/01` Phnôm Pênh & đổ bộ Bokor, `08/01` thành lập Hội đồng Nhân dân Cách mạng, `09–15/01` Kampot/Ream/Kampong Som, `10–12/01` Siem Reap/Sisophon/Battambang, `17/01` Koh Kong, `21/01–07/02` Kampong Speu, `17/03` Thiếu tướng Nguyễn Kim Tuấn hy sinh, `28/03` Tasanh, `29/04/1979` Leach) và việc lập 4 Mặt trận 579/779/479/979 | Việc điều động linh hoạt một tiểu đội xung kích duy nhất (**Tiểu đội 3 - Bão Lửa**) phối thuộc liên tiếp qua mũi Sư đoàn 7 QĐ4 (Don So – Neak Luong – Phnôm Pênh), Trung đoàn 66 Sư đoàn 304 (Bokor – Kampong Som), Sư đoàn 341 (Kampong Speu) và Sư đoàn 9 QĐ4 (Amleang – Leach) để người chơi được trải nghiệm trọn vẹn bức tranh toàn cảnh Giai đoạn 2 trong 4 màn chơi liền mạch |
| **Nhân vật & Đơn vị** | Các tướng lĩnh và đơn vị thực tế: Trung tướng Lê Trọng Tấn, Trung tướng Lê Đức Anh, Thiếu tướng Đoàn Khuê, Thiếu tướng Nguyễn Kim Tuấn, Thiếu tướng Hoàng Cầm, Thiếu tướng Nguyễn Hữu An, Thiếu tướng Lê Linh, Thiếu tướng Nguyễn Chánh; các Quân đoàn 2, 3, 4, Quân khu 5, 7, 9, Lữ đoàn HQĐB 101 & 126, Đoàn 901, các sư đoàn chủ lực VN & Khmer Đỏ, cùng Mặt trận UFNSK và Hội đồng do Heng Samrin làm Chủ tịch | 5 nhân vật tuyến Tiểu đội 3 (`QUAN-31`, `HUNG-30`, `NAM-32`, `DUNG-33`, `SOKHA`), cuốn sổ tay quân y của `DUNG-33`, cuộc giải cứu thường dân tại cổng chùa Phnôm Pênh, và biến cố `HUNG-30` bị thương nặng ở chân tại trận Leach bàn giao quyền Tiểu đội trưởng cho `QUAN-31` |
| **Cân bằng trận đánh Màn 06** | Lịch sử ghi nhận ngày 07/01/1979 Phnôm Pênh cơ bản bỏ trống do bộ máy Pol Pot tháo chạy vội, quân VN từ Neak Luong tiến vào không gặp kháng cự đáng kể ở quy mô toàn thành phố; khoảng 40.000 dân và lính Khmer Đỏ bị bỏ mặc tự thân vận động | Trong Màn 06 (`ch05_phnom_penh_1979`), trận giao tranh cửa ngõ đại lộ với xe M113 và hầm chỉ huy (vốn đã shipped trong game) được hợp lý hóa lịch sử thành **một cụm cản hậu ngoan cố bị ban lãnh đạo Pol Pot bỏ rơi ở cửa ngõ**, đồng thời khắc họa rõ nét bầu không khí rợn người của thủ đô bỏ trống và số phận những thường dân Campuchia bị kẹt lại |
