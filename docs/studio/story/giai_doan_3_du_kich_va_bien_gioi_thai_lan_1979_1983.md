# GIAI ĐOẠN 3 (06/1979 – 12/1983): MẶT TRẬN 479, CHIẾN TRANH DU KÍCH & NGỌN LỬA BIÊN GIỚI THÁI LAN

> **Dự án:** Chiến Trường Tây Nam 77-79: Tiểu Đội Xung Kích (Godot 4.7.2 Mobile Tactical FPS)
> **Tài liệu:** Hồ sơ Cốt truyện & Thiết kế Màn chơi — Giai đoạn 3/5 (Màn 09 đến Màn 12)
> **Phụ trách:** Department 1 (`ld-historian`) — Tay Nam 77 Game Studio
> **Tiêu chuẩn kiểm duyệt:** Đối chiếu nghiêm ngặt tư liệu Wikipedia, tách bạch Lịch sử thực tế và Hư cấu nghệ thuật Tiểu đội 3, tuân thủ tuyệt đối quy chuẩn Zero Parachute Flares và Pure MilSim.

---

## 1. HỒ SƠ TỔNG QUAN GIAI ĐOẠN 3

| Hạng mục | Nội dung chuẩn hóa |
| :--- | :--- |
| **Mốc thời gian** | Tháng 06/1979 đến đêm ngày 27/12/1983 (4 năm rưỡi chiến tranh dai dẳng) |
| **Chủ đề cảm xúc cốt lõi** | *Sức bền giữa cuộc chiến không hồi kết — Học làm người chỉ huy, sống chung với mìn rừng, giữ nhân tính giữa làn đạn chồng chéo và gieo mầm tự chủ cho bạn.* |
| **Phạm vi địa lý** | Địa bàn **Mặt trận 479** (Tây Bắc Campuchia — Battambang, Banteay Meanchey, Siem Reap, Pursat) dọc tuyến biên giới Thái Lan – Campuchia: Ban Laem (Chanthaburi), Ban Non Mak Mun & Nong Chan (Sa Kaeo), Sokh San (giáp Trat), Phnom Malai, nội địa Kampong Thom / Takéo, Yeang Dangkum, O'Bok, Phnom Chat, Chamkar Kor, và làng Thmar Puok. |
| **Phương châm chiến lược** | Chuyển dịch từ **"Việt Nam làm giúp Campuchia"** (1979–1981) sang **"Ta, bạn cùng làm"** (1982–1983). |
| **Vai trò trong 5 Giai đoạn** | Là bản lề biến chuyển chiến tranh: kết thúc giai đoạn hành quân thần tốc lật đổ chế độ diệt chủng (Giai đoạn 2), mở ra thực tại khắc nghiệt của chiến tranh du kích tiêu hao, bao vây cấm vận quốc tế, xung đột biên giới Thái – Việt và tích lũy thế trận tăng – thiết giáp chuẩn bị cho đại chiến dịch mùa khô quyết định (Giai đoạn 4: 1984–1985). |
| **Liên kết đầu vào (từ Giai đoạn 2)** | Tiếp nối trực tiếp tháng 05/1979 sau trận Leach (04/1979): Thượng sĩ **Lê Văn Hùng (`HUNG-30`)** bị thương nặng ở chân khi che mảnh cối cho đồng đội và dân thường, buộc chuyển tuyến sau về công tác tham mưu Mặt trận 479; **Trần Minh Quân (`QUAN-31`)** lần đầu gánh trọn trọng trách Tiểu đội trưởng Tiểu đội 3 – Bão Lửa hành quân lên Tây Bắc. |
| **Liên kết đầu ra (sang Giai đoạn 4)** | Khép lại đêm 27/12/1983 tại **làng Thmar Puok** (cách biên giới Thái Lan 16 dặm), nơi 350 bộ đội Việt Nam cùng đội hình xe tăng T-54 và xe bọc thép dàn quân dưới sương mùa khô, sẵn sàng mở màn chiến dịch mùa khô 1984–1985 (đèo Chong Phra Palai, Nong Samet, Ampil, Phnom Malai). |
| **Phân bổ màn chơi** | 4 Màn chơi chính: **Màn 09** (`pack_ch10_ban_laem_1979`), **Màn 10** (`pack_ch11_non_mak_mun_1980`), **Màn 11** (`pack_ch12_sokh_san_1982`), **Màn 12** (`pack_ch13_phnom_chat_1983`). |

---

## 2. BỐI CẢNH LỊCH SỬ CHUẨN HÓA (ĐỐI CHIẾU WIKIPEDIA)

### 2.1. Bảng niên biểu sự kiện lịch sử (04/1979 – 12/1983)

| Thời gian | Sự kiện lịch sử thực tế (đối chiếu 2 bài Wikipedia) | Ý nghĩa chiến lược & liên hệ cốt truyện |
| :--- | :--- | :--- |
| **04/1979** | Lực lượng Việt Nam tại Campuchia tổ chức lại còn Quân khu 5, Quân khu 7, Quân đoàn 4, Quân khu 9, hình thành **4 Mặt trận: 579, 779, 479 và 979**. | Tiểu đội 3 được biên chế lên **Mặt trận 479** đảm trách hướng Tây Bắc sát biên giới Thái Lan. |
| **Đầu 1979** | Đặng Tiểu Bình bí mật cử Cảnh Biểu và Thứ trưởng Ngoại giao Hàn Niệm Long sang Bangkok hội đàm với Thủ tướng Thái Kriangsak Chomanan tại căn cứ không quân Utapao; Thái Lan đồng ý cho Trung Quốc dùng lãnh thổ tiếp tế Khmer Đỏ qua **cảng Sattahip và Klong Yai**. Mỹ chuyển cho Thái đạn dược trị giá 11,3 triệu USD, thúc đẩy giao F-5E và nâng mức bán vũ khí từ 30 lên 50 triệu USD/năm. | Tàn quân Khmer Đỏ có đất đứng chân, nguồn tiếp tế 80 triệu USD/năm từ Trung Quốc cùng lương thực từ Chương trình Lương thực Thế giới (WFP) dưới sức ép của Mỹ cho 20.000–40.000 lính Khmer Đỏ. |
| **21/09/1979** | Đại hội đồng Liên Hợp Quốc bỏ phiếu ghế đại diện Campuchia: 71 phiếu ủng hộ Khmer Đỏ (TQ, Mỹ, 5 nước ASEAN...), 35 phiếu ủng hộ CHND Campuchia (VN, Liên Xô và 33 nước), 34 phiếu trắng, 12 không bỏ phiếu. | Việt Nam bị cô lập về ngoại giao và chịu cấm vận kinh tế từ Mỹ, ADB và World Bank; Khmer Đỏ giữ ghế LHQ tới năm 1990. |
| **10/1979** | Quân Việt Nam mở cuộc tấn công lớn vào các vị trí trú ẩn của Khmer Đỏ tại vùng núi biên giới, đẩy hàng ngàn binh lính Khmer Đỏ cùng gia đình và dân thường về biên giới Thái Lan. | Bối cảnh mở đầu **Màn 09**, giai đoạn chiến tranh mìn bộ binh bắt đầu bùng phát dữ dội. |
| **08/11/1979** | Pháo binh Thái Lan nã vào khu trại tị nạn Nong Chan (Khok Sung, Sa Kaeo), làm khoảng 100 người chết. | Đẩy căng thẳng vùng biên và bi kịch dân tị nạn lên mức báo động. |
| **12/11/1979** | Việt Nam tấn công vào **Ban Laem** (Pong Nam Ron, Chanthaburi), đẩy **5.000 binh lính và thường dân Khmer Đỏ** qua biên giới Thái Lan (một nửa chuyển về Kamput Holding Center). | Cao trào chiến đấu của **Màn 09**. |
| **14/11/1979** | ĐHĐ LHQ thông qua Nghị quyết 34/22 (91 thuận, 21 chống, 29 trắng) kêu gọi ngừng bắn, rút lực lượng nước ngoài (không nêu đích danh) và tái định cư dân tị nạn. | Việt Nam khẳng định làm nghĩa vụ quốc tế bảo vệ quyền con người theo đề nghị của CHND Campuchia. |
| **01/1980** | Chiến dịch quân sự vào Khmer Đỏ tại Phnom Chhat bắt đầu; Khmer Đỏ tái xâm nhập từ Thái Lan khoảng 3.000–4.000 quân. Đến cuối 1980, Khmer Đỏ hồi phục lên **20.000–40.000 quân**. | Hy vọng truy quét dứt điểm trong mùa khô 1979–1980 không thành; chiến tranh chuyển hẳn sang du kích dài ngày. |
| **23–26/06/1980** | Phản ứng với kế hoạch hồi hương người tị nạn, **200 bộ đội Việt Nam vượt biên lúc 02:00 sáng 23/06** vào **Ban Non Mak Mun – Nong Chan**. Trận đấu pháo 3 ngày làm ~200 người chết (22–130 lính Thái, 1 dân làng Thái, 72 bộ đội VN) cùng hàng trăm dân tị nạn thương vong giữa hai làn đạn. Ngày **24/06**, VN **bắn rơi 2 máy bay quân sự Thái Lan**. Ngày **26/06**, VN tạm giữ 2 quan chức cứu trợ (Robert Ashe và Tiến sĩ Pierre Perrin của ICRC) cùng 2 nhiếp ảnh gia Mỹ tại Nong Chan. | Trục sự kiện trung tâm của **Màn 10** — lần đầu bộ đội Việt Nam đối đầu trực diện hỏa lực chính quy và không quân Thái Lan giữa trại tị nạn quốc tế. |
| **22/10/1980** | ĐHĐ LHQ ra Nghị quyết 35/6 bày tỏ quan ngại xung đột lan sang Thái Lan và việc triển khai quân gần biên giới. | Áp lực quốc tế tiếp tục gia tăng đối với tuyến biên giới Mặt trận 479. |
| **04/01/1981** | 50–60 bộ đội Việt Nam vượt biên sâu nửa dặm, giao tranh 90 phút lúc sáng sớm với đội tuần tra Thái Lan (2 lính Thái chết, 1 bị thương). Thái Lan điều quân tiếp viện và báo động toàn tuyến. | Phân đoạn mở màn của **Màn 11**, mở đầu chuỗi đụng độ tiêu hao 1981–1982. |
| **Mùa xuân 1981** | CHND Campuchia thông qua hiến pháp mới, bầu 117 đại biểu quốc hội (Heng Samrin làm Chủ tịch nước, Hun Sen làm Bộ trưởng Ngoại giao), thành lập 3 sư đoàn quân đội mới nhưng an ninh vẫn dựa chủ yếu vào 180.000 quân Việt Nam (nòng cốt là Quân đoàn 4) dưới quyền Thượng tướng Lê Đức Anh. Cuối 1981, chiến tranh du kích Khmer Đỏ lan rộng. | Cơ sở lịch sử cho vai trò của **Trung úy SOKHA** trong quân đội CHND Campuchia (KPRAF) non trẻ. |
| **03/1982 & Năm 1982** | Đầu tháng 03/1982, hơn 300 lính VN vượt biên giao tranh biên phòng Thái. Trong năm 1982, **Sư đoàn 7 Việt Nam** mở chiến dịch dữ dội nhất kể từ 1979 đánh hạ **trại Sokh San của KPNLF**; cùng năm, nỗ lực đánh chiếm **Phnom Malai** bất thành. Ngày 21/10/1982, VN bắn cảnh cáo máy bay trinh sát Thái. | Hai chiến dịch xương sống giữa **Màn 11** (chiến thắng Sokh San và bài học xương máu ở Phnom Malai). |
| **07/1982 & 28/10/1982** | Tháng 07/1982, Việt Nam tuyên bố **rút quân từng phần đơn phương và vô điều kiện**. Khmer Đỏ lập tức tăng cường tiến công tại **Kampot, Takéo, Kampong Cham và Kampong Thom**; quân đội CHND Campuchia yếu ớt không chống đỡ nổi, khiến tình hình 1983 xấu đi và VN phải ngừng rút quân. Ngày 28/10/1982, LHQ ra Nghị quyết 37/6 thừa nhận cần giải pháp chính trị toàn diện trước khi rút quân. | Bước ngoặt cảm xúc cuối **Màn 11**: Tiểu đội 3 quay lại cứu đơn vị của SOKHA khỏi vỡ trận. |
| **01/1983** | Quân CHND Campuchia có VN yểm trợ mở đợt tấn công lớn vào **CGDK** (Liên minh 3 phe: Khmer Đỏ của Pol Pot, KPNLF của Son Sann, MOULINAKA của Sihanouk); >47.000 dân chạy sang Thái. Ngày **16/01**: VN tái chiếm **Yeang Dangkum**. Ngày **21/01**: pháo VN buộc Khmer Đỏ ở **O'Bok** dời trại sang Thái. Ngày **31/01**: **4.000 quân VN + xe thiết giáp** giao tranh **36 giờ** phá hủy **Nong Chan** (đối đầu 2.000 quân KPNLF & MOULINAKA; 24.000 dân di tản; Bệnh viện Khao-I-Dang tiếp nhận 100 thương binh dân sự; ít nhất 50 đạn pháo rơi sang đất Thái làm chết 1 nông dân 66 tuổi). | Nửa đầu của **Màn 12** — từ Yeang Dangkum, O'Bok đến 36 giờ kịch chiến Nong Chan. |
| **31/03 – 03/04/1983** | **1.000 quân VN + 600 quân CHND Campuchia + xe tăng T-54** cùng pháo binh và rocket đánh phá **Phnom Chat** (Ta Phraya, Sa Kaeo) và **Chamkar Kor** (30 thường dân chết, ~300 bị thương, ~22.000 dân sơ tán lên Red Hill; Trại David của Sihanouk bị đánh, dân chạy lên Green Hill; **1 máy bay phản lực Thái Lan bị bắn rơi**). Ngày **03/04**: 100 quân VN đánh giáp lá cà biên phòng Thái (5 lính Thái chết, 8 bị thương); **cuộc tấn công trại Ampil (trụ sở KPNLF) bị hủy bỏ** vì kho xăng phục vụ chiến dịch bị KPNLF phá hủy tuần trước. | Nửa sau và cao trào hiệp đồng binh chủng của **Màn 12**, khép lại bằng bài học hậu cần nhiên liệu ở hướng Ampil. |
| **27/12/1983** | **350 quân Việt Nam cùng xe tăng T-54 và xe bọc thép** triển khai tới **làng Thmar Puok** (đối diện Phnom Chat, cách căn cứ CGDK 14 dặm về phía đông nam, cách biên giới Thái 16 dặm). Cùng tháng 12, giao tranh biên giới tiếp diễn và tàu chiến VN bắt giữ 5 tàu cá Thái (130 ngư dân) cách bờ biển VN ~20 dặm. (Trước đó 27/10/1983, LHQ ra Nghị quyết 38/3). | Cảnh kết chuyển giao **Màn 12** sang Giai đoạn 4 (Đại chiến dịch mùa khô 1984–1985). |

