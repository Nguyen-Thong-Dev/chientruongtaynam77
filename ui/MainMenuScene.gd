class_name MainMenuScene
extends Control

# AAA 5-Phase Historical Story Campaign Hub (1975-1989) for Chien Truong Tay Nam 77-79.
# Chronological 22-milestone campaign browser across 5 historical phases (Stage B Ready).
# 100% zero emoji/dingbat -- crisp VectorIconDrawer silhouettes & geometric primitives.
# Responsive across 1280x720 (16:9) and iPhone 19.5:9 Dynamic Island safe areas.

signal deploy_chapter_requested(chapter_id: String)
signal open_settings_requested()

const KEY_ART_PATH: String = "res://assets/textures/key_art_banner.png"
const MIN_SAFE_PAD_X: float = 32.0
const MIN_SAFE_PAD_Y: float = 18.0
const MAX_MILESTONE_ROWS: int = 5

const COL_BG_SLATE: Color = Color(0.06, 0.08, 0.07, 0.88)
const COL_BG_DARK: Color = Color(0.04, 0.06, 0.05, 0.93)
const COL_AMBER: Color = Color(0.92, 0.48, 0.14, 1.0)
const COL_AMBER_HOT: Color = Color(0.98, 0.58, 0.18, 1.0)
const COL_GOLD: Color = Color(0.98, 0.78, 0.24, 1.0)
const COL_OLIVE: Color = Color(0.30, 0.40, 0.22, 1.0)
const COL_EMERALD: Color = Color(0.24, 0.82, 0.48, 1.0)
const COL_CRIMSON: Color = Color(0.90, 0.24, 0.22, 1.0)
const COL_TEXT: Color = Color(0.94, 0.92, 0.87, 1.0)
const COL_TEXT_DIM: Color = Color(0.74, 0.76, 0.71, 0.88)
const COL_TEXT_MUTED: Color = Color(0.56, 0.59, 0.56, 0.76)
const COL_BORDER: Color = Color(0.56, 0.62, 0.56, 0.36)

