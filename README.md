# Chiến Trường Tây Nam 77–79: Tiểu Đội Xung Kích

Game bắn súng góc nhìn thứ nhất chiến dịch tiểu đội (**AAA Mobile FPS Campaign**) lấy cảm hứng từ **Battlefield 6**, xây dựng bằng **Godot 4.7.2 (Forward Mobile — Vulkan / iOS Metal 60 FPS)** và **Blender 5.3.0 PBR**.

## Tổng Quan Chiến Dịch Lịch Sử (1977–1979)
Người chơi nhập vai **Hạ sĩ Trần Minh Quân (`QUÂN-31`)**, chiến đấu sát cánh cùng **Tiểu đội 3 ("Bão Lửa")** gồm **HÙNG-30** (AKM + Khói), **NAM-32** (Trung liên RPD + Tiếp đạn) và **DŨNG-33** (Chống tăng B41 + Quân y) qua 5 chương chiến dịch:

1. **Chương 1 — Đêm Xa Mát (`24/09/1977`, Tân Biên, Tây Ninh):** Phòng thủ chốt biên phòng trong đêm mưa dưới ánh pháo sáng dù, gọi pháo cối 82mm và đánh sập tháp canh địch.
2. **Chương 2 — Lửa Rừng Lò Gò (`19/12/1977`, Rừng Khộp Lò Gò, Tây Ninh):** Phản kích cùng Sư đoàn 302, tác chiến rừng khộp, Kéo & Cứu đồng đội và dùng B41 phá cụm lô-cốt gỗ đất.
3. **Chương 3 — Bình Minh Ba Chúc (`28/04/1978`, Tri Tôn, An Giang):** Cận chiến đô thị quanh cổng chùa & hẻm tường gạch, phá tường mở lối tạt sườn ổ đại liên DShK 12.7mm và diệt trận địa cối 82mm.
4. **Chương 4 — Phòng Tuyến Bến Sỏi (`23/12/1978`, Sông Vàm Cỏ Đông, Tây Ninh):** Hiệp đồng binh chủng cùng xe tăng **T-54** và thiết giáp **M113** bảo vệ đầu cầu phao sông Vàm Cỏ Đông, hạ thiết giáp địch và vượt sông phản công.
5. **Chương 5 — Thần Tốc Phnôm Pênh (`07/01/1979`, Cửa Ngõ Thủ Đô, Campuchia):** Đoàn tăng thiết giáp thọc sâu giải phóng đại lộ cửa ngõ thủ đô và bắn pháo hiệu Chiến Thắng.

## Tính Năng Cốt Lõi
- **Kinesthetic FPS Gunplay:** Chạy xung kích, Trượt chiến thuật (`Slide`), Vượt rào (`Vault`), Tựa súng lên bao cát (`Cover Mount`, giảm 55% độ giật), Ngắm đầu ruồi 3D thật (`ADS`), 5 vũ khí dựng 3D PBR bằng Blender (`AKM`, `RPD`, `B41 RPG-7`, `M79`, `K54`).
- **Tactical Destruction:** Phá hủy bao cát, tường gạch mở lối đi 2.2m, lô-cốt gỗ, tháp canh gỗ đổ sập 82 độ và thùng nhiên liệu nổ dây chuyền.
- **Battlefield 6 Squad AI & Drag-and-Revive:** Vòng lệnh Tiểu đội 5 hướng (`Tiến công`, `Áp chế`, `Phá hủy B41`, `Khói yểm trợ`, `Giữ vị trí`), màn khói che tầm nhìn vật lý (`LAYER_SMOKE_OCCLUDER`), kéo đồng đội bị thương về sau vật chắn để băng bó hồi sinh.
- **Ống Nhòm Gọi Pháo Cối 82mm & Hiệp Đồng Thiết Giáp:** Khóa tọa độ qua ống nhòm gọi loạt 5 quả cối 82mm; xe tăng T-54 & M113 xoay tháp pháo độc lập yểm trợ.
- **Tối Ưu iPhone 60 FPS Native Metal:** Đỉnh chỉ **244 draw calls** (< 400 budget) nhờ `MultiMeshInstance3D`, 2-pass Canvas triangle-array batching (`TouchControlsOverlay` chỉ 4 draw calls), 0-Emoji 100%, hỗ trợ Safe-Area `19.5:9`.

## Điều Khiển
- **iPhone / Mobile:** Cần ảo trái (đẩy viền ngoài để Xung kích), vuốt nửa phải xoay tâm (có Aim Assist), giữ nút Bắn phải hỗ trợ vừa bắn vừa ngắm (`Drag-to-Fire`), cụm nút ADS / Nạp đạn / Trượt / Vượt rào / Lựu đạn / Khói / Pháo cối / Vòng lệnh Tiểu đội `Q`.
- **PC (Chuột & Phím):** `WASD` Di chuyển, `Shift` Chạy, `C` Ngồi/Trượt, `Space` Nhảy/Vượt rào, `Chuột Trái` Bắn, `Chuột Phải` ADS, `R` Nạp đạn, `1-3` Đổi súng, `G` Lựu đạn F1, `T` Lựu đạn khói, `Q` Vòng lệnh Tiểu đội, `F` Kéo & Cứu, `B` Ống nhòm Pháo cối, `Esc` Tạm dừng/Cài đặt.

## Chạy Kiểm Thử & Phát Hành SideStore iOS `.ipa`
```powershell
# Static Audit & 0-Emoji Gate
python tools/ci/static_audit.py --require-assets

# 4/4 Headless CI Suites & Live Vulkan Draw-Call Audit
.\tools\ci\run_godot_guarded.ps1 -ProjectPath . -GodotArgs @("--headless","--audio-driver","Dummy","--script","res://tests/audit/test_wave1_core_fps.gd")
.\tools\ci\run_godot_guarded.ps1 -ProjectPath . -GodotArgs @("--headless","--audio-driver","Dummy","--script","res://tests/audit/test_wave2_squad_destruction.gd")
.\tools\ci\run_godot_guarded.ps1 -ProjectPath . -GodotArgs @("--headless","--audio-driver","Dummy","--script","res://tests/audit/test_wave3_campaign_levels.gd")
.\tools\ci\run_godot_guarded.ps1 -ProjectPath . -GodotArgs @("--audio-driver","Dummy","--script","res://tests/audit/test_wave4_aaa_full_vulkan.gd")
```

Để kích hoạt GitHub Actions tự build `.ipa` và cập nhật SideStore `apps.json`:
```powershell
git remote add origin https://github.com/Nguyen-Thong-Dev/ChienTruongTayNam77.git
git push -u origin main --tags
```
Sau khi Actions chạy xong, thêm nguồn SideStore:
`https://cdn.jsdelivr.net/gh/Nguyen-Thong-Dev/ChienTruongTayNam77@main/apps.json`