### 2.2. Cục diện quân sự – ngoại giao và cuộc sống người lính 1979–1983

Nếu Giai đoạn 2 (12/1978 – 05/1979) là những mũi thọc sâu thần tốc đạp tan bộ máy diệt chủng trong vòng vài tuần, thì Giai đoạn 3 (06/1979 – 12/1983) lại là cơn ác mộng âm ỉ kéo dài hơn bốn năm trời. Việt Nam rơi vào thế hai đầu thọ địch về cả ngoại giao lẫn kinh tế: bị cấm vận ngặt nghèo, các tổ chức tài chính quốc tế ngừng cho vay, trong khi một liên minh không chính thức giữa Trung Quốc, Hoa Kỳ và Thái Lan bơm hàng chục triệu USD, vũ khí qua hai cảng **Sattahip** và **Klong Yai**, tình báo vệ tinh và lương thực cứu trợ vào dọc tuyến trại tị nạn biên giới. Đáng sợ nhất đối với bộ binh tuyến đầu là **hàng triệu quả mìn bộ binh** do lực lượng đặc nhiệm Mỹ và Anh hướng dẫn Khmer Đỏ cài dày đặc khắp rừng khộp, bờ suối, đường mòn miền Tây Campuchia.

Trên bàn ngoại giao, lập trường hai bên Thái – Việt rơi vào thế giằng co lạnh buốt: Bộ trưởng Ngoại giao Thái Lan tuyên bố trên lãnh thổ Thái không hề có Khmer Đỏ mà chỉ có dân tị nạn, còn Khmer Đỏ chỉ ở trên đất Campuchia; phía Việt Nam đáp trả dứt khoát rằng quân tình nguyện chỉ đánh vào nơi có Khmer Đỏ, nơi bị tấn công là lãnh thổ Campuchia nên Thái Lan không có quyền phản đối. Thế giằng co ngôn từ đó đặt người lính bộ binh Việt Nam vào những trận địa ngặt nghèo chưa từng có: kẻ địch nấp lẫn trong các trại tị nạn hàng chục ngàn người dân, phía sau lưng họ là pháo binh và không quân của Quân đội Hoàng gia Thái Lan, còn bên cạnh lại có nhân viên Chữ thập đỏ Quốc tế (ICRC) và phóng viên phương Tây.

Song song với khói lửa biên giới là mặt trận thầm lặng cứu một dân tộc từ đống tro tàn. Hàng ngàn kỹ thuật viên, bác sĩ, cán bộ và bộ đội tình nguyện Việt Nam khôi phục điện nước, đường sắt, trạm xá, trường học, khơi lại từng giếng nước sạch và dựng lại từng mái nhà tranh cho hàng triệu người dân Campuchia hồi hương. Dưới chỉ đạo của Bộ Quốc phòng, bộ đội đi qua hai chặng lớn trong giai đoạn này: từ **"Việt Nam làm giúp Campuchia"** (đánh giặc, dựng chính quyền, giúp dân sản xuất) tiến lên **"Ta, bạn cùng làm"** khi những trung đoàn đầu tiên của Quân đội CHND Campuchia (KPRAF) bắt đầu ra trận. Cú vấp đau đớn của đợt rút quân thử nghiệm tháng 07/1982 chứng minh con đường trưởng thành của bạn không thể đốt cháy giai đoạn — nhưng đến tháng 03/1983 tại Phnom Chat, 600 lính KPRAF đã biết bám sườn xe tăng T-54 đánh thắng cùng 1.000 bộ đội Việt Nam.

---

## 3. CUNG BẬC PHÁT TRIỂN NHÂN VẬT TIỂU ĐỘI 3 & ĐỒNG ĐỘI

| Nhân vật | Đầu Giai đoạn 3 (06/1979) | Bước ngoặt cốt lõi (1979–1983) | Cuối Giai đoạn 3 (12/1983) |
| :--- | :--- | :--- | :--- |
| **`QUAN-31` — Trần Minh Quân (Người chơi)** *(sn 1957, Tây Ninh)* | **Thượng sĩ**, lần đầu cầm quân với tư cách Tiểu đội trưởng Tiểu đội 3 sau khi `HUNG-30` bị thương nặng ở Leach. Còn nặng áp lực tâm lý: sợ mình không đủ bình tĩnh như anh Hùng, sợ quyết định sai một bước sẽ mất anh em trên bãi mìn. | Qua đêm 02:00 sáng Non Mak Mun (06/1980) giữ kỷ luật bảo vệ nhân viên ICRC giữa hỗn loạn, rút quân bảo toàn lực lượng ở Phnom Malai (1982), và quyết đoán quay đầu cứu đơn vị của `SOKHA` trong biến cố rút quân tháng 07/1982. | **Thiếu úy** (26 tuổi), Tiểu đội trưởng dày dạn của Mặt trận 479. Lời nói ngắn gọn, quyết đoán, biết đọc bản đồ địa hình, biết điều phối hỏa lực cối 82mm lẫn hiệp đồng T-54 — đã thực sự kế thừa xứng đáng cốt cách của `HUNG-30`. |
| **`NAM-32` — Nguyễn Hoàng Nam** *(sn 1956, An Giang)* | **Trung sĩ**, xạ thủ RPD kỳ cựu từng trải qua Ba Chúc và Phnôm Pênh. Tình nguyện ở lại Mặt trận 479 cùng Quân. Ít nói hơn thời 1977 nhưng trầm tĩnh, là cánh tay phải giữ kỷ luật đội hình. | Trận đấu pháo 3 ngày Non Mak Mun (1980) bị sức ép pháo làm ù tai trái suốt một tuần nhưng vẫn không rời khẩu RPD; tại Sokh San (1982) một mình ghìm đầu toán hỏa lực KPNLF cho cả tiểu đội vượt bãi trống. | **Trung sĩ kỳ cựu** (sắp nâng Thượng sĩ sang 1984), trở thành "tấm khiên hỏa lực" vững chãi nhất Tiểu đội 3, luôn âm thầm gánh phần hiểm nguy nhất để che chắn cho tân binh `MINH-34`. |
| **`DUNG-33` — Phạm Đức Dũng** *(sn 1957, Đồng Nai)* | **Trung sĩ**, công binh – quân y mang AKM, B41 và cuốn sổ tay quân y ghi tên đồng đội cùng dân lành đã cứu từ thời Xa Mát – Ba Chúc. Sống khỏe mạnh, điềm đạm và nhân hậu. | Trở thành người thầy trực tiếp kèm cặp `MINH-34` cách dùng que thuốn gỡ mìn bộ binh, dạy Minh nghe tiếng dây vướng nổ trong gió rừng; tự tay sơ cứu dân tị nạn bị thương ở Nong Chan và thương binh KPRAF ở Kampong Thom (1982). | **Trung sĩ** chuyên gia gỡ mìn & quân y nòng cốt, giữ cuốn sổ tay đã dày thêm hàng trăm cái tên Campuchia và Việt Nam. Tình anh em sâu nặng giữa Dũng và Minh trong giai đoạn này là nền cảm xúc cho cao trào bi tráng ở Giai đoạn 4 (02/1985). |
| **`MINH-34` — Vũ Quang Minh** *(sn 1962, Hà Nam Ninh)* | **XUẤT HIỆN ĐẦU MÀN 09 (10/1979):** Binh nhất tân binh 17–18 tuổi, gầy gò, vai đeo máy vô tuyến **PRC-25** và súng AKM, mới bổ sung lên Mặt trận 479. Sợ rừng tối, ám ảnh nhất là mìn bộ binh và mìn vướng nổ ẩn dưới lớp lá khộp khô. | Lần đầu thoát chết nhờ `DUNG-33` kịp kéo giật lại trước một sợi dây mìn vướng ở đường mòn Ban Laem (11/1979); vỡ giọng báo tọa độ cối 82mm giữa mưa đạn Non Mak Mun (06/1980); tự tay băng bó cho một chiến sĩ KPRAF bị thương năm 1982. | **Binh nhất -> chuẩn bị lên Hạ sĩ**, trinh sát thông tin sắc sảo, không còn run tay khi đối mặt chớp lửa đầu nòng địch hay tiếng rít đạn cối; thuộc lòng quy trình dò mìn của `DUNG-33` và gọi Dũng bằng hai tiếng thân thương *"anh Ba"*. |
| **`SOKHA` — Chan Sokha** *(sn 1958, Kampong Cham)* | **Trung úy** quân đội CHND Campuchia (KPRAF), trưởng thành từ cậu liên lạc UFNSK ở Phnôm Pênh (Màn 06). Nhiệt huyết nhưng đại đội mới lập còn thiếu kinh nghiệm tác chiến độc lập, đa số lính mới tuyển từ nông dân vừa thoát nạn diệt chủng. | **Cú sốc tháng 07/1982:** Khi VN thử rút quân từng phần, đơn vị của Sokha bị Khmer Đỏ phản kích đánh tan tác tại Kampong Thom; Sokha đau đớn tự trách mình chưa đủ sức bảo vệ đồng bào khi phải chờ Tiểu đội 3 quay lại giải vây. | Lột xác mạnh mẽ về bản lĩnh chỉ huy: tháng 03/1983 dẫn cánh quân KPRAF trong đội hình 600 lính bạn hiệp đồng ăn ý với 1.000 quân VN và xe tăng T-54 đánh chiếm Phnom Chat – Chamkar Kor theo đúng tinh thần *"Ta, bạn cùng làm"*. |
| **`HUNG-30` — Lê Văn Hùng** *(sn 1953, Nghệ An)* | **Đại úy** sĩ quan tác chiến / tham mưu tại Sở chỉ huy tiền phương Mặt trận 479. Vết thương chân từ trận Leach (04/1979) khiến anh đi tập tễnh nhẹ, không thể xung phong bộ binh nhưng đầu óc tác chiến sắc bén hơn bao giờ hết. | Chỉ huy điều phối qua sóng PRC-25 cho Tiểu đội 3 suốt 4 năm; là người trực tiếp truyền lệnh giữ kỷ luật bảo đảm an toàn cho đoàn ICRC ngày 26/06/1980 và đau đáu khi phải ký lệnh hủy trận đánh Ampil ngày 03/04/1983 vì mất kho xăng. | Cầu nối vững chắc giữa Sở chỉ huy Mặt trận 479 với mũi xung kích của `QUAN-31`; tối 27/12/1983 trực tiếp xuống làng Thmar Puok kiểm tra đội hình T-54 và vỗ vai công nhận Quân đã thực sự trưởng thành. |

---

## 4. CHI TIẾT CÁC MÀN CHƠI CHÍNH (MÀN 09 – MÀN 12)

---

### MÀN 09: BÓNG ĐÊM BAN LAEM & ĐƯỜNG MÒN MÌN

#### 4.1. Hồ sơ màn chơi