# 5 Historical Campaign Phases & 22 Chronological Milestones (1975-1989 + Epilogue 1991-2003)
const STORY_PHASES: Array[Dictionary] = [
	{
		"id": "phase_1",
		"index": 1,
		"code": "GD 1: 1975–1978",
		"title": "PHÒNG THỦ BIÊN GIỚI",
		"header": "GIAI ĐOẠN 1  •  05/1975 – 22/12/1978",
		"range_label": "Mở đầu + Màn 01–04",
		"theme": "Sự nhẫn nhịn đến giới hạn cuối cùng — giữ từng tấc đất biên cương và bảo vệ đồng bào trước cuộc chiến tranh bắt buộc.",
		"roster": "Tiểu đội 3: QUAN-31, HUNG-30, NAM-32, DUNG-33",
		"milestones": [
			{
				"id": "m00_prologue",
				"code": "MỞ ĐẦU",
				"date": "05/1975 – 09/1977",
				"short_title": "Hồi ức & Thao trường",
				"title": "HỒI ỨC & THAO TRƯỜNG THỰC ĐỊA",
				"location": "PHÚ QUỐC • LÀNG XỘP • AN GIANG • TÂY NINH",
				"playable": true,
				"is_prologue": true,
				"chapter_id": "ch00_thao_truong",
				"pack_id": "",
				"synopsis": "Từ những tiếng súng không kịp lắng sau mùa xuân 1975 tại Phú Quốc, Thổ Chu, Làng Xộp và An Giang, tân binh Trần Minh Quân (QUAN-31) bước vào buổi diễn tập thực địa cùng Tiểu đội 3 'Bão Lửa' ngay trước đêm báo động cơ động lên cửa khẩu Xa Mát.",
			},
			{
				"id": "m01_xa_mat",
				"code": "MÀN 01",
				"date": "24–25/09/1977",
				"short_title": "Đêm Xa Mát",
				"title": "ĐÊM XA MÁT",
				"location": "CỬA KHẨU XA MÁT — TÂN BIÊN, TÂY NINH",
				"playable": true,
				"is_prologue": false,
				"chapter_id": "ch01_xa_mat_1977",
				"pack_id": "pack_ch01_xa_mat",
				"synopsis": "Giữa cơn mưa rừng gió mùa Tây Nam đêm 24/09/1977, 4 sư đoàn Khmer Đỏ tràn vào Tây Ninh và cắt đứt đường dây Đồn Biên phòng Xa Mát. Tiểu đội 3 cơ động dọc Đường 22B, giữ hào chữ chi, quét xóm nhà sàn Tân Lập, đánh sập tháp canh gỗ và giành lại sân Cột cờ.",
			},
			{
				"id": "m02_lo_go",
				"code": "MÀN 02",
				"date": "12/1977 – 01/1978",
				"short_title": "Lửa Rừng Lò Gò",
				"title": "LỬA RỪNG LÒ GÒ",
				"location": "RỪNG KHỘP LÒ GÒ — TÂN BIÊN, TÂY NINH",
				"playable": false,
				"is_prologue": false,
				"chapter_id": "ch02_lo_go_1977",
				"pack_id": "pack_ch02_lo_go",
				"synopsis": "Đòn phản công cảnh cáo cuối năm 1977 xuyên qua rừng khộp Lò Gò – Xóm Giữa. Tiểu đội 3 mở đường phá vỡ vòng phục kích, dập tắt cụm hỏa điểm đại liên 12.7mm và đẩy lùi lực lượng xâm lấn qua bên kia đường biên.",
			},
			{
				"id": "m03_ba_chuc",
				"code": "MÀN 03",
				"date": "04/1978",
				"short_title": "Bình Minh Ba Chúc",
				"title": "BÌNH MINH BA CHÚC",
				"location": "THỊ TRẤN BA CHÚC — TRI TÔN, AN GIANG",
				"playable": false,
				"is_prologue": false,
				"chapter_id": "ch03_ba_chuc_1978",
				"pack_id": "pack_ch03_ba_chuc",
				"synopsis": "Tiến công giải tỏa thị trấn Ba Chúc dưới chân Núi Tượng giữa nỗi đau thảm sát 3.157 dân thường. Siết chặt kỷ luật hỏa lực bảo vệ vùng dân cư quanh Chùa Tam Bửu, phá trận địa cối 82mm và giải cứu đồng bào còn kẹt lại.",
			},
			{
				"id": "m04_ben_soi",
				"code": "MÀN 04",
				"date": "13–22/12/1978",
				"short_title": "Phòng Tuyến Bến Sỏi",
				"title": "PHÒNG TUYẾN BẾN SỎI",
				"location": "SÔNG VÀM CỎ ĐÔNG — CHÂU THÀNH, TÂY NINH",
				"playable": false,
				"is_prologue": false,
				"chapter_id": "ch04_ben_soi_1978",
				"pack_id": "pack_ch04_ben_soi",
				"synopsis": "Chặn đứng gọng kìm 3 trong 19 sư đoàn Khmer Đỏ nhắm thẳng thị xã Tây Ninh. Hiệp đồng hộ tống xe tăng T-54 và thiết giáp M113 vượt cầu phao sông Vàm Cỏ Đông dưới ánh hoàng hôn đỏ rực, tạo bàn đạp mở màn tổng phản công.",
			},
		],
	},
	{
		"id": "phase_2",
		"index": 2,
		"code": "GD 2: 1978–1979",
		"title": "TỔNG PHẢN CÔNG",
		"header": "GIAI ĐOẠN 2  •  23/12/1978 – 05/1979",
		"range_label": "Màn 05–08",
		"theme": "Khí thế tổng tiến công thần tốc đập tan bộ máy diệt chủng Pol Pot, cùng cái giá xương máu khi truy quét rừng sâu.",
		"roster": "Tiểu đội 3: QUAN-31, HUNG-30, NAM-32, DUNG-33  +  SOKHA (từ Màn 06)",
		"milestones": [
			{
				"id": "m05_neak_loeung",
				"code": "MÀN 05",
				"date": "01–06/01/1979",
				"short_title": "Cầu Don So & Neak Luong",
				"title": "CỬA MỞ CẦU DON SO & BẾN PHÀ NEAK LUONG",
				"location": "SVAY RIENG • SÔNG MÊ KÔNG",
				"playable": false,
				"is_prologue": false,
				"chapter_id": "ch06_neak_loeung_1979",
				"pack_id": "pack_ch06_neak_loeung",
				"synopsis": "Phối thuộc mũi xung kích Quân đoàn 4 theo Quốc lộ 1 chọc thủng tuyến phòng ngự Svay Rieng, giành cầu Don So rồi đổ bộ vượt dòng Mê Kông trong đêm chiếm giữ bến phà Neak Luong, mở toang cửa ngõ Đông Nam vào Phnôm Pênh.",
			},
			{
				"id": "m06_phnom_penh",
				"code": "MÀN 06",
				"date": "07/01/1979",
				"short_title": "Thần Tốc Phnôm Pênh",
				"title": "THẦN TỐC PHNÔM PÊNH",
				"location": "THỦ ĐÔ PHNÔM PÊNH — CAMPUCHIA",
				"playable": false,
				"is_prologue": false,
				"chapter_id": "ch05_phnom_penh_1979",
				"pack_id": "pack_ch05_phnom_penh",
				"synopsis": "Tổng tiến công hiệp đồng tăng thiết giáp tiến vào thủ đô Phnôm Pênh bỏ trống sau hơn ba năm diệt chủng. Quét sạch chốt cản hậu địch, ứng cứu đoàn thường dân Khmer và kết nạp chiến sĩ liên lạc UFNSK Chan Sokha.",
			},
			{
				"id": "m07_bokor_kampong_som",
				"code": "MÀN 07",
				"date": "01–02/1979",
				"short_title": "Bokor – Kampong Som",
				"title": "BỜ BIỂN LỬA BOKOR – KAMPONG SOM",
				"location": "BOKOR • REAM • QL4 KAMPONG SPEU",
				"playable": false,
				"is_prologue": false,
				"chapter_id": "ch08_bokor_kampong_som_1979",
				"pack_id": "pack_ch08_phu_quoc",
				"synopsis": "Giải vây cánh quân đổ bộ duyên hải dưới chân núi Bokor, đánh chiếm quân cảng Ream và cảng Kampong Som rồi bám trụ giữ mạch máu Quốc lộ 4 qua 18 ngày phản kích dữ dội tại Kampong Speu.",
			},
			{
				"id": "m08_leach",
				"code": "MÀN 08",
				"date": "04/1979",
				"short_title": "Rừng Núi Leach",
				"title": "BỐN GỌNG KÌM RỪNG NÚI LEACH",
				"location": "CĂN CỨ LEACH — PHNUM KRAVANH",
				"playable": false,
				"is_prologue": false,
				"chapter_id": "ch09_leach_1979",
				"pack_id": "pack_ch09_leach_1979",
				"synopsis": "Trận hợp vây quy mô lớn cuối cùng đánh vào 6 sư đoàn tàn quân Khmer Đỏ trong thung lũng Phnum Kravanh. Giữa rừng cháy và mưa cối 82mm, HUNG-30 bị thương nặng chắn mảnh đạn cho đồng đội, trao quyền Tiểu đội trưởng lại cho QUAN-31.",
			},
		],
	},
	{
		"id": "phase_3",
		"index": 3,
		"code": "GD 3: 1979–1983",
		"title": "MẶT TRẬN 479",
		"header": "GIAI ĐOẠN 3  •  06/1979 – 12/1983",
		"range_label": "Màn 09–12",
		"theme": "Sức bền giữa chiến tranh du kích và bãi mìn biên giới Thái Lan — chuyển từ 'làm giúp' sang 'Ta, bạn cùng làm'.",
		"roster": "Tiểu đội 3: QUAN-31, NAM-32, DUNG-33, MINH-34  +  SOKHA  •  Bộ đàm: HUNG-30",
		"milestones": [
			{
				"id": "m09_ban_laem",
				"code": "MÀN 09",
				"date": "10–11/1979",
				"short_title": "Bóng Đêm Ban Laem",
				"title": "BÓNG ĐÊM BAN LAEM & ĐƯỜNG MÒN MÌN",
				"location": "TÂY BATTAMBANG — BAN LAEM",
				"playable": false,
				"is_prologue": false,
				"chapter_id": "ch10_ban_laem_1979",
				"pack_id": "pack_ch10_ban_laem_1979",
				"synopsis": "Tiểu đội 3 cơ động lên Mặt trận 479 tiếp nhận tân binh thông tin Vũ Quang Minh (MINH-34). Dò gỡ dây mìn vướng dưới ánh trăng non đêm 12/11/1979, đánh bật các cụm trú ẩn Khmer Đỏ ven núi Tây Battambang.",
			},
			{
				"id": "m10_non_mak_mun",
				"code": "MÀN 10",
				"date": "23–26/06/1980",
				"short_title": "Hai Giờ Sáng Non Mak Mun",
				"title": "HAI GIỜ SÁNG TẠI NON MAK MUN",
				"location": "NONG CHAN • BAN NON MAK MUN",
				"playable": false,
				"is_prologue": false,
				"chapter_id": "ch11_non_mak_mun_1980",
				"pack_id": "pack_ch11_non_mak_mun_1980",
				"synopsis": "Cuộc đột kích 02:00 sáng vào hành lang Nong Chan – Ban Non Mak Mun và ba ngày đấu pháo khốc liệt trên tuyến biên giới nhạy cảm. Giữ vững trận địa dưới hỏa lực không quân đối phương đồng thời bảo đảm an toàn cho dân tị nạn và nhân viên ICRC.",
			},
			{
				"id": "m11_sokh_san",
				"code": "MÀN 11",
				"date": "1981–1982",
				"short_title": "Bão Cát Sokh San",
				"title": "BÃO CÁT SOKH SAN & PHÉP THỬ 1982",
				"location": "SOKH SAN • PHNOM MALAI • KAMPONG THOM",
				"playable": false,
				"is_prologue": false,
				"chapter_id": "ch12_sokh_san_1982",
				"pack_id": "pack_ch12_sokh_san_1982",
				"synopsis": "Đánh hạ trại Sokh San trong chiến dịch mùa khô 1982, rút bài học xương máu trước phòng tuyến đá vôi Phnom Malai, rồi quay mũi hành quân giải vây cho đơn vị KPRAF non trẻ của Trung úy SOKHA giữa biến cố rút quân thử nghiệm.",
			},
			{
				"id": "m12_phnom_chat",
				"code": "MÀN 12",
				"date": "01–04/1983",
				"short_title": "Nong Chan & Phnom Chat",
				"title": "BA MƯƠI SÁU GIỜ NONG CHAN & PHNOM CHAT",
				"location": "NONG CHAN • PHNOM CHAT • THMAR PUOK",
				"playable": false,
				"is_prologue": false,
				"chapter_id": "ch13_phnom_chat_1983",
				"pack_id": "pack_ch13_phnom_chat_1983",
				"synopsis": "Ba mươi sáu giờ kịch chiến phá hủy căn cứ Nong Chan và hiệp đồng cùng 600 chiến sĩ KPRAF bên xe tăng T-54 đánh chiếm Phnom Chat – Chamkar Kor, trước khi tập kết đội hình tăng thiết giáp tại làng Thmar Puok cuối năm 1983.",
			},
		],
	},
	{
		"id": "phase_4",
		"index": 4,
		"code": "GD 4: 1984–1985",
		"title": "MÙA KHÔ QUYẾT ĐỊNH",
		"header": "GIAI ĐOẠN 4  •  03/1984 – 06/1985",
		"range_label": "Màn 13–16",
		"theme": "Cơn bão lửa mùa khô quy mô lớn nhất đánh sập toàn bộ sào huyệt biên giới — và sự hy sinh bi tráng của đồng đội.",
		"roster": "Tiểu đội 3: QUAN-31, NAM-32, DUNG-33, MINH-34  +  SOKHA",
		"milestones": [
			{
				"id": "m13_chong_phra_palai",
				"code": "MÀN 13",
				"date": "03–11/1984",
				"short_title": "Chong Phra Palai & Đồi 424",
				"title": "ĐÈO CHONG PHRA PALAI & ĐỒI 424",
				"location": "DÃY DÂNGRÊK • TRAVENG • NONG CHAN",
				"playable": false,
				"is_prologue": false,
				"chapter_id": "ch14_chong_phra_palai_1984",
				"pack_id": "pack_ch14_chong_phra_palai_1984",
				"synopsis": "Mở màn đại chiến dịch mùa khô từ Thmar Puok vượt vách đá sa thạch dãy Dângrêk qua 12 ngày chiến đấu tại đèo Chong Phra Palai, truy kích Đồi 424 Traveng và đánh hạ căn cứ Nong Chan lần cuối cùng.",
			},
			{
				"id": "m14_nong_samet_ampil",
				"code": "MÀN 14",
				"date": "12/1984–01/1985",
				"short_title": "Nong Samet & Bão Pháo Ampil",
				"title": "NONG SAMET & BÃO PHÁO AMPIL",
				"location": "NONG SAMET • BURIRAM • AMPIL — ĐỒI 37",
				"playable": false,
				"is_prologue": false,
				"chapter_id": "ch15_nong_samet_ampil_1985",
				"pack_id": "pack_ch15_nong_samet_ampil_1985",
				"synopsis": "Bình minh ngày Giáng Sinh 1984 xung kích cùng Sư đoàn 9 và 27 xe tăng T-54 đánh chiếm Nong Samet, rồi tiến qua trận bão pháo 130mm xóa sổ tổng hành dinh Ampil và Đồi 37 chỉ trong 36 giờ.",
			},
			{
				"id": "m15_phnom_malai",
				"code": "MÀN 15",
				"date": "02/1985",
				"short_title": "Pháo Đài Phnom Malai",
				"title": "ĐÊM XÉ MÌN PHÁO ĐÀI PHNOM MALAI",
				"location": "PHNOM MALAI • PHUM THMEI",
				"playable": false,
				"is_prologue": false,
				"chapter_id": "ch16_phnom_malai_1985",
				"pack_id": "pack_ch16_phnom_malai_1985",
				"synopsis": "Đòn quyết chiến đánh sập pháo đài đá vôi Phnom Malai và 'thủ đô lâm thời' Phum Thmei. Giữa cửa mở mìn dày đặc, công binh quân y Phạm Đức Dũng (DUNG-33) anh dũng hy sinh chắn mảnh đạn cứu MINH-34 cùng thương binh Campuchia.",
			},
			{
				"id": "m16_tatum_banthad",
				"code": "MÀN 16",
				"date": "03–05/1985",
				"short_title": "Tatum & Dãy Núi Banthad",
				"title": "VÒNG VÂY TATUM & DÃY NÚI BANTHAD",
				"location": "CAO ĐIỂM 361 TATUM • DÃY BANTHAD",
				"playable": false,
				"is_prologue": false,
				"chapter_id": "ch17_tatum_banthad_1985",
				"pack_id": "pack_ch17_tatum_banthad_1985",
				"synopsis": "Siết chặt nỗi đau mất DUNG-33, Tiểu đội 3 vu hồi đánh sườn căn cứ Tatum – Cao điểm 361 rồi kiên cường tử thủ qua 8 giờ kịch chiến trên sống núi dãy Banthad trước khi nghe Thông cáo Phnôm Pênh mở ra lộ trình rút quân.",
			},
		],
	},
	{
		"id": "phase_5",
		"index": 5,
		"code": "GD 5: 1985–1989",
		"title": "NGÀY TRỞ VỀ",
		"header": "GIAI ĐOẠN 5  •  08/1985 – 26/09/1989",
		"range_label": "Màn 17–20 + Hậu kết",
		"theme": "Chuyển giao 'Bạn làm ta giúp', giữ kỷ luật hòa bình trên 800 km biên giới và hành trình hồi hương ngày 26/09/1989.",
		"roster": "Tiểu đội 3: QUAN-31, NAM-32, MINH-34  •  Bàn giao: Thiếu tá SOKHA",
		"milestones": [
			{
				"id": "m17_haad_lek",
				"code": "MÀN 17",
				"date": "01–12/1986",
				"short_title": "Pháo Đài Ven Vịnh Haad Lek",
				"title": "PHÁO ĐÀI VEN VỊNH HAAD LEK",
				"location": "KOH KONG — HAAD LEK • ARANYAPRATHET",
				"playable": false,
				"is_prologue": false,
				"chapter_id": "ch18_haad_lek_1986",
				"pack_id": "pack_ch18_haad_lek_1986",
				"synopsis": "Bám trụ mỏm đồi cực nam ven Vịnh Thái Lan đối đầu pháo hạm ngoài khơi Haad Lek tháng 01/1986, rồi bảo vệ đội loa phát thanh dã chiến trên tuyến biên giới đối diện Aranyaprathet trong sương sớm tháng 12.",
			},
			{
				"id": "m18_chong_bok",
				"code": "MÀN 18",
				"date": "04–05/1987",
				"short_title": "Ngã Ba Núi Đá Chong Bok",
				"title": "NGÃ BA NÚI ĐÁ CHONG BOK",
				"location": "NGÃ BA THÁI – LÀO – CAMPUCHIA",
				"playable": false,
				"is_prologue": false,
				"chapter_id": "ch19_chong_bok_1987",
				"pack_id": "pack_ch19_chong_bok_1987",
				"synopsis": "Đấu trí từng thước chiến hào trên đỉnh núi đá hiểm trở ngã ba biên giới ba nước qua hai đợt tiến công mùa xuân 1987, cùng tiểu đoàn KPRAF của Thiếu tá SOKHA khép kín tuyến chốt giữ 800 km biên cương.",
			},
			{
				"id": "m19_ta_phraya",
				"code": "MÀN 19",
				"date": "04/1988–04/1989",
				"short_title": "Bàn Giao Chốt Ta Phraya",
				"title": "BÀN GIAO CHỐT CUỐI TA PHRAYA",
				"location": "BURIRAM — TA PHRAYA",
				"playable": false,
				"is_prologue": false,
				"chapter_id": "ch20_ta_phraya_ban_giao_1989",
				"pack_id": "pack_ch20_ta_phraya_ban_giao_1989",
				"synopsis": "Thực thi phương châm 'Bạn làm ta giúp' giữa thời kỳ ngoại giao Jakarta – Bangkok tan băng. Giữ kỷ luật hỏa lực nghiêm ngặt gần khu dân cư biên giới và lùi lại yểm trợ vòng ngoài khi SOKHA tự chủ chỉ huy tiền tuyến.",
			},
			{
				"id": "m20_ngay_tro_ve",
				"code": "MÀN 20",
				"date": "26/09/1989",
				"short_title": "Ngày 26/09 — Đường Về Tây Ninh",
				"title": "NGÀY 26 THÁNG 9 — ĐƯỜNG VỀ TÂY NINH",
				"location": "QUỐC LỘ 1 • PHNÔM PÊNH • TÂY NINH",
				"playable": false,
				"is_prologue": false,
				"chapter_id": "ch21_ngay_tro_ve_1989",
				"pack_id": "pack_ch21_ngay_tro_ve_1989",
				"synopsis": "Rời đại lộ Phnôm Pênh rợp cờ hoa sau lời chào từ biệt Thiếu tá SOKHA, đoàn xe quân tình nguyện ngược Quốc lộ 1 qua bến phà Neak Luong về cửa khẩu Tây Ninh, hội ngộ HUNG-30 và đặt cuốn sổ tay của DUNG-33 dưới chân bia tưởng niệm.",
			},
			{
				"id": "m21_epilogue",
				"code": "HẬU KẾT",
				"date": "1991–2003",
				"short_title": "Từ Chiến Trường Đến Hòa Bình",
				"title": "TỪ CHIẾN TRƯỜNG ĐẾN HÒA BÌNH",
				"location": "HIỆP ĐỊNH PARIS 1991 • HỒI SINH CAMPUCHIA",
				"playable": false,
				"is_prologue": false,
				"chapter_id": "ch22_epilogue_1991_2003",
				"pack_id": "pack_ch21_ngay_tro_ve_1989",
				"synopsis": "Trường đoạn hậu kết điện ảnh khép lại 14 năm trường ca: Hiệp định Paris 1991, sự tan rã hoàn toàn của Khmer Đỏ năm 1998, Campuchia gia nhập ASEAN và Tòa án Đặc biệt 2003 khẳng định chân lý lịch sử của cuộc chiến đấu bảo vệ nhân loại.",
			},
		],
	},
]


