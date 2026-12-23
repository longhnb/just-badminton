# gameplay_v2: điều khiển một lần bấm

Viết cho Long. Trạng thái: **đã chạy được trong game thật sau cờ, mặc định tắt; cảm giác điều khiển chưa được ai chơi thử.** Không có dòng nào dưới đây là "PASS cảm giác".

## Bật / tắt

| Cách | Bật | Tắt |
|---|---|---|
| Dòng lệnh | `godot --path . -- --v2` | `--v1` hoặc bỏ cờ |
| Biến môi trường | `GAMEPLAY_V2=1` | bỏ biến |
| Web | `index.html?v2=1` (chưa thử trên trình duyệt) | bỏ query |

Cờ không được lưu. Khi tắt, `tests/verify.gd` vẫn 102/102 và không có đường mã v2 nào chạy.

**v2.1 (23/12/2026):** thêm phím sáng, nhật ký CSV từng lần bấm, nhãn kết quả chế độ tập, sửa Q (chốt ở cạnh nhấn) và đồng bộ vợt với điểm chạm. Xem [v2/AUDIT-V2.1.md](v2/AUDIT-V2.1.md). Bảng "Chưa làm" bên dưới vẫn đúng, trừ dòng CSV nay có thêm cột.

Phím khi bật: trái hoặc `J` phông/nâng · phải hoặc `K` bỏ nhỏ/chặn · `E` tấn công · giữ `Q` khi bấm = cắt hoặc nửa lực · `Space` nhảy · `Shift` + hướng rướn một bước dài. Chỉ nhận cạnh nhấn: nhả chuột và giữ phím không làm gì. Chú thích phím và dòng gợi ý trong game đổi theo cờ; v2.1 chỉ thêm một cụm phím nhỏ trong suốt ở góc trái dưới (có thể ẩn).

## Bước 1: lỗi nằm ở đâu trong code thật (v1)

Log theo tick: [docs/v2/trace-v1.txt](v2/trace-v1.txt), tạo bằng `tests/v2/trace_v1.gd`. Cầu: nhảy đập từ (0; 2,88; -4,8) về (0; 0; +5,4), người đỡ đứng ở (0,3; 0; 4,14).

Đường đi: `game._input` (mouse-down) → `Command.swing_press` → `Athlete.step` bật `swing_charging` → mouse-up bật `swinging` → `Match._play` kiểm tra `in_reach` và "cầu đang tới gần" trong 0,2 s → `do_contact` → `Shots.select` chọn cú theo **lực giữ và WASD tại tick chạm** → `vel = res.v`.

Bằng chứng:

- **Hụt**: bấm tick 2, nhả tick 8, cửa sổ vung đóng ở tick 32, cầu chỉ vào tầm từ tick 35. Không có chạm, vợt vung không.
- **Đỡ được**: bấm tick 29, nhả tick 35, chạm tick 43.
- **Cùng một thao tác ra nhiều cú khác nhau.** Quét tick bấm 0–60 với tap 50 ms: trả được 43/61 mốc (cửa sổ không hẹp), nhưng cú ra là `block` 3, `net` 3, `drop` 23, `lift` 14 tùy mốc. Nguyên nhân: `incoming_fast` đo bằng tốc độ **tức thời** (>17 m/s). Cầu đập này giảm còn 16,3 m/s khi vào tầm (tick 35), nên nhánh "đỡ đập" gần như không bao giờ chạy và cú đỡ thành `lift` 23 m/s.
- Giữ chuột để tích lực thì hẹp hơn nhiều: chỉ 25/61 mốc trả được, toàn `lift`.

Kết luận có căn cứ: với kịch bản này lỗi chính của v1 là **cú đánh không đoán trước được**, không phải cửa sổ thời gian hẹp. Chưa đo trên các kịch bản khác và chưa có người chơi.

## Đã làm

Một pipeline duy nhất sau cờ: khi bật, vung giữ/nhả của `Athlete.step` và vòng chạm trong `Match._play` **không chạy**.

| Phần | File |
|---|---|
| Quy đổi mô hình tham chiếu sang game này (một chỗ duy nhất) | [src/v2/rig.gd](../src/v2/rig.gd) |
| Di chuyển hitter-local: phanh, split, rướn 19 tick, nhảy, bộ đệm nhảy | [src/v2/steps.gd](../src/v2/steps.gd), `Athlete.step_v2` |
| Giải vận tốc cho từng cú, cùng bộ tích phân với trận | [src/v2/solver.gd](../src/v2/solver.gd) |
| Tư thế chạm, chọn cú theo ý đồ, đích, phương án khi thiếu góc | [src/v2/stroke.gd](../src/v2/stroke.gd) |
| Một lệnh chờ mỗi người, dự báo chân và cầu, khóa trước 4 tick, chỉ đánh đúng tick đã hẹn | [src/v2/window.gd](../src/v2/window.gd) |
| Nối vào luật hiện có: giao cầu, id mỗi pha cầu, ghi log | `Match._v2_*` trong [src/match_sim.gd](../src/match_sim.gd) |
| AI nói cùng `Command`: một ý đồ mỗi pha, khóa kế hoạch khi đã nhảy | `AI._think_v2` |
| Aim chỉ đổi khi chuột thật sự di chuyển (camera trôi không kéo đích) | [src/game.gd](../src/game.gd) |
| CSV mỗi lần bấm | [src/v2/telemetry.gd](../src/v2/telemetry.gd), ghi `user://gameplay_v2_log.csv`, chỉ lưu máy |