| Thông số | Chi tiết thiết kế |
| :--- | :--- |
| **Mã màn / Gói DLC** | `ch10_ban_laem_1979` / `pack_ch10_ban_laem_1979.pck` |
| **Thời gian lịch sử** | Tháng 10 – 12/11/1979 (mở đầu bằng cảnh dân vận cuối mùa mưa tháng 10; chiến dịch chính đêm 12/11/1979) |
| **Tọa độ thực địa (DEM+OSM)** | `13.0811 N, 102.4456 E` (Khu vực biên giới Kamrieng, Tây Battambang đối diện Ban Laem, huyện Pong Nam Ron, tỉnh Chanthaburi, Thái Lan) |
| **Địa hình & Mốc chân trời** | Rừng khộp thưa đan xen rừng già lá rộng ven dãy núi biên giới phía Tây Battambang; con suối cạn biên giới đá cuội; phum làng Campuchia mới dựng lại nhà sàn lá thốt nốt; phía Tây hiện rõ dải núi đá Khao Soi Dao / Pong Nam Ron sẫm màu trên đường chân trời. |
| **Thời tiết & Ánh sáng** | **Đầu màn (Phân đoạn 1):** Chiều muộn ẩm ướt sau mưa rào tháng 10, nắng vàng nhạt xiên qua tán dầu. **Chiến đấu chính (Phân đoạn 2–4):** Đêm trăng non 12/11/1979, mây loãng, tầm nhìn dựa hoàn toàn vào **ánh trăng xanh bạc (đọc bóng địch tối đa 60–65m)**, ánh lửa bếp/lán trại cháy xa và đạn vạch đường. **TUYỆT ĐỐI KHÔNG PHÁO SÁNG DÙ (Zero Parachute Flares).** |
| **Trang bị đề xuất & Khí tài** | `AKM 7.62mm` (Quân, Dũng, Minh), `RPD 7.62mm` (Nam), `B41` (Dũng), `K54`, lựu đạn `F1`, lựu đạn khói, que thuốn dò mìn (vật phẩm tương tác cốt truyện/cơ chế), máy vô tuyến `PRC-25` (Minh mang trên lưng), ống nhòm gọi cối `82mm`. |

#### 4.2. Cảnh mở màn (Opening Cutscene & Briefing bộ đàm)

Màn chơi mở ra không phải bằng tiếng súng, mà bằng tiếng gầu gỗ kéo nước giếng cọt kẹt giữa một phum làng nhỏ ven đường mòn đất đỏ phía Tây Battambang (tháng 10/1979). Dưới phương châm **"Việt Nam làm giúp Campuchia"**, bộ đội công binh đang lợp lại mái tranh trường học, còn **Trung sĩ DUNG-33** ngồi dưới gốc thốt nốt băng vết loét sốt rét cho một cụ già Khmer, bên cạnh là cuốn sổ tay quân y đã ố vàng góc mép. Một chiếc xe tải quân sự phủ đầy bùn đỏ dừng lại ở đầu phum: một chiến sĩ trẻ măng, ba lô còn mùi vải mới, vai đeo máy bộ đàm `PRC-25` bước xuống, lúng túng chào theo điều lệnh — **Binh nhất Vũ Quang Minh (`MINH-34`, quê Hà Nam Ninh)**.

**QUAN-31** (lần đầu đứng ở vị trí Tiểu đội trưởng) tiếp nhận Minh trong ánh mắt dõi theo điềm tĩnh của `NAM-32`. Ngay tối hôm đó, trong lán chỉ huy tiền phương ánh đèn dầu leo lét, **Đại úy HUNG-30** (chân trái bước đi vẫn còn hơi khập khiễng sau vết thương ở Leach) trải bản đồ vùng núi biên giới Tây Battambang. Hung-30 thông báo tin trinh sát: sau đòn quét tháng 10 đẩy hàng ngàn tàn quân Khmer Đỏ dạt sát biên giới, chúng vừa nhận vũ khí mới từ tuyến tiếp tế đất Thái, đặc biệt đã cài dày đặc mìn bộ binh dọc các lối mòn quanh cửa mở **Ban Laem** (Pong Nam Ron). Nhiệm vụ của Tiểu đội 3: dẫn mũi trinh sát mở đường xuyên bãi mìn trong đêm **12/11/1979**, đánh sập chốt tiền tiêu và phối hợp đại đội đẩy tan cụm đóng quân của hơn 5.000 binh lính và lực lượng hậu cần Khmer Đỏ ra khỏi sườn núi biên giới.

#### 4.3. Nhịp chơi chiến thuật (4 Phân đoạn Gameplay Beats)

1. **Phân đoạn 1 — Dấu Chân Trên Đường Mòn Mìn (Lặng lẽ & Căng thẳng cao độ):**
   - Tiểu đội 3 xuất phát lúc 22:30 đêm 12/11/1979 theo con đường mòn dẫn về sườn tây giáp Ban Laem. Tốc độ di chuyển bắt buộc chậm (đi bộ `<= 3.3 m/s`, bò/cúi thấp `<= 1.1 m/s`), tuyệt đối không chạy nước rút.
   - Giới thiệu **cơ chế dò mìn chiến trường (Minefield Discipline)**: dưới ánh trăng xanh bạc, người chơi phải quan sát các dấu hiệu thực tế trên nền đất đỏ — ụ đất mới xới, nhánh cây gãy bất thường đặt làm dấu, hoặc sợi dây đồng mảnh căng ngang bụi cỏ. Khi lại gần trong tầm `2.5m`, người chơi có thể bấm nút *Đánh dấu (1-tap tactical ping)* để gọi **DUNG-33** bò lên cắm cọc tre đánh dấu hoặc dùng que thuốn vô hiệu hóa ngòi nổ.
   - Khoảnh khắc cốt truyện có thể chơi: `MINH-34` vì căng thẳng bước chệch khỏi dấu chân người đi trước; người chơi phải kịp thời hô dừng / ping vị trí để `DUNG-33` kéo tay Minh đứng chết trân cách sợi dây mìn vướng chỉ nửa bàn chân — tạo nút thắt tình anh em sâu sắc ngay từ màn đầu tiên của Minh.

2. **Phân đoạn 2 — Đánh Chiếm Chốt Tiền Tiêu Đồi Cây Khộp (Đột kích & Ngụy trang bụi rậm):**
   - Vượt qua hành lang mìn `180m`, Tiểu đội 3 tiếp cận tuyến hầm hào ngoại vi của tiểu đoàn Khmer Đỏ. Người chơi sử dụng cơ chế **Foliage Stealth** (`stealth_factor <= 0.35` khi ngồi, `<= 0.20` khi nằm bò trong cỏ tranh), dùng `Manual Lean / Auto-Peek` quan sát 2 tổ gác và 1 ụ súng máy đặt sau bao cát.
   - Người chơi đánh dấu mục tiêu cho `NAM-32` đặt càng chống RPD khóa góc sườn phải, còn `QUAN-31` và `DUNG-33` bất ngờ nổ súng điểm xạ (chế độ `SEMI` trên AKM tiết kiệm đạn), sau đó cho `DUNG-33` khai hỏa phát **B41** mở toang lô cốt gỗ đất. Làn khói từ lô cốt cháy hắt ánh cam nhạt lên tán rừng, soi rõ tàn quân áo bà ba đen chạy ngược về tuyến hai (không có bất kỳ pháo sáng dù nào).

3. **Phân đoạn 3 — Vượt Suối Đá Dưới Hỏa Lực Súng Cối Địch (Hiệp đồng Tiểu đội & Gọi Cối 82mm):**
   - Khi bị vỡ chốt tiền tiêu, Khmer Đỏ từ sườn núi phía Tây xả súng cối 60mm và trung liên khóa chặt lòng suối cạn biên giới. Địa hình lộ thiên rộng `45m` khiến chạy thẳng là tự sát.
   - Người chơi phải vận dụng trọn vẹn vòng lặp MilSim: ra lệnh `order_smoke` tung lựu đạn khói che tầm nhìn AI (`LAYER_SMOKE_OCCLUDER`), ra lệnh `order_suppress` để `NAM-32` ghìm đầu hỏa điểm, đồng thời luồn sang mô đá trái dùng ống nhòm gọi **cối 82mm** (`1.6s lock`) dập tắt trận địa cối địch trên sườn dốc.
   - Trong lúc vượt suối, một mảnh cối địch làm `MINH-34` bị thương nhẹ ở vai và ngã sát bờ đá; người chơi phải tung khói che, chạy xuống kéo Minh vào sau tảng đá (`Drag-Revive 2.6s`) hoặc yểm trợ cho `DUNG-33` lên băng bó — giúp tân binh vượt qua cú sốc máu lửa đầu tiên.

4. **Phân đoạn 4 — Đẩy Địch Qua Cửa Mở Ban Laem & Giữ Kỷ Luật Trước Dòng Người (Cao trào & Hậu quả nhân đạo):**
   - Hỏa lực cối 82mm của đại đội dọn sạch sườn tây. Tiểu đội 3 tiến vào khu trại hậu cần dựng bằng tre nứa của Khmer Đỏ đang bốc cháy loang lổ. Một toán tàn quân Khmer Đỏ ngoan cố định lợi dụng dòng hàng ngàn gia đình và dân thường đang hoảng loạn chạy về hướng Ban Laem làm lá chắn sống để phản kích từ cánh rừng chuối.
   - Người chơi buộc phải **kiểm soát đường đạn (Positive Target Identification)**: tuyệt đối không bắn bừa hay ném lựu đạn F1 về phía nhóm thường dân đang tháo chạy; thay vào đó dùng `Manual Lean` ngắm điểm xạ chính xác tiêu diệt các xạ thủ Khmer Đỏ có vũ khí nấp bên sườn đồi và thu giữ thùng đạn mới in ký hiệu tiếp tế vừa chuyển từ hướng biên giới vào.

#### 4.4. Kịch bản thoại bộ đàm tiêu biểu

> **`HUNG-30` (qua PRC-25):** "Bão Lửa nghe rõ không? Đêm nay không có ánh đèn đâu Quân ạ. Trăng non vừa đủ thấy bóng người, nhớ dặn tân binh đi đúng vết giày người trước. Mìn vùng Tây Battambang chúng rải như rải trấu đấy."
>
> **`QUAN-31`:** "Bão Lửa nghe rõ, thủ trưởng yên tâm. Toàn tiểu đội kiểm tra chốt an toàn, đi hàng một bám sát lưng nhau. Minh bám sau anh Dũng đúng ba bước chân, không được bước ra ngoài lối mòn!"
>
> **`DUNG-33` (thì thầm căng thẳng):** "Đứng im! Minh, chết chân tại chỗ! Đừng nhấc gót lên... Cúi mắt nhìn sát cỏ kìa — sợi dây đồng cột ngang gốc mây, kéo thẳng sang quả mìn hộp bên trái. Thở đều đi em, để anh cắt chốt."
>
> **`MINH-34` (giọng run nhưng cố nén):** "Em... em xin lỗi anh Ba, em không thấy trong bóng tối... Chân em không cử động nữa rồi..."
>
> **`NAM-32` (trầm giọng trấn an):** "Không sao đâu thằng em. Ai lần đầu gặp mìn rừng cũng cứng họng cả. Bám chắc báng súng vào, lát nữa tới suối đá để khẩu RPD của anh mở đường cho mà bò qua."
>
> **`QUAN-31`:** "Hỏa điểm cối địch ở sườn đồi bên kia suối! Minh bám sau đá giữ máy thông tin, tôi lấy tọa độ gọi cối 82 ly ngay. Nam trải đạn chế áp hai bụi tre góc hai giờ!"
>
> **`MINH-34` (hét qua tiếng nổ):** "Bão Lửa gọi trận địa cối! Tọa độ chốt rồi, bắn cấp tập năm quả đi! Em vẫn giữ sóng tốt, anh Quân cứ tiến lên!"
>
> **`QUAN-31` (phân đoạn cuối):** "Ngừng bắn về hướng đường mòn! Đằng trước toàn đàn bà con nít bị Pol Pot lùa theo! Chỉ ngắm bọn cầm súng bên sườn phải thôi — giữ nguyên kỷ luật!"

#### 4.5. Cảnh kết màn & Dư âm cảm xúc

Rạng sáng ngày 13/11/1979, sương trắng là là mặt suối biên giới. Phía bên kia rừng khộp hướng Ban Laem (Chanthaburi), dòng người gồm cả tàn quân Khmer Đỏ lẫn thường dân bị chúng lùa đi (tổng cộng 5.000 người theo ghi chép lịch sử) khuất dần về hướng Kamput. Trong khu lán trại bỏ lại, `DUNG-33` nhặt lên một vỏ thùng đạn chống tăng còn mới nguyên dầu mỡ bảo quản cùng những gói lương thực quốc tế bị xé dở. `QUAN-31` nhìn sang `MINH-34` lúc này đang ngồi tựa gốc cây, bàn tay quấn băng trắng vẫn hơi run nhưng ánh mắt đã khác hẳn chiều hôm qua. Quân hiểu ra một sự thật nghiệt ngã: cuộc chiến không kết thúc ở Phnôm Pênh, và cũng không kết thúc sau trận Ban Laem này.

---

### MÀN 10: HAI GIỜ SÁNG TẠI NON MAK MUN

#### 4.1. Hồ sơ màn chơi