class BackdropScrim extends Control:
	func _draw() -> void:
		var vp: Vector2 = size
		if vp.x <= 1.0 or vp.y <= 1.0:
			return

		# Left-to-right hardware-interpolated dark slate gradient scrim (zero overlap seams)
		var h_stops: PackedFloat32Array = PackedFloat32Array([0.0, 0.35, 0.65, 0.85, 1.0])
		for i in range(h_stops.size() - 1):
			var t0: float = h_stops[i]
			var t1: float = h_stops[i + 1]
			var x0: float = floorf(vp.x * t0)
			var x1: float = vp.x if i == h_stops.size() - 2 else floorf(vp.x * t1)
			if x1 <= x0:
				continue
			var c0: Color = Color(0.03, 0.05, 0.04, lerpf(0.93, 0.20, pow(t0, 0.85)))
			var c1: Color = Color(0.03, 0.05, 0.04, lerpf(0.93, 0.20, pow(t1, 0.85)))
			draw_polygon(
				PackedVector2Array([Vector2(x0, 0.0), Vector2(x1, 0.0), Vector2(x1, vp.y), Vector2(x0, vp.y)]),
				PackedColorArray([c0, c1, c1, c0])
			)

		# Bottom hardware-interpolated dark ramp for 5-Phase Historical Timeline Bar
		var bot_h: float = minf(vp.y * 0.30, 195.0)
		var v_stops: PackedFloat32Array = PackedFloat32Array([0.0, 0.45, 0.80, 1.0])
		for i in range(v_stops.size() - 1):
			var t0: float = v_stops[i]
			var t1: float = v_stops[i + 1]
			var y0: float = floorf(vp.y - bot_h + bot_h * t0)
			var y1: float = vp.y if i == v_stops.size() - 2 else floorf(vp.y - bot_h + bot_h * t1)
			if y1 <= y0:
				continue
			var bc0: Color = Color(0.03, 0.05, 0.04, lerpf(0.0, 0.90, pow(t0, 1.15)))
			var bc1: Color = Color(0.03, 0.05, 0.04, lerpf(0.0, 0.90, pow(t1, 1.15)))
			draw_polygon(
				PackedVector2Array([Vector2(0.0, y0), Vector2(vp.x, y0), Vector2(vp.x, y1), Vector2(0.0, y1)]),
				PackedColorArray([bc0, bc0, bc1, bc1])
			)

		# Top subtle vignette bar & Battlefield amber hairline rail
		draw_rect(Rect2(0.0, 0.0, vp.x, 82.0), Color(0.03, 0.05, 0.04, 0.48), true)
		draw_line(Vector2(28.0, 12.0), Vector2(vp.x - 28.0, 12.0), Color(0.92, 0.48, 0.14, 0.34), 1.2, true)


class VectorGlyphView extends Control:
	var icon_name: String = "settings"
	var icon_color: Color = Color(0.94, 0.92, 0.87, 1.0)
	var icon_line_width: float = 1.9

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var sz: float = minf(size.x, size.y) * 0.86
		VectorIconDrawer.draw_icon(self, icon_name, c, sz, icon_color, icon_line_width)


class UpdateBadgeDot extends Control:
	var badge_active: bool = false
	var _pulse_time: float = 0.0

	func _ready() -> void:
		visible = badge_active
		set_process(badge_active)

	func set_active(active: bool) -> void:
		if badge_active == active and visible == active:
			return
		badge_active = active
		visible = active
		_pulse_time = 0.0
		set_process(active)
		queue_redraw()

	func _process(delta: float) -> void:
		_pulse_time += delta * 4.2
		queue_redraw()

	func _draw() -> void:
		if not badge_active:
			return
		var c: Vector2 = size * 0.5
		var base_r: float = minf(size.x, size.y) * 0.30
		if base_r <= 0.4:
			return
		var pulse: float = 0.5 + 0.5 * sin(_pulse_time)
		VectorIconDrawer.begin_batch()
		VectorIconDrawer.batch_circle(c, base_r * (1.28 + 0.38 * pulse), Color(0.98, 0.62, 0.18, 0.34 - 0.16 * pulse), 16)
		VectorIconDrawer.batch_circle(c, base_r * 1.18, Color(0.04, 0.06, 0.05, 0.95), 14)
		VectorIconDrawer.batch_circle(c, base_r, Color(0.98, 0.72, 0.22, 1.0), 14)
		VectorIconDrawer.flush_batch(self)


