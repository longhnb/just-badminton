> **Lưu trữ (tách khỏi `docs/JV-ANALYSIS.md` ngày 25/12/2026).** Mục 3, 5, 7 nguyên văn: ghi chép của các đợt đầu. Điều khiển, file và số ở đây không còn đúng.

## 3. Bản đồ chuyển đổi

> Ghi chép cũ: bảng của bản đầu (giữ để tích lực, stamina, cầu cong). Điều khiển hiện tại xem [README](../../README.md).

| Bóng chuyền | Cầu lông (repo này) |
|---|---|
| Chuột chọn điểm rơi | Giữ nguyên: vòng hồng trên sân đối phương; xanh/đỏ khi giao (ô hợp lệ hay không) |
| Giữ LMB tích lực → thả | Giữ nguyên. Tích lực = **cú bay nhanh/phẳng hơn** (clear thấp hơn, đập nhanh hơn). Tap nhanh = bỏ nhỏ / gài lưới |
| Đập (nhảy + thả ở đỉnh) | **Smash**: phải đang ở trên không, cầu cao hơn 1.75 m, trước vai. Thả gần đỉnh nhảy → chất lượng cao |
| W lúc chạm = power | W = **drive/power smash**; S = **bỏ nhỏ** (hoặc gài lưới khi cầu thấp) |
| A/D lúc chạm = cú cong | A/D = **cầu cong** (lực ngang trong quỹ đạo; vòng ngắm KHÔNG bù – phải ngắm lệch ngược lại, đúng như JV) |
| Giao: click ném bóng, click đánh | Giữ nguyên. Tap = giao ngắn, giữ = giao cao sâu. Phải vào ô chéo, ra ngoài = lỗi giao |
| Dive RMB/Q | Giữ nguyên: lao người cứu cầu, cầu về lên cao, nằm 0.5 s, tốn stamina |
| Stamina + BAM jump | Giữ nguyên |
| 3 chạm | Không áp dụng (cầu lông 1 chạm/lượt, không đánh liên tiếp 2 lần) |
| Vật lý bóng parabol | **Cầu có lực cản bậc hai** (`flight.gd`): đập xong chậm dần rồi rơi gần thẳng đứng |

## 5. Kiểm chứng đã làm

> Ghi chép của bản đầu. Bộ test hiện tại xem [README](../../README.md#kiểm-thử).

`godot --headless --path . --script tests/verify.gd` → 55 kiểm tra (36 cho mô phỏng + 19 cho HUD/chỉ báo/cài đặt/camera/thống kê):
giao 2 click, giao sai ô = lỗi, tích lực nhảy + cửa sổ BAM + nhảy tap, stamina/sprint/dive, luật (lưới/ngoài/trong/deuce), độ chính xác cú đánh trên 81 vị trí×hướng, 4 trận AI vs AI (hard thắng easy cả hai chiều, cùng seed ra cùng kết quả), camera giữ cầu trong khung **0 frame mất trong 1461 frame rally**.

Chụp hình: `godot --path . --resolution 1280x720 --write-movie /tmp/x.avi --fixed-fps 60 -- --demo --level=hard --shots=2.4,3.5 --out=/tmp/shots` (cũng có `--pose=dive|bam|charge`). Dùng Movie Maker vì cửa sổ bị che thì macOS ngừng vẽ.

Bản web xuất thành công và nạp được menu trong Chrome headless (WebGL, shader viền OK).

## 7. Vòng 5 — chỉnh gameplay (tự đánh giá sau khi chơi thử)

> Ghi chép cũ: `shots.gd` không còn chọn cú, và các số dưới đây không còn đúng.

**Vấn đề người chơi báo:** chạy quá nhanh, sân nhỏ, Easy không ăn nổi 1 điểm, muốn đánh qua lưới phải rê chuột sang nửa sân đối phương, thiếu nhiều loại cú.

| Nguyên nhân gốc | Sửa |
|---|---|
| Điểm ngắm (chuột chiếu xuống sàn) dùng **nguyên văn** làm điểm rơi → chuột ở sân mình/ngoài sân = `OWN SIDE`/`OUT`/`NET` | `Shots.resolve_target`: chuột chỉ chọn **cạnh** và **độ sâu trong vùng tự nhiên của cú** (clear luôn sâu, drop luôn ngắn, smash theo chuột). Mọi cú luôn qua lưới và rơi trong sân đối phương (test 3072 cú, 0 lỗi). Giao cầu tự ép vào đúng ô chéo. Vòng ngắm hiện điểm **đã resolve** + tên cú |
| Sân so với nhân vật chibi quá nhỏ, chạy nhanh (4.3 / 7.0 m/s, gia tốc 46) | `src/court.gd` một nguồn hằng số, K = 1.2 (sân đơn 6.2 × 16.1 m); đi 3.7 / chạy 5.9 m/s, gia tốc 34/46; lực cản cầu 0.16 → 0.12 để clear vẫn tới cuối sân; camera lùi/cao hơn một chút |
| Điểm chạm tính theo khoảng cách tới **vai** → mọi cú đều rơi vào "cầu thấp" (lift) | Chạm tại điểm **đánh lý tưởng** (trước người, trên vai ~0.28 m) – cùng điểm dùng tính chất lượng |
| Thời gian chạm quá hẹp (0.15 s), chất lượng phạt nặng | Cửa sổ 0.2 s, tầm với 1.5 m, phạt mềm hơn, sai số đích bị chặn (không biến thành điểm tặng) |
| AI Easy gần như Medium, đánh góc biên, nhảy smash | Easy: phản ứng 0.55 s, chạy 68% tốc độ, không sprint/lao/nhảy, chỉ clear/lift (+12% bỏ nhỏ), sai số lớn. AI dùng đúng bộ chọn cú `Shots.select` như người chơi (chọn cú rồi tìm lực + phím cho ra cú đó) |

**Bảng cú đánh** (`src/shots.gd`, thuần hàm, có test): giao ngắn/cao · smash (đứng = ×0.88, nhảy = ×1.1) · half smash · slice (chém, cầu cong nhưng **vẫn rơi đúng điểm** nhờ bù quỹ đạo) · kill (vồ) · drive · push (đẩy) · clear · lift · drop · net · block. Thuận tay / trái tay / choàng đầu suy ra từ vị trí cầu so với người (trái tay: lực ×0.86, không smash trọn lực). Mỗi cú có chuỗi dự phòng (smash→drive→clear, net→drop→clear, …) nên cú không thể qua lưới sẽ tự đổi sang cú khả thi thay vì ăn lỗi lưới.

**Hiệu chuẩn độ khó** bằng bot "novice" (AI giả người chơi bình thường; không phải người thật): thắng Easy ~95% số điểm, Medium ~53%, Hard ~38% (6 trận tới 21 mỗi cặp). Đây là **cận trên** của người chơi thật vì bot không bị lỗi chuột/thời điểm; hằng số trong `LEVELS` (`src/ai.gd`) cần chỉnh theo người chơi thật.