| Thông số | Chi tiết thiết kế |
| :--- | :--- |
| **Mã màn / Gói DLC** | `ch11_non_mak_mun_1980` / `pack_ch11_non_mak_mun_1980.pck` |
| **Thời gian lịch sử** | **23/06/1980 – 26/06/1980** (khởi đầu đúng 02:00 sáng ngày 23/06, kéo dài qua 3 ngày đấu pháo đến cuộc chạm trán nhân đạo ngày 26/06) |
| **Tọa độ thực địa (DEM+OSM)** | `13.8319 N, 102.7333 E` (Nong Chan) & `13.7980 N, 102.7120 E` (Ban Non Mak Mun, huyện Khok Sung, tỉnh Sa Kaeo, Thái Lan — sát biên giới Tây Bắc Banteay Meanchey) |
| **Địa hình & Mốc chân trời** | Đồng bằng cát pha đất sét phẳng rộng lưa thưa bụi gai, ruộng khô đầu mùa mưa, kênh mương thoát nước, nhà sàn gỗ lợp tôn của hai ngôi làng biên giới và khu lều bạt/trại tranh tre rộng lớn của trại Nong Chan; xa về phía Tây là tuyến đường biên giới và dãy đồi thấp hướng Aranyaprathet. |
| **Thời tiết & Ánh sáng** | **Phân đoạn 1 (02:00 sáng 23/06):** Đêm ẩm tháng 6 không mưa, trăng khuyết mờ sau mây, ánh chớp đầu nòng pháo và mái tranh cháy làm nguồn sáng chủ đạo (**Zero Parachute Flares**). **Phân đoạn 2–3 (24/06):** Trời nắng gắt xen mây giông xám nặng, cột khói đen bốc cao trên đồng trống. **Phân đoạn 4 (26/06):** Trời âm u xám bạc sau mưa rào, mặt đất lầy lội bùn đất và mảnh vải bạt rách. |
| **Trang bị đề xuất & Khí tài** | `AKM 7.62mm`, `RPD 7.62mm`, `B41`, `M79 40mm`, `K54`, lựu đạn `F1` và lựu đạn khói; trên trận địa có **trận địa súng máy phòng không `DShK 12.7mm`** (yểm trợ/phối hợp bảo vệ ngày 24/06), hỏa lực pháo cối chi viện hai chiều. |

#### 4.2. Cảnh mở màn (Opening Cutscene & Briefing bộ đàm)

Màn hình đen mở ra bằng dòng tin điện báo ngắn gọn về bối cảnh đầu năm 1980: sau khi kế hoạch truy quét mùa khô 1979–1980 gặp bức tường biên giới, hàng ngàn lính Khmer Đỏ núp bóng dòng người tị nạn và chiến dịch "hồi hương tự nguyện" từ đất Thái để thẩm thấu trở lại đánh phá nội địa Campuchia. Đúng **01:45 sáng ngày 23/06/1980**, Tiểu đội 3 nằm ép bụng trong mương nước khô cùng mũi đột kích gồm **200 bộ đội Việt Nam**. Phía trước `300m` là ranh giới mờ ảo giữa rừng gai Campuchia với **Ban Non Mak Mun** và khu trại rộng lớn **Nong Chan**.

Giọng **Đại úy HUNG-30** trầm nặng qua tai nghe PRC-25: đây là đòn đánh chặn mang tính cảnh cáo chiến lược, mục tiêu là quét sạch các ổ tập kết vũ trang Khmer Đỏ nấp sau tuyến hồi hương, nhưng đối phương lần này không chỉ có Khmer Đỏ — phía sau làng là các đại đội chính quy và pháo binh Quân đội Hoàng gia Thái Lan. Đúng **02:00 sáng**, tiếng còi ngắn cất lên trong gió ẩm. Hai trăm bóng lính áo xanh Tô Châu đồng loạt vượt bờ ruộng trong im lặng tuyệt đối.

#### 4.3. Nhịp chơi chiến thuật (4 Phân đoạn Gameplay Beats)

1. **Phân đoạn 1 — Đột Kích 02:00 Sáng Vào Ban Non Mak Mun (Tiếp cận không pháo sáng & Tác chiến làng mạc):**
   - Trong bóng đêm lờ mờ không pháo sáng dù, đội hình chia hai mũi áp sát dãy nhà sàn gỗ và bờ tre đầu làng Ban Non Mak Mun. Không còn lợi thế rừng sâu như Ban Laem, tầm nhìn ở vùng ruộng thoáng rất dễ bị súng máy từ các lô cốt đầu làng khóa chặt.
   - Người chơi phải dẫn Tiểu đội 3 di chuyển theo nhịp **Bounding Overwatch** (`NAM-32` giữ mương nước chế áp ổ súng máy đầu làng, `QUAN-31` và `DUNG-33` bò men hàng rào tre áp sát ném lựu đạn F1 hoặc dùng **M79 40mm** bắn cầu vồng qua mái nhà phá hỏa điểm).
   - Mục tiêu: kiểm soát trục đường đất cắt qua Ban Non Mak Mun và chiếm tuyến công sự đầu trại Nong Chan trước lúc bình minh.

2. **Phân đoạn 2 — Bão Pháo Ba Ngày & Bám Hầm Giữa Đồng Trống (Phòng ngự sinh tồn dưới hỏa lực hạng nặng):**
   - Sáng ngày 23 và suốt ngày 24/06, chiến sự bùng lên thành **trận đấu pháo kéo dài 3 ngày** khốc liệt chưa từng thấy kể từ tháng 01/1979. Pháo binh tầm xa của quân Thái nã dồn dập xuống trận địa ta lẫn rìa khu trại; đồng thời bộ binh chính quy Thái (mặc quân phục rằn ri/ô-liu khác biệt hoàn toàn áo đen Khmer Đỏ, tác chiến theo đội hình bài bản và gọi pháo chuẩn xác) mở đợt phản kích trực diện.
   - Cơ chế gameplay nhấn mạnh **Sống sót & Sơ cứu dưới hỏa lực pháo**: mỗi khi nghe tiếng rít đạn pháo dày đặc, người chơi phải lập tức bấm *Nằm rạp (Prone)* xuống giao thông hào hoặc hố pháo, tự băng bó (`Self-Bandage 2.5s`) khi HP tụt dưới 75%, và kéo đồng đội/bộ đội đơn vị bạn bị sức ép ngã gục vào hầm chữ A (`Drag-Revive 2.6s`).
   - Giữa các đợt pháo chuyển làn, người chơi dùng ống nhòm chỉ thị tọa độ cho trận địa cối 82mm của ta chế áp các ổ đại liên và xe thiết giáp trinh sát đối phương đang ép sát rìa làng.

3. **Phân đoạn 3 — Ngày 24/06: Bầu Trời Lửa Nong Chan (Bảo vệ trận địa phòng không 12.7mm):**
   - Trưa ngày **24/06/1980**, khi hai bên đang giằng co từng bờ đất ở Nong Chan, tiếng động cơ cánh quạt và trực thăng/máy bay trinh sát – cường kích quân sự Thái Lan gầm rú sà thấp chỉ điểm pháo và bắn phá trận địa ta.
   - Nhiệm vụ khẩn cấp của Tiểu đội 3: cơ động vượt `120m` rãnh thoát nước dưới màn khói để tiếp ứng một **khẩu đội súng máy phòng không `DShK 12.7mm`** của tiểu đoàn đang bị toán biệt kích và Khmer Đỏ đánh tạt sườn nhằm bịt mắt hỏa lực phòng không.
   - Người chơi cùng `NAM-32` và `DUNG-33` quét sạch mũi tập kích bộ binh áp sát ụ 12.7mm (dùng AKM tầm gần và B41 diệt xe vũ trang địch yểm trợ), giữ vững trận địa suốt 90 giây để tổ 12.7mm và hỏa lực phòng không tuyến sau xả đạn vạch đường dày đặc — kích hoạt phân cảnh điện ảnh in-engine: **2 chiếc máy bay quân sự Thái Lan bốc khói đen, chao đảo rơi xuống ngoài rìa biên giới**, làm chững hẳn thế phản công đường không của đối phương.

4. **Phân đoạn 4 — Ngày 26/06: Hành Lang Nhân Đạo Giữa Tro Tàn Nong Chan (Không nổ súng bừa bãi — Kỷ luật người lính):**
   - Sáng ngày **26/06/1980**, tiếng pháo tạm lắng sau ba ngày đẫm máu (sử liệu ghi nhận tổng cộng khoảng 200 người chết ở các lực lượng vũ trang — trong đó có 72 bộ đội Việt Nam, 22 đến 130 binh sĩ Thái, 1 dân làng Thái — cùng hàng trăm dân tị nạn chết oan do đạn pháo rơi trúng trại và kẹt giữa hai làn đạn).
   - Tiểu đội 3 nhận lệnh tuần tra rà soát góc tây trại Nong Chan trước giờ rút quân chiến thuật. Không khí màn chơi chuyển từ hỏa lực dữ dội sang sự im lặng rợn người: những túp lều bạt rách tả tơi, mùi khói nồng nặc, người dân tị nạn ngồi nép sau đống bao gạo cứu trợ.
   - Ở một trạm xá dã chiến mang biểu tượng **Chữ thập đỏ**, một tốp lính trẻ đơn vị bạn vừa mất đồng đội đang cực kỳ kích động khi phát hiện 4 người phương Tây mặc áo ghi-lê cứu trợ và đeo máy ảnh — chính là **Robert Ashe**, **Tiến sĩ Pierre Perrin** (điều phối viên y tế ICRC) cùng **2 nhiếp ảnh gia Mỹ**.
   - Người chơi (vai `QUAN-31`) phải bước ra đứng chắn giữa họng súng căng thẳng, dùng hộp thoại chỉ huy kiên quyết hạ súng toàn tổ, để `DUNG-33` kiểm tra y tế và `MINH-34` báo cáo trực tiếp cho `HUNG-30` xác nhận giữ nguyên an toàn tính mạng, thu xếp bàn giao nhóm cứu trợ và nhà báo theo đúng quy định cấp trên trước khi toàn đơn vị rút khỏi Ban Non Mak Mun.

#### 4.4. Kịch bản thoại bộ đàm tiêu biểu

> **`HUNG-30` (01:55 sáng 23/06):** "Bão Lửa nghe rõ! Đúng hai giờ xuất kích. Quét sạch chốt vũ trang Khmer Đỏ nấp sau Nong Chan, tuyệt đối không nổ súng vào nhà dân. Đằng sau là pháo chính quy Thái đấy, vào làng phải đào hố cá nhân ngay!"
>
> **`NAM-32` (trong tiếng pháo nổ vang rền):** "Đất rung muốn vỡ màng nhĩ rồi Quân ơi! Không phải cối nhẹ của Pôn Pốt đâu — pháo bầy hạng nặng của quân Thái đấy! Nằm rạp hết xuống mương!"
>
> **`MINH-34` (hét qua ống nghe PRC-25):** "Anh Quân! Khẩu đội 12 ly 7 ở gò mối phía Đông bị địch đánh tạt sườn rồi! Máy bay Thái đang vòng lại chỉ điểm pháo thẳng vào đầu đại đội hai!"
>
> **`QUAN-31`:** "Tất cả bám theo tôi! Tung khói ra đồng trống, vận động dọc rãnh nước lên cứu khẩu đội 12 ly 7 ngay! Dũng chuẩn bị B41 khóa con xe đi đầu bên cánh trái!"
>
> **`DUNG-33` (khi 2 máy bay Thái bị bắn hạ ngày 24/06):** "Trúng rồi! Một chiếc bốc khói đuôi đâm xuống rừng rồi! Chiếc thứ hai cũng dính đạn phòng không — trời ơi, anh em khẩu đội mình giỏi quá!"
>
> **`QUAN-31` (sáng 26/06 tại trạm xá Nong Chan):** "Tất cả hạ nòng súng xuống! Tôi ra lệnh bỏ ngón tay khỏi cò! Nhìn băng tay trắng có chữ thập đỏ trên vai họ kìa — họ là bác sĩ cứu trợ quốc tế, không phải lính bắn mình!"
>
> **`DUNG-33` (nhìn sổ tay quân y, giọng khàn đặc):** "Họ đang băng cho mấy đứa nhỏ Khmer bị mảnh pháo cắt ngang chân... Anh Quân báo anh Hùng đi, giữ họ an toàn tuyệt đối, đừng để ai đụng vào một sợi tóc."
>
> **`HUNG-30` (qua PRC-25, giọng trầm lắng):** "Rõ rồi Quân. Đưa họ về điểm kiểm soát an toàn theo đúng mệnh lệnh cấp trên. Bảy mươi hai anh em ta nằm lại ba ngày qua... đủ máu rồi. Chuẩn bị đội hình rút về bên kia biên giới."

#### 4.5. Cảnh kết màn & Dư âm cảm xúc

Chiều 26/06/1980, Tiểu đội 3 rút qua ranh giới rừng gai trong cơn mưa rào đầu mùa. `QUAN-31` ngoái lại nhìn những cột khói xám bốc lên từ Non Mak Mun và Nong Chan. Ba ngày giao tranh đã thay đổi hoàn toàn nhận thức của cả tiểu đội: từ nay trở đi, phía bên kia đường biên giới không còn là hậu cứ lẩn trốn lẻ tẻ nữa, mà là một bàn cờ quân sự – ngoại giao nóng bỏng có pháo binh, máy bay và ống kính truyền thông cả thế giới chĩa vào. Trong ba lô, `DUNG-33` lặng lẽ viết thêm những cái tên đồng đội ngã xuống ngày 23–25/06 vào trang giấy đã nhòe nước mưa.