class PhaseTimelineCard extends Button:
	var phase_id: String = ""
	var code_text: String = "GD 1: 1975–1978"
	var title_text: String = "PHÒNG THỦ BIÊN GIỚI"
	var range_text: String = "Mở đầu + Màn 01–04"
	var playable_count: int = 0
	var total_count: int = 5
	var is_selected_phase: bool = false

	func _init() -> void:
		flat = true
		text = ""
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _truncate(font: Font, s: String, fsize: int, max_w: float) -> String:
		if max_w <= 12.0 or font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= max_w:
			return s
		var out: String = s
		while out.length() > 3 and font.get_string_size(out + "...", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > max_w:
			out = out.substr(0, out.length() - 1)
		return out + "..."

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		var font: Font = ThemeDB.fallback_font
		if font == null or r.size.x <= 8.0 or r.size.y <= 8.0:
			return

		var has_playable: bool = playable_count > 0
		var hovered: bool = is_hovered()

		var bg: Color = Color(0.05, 0.07, 0.06, 0.84)
		if is_selected_phase:
			bg = Color(0.16, 0.12, 0.07, 0.94)
		elif not has_playable:
			bg = Color(0.04, 0.055, 0.05, 0.78)
		if hovered and not is_selected_phase:
			bg = Color(0.11, 0.13, 0.11, 0.90)

		var border: Color = Color(0.92, 0.48, 0.14, 1.0) if is_selected_phase else (Color(0.75, 0.78, 0.74, 0.56) if hovered else Color(0.48, 0.54, 0.48, 0.34))
		draw_rect(r, bg, true)
		draw_rect(r, border, false, 2.0 if is_selected_phase else 1.1, true)

		if is_selected_phase:
			draw_rect(Rect2(0.0, 0.0, r.size.x, 4.0), Color(0.98, 0.56, 0.16, 1.0), true)
			draw_rect(Rect2(2.0, 4.0, r.size.x - 4.0, 1.5), Color(0.98, 0.78, 0.24, 0.42), true)
		elif has_playable:
			draw_rect(Rect2(0.0, 0.0, r.size.x, 3.0), Color(0.24, 0.82, 0.48, 0.82), true)

		var pad_x: float = 10.0

		# Top-right badge pill ("2/5 MỞ" or lock + "SẮP CÓ")
		var badge_w: float = 64.0 if has_playable else 68.0
		var badge_h: float = 18.0
		var badge_r: Rect2 = Rect2(r.size.x - badge_w - 8.0, 9.0, badge_w, badge_h)
		if has_playable:
			var bcol: Color = Color(0.98, 0.78, 0.24, 1.0) if is_selected_phase else Color(0.24, 0.82, 0.48, 1.0)
			draw_rect(badge_r, Color(bcol.r, bcol.g, bcol.b, 0.20), true)
			draw_rect(badge_r, Color(bcol.r, bcol.g, bcol.b, 0.82), false, 1.0, true)
			var btxt: String = "%d/%d MỞ" % [playable_count, total_count]
			var btw: float = font.get_string_size(btxt, HORIZONTAL_ALIGNMENT_CENTER, -1, 10).x
			draw_string(font, Vector2(badge_r.get_center().x - btw * 0.5, badge_r.position.y + 13.0), btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, bcol)
		else:
			var lcol: Color = Color(0.68, 0.70, 0.68, 0.78) if is_selected_phase else Color(0.56, 0.59, 0.56, 0.68)
			draw_rect(badge_r, Color(0.14, 0.17, 0.16, 0.64), true)
			draw_rect(badge_r, Color(lcol.r, lcol.g, lcol.b, 0.48), false, 1.0, true)
			# Crisp geometric padlock icon (zero emoji)
			var lc: Vector2 = Vector2(badge_r.position.x + 11.0, badge_r.get_center().y + 1.0)
			draw_arc(lc + Vector2(0.0, -3.2), 3.0, PI, TAU, 12, lcol, 1.3, true)
			draw_rect(Rect2(lc.x - 4.0, lc.y - 2.4, 8.0, 6.2), lcol, false, 1.3, true)
			draw_circle(lc + Vector2(0.0, 0.8), 1.0, lcol)
			draw_string(font, Vector2(badge_r.position.x + 20.0, badge_r.position.y + 13.0), "SẮP CÓ", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, lcol)

		# Line 1: Phase code & years
		var code_max_w: float = maxf(badge_r.position.x - pad_x - 6.0, 40.0)
		var hdr_col: Color = Color(0.98, 0.78, 0.24, 1.0) if is_selected_phase else (Color(0.92, 0.48, 0.14, 0.92) if has_playable else Color(0.66, 0.68, 0.64, 0.82))
		draw_string(font, Vector2(pad_x, 22.0), _truncate(font, code_text, 11, code_max_w), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, hdr_col)

		# Line 2: Phase title
		var title_max_w: float = maxf(r.size.x - pad_x * 2.0, 48.0)
		var title_col: Color = Color(0.96, 0.94, 0.89, 1.0) if (is_selected_phase or has_playable) else Color(0.76, 0.78, 0.74, 0.88)
		draw_string(font, Vector2(pad_x, 44.0), _truncate(font, title_text, 13, title_max_w), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, title_col)

		# Line 3: Milestone range subtitle
		var range_col: Color = Color(0.78, 0.80, 0.75, 0.88) if (is_selected_phase or has_playable) else Color(0.54, 0.57, 0.54, 0.72)
		draw_string(font, Vector2(pad_x, 63.0), _truncate(font, range_text, 11, title_max_w), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, range_col)


class MilestoneRowButton extends Button:
	var milestone_id: String = ""
	var code_text: String = "MỞ ĐẦU"
	var date_text: String = "05/1975 – 09/1977"
	var title_text: String = "Hồi ức & Thao trường"
	var is_selected_row: bool = false
	var is_playable_row: bool = false
	var rank_text: String = ""
	var row_index: int = 0
	var total_rows: int = 5

	func _init() -> void:
		flat = true
		text = ""
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _truncate(font: Font, s: String, fsize: int, max_w: float) -> String:
		if max_w <= 12.0 or font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= max_w:
			return s
		var out: String = s
		while out.length() > 3 and font.get_string_size(out + "...", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > max_w:
			out = out.substr(0, out.length() - 1)
		return out + "..."

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		var font: Font = ThemeDB.fallback_font
		if font == null or r.size.x <= 8.0 or r.size.y <= 8.0:
			return

		var hovered: bool = is_hovered()
		var bg: Color = Color(0.05, 0.07, 0.06, 0.76)
		if is_selected_row:
			bg = Color(0.18, 0.13, 0.07, 0.94)
		elif hovered:
			bg = Color(0.10, 0.13, 0.11, 0.88)

		var border: Color = Color(0.92, 0.48, 0.14, 0.96) if is_selected_row else (Color(0.68, 0.72, 0.68, 0.46) if hovered else Color(0.46, 0.52, 0.46, 0.28))
		draw_rect(r, bg, true)
		draw_rect(r, border, false, 1.8 if is_selected_row else 1.0, true)

		if is_selected_row:
			draw_rect(Rect2(0.0, 0.0, 3.5, r.size.y), Color(0.98, 0.58, 0.18, 1.0), true)

		# Left vertical chronological rail & milestone node
		var rail_x: float = 17.0
		var node_y: float = r.size.y * 0.5
		var rail_col: Color = Color(0.92, 0.48, 0.14, 0.46) if (is_playable_row or is_selected_row) else Color(0.46, 0.52, 0.48, 0.34)
		if row_index > 0:
			draw_line(Vector2(rail_x, 0.0), Vector2(rail_x, node_y - 6.0), rail_col, 1.6, true)
		if row_index < total_rows - 1:
			draw_line(Vector2(rail_x, node_y + 6.0), Vector2(rail_x, r.size.y), rail_col, 1.6, true)

		var node_c: Vector2 = Vector2(rail_x, node_y)
		if is_selected_row:
			draw_circle(node_c, 7.2, Color(0.98, 0.62, 0.18, 0.30))
			draw_circle(node_c, 4.6, Color(0.98, 0.78, 0.24, 1.0))
		elif not rank_text.is_empty() or is_playable_row:
			draw_circle(node_c, 4.4, Color(0.24, 0.82, 0.48, 0.92))
		else:
			draw_circle(node_c, 4.2, Color(0.06, 0.08, 0.07, 0.95))
			draw_arc(node_c, 4.2, 0.0, TAU, 16, Color(0.58, 0.62, 0.58, 0.68), 1.4, true)

		# Right-aligned status badge ("HẠNG S" / "SẴN SÀNG" / padlock + "SẮP CÓ")
		var badge_w: float = 72.0
		var badge_h: float = 20.0
		var badge_r: Rect2 = Rect2(r.size.x - badge_w - 8.0, (r.size.y - badge_h) * 0.5, badge_w, badge_h)
		if not rank_text.is_empty():
			var rcol: Color = Color(0.98, 0.78, 0.24, 1.0) if rank_text == "S" else (Color(0.24, 0.82, 0.48, 1.0) if rank_text == "A" else Color(0.92, 0.48, 0.14, 1.0))
			draw_rect(badge_r, Color(rcol.r, rcol.g, rcol.b, 0.20), true)
			draw_rect(badge_r, rcol, false, 1.1, true)
			VectorIconDrawer.draw_icon(self, "star", Vector2(badge_r.position.x + 11.0, badge_r.get_center().y), 10.0, rcol, 1.2)
			draw_string(font, Vector2(badge_r.position.x + 21.0, badge_r.position.y + 14.0), "HẠNG " + rank_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, rcol)
		elif is_playable_row:
			var ecol: Color = Color(0.24, 0.82, 0.48, 1.0)
			draw_rect(badge_r, Color(ecol.r, ecol.g, ecol.b, 0.18), true)
			draw_rect(badge_r, Color(ecol.r, ecol.g, ecol.b, 0.78), false, 1.1, true)
			var stxt: String = "SẴN SÀNG"
			var stw: float = font.get_string_size(stxt, HORIZONTAL_ALIGNMENT_CENTER, -1, 10).x
			draw_string(font, Vector2(badge_r.get_center().x - stw * 0.5, badge_r.position.y + 14.0), stxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ecol)
		else:
			var lcol: Color = Color(0.66, 0.69, 0.66, 0.74) if is_selected_row else Color(0.56, 0.59, 0.56, 0.64)
			draw_rect(badge_r, Color(0.13, 0.16, 0.15, 0.58), true)
			draw_rect(badge_r, Color(lcol.r, lcol.g, lcol.b, 0.44), false, 1.0, true)
			var lc: Vector2 = Vector2(badge_r.position.x + 12.0, badge_r.get_center().y + 1.0)
			draw_arc(lc + Vector2(0.0, -3.2), 3.0, PI, TAU, 12, lcol, 1.3, true)
			draw_rect(Rect2(lc.x - 4.0, lc.y - 2.4, 8.0, 6.2), lcol, false, 1.3, true)
			draw_circle(lc + Vector2(0.0, 0.8), 1.0, lcol)
			draw_string(font, Vector2(badge_r.position.x + 22.0, badge_r.position.y + 14.0), "SẮP CÓ", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, lcol)

		# Text block strictly bounded clear of right badge
		var text_x: float = 32.0
		var text_max_w: float = maxf(badge_r.position.x - text_x - 8.0, 60.0)
		var meta_line: String = "%s  •  %s" % [code_text, date_text]
		var meta_col: Color = Color(0.98, 0.78, 0.24, 1.0) if is_selected_row else (Color(0.92, 0.48, 0.14, 0.90) if is_playable_row else Color(0.64, 0.67, 0.64, 0.78))
		draw_string(font, Vector2(text_x, 20.0), _truncate(font, meta_line, 11, text_max_w), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, meta_col)

		var ttl_col: Color = Color(0.96, 0.94, 0.89, 1.0) if (is_selected_row or is_playable_row) else Color(0.78, 0.80, 0.76, 0.84)
		draw_string(font, Vector2(text_x, 40.0), _truncate(font, title_text, 13, text_max_w), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ttl_col)


var _selected_phase_id: String = "phase_1"
var _selected_milestone_id: String = "m00_prologue"
var _selected_chapter_id: String = GameConstants.SANDBOX_CHAPTER_ID

var _margin_root: MarginContainer = null
var _top_bar: HBoxContainer = null
var _util_row: HBoxContainer = null
var _lbl_game_title: Label = null
var _lbl_sub: Label = null

var _mid_row: HBoxContainer = null
var _milestones_panel: PanelContainer = null
var _lbl_phase_header: Label = null
var _lbl_phase_counter: Label = null
var _lbl_phase_theme: Label = null
var _milestone_list_vbox: VBoxContainer = null
var _milestone_rows: Array[MilestoneRowButton] = []

var _spotlight_panel: PanelContainer = null
var _lbl_date_badge: Label = null
var _lbl_location: Label = null
var _lbl_rank_badge: Label = null
var _lbl_chapter_title: Label = null
var _lbl_roster: Label = null
var _lbl_synopsis: Label = null
var _lbl_lock_notice: Label = null

var _btn_primary_akm: Button = null
var _btn_primary_rpd: Button = null
var _btn_sec_b41: Button = null
var _btn_sec_m79: Button = null
var _btn_deploy: Button = null
var _btn_sandbox: Button = null
var _btn_resource_manager: Button = null
var _resource_badge_dot: UpdateBadgeDot = null
var _btn_hud_editor: Button = null
var _btn_settings: Button = null

var _phase_cards: Dictionary = {} # phase_id -> PhaseTimelineCard
var _dlc_signal_entries: Array[Dictionary] = []
var _last_resource_manager_press_ms: int = -10000
var _cached_eb: Node = null
var _cached_catalog: Node = null
var _cached_state: Node = null
var _cached_audio: Node = null
var _cached_dlc: Node = null


func _ready() -> void:
	name = "MainMenuScene"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	_sync_initial_selection()
	_build_ui()
	_apply_safe_margins()
	resized.connect(_apply_safe_margins)
	_connect_dlc_signals()
	refresh_campaign_cards()
	refresh_dlc_badge()


func _exit_tree() -> void:
	_disconnect_dlc_signals()
	if is_connected("resized", _apply_safe_margins):
		disconnect("resized", _apply_safe_margins)
	_milestone_rows.clear()
	_phase_cards.clear()
	_cached_eb = null
	_cached_catalog = null
	_cached_state = null
	_cached_audio = null
	_cached_dlc = null


func _input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION:
		return


# ==============================================================================
# PUBLIC API (BACKWARD COMPATIBLE + 5-PHASE STORY CAMPAIGN HUB)
# ==============================================================================

func get_phase_count() -> int:
	return STORY_PHASES.size()


func get_total_milestone_count() -> int:
	var total: int = 0
	for ph in STORY_PHASES:
		var ms_v: Variant = ph.get("milestones", [])
		if ms_v is Array:
			total += (ms_v as Array).size()
	return total


func get_selected_phase_id() -> String:
	return _selected_phase_id


func select_phase(phase_id: String) -> void:
	var ph: Dictionary = _find_phase(phase_id)
	if ph.is_empty():
		return
	_selected_phase_id = str(ph.get("id", "phase_1"))
	var ms_list: Array[Dictionary] = get_milestones_for_phase(_selected_phase_id)
	if not ms_list.is_empty():
		var first_m: Dictionary = ms_list[0]
		_selected_milestone_id = str(first_m.get("id", "m00_prologue"))
		_selected_chapter_id = str(first_m.get("chapter_id", GameConstants.SANDBOX_CHAPTER_ID))
	refresh_campaign_cards()


func get_selected_milestone_id() -> String:
	return _selected_milestone_id


func select_milestone(milestone_id: String) -> void:
	var found: Dictionary = _find_milestone_with_phase(milestone_id)
	if found.is_empty():
		return
	var ph: Dictionary = found["phase"] as Dictionary
	var ms: Dictionary = found["milestone"] as Dictionary
	_selected_phase_id = str(ph.get("id", "phase_1"))
	_selected_milestone_id = str(ms.get("id", "m00_prologue"))
	_selected_chapter_id = str(ms.get("chapter_id", GameConstants.SANDBOX_CHAPTER_ID))
	var cs: Node = _state()
	if cs != null and "current_chapter_id" in cs and bool(ms.get("playable", false)):
		cs.set("current_chapter_id", _selected_chapter_id)
	refresh_campaign_cards()


func get_milestones_for_phase(phase_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ph: Dictionary = _find_phase(phase_id)
	if ph.is_empty():
		return out
	var ms_v: Variant = ph.get("milestones", [])
	if ms_v is Array:
		for item in (ms_v as Array):
			if item is Dictionary:
				out.append((item as Dictionary).duplicate(true))
	return out


func is_selected_milestone_playable() -> bool:
	var ms: Dictionary = _get_selected_milestone()
	return bool(ms.get("playable", false))


func get_selected_chapter_id() -> String:
	return _selected_chapter_id


func select_chapter(chapter_id: String) -> void:
	var clean_id: String = chapter_id.strip_edges()
	if clean_id.is_empty():
		return
	for ph in STORY_PHASES:
		var ms_v: Variant = ph.get("milestones", [])
		if not (ms_v is Array):
			continue
		for m_v in (ms_v as Array):
			if not (m_v is Dictionary):
				continue
			var ms: Dictionary = m_v as Dictionary
			if str(ms.get("chapter_id", "")) == clean_id:
				_selected_phase_id = str(ph.get("id", "phase_1"))
				_selected_milestone_id = str(ms.get("id", "m00_prologue"))
				_selected_chapter_id = clean_id
				var cs: Node = _state()
				if cs != null and "current_chapter_id" in cs and bool(ms.get("playable", false)):
					cs.set("current_chapter_id", clean_id)
				refresh_campaign_cards()
				return


func refresh_campaign_cards() -> void:
	var cs: Node = _state()
	var completed: Dictionary = {}
	var prim_w: String = GameConstants.WEAPON_AKM
	var sec_w: String = GameConstants.WEAPON_B41

	if cs != null:
		var cc_v: Variant = cs.get("completed_chapters")
		if cc_v is Dictionary:
			completed = cc_v as Dictionary
		var pv: Variant = cs.get("selected_primary_weapon")
		if pv != null and not str(pv).is_empty():
			prim_w = str(pv)
		var sv: Variant = cs.get("selected_secondary_weapon")
		if sv != null and not str(sv).is_empty():
			sec_w = str(sv)

	# 1. Update bottom 5-Phase Timeline Cards
	for ph in STORY_PHASES:
		var pid: String = str(ph.get("id", ""))
		if not _phase_cards.has(pid):
			continue
		var pcard: PhaseTimelineCard = _phase_cards[pid] as PhaseTimelineCard
		if not is_instance_valid(pcard):
			continue
		var p_playable: int = 0
		var p_total: int = 0
		var ms_v: Variant = ph.get("milestones", [])
		if ms_v is Array:
			p_total = (ms_v as Array).size()
			for item in (ms_v as Array):
				if item is Dictionary and bool((item as Dictionary).get("playable", false)):
					p_playable += 1
		pcard.playable_count = p_playable
		pcard.total_count = p_total
		pcard.is_selected_phase = (pid == _selected_phase_id)
		pcard.queue_redraw()

	# 2. Update Left Phase Milestones Panel (pooled 5 row buttons, zero runtime allocations)
	var cur_phase: Dictionary = _find_phase(_selected_phase_id)
	if cur_phase.is_empty():
		cur_phase = STORY_PHASES[0]
		_selected_phase_id = str(cur_phase.get("id", "phase_1"))

	var cur_ms_list: Array[Dictionary] = get_milestones_for_phase(_selected_phase_id)
	var playable_in_phase: int = 0
	for ms_item in cur_ms_list:
		if bool(ms_item.get("playable", false)):
			playable_in_phase += 1

	if is_instance_valid(_lbl_phase_header):
		_lbl_phase_header.text = str(cur_phase.get("header", ""))
	if is_instance_valid(_lbl_phase_counter):
		if playable_in_phase > 0:
			_lbl_phase_counter.text = "%d/%d KHẢ DỤNG" % [playable_in_phase, cur_ms_list.size()]
			_lbl_phase_counter.add_theme_color_override("font_color", COL_EMERALD)
		else:
			_lbl_phase_counter.text = "SẮP RA MẮT"
			_lbl_phase_counter.add_theme_color_override("font_color", COL_TEXT_MUTED)
	if is_instance_valid(_lbl_phase_theme):
		_lbl_phase_theme.text = str(cur_phase.get("theme", ""))

	for i in range(_milestone_rows.size()):
		var row_btn: MilestoneRowButton = _milestone_rows[i]
		if not is_instance_valid(row_btn):
			continue
		if i < cur_ms_list.size():
			var ms: Dictionary = cur_ms_list[i]
			var mid: String = str(ms.get("id", ""))
			var cid: String = str(ms.get("chapter_id", ""))
			var is_pro: bool = bool(ms.get("is_prologue", false))
			var is_playable_ms: bool = bool(ms.get("playable", false))
			var rank_str: String = ""
			if not is_pro and is_playable_ms and not cid.is_empty() and completed.has(cid) and completed[cid] is Dictionary:
				rank_str = str((completed[cid] as Dictionary).get("rank", ""))
			row_btn.visible = true
			row_btn.milestone_id = mid
			row_btn.code_text = str(ms.get("code", ""))
			row_btn.date_text = str(ms.get("date", ""))
			row_btn.title_text = str(ms.get("short_title", ms.get("title", "")))
			row_btn.is_playable_row = is_playable_ms
			row_btn.is_selected_row = (mid == _selected_milestone_id)
			row_btn.rank_text = rank_str
			row_btn.row_index = i
			row_btn.total_rows = cur_ms_list.size()
			row_btn.queue_redraw()
		else:
			row_btn.visible = false
			row_btn.milestone_id = ""

	# 3. Update Center-Left Spotlight Dossier & Loadout
	_refresh_spotlight_card(cur_phase, completed)
	_refresh_loadout_buttons(prim_w, sec_w)
	refresh_dlc_badge()


# ==============================================================================
# UI TREE CONSTRUCTION
# ==============================================================================

func _build_ui() -> void:
	# 1. Full-bleed Key Art Banner
	var bg_tex: TextureRect = TextureRect.new()
	bg_tex.name = "KeyArtBackground"
	bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(KEY_ART_PATH):
		bg_tex.texture = load(KEY_ART_PATH) as Texture2D
	add_child(bg_tex)

	# 2. Cinematic Battlefield Gradient Scrim
	var scrim: BackdropScrim = BackdropScrim.new()
	scrim.name = "CinematicScrim"
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)

	# 3. Safe-Area Responsive Layout Container
	_margin_root = MarginContainer.new()
	_margin_root.name = "SafeAreaRoot"
	_margin_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_margin_root)

	var main_vbox: VBoxContainer = VBoxContainer.new()
	main_vbox.name = "MainVBox"
	main_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_theme_constant_override("separation", 10)
	_margin_root.add_child(main_vbox)

	# --- 1. TOP HEADER ROW (3 UTILITY BUTTONS ONLY) ---
	_top_bar = HBoxContainer.new()
	_top_bar.add_theme_constant_override("separation", 12)
	main_vbox.add_child(_top_bar)

	var title_box: HBoxContainer = HBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 12)
	_top_bar.add_child(title_box)

	var accent_bar: ColorRect = ColorRect.new()
	accent_bar.custom_minimum_size = Vector2(5.0, 52.0)
	accent_bar.color = COL_AMBER
	title_box.add_child(accent_bar)

	var title_stack: VBoxContainer = VBoxContainer.new()
	title_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_stack.add_theme_constant_override("separation", 2)
	title_box.add_child(title_stack)

	_lbl_game_title = Label.new()
	_lbl_game_title.text = "CHIẾN TRƯỜNG TÂY NAM 77–79"
	_lbl_game_title.clip_text = true
	_lbl_game_title.add_theme_font_size_override("font_size", 26)
	_lbl_game_title.add_theme_color_override("font_color", COL_TEXT)
	title_stack.add_child(_lbl_game_title)

	_lbl_sub = Label.new()
	_lbl_sub.text = "TIỂU ĐỘI XUNG KÍCH  |  CHIẾN DỊCH CỐT TRUYỆN 1975–1989"
	_lbl_sub.clip_text = true
	_lbl_sub.add_theme_font_size_override("font_size", 12)
	_lbl_sub.add_theme_color_override("font_color", COL_AMBER)
	title_stack.add_child(_lbl_sub)

	_util_row = HBoxContainer.new()
	_util_row.alignment = BoxContainer.ALIGNMENT_END
	_util_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_util_row.add_theme_constant_override("separation", 8)
	_top_bar.add_child(_util_row)

	_btn_resource_manager = _create_icon_button("download", "QUẢN LÝ TÀI NGUYÊN", Vector2(182.0, 38.0))
	_btn_resource_manager.name = "BtnMainMenuResourceManager"
	_btn_resource_manager.pressed.connect(_on_resource_manager_pressed)
	_util_row.add_child(_btn_resource_manager)

	_resource_badge_dot = UpdateBadgeDot.new()
	_resource_badge_dot.name = "ResourceUpdateBadgeDot"
	_resource_badge_dot.anchor_left = 1.0
	_resource_badge_dot.anchor_right = 1.0
	_resource_badge_dot.anchor_top = 0.0
	_resource_badge_dot.anchor_bottom = 0.0
	_resource_badge_dot.offset_left = -13.0
	_resource_badge_dot.offset_right = -1.0
	_resource_badge_dot.offset_top = 1.0
	_resource_badge_dot.offset_bottom = 13.0
	_resource_badge_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btn_resource_manager.add_child(_resource_badge_dot)

	_btn_hud_editor = _create_icon_button("layout", "TÙY CHỈNH HUD", Vector2(142.0, 38.0))
	_btn_hud_editor.name = "BtnMainMenuHUDEditor"
	_btn_hud_editor.pressed.connect(_on_hud_editor_pressed)
	_util_row.add_child(_btn_hud_editor)

	_btn_settings = _create_icon_button("settings", "CÀI ĐẶT", Vector2(110.0, 38.0))
	_btn_settings.pressed.connect(_on_settings_pressed)
	_util_row.add_child(_btn_settings)

	# --- 2. MIDDLE ROW: 2-COLUMN STORY CAMPAIGN WORKSPACE (LEAVES RIGHT OPEN FOR KEY ART) ---
	_mid_row = HBoxContainer.new()
	_mid_row.name = "StoryWorkspaceRow"
	_mid_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mid_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	_mid_row.add_theme_constant_override("separation", 14)
	main_vbox.add_child(_mid_row)

	# 2A. Left Column: PhaseMilestonesPanel (Chronological Milestones in Selected Phase)
	_milestones_panel = PanelContainer.new()
	_milestones_panel.name = "PhaseMilestonesPanel"
	_milestones_panel.custom_minimum_size = Vector2(390.0, 0.0)
	_milestones_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_milestones_panel.add_theme_stylebox_override("panel", _make_panel_style(COL_BG_DARK, COL_BORDER, 1, 3, COL_AMBER))
	_mid_row.add_child(_milestones_panel)

	var ms_pad: MarginContainer = MarginContainer.new()
	ms_pad.add_theme_constant_override("margin_left", 14)
	ms_pad.add_theme_constant_override("margin_right", 14)
	ms_pad.add_theme_constant_override("margin_top", 12)
	ms_pad.add_theme_constant_override("margin_bottom", 12)
	_milestones_panel.add_child(ms_pad)

	var ms_vbox: VBoxContainer = VBoxContainer.new()
	ms_vbox.add_theme_constant_override("separation", 7)
	ms_pad.add_child(ms_vbox)

	var ms_hdr_row: HBoxContainer = HBoxContainer.new()
	ms_hdr_row.add_theme_constant_override("separation", 8)
	ms_vbox.add_child(ms_hdr_row)

	_lbl_phase_header = Label.new()
	_lbl_phase_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_phase_header.clip_text = true
	_lbl_phase_header.add_theme_font_size_override("font_size", 12)
	_lbl_phase_header.add_theme_color_override("font_color", COL_GOLD)
	ms_hdr_row.add_child(_lbl_phase_header)

	_lbl_phase_counter = Label.new()
	_lbl_phase_counter.add_theme_font_size_override("font_size", 11)
	_lbl_phase_counter.add_theme_color_override("font_color", COL_EMERALD)
	ms_hdr_row.add_child(_lbl_phase_counter)

	_lbl_phase_theme = Label.new()
	_lbl_phase_theme.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_phase_theme.custom_minimum_size = Vector2(0.0, 28.0)
	_lbl_phase_theme.add_theme_font_size_override("font_size", 11)
	_lbl_phase_theme.add_theme_color_override("font_color", COL_TEXT_DIM)
	ms_vbox.add_child(_lbl_phase_theme)

	var ms_div: ColorRect = ColorRect.new()
	ms_div.custom_minimum_size = Vector2(0.0, 1.0)
	ms_div.color = Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.45)
	ms_vbox.add_child(ms_div)

	_milestone_list_vbox = VBoxContainer.new()
	_milestone_list_vbox.name = "MilestoneListVBox"
	_milestone_list_vbox.add_theme_constant_override("separation", 6)
	ms_vbox.add_child(_milestone_list_vbox)

	_milestone_rows.clear()
	for idx in range(MAX_MILESTONE_ROWS):
		var row_btn: MilestoneRowButton = MilestoneRowButton.new()
		row_btn.name = "MilestoneRow_%d" % idx
		row_btn.custom_minimum_size = Vector2(358.0, 52.0)
		row_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row_idx_captured: int = idx
		row_btn.pressed.connect(func() -> void: _on_milestone_row_pressed(row_idx_captured))
		_milestone_list_vbox.add_child(row_btn)
		_milestone_rows.append(row_btn)

	# 2B. Center-Left Column: Selected Milestone Spotlight Dossier Card
	_spotlight_panel = PanelContainer.new()
	_spotlight_panel.name = "SpotlightCard"
	_spotlight_panel.custom_minimum_size = Vector2(490.0, 0.0)
	_spotlight_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_spotlight_panel.add_theme_stylebox_override("panel", _make_panel_style(COL_BG_SLATE, COL_BORDER, 1, 4, COL_AMBER))
	_mid_row.add_child(_spotlight_panel)

	var card_pad: MarginContainer = MarginContainer.new()
	card_pad.add_theme_constant_override("margin_left", 18)
	card_pad.add_theme_constant_override("margin_right", 18)
	card_pad.add_theme_constant_override("margin_top", 14)
	card_pad.add_theme_constant_override("margin_bottom", 14)
	_spotlight_panel.add_child(card_pad)

	var card_v: VBoxContainer = VBoxContainer.new()
	card_v.add_theme_constant_override("separation", 8)
	card_pad.add_child(card_v)

	# Meta Row: Date Pill + Location + Status/Rank Badge
	var meta_row: HBoxContainer = HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 8)
	card_v.add_child(meta_row)

	var date_panel: PanelContainer = PanelContainer.new()
	date_panel.add_theme_stylebox_override("panel", _make_pill_style(Color(0.92, 0.48, 0.14, 0.24), COL_AMBER))
	meta_row.add_child(date_panel)

	_lbl_date_badge = Label.new()
	_lbl_date_badge.text = "05/1975 – 09/1977"
	_lbl_date_badge.add_theme_font_size_override("font_size", 11)
	_lbl_date_badge.add_theme_color_override("font_color", COL_GOLD)
	date_panel.add_child(_lbl_date_badge)

	_lbl_location = Label.new()
	_lbl_location.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_location.clip_text = true
	_lbl_location.add_theme_font_size_override("font_size", 11)
	_lbl_location.add_theme_color_override("font_color", COL_TEXT_DIM)
	meta_row.add_child(_lbl_location)

	_lbl_rank_badge = Label.new()
	_lbl_rank_badge.add_theme_font_size_override("font_size", 11)
	_lbl_rank_badge.add_theme_color_override("font_color", COL_EMERALD)
	meta_row.add_child(_lbl_rank_badge)

	# Milestone Title
	_lbl_chapter_title = Label.new()
	_lbl_chapter_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_chapter_title.add_theme_font_size_override("font_size", 20)
	_lbl_chapter_title.add_theme_color_override("font_color", COL_TEXT)
	card_v.add_child(_lbl_chapter_title)

	# Historical Squad Roster Line (accurate per phase)
	_lbl_roster = Label.new()
	_lbl_roster.clip_text = true
	_lbl_roster.add_theme_font_size_override("font_size", 11)
	_lbl_roster.add_theme_color_override("font_color", COL_GOLD)
	card_v.add_child(_lbl_roster)

	# Historical Synopsis
	_lbl_synopsis = Label.new()
	_lbl_synopsis.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_synopsis.custom_minimum_size = Vector2(0.0, 56.0)
	_lbl_synopsis.add_theme_font_size_override("font_size", 13)
	_lbl_synopsis.add_theme_color_override("font_color", Color(0.89, 0.90, 0.86, 0.95))
	card_v.add_child(_lbl_synopsis)

	# Thin divider
	var div: ColorRect = ColorRect.new()
	div.custom_minimum_size = Vector2(0.0, 1.0)
	div.color = COL_BORDER
	card_v.add_child(div)

	# Compact Loadout Quick Selector
	var loadout_grid: VBoxContainer = VBoxContainer.new()
	loadout_grid.add_theme_constant_override("separation", 6)
	card_v.add_child(loadout_grid)

	var prim_row: HBoxContainer = HBoxContainer.new()
	prim_row.add_theme_constant_override("separation", 8)
	loadout_grid.add_child(prim_row)

	var lbl_prim: Label = Label.new()
	lbl_prim.text = "VŨ KHÍ CHÍNH"
	lbl_prim.custom_minimum_size = Vector2(106.0, 0.0)
	lbl_prim.add_theme_font_size_override("font_size", 11)
	lbl_prim.add_theme_color_override("font_color", COL_TEXT_DIM)
	prim_row.add_child(lbl_prim)

	_btn_primary_akm = _create_icon_button("akm", "AKM 7.62mm", Vector2(162.0, 34.0))
	_btn_primary_akm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_primary_akm.pressed.connect(func() -> void: _select_primary_weapon(GameConstants.WEAPON_AKM))
	prim_row.add_child(_btn_primary_akm)

	_btn_primary_rpd = _create_icon_button("rpd", "RPD 7.62mm", Vector2(162.0, 34.0))
	_btn_primary_rpd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_primary_rpd.pressed.connect(func() -> void: _select_primary_weapon(GameConstants.WEAPON_RPD))
	prim_row.add_child(_btn_primary_rpd)

	var sec_row: HBoxContainer = HBoxContainer.new()
	sec_row.add_theme_constant_override("separation", 8)
	loadout_grid.add_child(sec_row)

	var lbl_sec: Label = Label.new()
	lbl_sec.text = "HỎA LỰC PHỤ"
	lbl_sec.custom_minimum_size = Vector2(106.0, 0.0)
	lbl_sec.add_theme_font_size_override("font_size", 11)
	lbl_sec.add_theme_color_override("font_color", COL_TEXT_DIM)
	sec_row.add_child(lbl_sec)

	_btn_sec_b41 = _create_icon_button("b41", "B41 (RPG-7)", Vector2(162.0, 34.0))
	_btn_sec_b41.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_sec_b41.pressed.connect(func() -> void: _select_secondary_weapon(GameConstants.WEAPON_B41))
	sec_row.add_child(_btn_sec_b41)

	_btn_sec_m79 = _create_icon_button("m79", "M79 40mm", Vector2(162.0, 34.0))
	_btn_sec_m79.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_sec_m79.pressed.connect(func() -> void: _select_secondary_weapon(GameConstants.WEAPON_M79))
	sec_row.add_child(_btn_sec_m79)

	# CTA Row: Primary Campaign Deploy + Compact Free Firing Range Button
	var cta_row: HBoxContainer = HBoxContainer.new()
	cta_row.add_theme_constant_override("separation", 10)
	card_v.add_child(cta_row)

	_btn_deploy = _create_styled_button("BẮT ĐẦU MỞ ĐẦU (1975–1977)", Vector2(240.0, 42.0), true)
	_btn_deploy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_deploy.pressed.connect(_on_deploy_pressed)
	cta_row.add_child(_btn_deploy)

	_btn_sandbox = _create_sandbox_button("THAO TRƯỜNG TỰ DO", Vector2(174.0, 42.0))
	_btn_sandbox.name = "BtnSandboxTraining"
	_btn_sandbox.pressed.connect(launch_sandbox)
	cta_row.add_child(_btn_sandbox)

	# Contextual Pack / Milestone Notice
	_lbl_lock_notice = Label.new()
	_lbl_lock_notice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_lock_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_lock_notice.add_theme_font_size_override("font_size", 11)
	_lbl_lock_notice.add_theme_color_override("font_color", COL_TEXT_DIM)
	card_v.add_child(_lbl_lock_notice)

	# --- 3. BOTTOM ROW: 5-PHASE STORY TIMELINE BAR (1975-1989) ---
	var timeline_wrap: VBoxContainer = VBoxContainer.new()
	timeline_wrap.add_theme_constant_override("separation", 5)
	main_vbox.add_child(timeline_wrap)

	var lbl_tl: Label = Label.new()
	lbl_tl.text = "CHIẾN DỊCH CỐT TRUYỆN 5 GIAI ĐOẠN (1975–1989)"
	lbl_tl.add_theme_font_size_override("font_size", 12)
	lbl_tl.add_theme_color_override("font_color", COL_AMBER)
	timeline_wrap.add_child(lbl_tl)

	var tl_rail: ColorRect = ColorRect.new()
	tl_rail.custom_minimum_size = Vector2(0.0, 2.0)
	tl_rail.color = Color(0.92, 0.48, 0.14, 0.48)
	timeline_wrap.add_child(tl_rail)

	var phase_row: HBoxContainer = HBoxContainer.new()
	phase_row.name = "PhaseTimelineRow"
	phase_row.add_theme_constant_override("separation", 10)
	timeline_wrap.add_child(phase_row)

	_phase_cards.clear()
	for ph in STORY_PHASES:
		var pid: String = str(ph.get("id", ""))
		var pcard: PhaseTimelineCard = PhaseTimelineCard.new()
		pcard.name = "PhaseCard_" + pid
		pcard.phase_id = pid
		pcard.code_text = str(ph.get("code", ""))
		pcard.title_text = str(ph.get("title", ""))
		pcard.range_text = str(ph.get("range_label", ""))
		pcard.custom_minimum_size = Vector2(0.0, 74.0)
		pcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pid_captured: String = pid
		pcard.pressed.connect(func() -> void: _on_phase_card_pressed(pid_captured))
		phase_row.add_child(pcard)
		_phase_cards[pid] = pcard