Quy đổi cho nhân vật chibi hiện có (art giữ nguyên): vai cao 0,95 m, tầm với tính để **tái tạo đúng bảng rướn của tài liệu** (đi bộ từ 3,0 m hụt; rướn chạm tick 12 ở cao 0,57 m; rướn từ 3,4 m hụt). Tầm tối đa 1,18 m (+0,125 nghiêng người) ngắn hơn v1 (1,5 m). Độ sâu cú đánh nhân với K = 1,2 của sân. Hệ số cản 0,12 và sân K = 1,2 của game được giữ.

Khi bật v2 **không còn**: tích lực, BAM, thể lực, nhào người (dive), dừng hình khi đập mạnh. Lý do hitstop: nó nuốt các lần bấm trong 50 ms.

## Số đo

Chạy lại: `tests/v2/accept.gd`, `tests/v2/sim.gd`, `tests/v2/compare.gd`.

| Phép thử | Kết quả |
|---|---|
| Rướn cứu, cầu cao 1,01 m cách lưới 0,75 m | 3,0 m: đi bộ hụt, rướn chạm tick 12 (ra `net`); 3,2 m: rướn tick 16; 3,4 m: rướn hụt. Tài liệu: 3,0 m tick 12, 3,4 m hụt |
| Đỡ nhảy đập, bấm ở từng tick 0–60 | Chế độ thường **35/61** (tick 12–46). Có hỗ trợ **47/61** (tick 0–46). Cú ra luôn là `block` khi bấm phải. Tài liệu: thường 9–47. Lệch ngang 2,55 m vẫn hụt |
| Lưới giải 810 tổ hợp (vị trí × độ cao × ý đồ × hướng) | tất cả qua lưới và hạ cánh hợp lệ, sai lệch so với đích đã giải ≤ 0,0002 m. Sai số nhỏ vì giải và kiểm bằng cùng mô hình |
| `sim.gd` qua Match thật | 25/25: một pha một cú dù bấm 20 lần liên tiếp, lệnh bấm trước lúc đối thủ giao không sống sang pha sau, 3 kiểu giao hợp lệ từ cả hai bên, cùng đầu vào cho cùng trận, mọi hụt đều có lý do |
| Hồi quy v1 | `tests/verify.gd` 102/102 |

Trước/sau cho cùng cầu đập ([docs/v2/compare-smash-defence.csv](v2/compare-smash-defence.csv)):

| | trả được | cú ra |
|---|---|---|
| v1 tap | 43/61 | block 3, net 3, drop 23, lift 14 |
| v1 giữ 0,25 s | 25/61 | lift 25 |
| v2 chuột trái | 47/61 | lift 47 |
| v2 chuột phải | 47/61 | block 47 |

## Chưa làm hoặc chưa kiểm chứng

- **Chưa ai chơi thử.** Tốc độ chạy (5,8 m/s tiến, 4,55 lùi) gần bằng tốc độ SPRINT cũ (5,9) và áp dụng liên tục; bạn từng nói v1 quá nhanh. Các núm chỉnh nằm ở `src/v2/rig.gd`.
- **Độ khó AI chưa chỉnh cho v2.** Người chơi "novice" (bot, không phải người) ăn easy 33:0, medium 13:33, hard 0:33. Cần chỉnh bằng người thật.
- **Rig/IK, hoạt ảnh rướn, ve, choàng đầu:** chưa làm. Nhân vật vẫn dùng hoạt ảnh v1; rướn hiện chỉ là bước chạy nhanh, chưa có tư thế riêng. Chưa đo sai số tâm dây trên rig thật.
- **Quay 1× và 0,25×, clip chơi tự do bằng người thật:** chưa có. Chỉ có một ảnh chụp giao diện v2 ở chế độ demo (AI đấu AI).
- **Web, hai máy, đánh đôi, chuột phải trong canvas, alt-tab, 30/60/120 FPS:** chưa thử. Export web biên dịch được; chưa mở trong trình duyệt. Không có mạng, rollback hay phân xử hai người cùng chạm (game chưa có đánh đôi, `court.gd` của gói mẫu không dùng).
- Cú cắt (`Q` + phải) và nửa lực (`Q` + `E`) có trong bộ giải nhưng chưa có hoạt ảnh riêng. Đã bỏ cú `slice` cong ngang của v1 theo tài liệu.
- Cửa sổ 0,2 s / 0,325 s, ngưỡng 0,115 m là số của tài liệu, chưa chỉnh theo cảm giác.