---

### MÀN 11: BÃO CÁT SOKH SAN & PHÉP THỬ RÚT QUÂN 1982

#### 4.1. Hồ sơ màn chơi

| Thông số | Chi tiết thiết kế |
| :--- | :--- |
| **Mã màn / Gói DLC** | `ch12_sokh_san_1982` / `pack_ch12_sokh_san_1982.pck` |
| **Thời gian lịch sử** | **01/1981 – 12/1982** (Mở màn hồi ức ngắn tuần tra 04/01/1981 & 03/1982; 3 chiến dịch playable chính: Sư đoàn 7 đánh **Sokh San 1982**, đợt tiến công **Phnom Malai 1982 bất thành**, và biến cố **rút quân từng phần tháng 07/1982** giải vây đơn vị SOKHA ở Kampong Thom) |
| **Tọa độ thực địa (DEM+OSM)** | Cụm 1 (Sokh San — biên giới Tây Nam giáp Bo Rai, Trat): `12.5000 N, 102.6000 E`; Cụm 2 (Phnom Malai — vách núi đá vôi): `13.4170 N, 102.6000 E`; Cụm 3 (Nội địa Kampong Thom): `12.7111 N, 104.8887 E` |
| **Địa hình & Mốc chân trời** | Chuyển biến mạnh qua 3 bản đồ con (hoặc 3 khu vực nối tiếp trong một chiến dịch lớn): (1) Rừng hỗn giao dày đặc xen khe suối cạn đỏ bụi mùa khô vùng chân dãy Đậu Khấu (Sokh San); (2) Sườn núi đá vôi dựng đứng rải đầy hốc hang và bãi mìn ở Phnom Malai; (3) Ruộng lúa ngập nước mưa tháng 7 xen rừng thốt nốt và phum làng bị đốt phá ở Kampong Thom. |
| **Thời tiết & Ánh sáng** | **Sokh San (Mùa khô 1982):** Nắng trưa chói gắt, gió khô cuốn bụi đất đỏ quẩn ngang tầm ngắm. **Phnom Malai:** Chiều tà mây xám mù sương núi, khói cháy bụi rậm dày đặc. **Kampong Thom (07/1982):** Mưa gió mùa tầm tã lúc chập tối chuyển sang đêm mây đen — **chỉ có ánh chớp trời giông và ánh lửa nhà tranh cháy (Zero Parachute Flares)**. |
| **Trang bị đề xuất & Khí tài** | `AKM 7.62mm`, `RPD 7.62mm`, `B41`, `M79 40mm`, `K54`, lựu đạn khói (đặc biệt thiết yếu khi rút lui ở Phnom Malai), `F1`, ống nhòm cối `82mm`; phối hợp xe bọc thép **M113** và bộ binh **Sư đoàn 7** ở Sokh San, đồng hành đại đội **KPRAF** của Trung úy `SOKHA` ở Kampong Thom. |

#### 4.2. Cảnh mở màn (Opening Cutscene & Briefing bộ đàm)

Bản đồ chiến sự Mặt trận 479 tua nhanh qua hai năm tiêu hao ròng rã (1981–1982) bằng chuỗi cảnh dựng ngắn đậm chất tư liệu chiến trường: rạng sáng **04/01/1981**, toán tuần tra 50–60 bộ đội Việt Nam đụng độ 90 phút bằng súng phóng lựu M79 và AKM sâu nửa dặm bên biên giới; sang **đầu tháng 03/1982**, chuỗi đụng độ hơn 300 bộ đội dọc biên phòng; và tháng 10/1982 súng trường ta bắn đuổi chiếc máy bay trinh sát Thái bay sà sát đỉnh rừng. Giọng kể trầm đục của **Thiếu úy QUAN-31** cất lên: *"Ba năm sau ngày giải phóng Phnôm Pênh, kẻ địch không còn chỉ có Khmer Đỏ. Từ hai cảng biển bên Thái, súng đạn chảy về nuôi thêm cả hàng vạn quân KPNLF. Còn chúng tôi — một tiểu đội chưa đầy bốn người — cứ đi hết mùa khô này sang mùa mưa khác."*

Trong cánh rừng đỏ bụi phía Tây Nam giáp tỉnh Trat, **Tiểu đội 3** nhận lệnh phối thuộc cánh mũi nhọn của **Sư đoàn 7 Việt Nam** chuẩn bị đánh vào **trại Sokh San** — một trong những căn cứ kiên cố của KPNLF.

#### 4.3. Nhịp chơi chiến thuật (4 Phân đoạn Gameplay Beats)

1. **Phân đoạn 1 — Phối Thuộc Sư Đoàn 7 Phá Căn Cứ Sokh San (Đột kích công sự KPNLF):**
   - Trong chiến dịch dữ dội nhất kể từ năm 1979, Tiểu đội 3 theo sát đội hình bộ binh **Sư đoàn 7** đánh vỗ mặt và bọc sườn vào **căn cứ Sokh San của KPNLF**. Khác với Khmer Đỏ thường phân tán đánh du kích lẻ, quân KPNLF bố trí hệ thống giao thông hào, hàng rào chông kẽm gai và ổ đại liên bài bản hơn theo kiểu quân chính quy cũ, trang bị cả súng trường phương Tây và súng phóng lựu M79.
   - Người chơi thực hiện đánh phá theo từng lớp công sự: dùng `Manual Lean` hạ xạ thủ trên tháp canh tre, ra lệnh `order_breach` để `DUNG-33` bắn **B41** mở cửa rào phòng ngự, rồi cùng `NAM-32` tràn vào quét sạch sở chỉ huy tiền phương trại Sokh San, đẩy tàn quân KPNLF tháo chạy dạt hẳn qua biên giới Thái Lan.

2. **Phân đoạn 2 — Vách Đá Phnom Malai: Bài Học Đắng Năm 1982 (Tiến công bất thành & Rút lui chiến thuật có trật tự):**
   - Chuyển cảnh sang hướng Tây Bắc: thừa thắng sau Sokh San, một cánh quân VN – CHND Campuchia mở mũi đột kích thăm dò vào sào huyệt **Phnom Malai** của Khmer Đỏ (nơi mà lịch sử ghi nhận **nỗ lực đánh chiếm năm 1982 đã bất thành**).
   - Gameplay thiết kế chủ đích tạo cảm giác **áp lực địa hình bất lợi cực độ**: vách đá vôi dựng đứng che kín các hốc hang đại liên và súng chống tăng, còn con đường độc đạo ngập dày bãi mìn đạp và mìn vướng bộ binh. Mỗi bước tiến công chỉ được 20–30m lại bị hỏa lực từ trên cao ghìm chết, đạn cối 82mm của ta rất khó xuyên vào khe hang đá sâu.
   - Khi `HUNG-30` qua vô tuyến đánh giá chưa đủ đường cơ động cho xe tăng và pháo hạng nặng 130mm (phải chờ tới khi dân công mở đường mùa khô 1984–1985), lệnh **rút lui bảo toàn lực lượng** được ban ra. Người chơi phải thực thi một phân đoạn rút lui chiến thuật mẫu mực: ném liên tiếp 3–4 quả lựu đạn khói tạo tường mù che tầm bắn từ đỉnh đá, cử `NAM-32` bắn chế áp từng nhịp ngắn, tự tay kéo một chiến sĩ trinh sát đơn vị bạn bị mảnh mìn găm chân lùi khỏi vùng tử địa (`Drag-Revive`). Đây là lời hẹn máu xương buộc Tiểu đội 3 phải quay lại Phnom Malai trong Giai đoạn 4.

3. **Phân đoạn 3 — Tháng 07/1982: Cuộc Rút Quân Dang Dở & Tín Hiệu Cầu Cứu Của SOKHA (Chuyển biến tâm lý):**
   - Tháng **07/1982**, đài phát thanh truyền đi thông báo lịch sử: Việt Nam tuyên bố **rút quân từng phần đơn phương và vô điều kiện** để từng bước chuyển giao sang phương châm **"Ta, bạn cùng làm"**. Trên tuyến đường đất lầy lội mưa tháng 7, một trung đoàn bạn đang xếp ba lô chuẩn bị hành quân về hướng Đông. Tiểu đội 3 dừng chân tại điểm tập kết tạm gần ranh giới tỉnh **Kampong Thom**, nơi `MINH-34` hào hứng khoe lá thư mẹ gửi từ Hà Nam Ninh.
   - Đột ngột, máy `PRC-25` trên lưng Minh réo lên tiếng gọi đứt quãng bằng thứ tiếng Việt lơ lớ đầy hoảng loạn của **Trung úy SOKHA**: *"Quân ơi... đại đội tôi ở phum phía Tây Kampong Thom bị hai tiểu đoàn Khmer Đỏ bao vây rồi! Chúng đánh từ bốn hướng — Kampot, Takéo, Kampong Cham khắp nơi đều nổ súng! Lính mới của tôi vỡ cánh trái rồi, đạn sắp cạn..."*
   - `QUAN-31` xin lệnh `HUNG-30` lập tức quay đầu chi viện. Tiểu đội 3 vứt bỏ balô hành quân nặng, chỉ mang vũ khí, cơ số đạn tối đa và túi quân y, chạy bộ băng mưa xuyên cánh đồng ngập nước về phía ánh lửa cháy sáng rực chân trời.

4. **Phân đoạn 4 — Giữ Chốt Đêm Mưa Cùng Đại Đội KPRAF (Đỡ lấy người đồng đội gục ngã):**
   - Đến rìa phum lúc chập tối trong cơn mưa tầm tã, Tiểu đội 3 chứng kiến cảnh tượng xót xa: phòng tuyến của đơn vị **KPRAF** non trẻ của **SOKHA** bị xé rách, nhiều chiến sĩ Campuchia trẻ măng hoảng loạn tháo lui trước tiếng hô xung phong và đạn B40 của Khmer Đỏ tràn tới như nước lũ. Bản thân SOKHA bị mảnh đạn sượt trán, máu hòa nước mưa, tay vẫn ghì chặt khẩu AK bám bờ đất một mình giữ cửa chùa nơi dân làng đang trú ẩn.
   - Nhịp chiến đấu phòng ngự 3 đợt (3-Wave Defense) giữa mưa đêm (chỉ sáng bừng mỗi khi tia sét xé ngang bầu trời và ánh lửa mái nhà cháy — Zero Flares): người chơi chỉ huy Tiểu đội 3 lập tuyến chặn ngay trước cổng chùa, đặt `NAM-32` khóa ngã ba đường làng, phối hợp cùng SOKHA ổn định lại tinh thần khoảng chục chiến sĩ KPRAF còn bám trụ, đánh bật các mũi xung phong Khmer Đỏ trong tầm gần (`15–40m`) và gọi cối 82mm của đơn vị tăng viện khóa đường tiến của địch.

#### 4.4. Kịch bản thoại bộ đàm tiêu biểu

> **`QUAN-31` (khi đánh Sokh San cùng Sư đoàn 7):** "Cánh trái Sư đoàn 7 mở rào rồi! Dũng nạp B41 phá ụ đại liên trên chòi gỗ đi! Bọn KPNLF này bắn có bài bản hơn Pôn Pốt, đừng đứa nào ló đầu quá hai giây!"
>
> **`NAM-32` (tại sườn đá Phnom Malai 1982):** "Không lên nổi đâu Quân ơi! Đá vôi dựng đứng như tường thành, hang hốc kín mít, còn dưới chân toàn mìn! Đạn cối 82 của mình gõ vào vách núi như gãi ghẻ vậy!"
>
> **`HUNG-30` (qua PRC-25, giọng dứt khoát):** "Bão Lửa nghe rõ! Lệnh Mặt trận: dừng đột kích Phnom Malai, tung khói rút toàn bộ về tuyến xuất phát ngay! Chưa mở đường đưa xe tăng với pháo 130 ly vào được thì không nướng quân ở đó!"
>
> **`SOKHA` (tháng 07/1982, giọng đứt quãng giữa tiếng nổ trên PRC-25):** "Bão Lửa! Quân ơi nghe tôi nói không?! Việt Nam vừa rút một phần quân là Pôn Pốt đổ từ rừng ra đánh khắp Kampong Thom, Takéo rồi! Lính tôi mới cầm súng được bốn tháng... vỡ hết sườn tây rồi Quân ơi!"
>
> **`MINH-34` (mặt tái đi, ôm chặt máy vô tuyến):** "Anh Quân! Tín hiệu anh Sokha chỉ còn cách mình bốn cây số hướng Bắc! Chùa phum đang cháy sáng cả góc trời kìa!"
>
> **`QUAN-31`:** "Báo anh Hùng: Tiểu đội 3 quay lại cứu đại đội bạn ngay! Bỏ hết ba lô lại, chỉ mang súng đạn và túi cứu thương! Sokha cố giữ cổng chùa mười lăm phút nữa, Bão Lửa đang chạy tới!"
>
> **`SOKHA` (khi Tiểu đội 3 vừa phá vây chạy vào cổng chùa):** "Quân... tôi xin lỗi... Tôi là người Campuchia mà không giữ nổi làng cho dân mình... Nếu các anh về hết năm nay, Pôn Pốt sẽ giết sạch như năm bảy lăm mất..."
>
> **`DUNG-33` (vừa băng trán cho Sokha giữa mưa):** "Đừng nói bậy Sokha! Tay cậu còn run nhưng cậu có bỏ chạy đâu? Cậu đứng đây che cho mấy chục bà con trong chùa đấy thôi. Vỡ thì đứng dậy đánh lại, anh em tôi chưa về ngay đâu!"