func _refresh_spotlight_card(phase_dict: Dictionary, completed: Dictionary) -> void:
	var ms: Dictionary = _get_selected_milestone()
	var mid: String = str(ms.get("id", "m00_prologue"))
	var code_str: String = str(ms.get("code", "MỞ ĐẦU"))
	var date_str: String = str(ms.get("date", ""))
	var loc_str: String = str(ms.get("location", ""))
	var title_str: String = str(ms.get("title", ""))
	var syn_str: String = str(ms.get("synopsis", ""))
	var roster_str: String = str(phase_dict.get("roster", "Tiểu đội 3: QUAN-31, HUNG-30, NAM-32, DUNG-33"))
	var is_playable: bool = bool(ms.get("playable", false))
	var is_prologue: bool = bool(ms.get("is_prologue", false))
	var cid: String = str(ms.get("chapter_id", ""))

	if is_instance_valid(_lbl_date_badge):
		_lbl_date_badge.text = date_str
	if is_instance_valid(_lbl_location):
		_lbl_location.text = loc_str
	if is_instance_valid(_lbl_chapter_title):
		_lbl_chapter_title.text = "%s — %s" % [code_str, title_str]
	if is_instance_valid(_lbl_roster):
		_lbl_roster.text = roster_str
	if is_instance_valid(_lbl_synopsis):
		_lbl_synopsis.text = syn_str

	if is_instance_valid(_lbl_rank_badge):
		if not is_prologue and is_playable and not cid.is_empty() and completed.has(cid) and completed[cid] is Dictionary:
			var rec: Dictionary = completed[cid] as Dictionary
			var r_str: String = str(rec.get("rank", "B"))
			var sc: int = int(rec.get("score", 0))
			_lbl_rank_badge.text = "HẠNG %s  (%d Đ)" % [r_str, sc]
			_lbl_rank_badge.add_theme_color_override("font_color", COL_GOLD if r_str == "S" else COL_EMERALD)
		elif is_playable:
			_lbl_rank_badge.text = "SẴN SÀNG"
			_lbl_rank_badge.add_theme_color_override("font_color", COL_EMERALD)
		else:
			_lbl_rank_badge.text = "SẮP RA MẮT"
			_lbl_rank_badge.add_theme_color_override("font_color", COL_TEXT_MUTED)

	if is_instance_valid(_btn_deploy):
		if mid == "m00_prologue" or is_prologue:
			_btn_deploy.disabled = false
			_btn_deploy.text = "BẮT ĐẦU MỞ ĐẦU (1975–1977)"
		elif mid == "m01_xa_mat" or is_playable:
			_btn_deploy.disabled = false
			_btn_deploy.text = "RA TRẬN — ĐÊM XA MÁT" if mid == "m01_xa_mat" else ("RA TRẬN — " + title_str)
		else:
			_btn_deploy.disabled = true
			_btn_deploy.text = "SẮP RA MẮT (GIAI ĐOẠN B)"

	if is_instance_valid(_lbl_lock_notice):
		if mid == "m00_prologue" or is_prologue:
			_lbl_lock_notice.text = "Hồi ức điện ảnh 1975–1977 & huấn luyện thực địa Tiểu đội 3 trước đêm cơ động Xa Mát."
			_lbl_lock_notice.add_theme_color_override("font_color", COL_TEXT_DIM)
		elif mid == "m01_xa_mat":
			if _is_ch01_pack_ready():
				_lbl_lock_notice.text = "Gói thực địa Đêm Xa Mát 1977 sẵn sàng (5 phân khu 20 phút, 6 mô hình 1977 & 6 tranh 2.5D)."
				_lbl_lock_notice.add_theme_color_override("font_color", COL_EMERALD)
			else:
				_lbl_lock_notice.text = "Chơi được ngay bản cơ bản; tải 'Chương 1: Đêm Xa Mát' trong Quản lý tài nguyên để mở đủ DEM & phim 2.5D."
				_lbl_lock_notice.add_theme_color_override("font_color", COL_AMBER)
		else:
			_lbl_lock_notice.text = "Cột mốc thuộc lộ trình cốt truyện 5 Giai đoạn (Stage B) — sẽ phát hành dạng gói .pck miễn phí."
			_lbl_lock_notice.add_theme_color_override("font_color", COL_TEXT_DIM)