#### 4.5. Cảnh kết màn & Dư âm cảm xúc

Rạng sáng sau trận mưa bão tháng 07/1982, quân tăng viện Việt Nam tới giải tỏa hoàn toàn vòng vây quanh phum làng Kampong Thom. `SOKHA` ngồi lặng bên bậc thềm ngôi chùa loang lổ vết đạn, tay nắm chặt chiếc mũ mềm ướt sũng, nước mắt lặng lẽ chảy trên gò má gầy guộc. Bên cạnh, `QUAN-31` nghe qua sóng vô tuyến thông báo chính thức từ sở chỉ huy: trước thực tế Khmer Đỏ lợi dụng thời cơ phản kích dữ dội tại Kampot, Takéo, Kampong Cham và Kampong Thom trong khi quân đội CHND Campuchia chưa đủ sức tự đứng vững, **Việt Nam buộc phải tạm dừng kế hoạch rút quân**. `MINH-34` lặng lẽ cất lá thư quê nhà vào sâu trong túi áo ngực; anh và cả Tiểu đội 3 hiểu rằng chặng đường ở lại Campuchia vẫn còn rất dài — và nhiệm vụ lúc này không chỉ là đánh giặc thay bạn, mà là rèn cho đơn vị của Sokha đủ thép để tự đứng trên đôi chân mình.

---

### MÀN 12: BA MƯƠI SÁU GIỜ Ở NONG CHAN & PHNOM CHAT

#### 4.1. Hồ sơ màn chơi

| Thông số | Chi tiết thiết kế |
| :--- | :--- |
| **Mã màn / Gói DLC** | `ch13_phnom_chat_1983` / `pack_ch13_phnom_chat_1983.pck` |
| **Thời gian lịch sử** | **01/1983 – 27/12/1983** (Chuỗi mở đầu Yeang Dangkum 16/01 & O'Bok 21/01; Trận 36 giờ **Nong Chan 31/01/1983**; Trận hiệp đồng T-54 & KPRAF đánh **Phnom Chat & Chamkar Kor 31/03 – 03/04/1983**; Cảnh kết **27/12/1983 tại làng Thmar Puok**) |
| **Tọa độ thực địa (DEM+OSM)** | Yeang Dangkum: `13.7552 N, 102.7552 E`; Nong Chan: `13.8319 N, 102.7333 E`; Phnom Chat (Ta Phraya, Sa Kaeo): `13.9328 N, 102.7828 E`; Làng Thmar Puok: `13.9399 N, 103.0531 E` |
| **Địa hình & Mốc chân trời** | Đồng trống bụi đỏ Tây Bắc Banteay Meanchey ăn sát tuyến đồi biên giới Ta Phraya; phum Yeang Dangkum rào tre; khu công sự bao cát – hào nối liền rộng lớn của trại Nong Chan; cụm núi đồi thấp **Phnom Chat** & rừng thưa **Chamkar Kor** có đường xe tăng mở dã chiến; cuối màn là trục đường đất rộng dẫn vào làng **Thmar Puok** nhìn thẳng về dải núi biên giới phía Tây Bắc cách 16 dặm. |
| **Thời tiết & Ánh sáng** | **Tháng 01/1983 (Yeang Dangkum & 36 giờ Nong Chan):** Trời mùa khô nắng gắt chuyển sang đêm khô trăng sáng sao dày và rạng đông đỏ bụi (chuyển thời gian thực ngày -> đêm -> bình minh, **Zero Parachute Flares**). **31/03 – 03/04/1983 (Phnom Chat):** Nắng cuối mùa khô gay gắt `38 độ C`, mây bụi đỏ dày đặc do xích xe tăng T-54 cày tung. **27/12/1983 (Thmar Puok):** Đêm cuối năm se lạnh, sương mùa khô mỏng phủ trên tháp pháo thép T-54 dưới ánh trăng cuối tháng. |
| **Trang bị đề xuất & Khí tài** | `AKM 7.62mm`, `RPD 7.62mm`, `B41`, `M79 40mm`, `K54`, `F1`, lựu đạn khói, ống nhòm gọi cối `82mm`; hiệp đồng trực tiếp **xe thiết giáp M113** (Nong Chan 31/01) và **xe tăng chủ lực T-54** (Phnom Chat 31/03 & Thmar Puok 27/12), pháo phản lực/pháo binh cấp sư đoàn yểm trợ từ xa. |

#### 4.2. Cảnh mở màn (Opening Cutscene & Briefing bộ đàm)

Bước sang tháng 01/1983, đối thủ không còn đánh lẻ tẻ từng nhóm mà đã hợp nhất thành **Liên minh Chính phủ Kampuchea Dân chủ (CGDK)** gồm 3 phe: Khmer Đỏ của Pol Pot, KPNLF của Son Sann và lực lượng MOULINAKA của Sihanouk. Tại sở chỉ huy dã chiến Mặt trận 479, **Đại úy HUNG-30** điểm vào hàng loạt dấu đỏ trên bản đồ biên giới tỉnh Banteay Meanchey – Sa Kaeo: cuối tháng 12/1982, quân vũ trang KPNLF đã liều lĩnh tràn qua đánh chiếm thôn **Yeang Dangkum** ngay phía đông Nong Chan để mở bàn đạp vào nội địa.

Giọng `HUNG-30` dứt khoát: *"Năm nay ta không để chúng giữ thế chủ động nữa. Mở đầu là lấy lại Yeang Dangkum, ép pháo bật Khmer Đỏ khỏi O'Bok, rồi đánh thẳng vào sào huyệt Nong Chan. Và lần này — các cậu sẽ có cánh quân của Trung úy Sokha cùng xe thiết giáp đi ngay bên sườn."* Cảnh chuyển xuống bãi tập kết: **Trung úy SOKHA** đứng trước hàng quân KPRAF chỉnh tề hơn hẳn nửa năm trước; anh bắt chặt tay `QUAN-31` — nỗi hổ thẹn của tháng 07/1982 nay đã biến thành ánh mắt sắt đá.

#### 4.3. Nhịp chơi chiến thuật (4 Phân đoạn Gameplay Beats)

1. **Phân đoạn 1 — Khởi Động Chiến Dịch Tháng Giêng: Yeang Dangkum (16/01) & O'Bok (21/01):**
   - Nhịp mở đầu tốc độ chắc gọn: sáng **16/01/1983**, Tiểu đội 3 dẫn đầu mũi xung kích đánh tạt sườn tái chiếm thôn **Yeang Dangkum** từ tay KPNLF. Giao tranh tầm trung qua các bờ ruộng khô và vườn xoài thưa; người chơi tận dụng `Auto-Peek` và `NAM-32` chế áp để dọn sạch 3 chốt gác KPNLF, giành lại bàn đạp phía đông Nong Chan.
   - Chuyển nhanh sang cảnh trinh sát trên điểm cao đá nhìn xuống **O'Bok** (**21/01/1983**): người chơi cùng `MINH-34` ẩn mình trong tán cây khộp (`Foliage Stealth`), dùng ống nhòm xác định 3 mục tiêu kho đạn và doanh trại Khmer Đỏ, truyền tọa độ cho pháo binh ta dập chính xác, buộc toàn bộ lực lượng Khmer Đỏ ở O'Bok phải tháo chạy dời doanh trại qua biên giới Thái.

2. **Phân đoạn 2 — Ba Mươi Sáu Giờ Kịch Chiến Tại Nong Chan (31/01/1983):**
   - Ngày **31/01/1983**, dưới lưới hỏa lực pháo binh mạnh yểm trợ, **4.000 bộ đội Việt Nam cùng xe thiết giáp** tiến công phá hủy căn cứ vũ trang tại **Nong Chan**, đối đầu khoảng **2.000 quân KPNLF và MOULINAKA**.
   - Đây là phân đoạn chiến đấu kéo dài thể hiện nhịp độ chuyển dịch **ngày -> đêm -> bình minh** trong cùng một chiến dịch 36 giờ:
     * *Nhịp ban ngày:* Tiểu đội 3 bám sườn một xe bọc thép **M113** tiến qua bãi trống, dùng AKM và M79 hạ các tổ xạ thủ chống tăng địch ẩn trong hào zig-zag nhằm bảo vệ xe thiết giáp.
     * *Nhịp ban đêm (Zero Flares):* Quân KPNLF và MOULINAKA phản kích quyết liệt dưới ánh trăng và ánh lửa từ những dãy kho bốc cháy; người chơi phải giữ vững tuyến hào vừa chiếm, luân phiên tiếp đạn (`resupply_ammo`) cùng `NAM-32` và `DUNG-33`, đẩy lùi hai đợt phản công trước khi bình minh lên và đối phương rút chạy hoàn toàn sau 36 giờ chiến đấu.
   - Ghi dấu nhân đạo trong chiến trận: trong lúc chiến sự bùng nổ, `HUNG-30` nhắc nghiêm qua máy vô tuyến về dòng **24.000 dân tị nạn** đang đổ về hướng Tây và bệnh viện **Khao-I-Dang** — người chơi được nhắc giữ đúng góc bắn vào hệ thống công sự vũ trang, tránh hướng hành lang sơ tán dân thường.

3. **Phân đoạn 3 — Liên Quân T-54 & KPRAF Đánh Phnom Chat – Chamkar Kor (31/03 – 03/04/1983):**
   - Hai tháng sau, ngày **31/03/1983**, chiến dịch hiệp đồng binh chủng lớn nhất Giai đoạn 3 mở màn: **1.000 bộ đội Việt Nam và 600 quân chính phủ CHND Campuchia (KPRAF)** dưới sự yểm trợ của pháo binh, rocket và **xe tăng T-54** đồng loạt công kích các cứ điểm Khmer Đỏ tại **Phnom Chat** (huyện Ta Phraya, Sa Kaeo) và **Chamkar Kor**.
   - **Khoảnh khắc tỏa sáng của "Ta, bạn cùng làm":** Bên cánh phải của Tiểu đội 3, đại đội KPRAF của **Trung úy SOKHA** không còn lúng túng như năm 1982 nữa — họ dàn đội hình tản rộng chuẩn xác, tự động yểm trợ hỏa lực chéo và phối hợp cùng Tiểu đội 3 bảo vệ hai chiếc **T-54** lầm lũi nghiền nát hàng rào công sự Khmer Đỏ.
   - Người chơi phải tập trung tiêu diệt các xạ thủ B40/B41 Khmer Đỏ nấp trên mô đất cao và trong gốc cây dầu (theo cơ chế `tank_support`: nếu để xe tăng T-54 bị bắn hỏng xích, nhịp tiến công sẽ bị khựng lại trước hỏa lực phản kích từ sườn đồi).
   - Sang đầu tháng 4 (sau khi phá hủy trại Phnom Chat và hướng Trại David của Sihanouk cũng bị đánh, dân thường sơ tán lên Red Hill và Green Hill), trên nền trời bụi đỏ bỗng vang tiếng rít chói tai của phản lực Thái Lan can thiệp — một loạt tên lửa/đạn phòng không ta vút lên bắn hạ **1 máy bay phản lực Thái Lan**. Ngày **03/04/1983**, trong mũi truy kích 100 bộ đội, Tiểu đội 3 trải qua một pha giao tranh giáp lá cà căng thẳng tầm cực gần (`< 15m`) trong rừng tre với tổ biên phòng Thái trước khi giữ vững bàn đạp.

4. **Phân đoạn 4 — Bài Học Kho Xăng Ampil (03/04) & Đêm Tập Kết Thmar Puok (27/12/1983):**
   - Ngay khi Tiểu đội 3 và SOKHA đang chỉnh đốn đội hình bên cạnh hai chiếc T-54 vừa làm chủ Phnom Chat để chờ lệnh đánh thẳng vào **Ampil** (đại bản doanh chính của KPNLF), máy `PRC-25` của `MINH-34` phát ra tin sét đánh từ **Đại úy HUNG-30**: *Trận tấn công vào Ampil buộc phải bãi bỏ khẩn cấp!* Tuần trước, biệt kích KPNLF đã luồn sâu phá hủy toàn bộ **kho xăng dự trữ** phục vụ chiến dịch khiến sư đoàn thiếu nhiên liệu và đội hình xe tăng T-54 không thể xuất kích. Tiếng động cơ T-54 tắt lịm giữa bãi đất bụi mù tạo nên một khoảng lặng cay đắng — bài học xương máu về bảo vệ hậu cần.
   - **Cảnh kết playable (Đêm 27/12/1983 — Làng Thmar Puok):** Thời gian lướt nhanh sang cuối năm 1983. Người chơi điều khiển `QUAN-31` ở góc nhìn thứ nhất đi bộ chầm chậm qua trục đường đất của **làng Thmar Puok** (tây Campuchia, đối diện Phnom Chat, cách căn cứ CGDK 14 dặm về phía đông nam và cách biên giới Thái Lan 16 dặm). Không có tiếng súng — chỉ có tiếng xích sắt **xe tăng T-54** và xe bọc thép lăn trầm đục trong đêm sương lạnh, mùi dầu diesel nồng đậm, và **350 bộ đội Việt Nam** lặng lẽ kiểm tra từng thùng nhiên liệu đã được canh gác nghiêm ngặt, từng hòm đạn pháo 100mm và từng dây đạn RPD.

#### 4.4. Kịch bản thoại bộ đàm tiêu biểu

> **`QUAN-31` (sáng 16/01 tại Yeang Dangkum):** "Bão Lửa đã làm chủ góc đông Yeang Dangkum! KPNLF đang rút ngược về Nong Chan. Báo đại đội bạn chuẩn bị chốt giữ phum ngay!"
>
> **`MINH-34` (đêm 31/01, giờ thứ 22 trận Nong Chan):** "Cối địch lại giã xuống tuyến hào hai rồi anh Quân! Em không thấy rõ tụi nó ở bụi cỏ bên trái, chỉ thấy chớp đầu nòng thôi!"
>
> **`NAM-32` (vừa thay hộp đạn tròn RPD):** "Cứ nhằm thẳng mấy chớp lửa đó mà ghìm! Đánh thông ngày thông đêm tới sáng là bọn KPNLF với MOULINAKA hết hơi ngay. Anh em giữ lấy sườn con M113 nhé!"
>
> **`SOKHA` (31/03 tại Phnom Chat, giọng rắn rỏi đầy tự tin):** "Quân ơi! Sáu trăm lính bạn bên cánh phải đã bám sát sườn chiếc T-54 số hai rồi! Năm nay chúng tôi không để các anh phải quay lại cứu nữa đâu — tiến lên!"
>
> **`DUNG-33` (khi T-54 húc đổ lô cốt Phnom Chat):** "Xạ thủ B40 Khmer Đỏ trên mô đất góc mười giờ! Quân hạ nó mau, không nó bắn đứt xích xe tăng mình bây giờ!"
>
> **`HUNG-30` (qua PRC-25 ngày 03/04, giọng nghẹn lại đầy tiếc nuối):** "Bão Lửa... lệnh Sư đoàn: dừng mũi tiến công hướng Ampil ngay lập tức. Biệt kích KPNLF luồn sâu đốt sạch kho xăng tiền phương tuần trước rồi... Tăng không còn dầu mà chạy nữa. Cho anh em chuyển sang phòng ngự chốt giữ!"
>
> **`NAM-32` (đập tay lên thành thép T-54 nguội ngắt):** "Tức nghẹn họng thật! Đánh tới cửa rồi mà mất xăng thì tăng mạnh mấy cũng thành đống sắt đứng trơ..."
>
> **`HUNG-30` (đêm 27/12/1983, trực tiếp đứng cạnh QUAN-31 tại làng Thmar Puok):** "Lần này không còn thiếu dầu nữa đâu Quân ạ. Từ đây ra biên giới đúng mười sáu dặm. Hàng chục ngàn dân công bạn đang mở đường ngày đêm rồi. Nghỉ ngơi cho chắc sức — mùa khô tới chúng ta sẽ dọn sạch từng căn cứ một, kể cả Ampil lẫn Phnom Malai."

#### 4.5. Cảnh kết màn & Dư âm cảm xúc

Đêm 27/12/1983 buông xuống làng Thmar Puok. `QUAN-31` đứng bên cạnh `NAM-32`, `DUNG-33`, `MINH-34` và `SOKHA` trên bờ đê đất nhìn về phía Tây Bắc — nơi dải núi biên giới sẫm đen dưới bầu trời sao lạnh. Bốn năm rưỡi kể từ ngày rời Leach, Tiểu đội 3 không còn là những chàng lính trẻ bỡ ngỡ nữa: `QUAN-31` đã đủ bản lĩnh của một sĩ quan chỉ huy, `MINH-34` đã hết run sợ trước mìn rừng, `DUNG-33` vẫn bình an với cuốn sổ tay quân y dày kín tên người sống lẫn người ngã xuống, và `SOKHA` đã đứng ngang hàng như một người đồng đội thực thụ. Phía sau lưng họ, những cỗ xe tăng T-54 im lìm chờ lệnh nổ máy — báo hiệu cơn bão lớn nhất của cuộc chiến trong mùa khô 1984–1985 sắp bắt đầu.

---

## 5. ĐẤU PHÁP, HỆ THỐNG KẺ ĐỊCH MỚI & CƠ CHẾ ĐẶC TRƯNG GIAI ĐOẠN 3

### 5.1. Sự tiến hóa của hệ thống kẻ địch (Đa phe — Đa đấu pháp)

Khác với Giai đoạn 1 và 2 chỉ đối đầu chủ yếu bộ binh Khmer Đỏ chính quy/bán chính quy, Giai đoạn 3 mở rộng toàn diện hành vi AI (`Tactical AI 2.0`) thành 3 nhóm đối thủ có bản sắc chiến thuật rõ rệt:

| Phe đối lập | Xuất hiện chính | Diện mạo trực quan (PBR) | Đấu pháp & Hành vi AI đặc trưng |
| :--- | :--- | :--- | :--- |
| **Tàn quân du kích Khmer Đỏ** | Màn 09, 10, 11 (Phnom Malai, Kampong Thom), 12 (O'Bok, Phnom Chat) | Áo bà ba đen bạc màu mồ hôi, khăn rằn krama cũ, mũ mềm/dép lốp, mang AK, B40/B41, cối 60mm. | Phục kích rừng khộp theo tổ 3–5 tên; gài **bãi mìn bộ binh và dây vướng nổ** dọc đường mòn; lợi dụng hang đá (Phnom Malai) hoặc trộn lẫn sát tuyến dân tị nạn để đánh tập kích rồi rút sâu sang biên giới. |
| **Quân vũ trang KPNLF & MOULINAKA** | Màn 11 (Sokh San), Màn 12 (Yeang Dangkum, Nong Chan) | Quân phục kaki/xanh xám pha lẫn đồ rằn ri cũ, băng nhận diện riêng, trang bị súng trường tấn công, súng phóng lựu M79 và đại liên đặt trên công sự. | Đóng giữ căn cứ công sự bao cát – hào nối liền; chiến đấu phòng ngự theo tuyến có tổ chức, biết phản kích ban đêm (36 giờ Nong Chan) và cử biệt kích luồn sâu đánh phá hậu cần (sự kiện kho xăng Ampil). |
| **Lực lượng Biên phòng & Chính quy Thái Lan** | Màn 10 (Ban Non Mak Mun – Nong Chan), Màn 12 (giáp lá cà 03/04/1983) | Quân phục tác chiến chính quy màu ô-liu/rằn ri chuẩn, mũ sắt, trang bị chuẩn phương Tây, có pháo binh hạng nặng và máy bay quân sự yểm trợ. | Kỷ luật hỏa lực chặt chẽ, gọi pháo bắn chặn cực nhanh vào tọa độ bộ binh ta vừa lộ vị trí; phối hợp máy bay quân sự và sẵn sàng đánh giáp lá cà giữ chốt biên giới. |

### 5.2. Các cơ chế Gameplay đặc trưng mới cho Godot 4.7.2

1. **Hệ thống Chiến tranh Mìn bộ binh (`Minefield_System`):**
   - Triển khai thực tế không hiện icon phát sáng giả tạo (giữ trọn chuẩn Pure MilSim): mìn vướng và mìn đạp chỉ nhận biết bằng **manh mối hình học và chất liệu PBR** (đất đỏ mới đắp lồi nhẹ, cọc gỗ nhỏ, sợi dây mảnh bắt sáng yếu dưới ánh trăng hoặc góc nắng xiên).
   - Người chơi buộc phải đi chậm (`<= 3.3 m/s`), quan sát mặt đất, dùng **1-Tap Tactical Ping** đánh dấu để `DUNG-33` (hoặc chính người chơi khi giữ nút tương tác `2.0s`) cắm tiêu đánh dấu/vô hiệu hóa ngòi nổ. Chạy nước rút bừa vào rừng ngoài lối mòn dẫn đến chấn thương nặng tức thì (kích hoạt trạng thái cần `Self-Bandage` hoặc `Drag-Revive`).
2. **Kỷ luật Hỏa lực Nhân đạo & Bảo vệ Dân thường (`ROE_Humanitarian_Guard`):**
   - Xuất hiện rõ rệt tại Ban Laem (Màn 09), Nong Chan 1980 (Màn 10 — đoàn cứu trợ ICRC & 2 nhiếp ảnh gia) và Nong Chan 1983 (Màn 12 — dòng 24.000 dân tị nạn).
   - Người chơi phải phân biệt rõ địch cầm súng với dân thường/nhân viên Chữ thập đỏ trước khi bóp cò; không thưởng điểm bạo lực, bắn trúng thường dân hoặc nhân viên cứu trợ dẫn đến cảnh báo kỷ luật nặng hoặc thất bại nhiệm vụ ngay lập tức (*"Vi phạm kỷ luật chiến trường"*).
3. **Sống sót dưới Bão Pháo & Bảo vệ Trận địa Phòng không (`Artillery_Barrage` & `AA_Defense`):**
   - Trong Màn 10 (3 ngày đấu pháo Non Mak Mun), sóng đạn pháo đối phương có tiếng rít báo trước `1.8–2.4s`, ép người chơi nằm rạp (`Prone`) xuống hố pháo/giao thông hào để giảm 80% sát thương mảnh văng, kết hợp kéo đồng đội bị choáng sức ép vào hầm chữ A.
   - Bảo vệ khẩu đội `DShK 12.7mm` trước bộ binh đánh tạt sườn để đồng minh phòng không hạ 2 máy bay Thái ngày 24/06/1980.
4. **Hiệp đồng Tăng – Bộ Binh & Đồng minh KPRAF (`Combined_Arms_T54` & `Allied_Squad_KPRAF`):**
   - Tại Màn 12 (Nong Chan & Phnom Chat), người chơi vừa chỉ huy Tiểu đội 3 vừa phối hợp với một tiểu đội đồng minh **KPRAF** do `SOKHA` dẫn đầu và yểm trợ hai bên sườn xe thiết giáp `M113` / xe tăng `T-54` khỏi hỏa lực B40 địch — tiền đề trực tiếp cho quy mô đại chiến dịch xe tăng ở Giai đoạn 4.

---

## 6. GHI CHÚ KỸ THUẬT CHO STUDIO `taynam77-studio`

### 6.1. Dữ liệu vệ tinh Copernicus DEM + OSM lọc lịch sử 1970s–1980s

- **Quy tắc lọc OSM nghiêm ngặt:** Toàn bộ khu vực biên giới Sa Kaeo – Banteay Meanchey và Pong Nam Ron – Kamrieng hiện đại đã có nhiều đường nhựa lớn, casino cửa khẩu (Poipet/Ban Laem mới) và nhà bê tông xây sau năm 1995. Khi chạy pipeline DEM+OSM, `ld-historian` và `eng-core-godot` BẮT BUỘC:
  - Chỉ giữ lại đường đồng mức độ cao (Copernicus DEM 30m), mạng lưới suối cạn biên giới, hồ/đầm tự nhiên, và trục đường đất liên thôn lịch sử (tương ứng đường xe bò và đường mở dã chiến đầu thập niên 1980).
  - Loại bỏ 100% đường cao tốc hiện đại, cầu bê tông mới, khu đô thị cửa khẩu hậu-1990; thay thế bằng **làng nhà sàn gỗ/lá thốt nốt, trại lều bạt khung tre nứa (Nong Chan/Phnom Chat), hào đất chữ A và rừng khộp thưa**.
- **Ngân sách hiệu năng iOS Metal (`Forward Mobile`):**
  - Mục tiêu cứng: `< 350` Draw Calls trên mọi khung hình chiến đấu, duy trì ổn định `60 FPS` (hỗ trợ preset lên `120 FPS` trên iPhone Pro), `msaa_3d = 1`, bóng đổ `2048px`.
  - Chiến lược gom mẻ (`MultiMeshInstance3D`): gộp toàn bộ cỏ tranh khô, bụi khộp, cọc rào tre trại tị nạn, bao cát công sự và cột lều bạt theo từng vùng chunk để giữ Draw Calls thấp ngay cả ở chiến trường đông người (Nong Chan 36 giờ và Phnom Chat).
  - Tuyệt đối không dùng đèn điểm động (OmniLight) tràn lan vào ban đêm — chỉ sử dụng DirectionalLight ánh trăng mềm + tối đa `2–3` nguồn sáng cháy cục bộ và bake Lightmap/Fog mờ theo chuẩn Zero Parachute Flares.

### 6.2. Danh sách Tài sản 3D mới cần `art-blender-lead` sản xuất

Tuân thủ chặt chẽ `ART_BIBLE.md` (PBR anti-toy, `roughness >= 0.58` cho kim loại sơn/vải bạt, `alphaMode = "MASK"` và `doubleSided = true` cho toàn bộ tán lá/lưới ngụy trang, lossless PNG cho mọi bản đồ normal/roughness/alpha):

| Mã tài sản đề xuất | Mô tả & Công năng | Màn sử dụng | Ghi chú PBR / Polycount |
| :--- | :--- | :--- | :--- |
| `prop_prc25_backpack.glb` | Máy vô tuyến PRC-25 đeo lưng của `MINH-34` (ăng-ten roi mảnh, tổ hợp nghe nói) | Màn 09–12 | Kim loại sơn ô-liu mờ (`metallic <= 0.35`, `roughness 0.65`), `< 1.8k tris` |
| `prop_mine_set_80s.glb` | Bộ 3 loại mìn bộ binh lịch sử (mìn hộp nhựa, mìn vướng dây đồng, cọc tre đánh dấu công binh) + que thuốn dò mìn FP | Màn 09, 11 | Đất phủ mờ không bóng nhựa, dây đồng mỏng đọc được trong tầm `< 3m` |
| `kit_border_camp_bamboo.glb` | Bộ mô-đun trại biên giới (khung tre nứa, mái bạt xanh/xám bạc nắng, bao gạo cứu trợ, trạm xá treo cờ Chữ thập đỏ) | Màn 10, 11, 12 | Vải bạt `roughness 0.88–0.95`, dùng chung 1 texture atlas `1024px` |
| `char_kpraf_soldier.glb` | Biến thể ngoại hình chiến sĩ KPRAF & `SOKHA` (quân phục xanh xám/kaki CHND Campuchia, phù hiệu mũ riêng, dùng chung skeleton 53 xương MPFB2) | Màn 11, 12 | Tái sử dụng toàn bộ 14 animation clips chuẩn từ `soldier_vn_body.glb` |
| `char_kpnlf_thai_variants.glb` | Biến thể quân phục KPNLF (vải kaki/rằn ri cũ) và lính biên phòng chính quy Thái Lan (mũ sắt, quân phục ô-liu chuẩn) | Màn 10, 11, 12 | Tái sử dụng skeleton 53 xương, phân biệt rõ bóng hình từ tầm `40–70m` |
| `char_icrc_civilian_set.glb` | Mô hình nhân viên y tế Chữ thập đỏ (áo ghi-lê trắng có chữ thập đỏ) và dân thường Campuchia | Màn 09, 10, 12 | Không có vũ khí, animation cúi nấp/chạy sơ tán/chăm sóc thương binh |
| `prop_fuel_drum_depot.glb` | Cụm phuy xăng dầu, lưới ngụy trang và bến đỗ bảo dưỡng xe tăng T-54 tại Thmar Puok | Màn 12 | Dùng cho đoạn kết 27/12/1983 và tái sử dụng cho Giai đoạn 4 |
| `vfx_aircraft_distant_crash.glb` | Mô hình máy bay trinh sát/phản lực tầm xa bay trên trần trời + vệt khói đen khi bị bắn hạ | Màn 10, 12 | Low-poly `< 1.2k tris`, hoạt ảnh theo đường spline trên trời, tốn `< 2` Draw Calls |

### 6.3. Danh sách Âm thanh & Thoại VO cho `eng-ux-av` (`pack_audio_hq.pck`)

- **Âm thanh môi trường đặc trưng vùng Tây Bắc Campuchia:** tiếng ve rừng khộp mùa khô giòn tan (Màn 09, 11, 12), tiếng gió nóng thổi rạt cỏ tranh khô (Sokh San), tiếng mưa giông xối xả và sấm rền nội địa Kampong Thom (Màn 11), tiếng nổ máy diesel trầm nặng cùng tiếng nghiến xích thép của T-54 trong đêm sương Thmar Puok (Màn 12).
- **Âm thanh chiến trường chuyên biệt:** tiếng rè tĩnh điện đặc trưng của máy vô tuyến `PRC-25` khi `HUNG-30` và `SOKHA` truyền tin từ xa; tiếng rít dài xé gió đặc trưng của đạn pháo hạng nặng trước lúc chạm đất (tín hiệu gameplay buộc người chơi nằm rạp); tiếng rít gầm của cánh quạt/phản lực sà thấp hòa cùng tiếng điểm xạ nặng nề của đại liên phòng không `DShK 12.7mm`.
- **Hệ thống thoại tiếng Việt & tiếng Khmer nhẹ:** bổ sung khoảng `110–140` câu thoại mới cho 6 nhân vật (`QUAN-31`, `NAM-32`, `DUNG-33`, `MINH-34`, `SOKHA` với giọng nói tiếng Việt có âm sắc Khmer chân thật và vài câu khẩu lệnh ngắn tiếng Khmer cho đồng đội KPRAF, cùng `HUNG-30` qua bộ lọc radio).

### 6.4. Phân bổ gói DLC `.pck` (Asset-Only)

- Giữ nguyên nguyên tắc Base `.ipa < 150 MB`; toàn bộ dữ liệu địa hình DEM, HDRI và mô hình đặc thù của Giai đoạn 3 đóng gói thành 4 module tải theo yêu cầu:
  - `pack_ch10_ban_laem_1979.pck` (Màn 09)
  - `pack_ch11_non_mak_mun_1980.pck` (Màn 10)
  - `pack_ch12_sokh_san_1982.pck` (Màn 11)
  - `pack_ch13_phnom_chat_1983.pck` (Màn 12)

---

## 7. ĐIỂM NỐI SANG GIAI ĐOẠN 4 & NGUỒN TƯ LIỆU LỊCH SỬ ĐỐI CHIẾU

### 7.1. Điểm nối trực tiếp sang Giai đoạn 4 (1984 – 06/1985)

Cảnh kết đêm **27/12/1983** tại **làng Thmar Puok** (đối diện Phnom Chat, cách căn cứ CGDK 14 dặm về phía đông nam và cách biên giới Thái Lan 16 dặm) đóng vai trò đường băng cảm xúc và chiến lược dẫn thẳng sang **Giai đoạn 4 (`giai_doan_4_chien_dich_mua_kho_1984_1985.md`)**:
- **Về thế trận quân sự:** 350 bộ đội Việt Nam cùng đội hình xe tăng T-54 và xe bọc thép đã ém sẵn ngay cửa ngõ Tây Bắc; bài học thiếu xăng ở Ampil ngày 03/04/1983 và bài học thiếu pháo nặng/đường cơ động ở Phnom Malai năm 1982 đã được rút kinh nghiệm sâu sắc — mở đường cho đòn đánh 12 ngày ở **Chong Phra Palai (03/1984)**, **Đồi 424 Traveng (11/1984)**, **Nong Samet (25/12/1984)**, **Ampil (01/1985)** và **Phnom Malai – Phum Thmei (02/1985)**.
- **Về trạng thái nhân vật bàn giao sang đầu Màn 13:**
  - `QUAN-31`: Thiếu úy (sắp phong Trung úy) Tiểu đội trưởng bản lĩnh của Mặt trận 479.
  - `NAM-32`: Trung sĩ kỳ cựu (sắp phong Thượng sĩ) giữ hỏa lực RPD cánh sườn.
  - `DUNG-33`: Trung sĩ công binh/quân y vẫn hoàn toàn khỏe mạnh, giữ cuốn sổ tay quân y dày kín — sẵn sàng cho chặng đường đỉnh cao và sự hy sinh bi tráng tại sườn núi Phnom Malai tháng 02/1985.
  - `MINH-34`: Binh nhất -> Hạ sĩ trinh sát thông tin trưởng thành, gắn bó máu thịt với `DUNG-33`.
  - `SOKHA`: Trung úy -> sắp phong Đại úy KPRAF đã vượt qua mặc cảm 1982, sẵn sàng sát cánh cùng Tiểu đội 3 đánh sập Ampil và Phnom Malai.
  - `HUNG-30`: Đại úy tham mưu Mặt trận 479 tiếp tục điều phối pháo M-46 130mm và chi viện tác chiến.

### 7.2. Bảng phân tách minh bạch: Lịch sử thực tế vs. Hư cấu nghệ thuật

| Hạng mục | Lịch sử thực tế (100% đối chiếu từ 2 bài Wikipedia) | Hư cấu nghệ thuật (Kịch bản Tiểu đội 3) |
| :--- | :--- | :--- |
| **Tổ chức & Địa danh** | 4 Mặt trận (579, 779, 479, 979); tuyến tiếp tế qua cảng Sattahip & Klong Yai; đặc nhiệm Mỹ – Anh hướng dẫn đặt hàng triệu quả mìn; 3 giai đoạn phương châm (*"Việt Nam làm giúp Campuchia"*, *"Ta, bạn cùng làm"*, *"Bạn làm ta giúp"*); các trận Ban Laem (12/11/1979), Ban Non Mak Mun & Nong Chan (23–26/06/1980), 04/01/1981, 03/1982, Sư đoàn 7 đánh Sokh San (1982), Phnom Malai bất thành (1982), rút quân từng phần 07/1982 và phản công Khmer Đỏ tại Kampot/Takéo/Kampong Cham/Kampong Thom, Yeang Dangkum (16/01/1983), O'Bok (21/01/1983), 36 giờ Nong Chan (31/01/1983), Phnom Chat & Chamkar Kor (31/03–04/1983), hủy đánh Ampil do mất kho xăng (03/04/1983), tập kết 350 quân + T-54 tại Thmar Puok (27/12/1983). | Việc điều động cụ thể **Tiểu đội 3 – Bão Lửa** đi qua cả 4 điểm nóng đại diện trong giai đoạn 1979–1983 để người chơi trải nghiệm xuyên suốt cục diện toàn Mặt trận 479. |
| **Lực lượng, Thương vong & Nhân vật lịch sử** | 5.000 người bị đẩy qua Ban Laem (12/11/1979); 200 bộ đội VN vượt biên lúc 02:00 sáng 23/06/1980, đấu pháo 3 ngày (22–130 lính Thái, 1 dân làng Thái, 72 bộ đội VN chết, bắn hạ 2 máy bay Thái 24/06), tạm giữ Robert Ashe, Tiến sĩ Pierre Perrin (ICRC) và 2 nhiếp ảnh gia Mỹ ngày 26/06; 4.000 quân VN vs 2.000 KPNLF tại Nong Chan (31/01/1983); 1.000 quân VN + 600 KPRAF + T-54 đánh Phnom Chat (31/03/1983); các nghị quyết LHQ 34/22, 35/6, 37/6, 38/3; các nhà lãnh đạo lịch sử (Thượng tướng Lê Đức Anh, Heng Samrin, Hun Sen, Thủ tướng Kriangsak...). | 6 nhân vật hư cấu của tuyến truyện trung tâm (`QUAN-31` Trần Minh Quân, `HUNG-30` Lê Văn Hùng, `NAM-32` Nguyễn Hoàng Nam, `DUNG-33` Phạm Đức Dũng, `MINH-34` Vũ Quang Minh, `SOKHA` Chan Sokha), cuốn sổ tay quân y, các đoạn hội thoại bộ đàm và tình huống trực tiếp cứu đơn vị Sokha tại một phum thuộc Kampong Thom tháng 07/1982. |

### 7.3. Nguồn tư liệu lịch sử đối chiếu

1. **Wikipedia Tiếng Việt — *Chiến tranh biên giới Việt Nam – Campuchia*:** Đối chiếu các mục *Thành lập chính quyền mới tại Campuchia*, *Căng thẳng biên giới với Thái Lan*, *Phản ứng quốc tế* (Nghị quyết ĐHĐ LHQ 34/22, 35/6, 37/6, 38/3), *Giai đoạn bình định lãnh thổ (1980–1989)* (Hoa Kỳ, Trung Quốc và Thái Lan hỗ trợ Khmer Đỏ & KPNLF; 4 Mặt trận 579/779/479/979; Sư đoàn 7 đánh Sokh San 1982; Phnom Malai 1982; đợt rút quân từng phần tháng 07/1982) và *Hoạt động hỗ trợ tại Campuchia của quân tình nguyện Việt Nam*.
   - Liên kết tham chiếu: `https://vi.wikipedia.org/wiki/Chi%E1%BA%BFn_tranh_bi%C3%AAn_gi%E1%BB%9Bi_Vi%E1%BB%87t_Nam_%E2%80%93_Campuchia`
2. **Wikipedia Tiếng Việt — *Xung đột Thái Lan – Việt Nam (1979–1989)*:** Đối chiếu các mục *Nguyên nhân* và toàn bộ mục *Diễn biến* các năm **1979, 1980, 1981, 1982, 1983** (Ban Laem 12/11/1979; Ban Non Mak Mun & Nong Chan 23–26/06/1980; 04/01/1981; 03/1982 & 21/10/1982; Yeang Dangkum 16/01/1983; O'Bok 21/01/1983; Nong Chan 31/01/1983; Phnom Chat, Chamkar Kor & sự cố kho xăng Ampil 31/03–03/04/1983; triển khai tại Thmar Puok 27/12/1983).
   - Liên kết tham chiếu: `https://vi.wikipedia.org/wiki/Xung_%C4%91%E1%BB%99t_Th%C3%A1i_Lan_%E2%80%93_Vi%E1%BB%87t_Nam_(1979%E2%80%931989)`