func _refresh_loadout_buttons(prim_w: String, sec_w: String) -> void:
	_style_toggle_button(_btn_primary_akm, prim_w == GameConstants.WEAPON_AKM)
	_style_toggle_button(_btn_primary_rpd, prim_w == GameConstants.WEAPON_RPD)
	_style_toggle_button(_btn_sec_b41, sec_w == GameConstants.WEAPON_B41)
	_style_toggle_button(_btn_sec_m79, sec_w == GameConstants.WEAPON_M79)


# ==============================================================================
# INTERACTION CALLBACKS
# ==============================================================================

func _on_phase_card_pressed(phase_id: String) -> void:
	_play_ui_click()
	select_phase(phase_id)


func _on_milestone_row_pressed(row_idx: int) -> void:
	if row_idx < 0 or row_idx >= _milestone_rows.size():
		return
	var row_btn: MilestoneRowButton = _milestone_rows[row_idx]
	if not is_instance_valid(row_btn) or row_btn.milestone_id.is_empty():
		return
	_play_ui_click()
	select_milestone(row_btn.milestone_id)


func _select_primary_weapon(weapon_id: String) -> void:
	_play_ui_click()
	var cs: Node = _state()
	if cs != null:
		if "selected_primary_weapon" in cs:
			cs.set("selected_primary_weapon", weapon_id)
		if cs.has_method("save_progress"):
			cs.call("save_progress")
	refresh_campaign_cards()


func _select_secondary_weapon(weapon_id: String) -> void:
	_play_ui_click()
	var cs: Node = _state()
	if cs != null:
		if "selected_secondary_weapon" in cs:
			cs.set("selected_secondary_weapon", weapon_id)
		if cs.has_method("save_progress"):
			cs.call("save_progress")
	refresh_campaign_cards()


func _on_deploy_pressed() -> void:
	var ms: Dictionary = _get_selected_milestone()
	if not bool(ms.get("playable", false)):
		return
	if bool(ms.get("is_prologue", false)) or str(ms.get("id", "")) == "m00_prologue":
		launch_prologue()
		return
	var target_ch: String = str(ms.get("chapter_id", GameConstants.CHAPTER_IDS[0]))
	_play_ui_click()
	var eb: Node = _eb()
	if eb != null and eb.has_signal("prologue_mode_requested"):
		eb.emit_signal("prologue_mode_requested", false)
	var cs: Node = _state()
	if cs != null:
		if "current_chapter_id" in cs:
			cs.set("current_chapter_id", target_ch)
		if cs.has_method("save_progress"):
			cs.call("save_progress")
	deploy_chapter_requested.emit(target_ch)


func launch_sandbox() -> void:
	_play_ui_click()
	var eb: Node = _eb()
	if eb != null and eb.has_signal("prologue_mode_requested"):
		eb.emit_signal("prologue_mode_requested", false)
	var cs: Node = _state()
	if cs != null:
		if "current_chapter_id" in cs:
			cs.set("current_chapter_id", GameConstants.SANDBOX_CHAPTER_ID)
		if cs.has_method("save_progress"):
			cs.call("save_progress")
	deploy_chapter_requested.emit(GameConstants.SANDBOX_CHAPTER_ID)


func launch_prologue() -> void:
	_play_ui_click()
	var eb: Node = _eb()
	if eb != null and eb.has_signal("prologue_mode_requested"):
		eb.emit_signal("prologue_mode_requested", true)
	var cs: Node = _state()
	if cs != null:
		if "current_chapter_id" in cs:
			cs.set("current_chapter_id", GameConstants.SANDBOX_CHAPTER_ID)
		if cs.has_method("save_progress"):
			cs.call("save_progress")
	deploy_chapter_requested.emit(GameConstants.SANDBOX_CHAPTER_ID)


func get_sandbox_button() -> Button:
	return _btn_sandbox


func get_prologue_button() -> Button:
	for row_btn in _milestone_rows:
		if is_instance_valid(row_btn) and row_btn.milestone_id == "m00_prologue":
			return row_btn
	return _btn_deploy


func get_hud_editor_button() -> Button:
	return _btn_hud_editor


func get_resource_manager_button() -> Button:
	return _btn_resource_manager


func _on_resource_manager_pressed() -> void:
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_resource_manager_press_ms < 160:
		return
	_last_resource_manager_press_ms = now_ms
	_play_ui_click()
	var eb: Node = _eb()
	if eb != null and eb.has_signal("request_open_resource_manager"):
		eb.emit_signal("request_open_resource_manager", "", false)


func refresh_dlc_badge() -> void:
	_connect_dlc_signals()
	var has_updates: bool = _has_pending_dlc_updates()
	if is_instance_valid(_resource_badge_dot):
		_resource_badge_dot.set_active(has_updates)
	if is_instance_valid(_btn_resource_manager):
		var bd: Color = Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.72) if has_updates else COL_BORDER
		var bg: Color = Color(0.14, 0.11, 0.06, 0.90) if has_updates else COL_BG_SLATE
		_btn_resource_manager.add_theme_stylebox_override("normal", _make_panel_style(bg, bd, 1, 0, bd))
		var glyph: VectorGlyphView = _btn_resource_manager.find_child("IconGlyph", true, false) as VectorGlyphView
		if is_instance_valid(glyph):
			glyph.icon_color = COL_GOLD if has_updates else COL_TEXT
			glyph.queue_redraw()


func _is_ch01_pack_ready() -> bool:
	var dlc: Node = _dlc()
	if dlc == null:
		return false
	if dlc.has_method("is_chapter_pack_active") and bool(dlc.call("is_chapter_pack_active", "ch01_xa_mat_1977")):
		return true
	if dlc.has_method("is_pack_installed") and bool(dlc.call("is_pack_installed", GameConstants.DLC_PACK_CH01_XA_MAT)):
		return true
	return false


func _has_pending_dlc_updates() -> bool:
	var dlc: Node = _dlc()
	if dlc == null:
		return false
	if dlc.has_method("has_pending_updates"):
		return bool(dlc.call("has_pending_updates"))
	if dlc.has_method("get_all_packs") and dlc.has_method("get_pack_status"):
		var packs_v: Variant = dlc.call("get_all_packs")
		if packs_v is Array:
			for p_v in (packs_v as Array):
				if not (p_v is Dictionary):
					continue
				var pid: String = str((p_v as Dictionary).get("id", ""))
				if pid.is_empty():
					continue
				var st: int = int(dlc.call("get_pack_status", pid))
				if st == 7 or st == 8:
					return true
	return false


func _connect_dlc_signals() -> void:
	var eb: Node = _eb()
	var dlc: Node = _dlc()
	var targets: Array[Node] = []
	if eb != null:
		targets.append(eb)
	if dlc != null and dlc != eb:
		targets.append(dlc)
	for node in targets:
		_connect_dlc_signal_once(node, "dlc_manifest_updated", _on_dlc_manifest_updated)
		_connect_dlc_signal_once(node, "dlc_pack_installed", _on_dlc_pack_installed)
		_connect_dlc_signal_once(node, "dlc_pack_status_changed", _on_dlc_pack_status_changed)
		_connect_dlc_signal_once(node, "dlc_pack_deleted", _on_dlc_pack_deleted)


func _connect_dlc_signal_once(node: Node, sig_name: String, cb: Callable) -> void:
	if node == null or not is_instance_valid(node) or not node.has_signal(sig_name):
		return
	if node.is_connected(sig_name, cb):
		return
	node.connect(sig_name, cb)
	_dlc_signal_entries.append({"node": node, "signal": sig_name, "callable": cb})


func _disconnect_dlc_signals() -> void:
	for entry in _dlc_signal_entries:
		var node: Node = entry.get("node", null) as Node
		var sig_name: String = str(entry.get("signal", ""))
		var cb_v: Variant = entry.get("callable", null)
		if is_instance_valid(node) and not sig_name.is_empty() and cb_v is Callable:
			var cb: Callable = cb_v as Callable
			if node.is_connected(sig_name, cb):
				node.disconnect(sig_name, cb)
	_dlc_signal_entries.clear()


func _on_dlc_manifest_updated(_online_ok: bool) -> void:
	refresh_dlc_badge()


func _on_dlc_pack_installed(_pack_id: String) -> void:
	refresh_campaign_cards()


func _on_dlc_pack_status_changed(_pack_id: String, _status: int) -> void:
	refresh_dlc_badge()


func _on_dlc_pack_deleted(_pack_id: String, _freed_bytes: int) -> void:
	refresh_campaign_cards()


func _on_hud_editor_pressed() -> void:
	_play_ui_click()
	var eb: Node = _eb()
	if eb != null and eb.has_signal("request_open_hud_editor"):
		eb.emit_signal("request_open_hud_editor")


func _on_settings_pressed() -> void:
	_play_ui_click()
	open_settings_requested.emit()


# ==============================================================================
# STYLING, SAFE-AREA & RESPONSIVE HELPERS
# ==============================================================================

func _apply_safe_margins() -> void:
	if not is_instance_valid(_margin_root):
		return
	var vp: Vector2 = size
	if vp.x < 64.0 or vp.y < 64.0:
		vp = Vector2(1280.0, 720.0)

	var left_m: float = MIN_SAFE_PAD_X
	var right_m: float = MIN_SAFE_PAD_X
	var top_m: float = MIN_SAFE_PAD_Y
	var bot_m: float = MIN_SAFE_PAD_Y

	var win_sz: Vector2i = DisplayServer.window_get_size()
	var safe_r: Rect2i = DisplayServer.get_display_safe_area()
	if win_sz.x > 0 and win_sz.y > 0 and safe_r.size.x > 0 and safe_r.size.y > 0:
		var win_p: Vector2i = DisplayServer.window_get_position()
		var sx: float = vp.x / float(win_sz.x)
		var sy: float = vp.y / float(win_sz.y)
		left_m = clampf(maxf(MIN_SAFE_PAD_X, float(maxi(0, safe_r.position.x - win_p.x)) * sx + 14.0), MIN_SAFE_PAD_X, vp.x * 0.14)
		right_m = clampf(maxf(MIN_SAFE_PAD_X, float(maxi(0, (win_p.x + win_sz.x) - (safe_r.position.x + safe_r.size.x))) * sx + 14.0), MIN_SAFE_PAD_X, vp.x * 0.14)
		top_m = clampf(maxf(MIN_SAFE_PAD_Y, float(maxi(0, safe_r.position.y - win_p.y)) * sy + 8.0), MIN_SAFE_PAD_Y, vp.y * 0.12)
		bot_m = clampf(maxf(MIN_SAFE_PAD_Y, float(maxi(0, (win_p.y + win_sz.y) - (safe_r.position.y + safe_r.size.y))) * sy + 8.0), MIN_SAFE_PAD_Y, vp.y * 0.12)

	_margin_root.add_theme_constant_override("margin_left", int(round(left_m)))
	_margin_root.add_theme_constant_override("margin_right", int(round(right_m)))
	_margin_root.add_theme_constant_override("margin_top", int(round(top_m)))
	_margin_root.add_theme_constant_override("margin_bottom", int(round(bot_m)))
	_update_responsive_layout(vp.x - left_m - right_m)


func _update_responsive_layout(usable_w: float) -> void:
	var compact_bar: bool = usable_w < 1100.0
	if is_instance_valid(_top_bar):
		_top_bar.add_theme_constant_override("separation", 8 if compact_bar else 12)
	if is_instance_valid(_util_row):
		_util_row.add_theme_constant_override("separation", 6 if compact_bar else 8)
	if is_instance_valid(_lbl_game_title):
		_lbl_game_title.add_theme_font_size_override("font_size", 22 if compact_bar else 26)
	if is_instance_valid(_lbl_sub):
		_lbl_sub.add_theme_font_size_override("font_size", 10 if compact_bar else 12)
	var btn_fs: int = 11 if compact_bar else 12
	_resize_top_icon_button(_btn_resource_manager, 174.0 if compact_bar else 184.0, btn_fs)
	_resize_top_icon_button(_btn_hud_editor, 134.0 if compact_bar else 144.0, btn_fs)
	_resize_top_icon_button(_btn_settings, 98.0 if compact_bar else 110.0, btn_fs)

	# Middle 2-column workspace scaling so zero clipping occurs on narrow viewports
	var compact_mid: bool = usable_w < 960.0
	var left_w: float = clampf(usable_w * 0.41, 300.0, 390.0) if compact_mid else 390.0
	var right_w: float = clampf(usable_w * 0.55, 400.0, 490.0) if compact_mid else 490.0
	var row_w: float = maxf(left_w - 30.0, 268.0)

	if is_instance_valid(_mid_row):
		_mid_row.add_theme_constant_override("separation", 10 if compact_mid else 14)
	if is_instance_valid(_milestones_panel):
		_milestones_panel.custom_minimum_size = Vector2(left_w, 0.0)
	for rb in _milestone_rows:
		if is_instance_valid(rb):
			rb.custom_minimum_size = Vector2(row_w, 52.0)
	if is_instance_valid(_spotlight_panel):
		_spotlight_panel.custom_minimum_size = Vector2(right_w, 0.0)
	if is_instance_valid(_btn_sandbox):
		_btn_sandbox.custom_minimum_size = Vector2(148.0 if compact_mid else 174.0, 42.0)
	var load_w: float = 132.0 if compact_mid else 162.0
	for lbtn in [_btn_primary_akm, _btn_primary_rpd, _btn_sec_b41, _btn_sec_m79]:
		if is_instance_valid(lbtn):
			lbtn.custom_minimum_size = Vector2(load_w, 34.0)


func _resize_top_icon_button(btn: Button, width: float, font_size: int) -> void:
	if not is_instance_valid(btn):
		return
	btn.custom_minimum_size = Vector2(width, 38.0)
	var lbl: Label = btn.find_child("BtnLabel", true, false) as Label
	if is_instance_valid(lbl):
		lbl.add_theme_font_size_override("font_size", font_size)


func _create_styled_button(label_text: String, min_sz: Vector2, is_primary: bool) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.custom_minimum_size = min_sz
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 14 if is_primary else 13)

	if is_primary:
		btn.add_theme_stylebox_override("normal", _make_panel_style(COL_AMBER, COL_GOLD, 1, 0, COL_AMBER))
		btn.add_theme_stylebox_override("hover", _make_panel_style(COL_AMBER_HOT, COL_GOLD, 2, 0, COL_GOLD))
		btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.74, 0.36, 0.09, 1.0), COL_GOLD, 1, 0, COL_AMBER))
		btn.add_theme_stylebox_override("disabled", _make_panel_style(Color(0.16, 0.18, 0.17, 0.78), COL_BORDER, 1, 0, COL_BORDER))
		btn.add_theme_color_override("font_color", Color(0.05, 0.06, 0.05, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(0.04, 0.05, 0.04, 1.0))
		btn.add_theme_color_override("font_pressed_color", COL_TEXT)
		btn.add_theme_color_override("font_disabled_color", COL_TEXT_DIM)
	else:
		btn.add_theme_stylebox_override("normal", _make_panel_style(COL_BG_SLATE, COL_BORDER, 1, 0, COL_BORDER))
		btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.14, 0.17, 0.15, 0.92), COL_AMBER, 1, 0, COL_AMBER))
		btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.22, 0.15, 0.08, 0.94), COL_GOLD, 1, 0, COL_GOLD))
		btn.add_theme_stylebox_override("disabled", _make_panel_style(Color(0.06, 0.09, 0.07, 0.60), Color(0.24, 0.82, 0.48, 0.40), 1, 0, COL_EMERALD))
		btn.add_theme_color_override("font_color", COL_TEXT)
		btn.add_theme_color_override("font_hover_color", COL_GOLD)
		btn.add_theme_color_override("font_disabled_color", COL_EMERALD)
	return btn


func _create_sandbox_button(label_text: String, min_sz: Vector2) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.custom_minimum_size = min_sz
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.08, 0.20, 0.13, 0.92), COL_EMERALD, 1, 3, COL_EMERALD))
	btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.12, 0.30, 0.19, 0.96), COL_GOLD, 2, 3, COL_GOLD))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.06, 0.16, 0.10, 0.96), COL_EMERALD, 1, 3, COL_EMERALD))
	btn.add_theme_color_override("font_color", COL_TEXT)
	btn.add_theme_color_override("font_hover_color", COL_GOLD)
	btn.add_theme_color_override("font_pressed_color", COL_EMERALD)
	return btn


func _create_icon_button(icon_key: String, label_text: String, min_sz: Vector2) -> Button:
	var btn: Button = Button.new()
	btn.text = ""
	btn.custom_minimum_size = min_sz
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_stylebox_override("normal", _make_panel_style(COL_BG_SLATE, COL_BORDER, 1, 0, COL_BORDER))
	btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.14, 0.17, 0.15, 0.92), COL_AMBER, 1, 0, COL_AMBER))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.24, 0.16, 0.08, 0.95), COL_GOLD, 1, 0, COL_GOLD))

	var row: HBoxContainer = HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 7)
	btn.add_child(row)

	var glyph: VectorGlyphView = VectorGlyphView.new()
	glyph.name = "IconGlyph"
	glyph.icon_name = icon_key
	glyph.icon_color = COL_TEXT
	var is_compact_icon: bool = (icon_key == "settings" or icon_key == "layout" or icon_key == "download")
	glyph.custom_minimum_size = Vector2(18.0 if is_compact_icon else 26.0, 18.0 if is_compact_icon else 20.0)
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(glyph)

	var lbl: Label = Label.new()
	lbl.name = "BtnLabel"
	lbl.text = label_text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", COL_TEXT)
	row.add_child(lbl)
	return btn


func _style_toggle_button(btn: Button, is_active: bool) -> void:
	if not is_instance_valid(btn):
		return
	var bg: Color = Color(0.24, 0.15, 0.07, 0.92) if is_active else Color(0.06, 0.08, 0.07, 0.78)
	var bd: Color = COL_AMBER if is_active else COL_BORDER
	btn.add_theme_stylebox_override("normal", _make_panel_style(bg, bd, 2 if is_active else 1, 3 if is_active else 0, COL_AMBER))
	btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.28, 0.18, 0.09, 0.94), COL_GOLD, 2, 3 if is_active else 0, COL_GOLD))
	var glyph: VectorGlyphView = btn.find_child("IconGlyph", true, false) as VectorGlyphView
	if is_instance_valid(glyph):
		glyph.icon_color = COL_GOLD if is_active else COL_TEXT_DIM
		glyph.queue_redraw()
	var lbl: Label = btn.find_child("BtnLabel", true, false) as Label
	if is_instance_valid(lbl):
		lbl.add_theme_color_override("font_color", COL_TEXT if is_active else COL_TEXT_DIM)


func _make_panel_style(bg: Color, border: Color, bw: int, left_accent_w: int, left_col: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_top = bw
	sb.border_width_right = bw
	sb.border_width_bottom = bw
	sb.border_width_left = maxi(bw, left_accent_w)
	if left_accent_w > bw:
		sb.border_color = left_col
	sb.corner_radius_top_left = 2
	sb.corner_radius_top_right = 2
	sb.corner_radius_bottom_left = 2
	sb.corner_radius_bottom_right = 2
	return sb


func _make_pill_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0
	sb.corner_radius_top_left = 2
	sb.corner_radius_top_right = 2
	sb.corner_radius_bottom_left = 2
	sb.corner_radius_bottom_right = 2
	return sb


func _sync_initial_selection() -> void:
	_selected_phase_id = "phase_1"
	_selected_milestone_id = "m00_prologue"
	_selected_chapter_id = GameConstants.SANDBOX_CHAPTER_ID

	var cs: Node = _state()
	if cs == null:
		return
	var has_ch01_progress: bool = false
	var cc_v: Variant = cs.get("completed_chapters")
	if cc_v is Dictionary and (cc_v as Dictionary).has("ch01_xa_mat_1977"):
		has_ch01_progress = true
	var cp_v: Variant = cs.get("active_checkpoint")
	if cp_v is Dictionary and str((cp_v as Dictionary).get("chapter_id", "")) == "ch01_xa_mat_1977":
		has_ch01_progress = true

	if has_ch01_progress:
		_selected_phase_id = "phase_1"
		_selected_milestone_id = "m01_xa_mat"
		_selected_chapter_id = "ch01_xa_mat_1977"


func _find_phase(phase_id: String) -> Dictionary:
	var clean_id: String = phase_id.strip_edges()
	for ph in STORY_PHASES:
		if str(ph.get("id", "")) == clean_id:
			return ph
	return {}


func _find_milestone_with_phase(milestone_id: String) -> Dictionary:
	var clean_id: String = milestone_id.strip_edges()
	for ph in STORY_PHASES:
		var ms_v: Variant = ph.get("milestones", [])
		if not (ms_v is Array):
			continue
		for item in (ms_v as Array):
			if item is Dictionary and str((item as Dictionary).get("id", "")) == clean_id:
				return {"phase": ph, "milestone": item as Dictionary}
	return {}


func _get_selected_milestone() -> Dictionary:
	var found: Dictionary = _find_milestone_with_phase(_selected_milestone_id)
	if not found.is_empty():
		return found["milestone"] as Dictionary
	var ph0: Dictionary = STORY_PHASES[0]
	var ms_v: Variant = ph0.get("milestones", [])
	if ms_v is Array and not (ms_v as Array).is_empty():
		return (ms_v as Array)[0] as Dictionary
	return {}


func _eb() -> Node:
	if not is_instance_valid(_cached_eb) and is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_eb = tree.root.get_node_or_null("EventBus")
	return _cached_eb if is_instance_valid(_cached_eb) else null


func _dlc() -> Node:
	if not is_instance_valid(_cached_dlc) and is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_dlc = tree.root.get_node_or_null("DLCManager")
	return _cached_dlc if is_instance_valid(_cached_dlc) else null


func _catalog() -> Node:
	if not is_instance_valid(_cached_catalog) and is_inside_tree():
		_cached_catalog = get_node_or_null("/root/DataCatalog")
	return _cached_catalog


func _state() -> Node:
	if not is_instance_valid(_cached_state) and is_inside_tree():
		_cached_state = get_node_or_null("/root/CampaignState")
	return _cached_state


func _audio() -> Node:
	if not is_instance_valid(_cached_audio) and is_inside_tree():
		_cached_audio = get_node_or_null("/root/AudioManager")
	return _cached_audio


func _play_ui_click() -> void:
	var au: Node = _audio()
	if au != null and au.has_method("play_ui_click"):
		au.call("play_ui_click")
