---
name: game-feel-and-camera
description: Dùng khi sửa camera, vòng ngắm, halo, dấu X, hitstop, hoạt ảnh, âm thanh, HUD của Just Badminton, hoặc khi người chơi báo giật, khó nhìn, bị che, thiếu lực, bấm không ăn.
---

# Game Feel & Camera — Chuẩn trải nghiệm thực chiến

Người chơi đánh giá 80% chất lượng game thể thao qua những gì mắt nhìn thấy, tai nghe thấy và cảm giác phản hồi ở đầu ngón tay. Mọi thay đổi ở lớp hiển thị (`game.gd`, `camera_rig.gd`, `shuttle_view.gd`, `court_markers.gd`, `char_view.gd`, `hud.gd`, `fx.gd`, `sfx.gd`) phải tuân thủ 5 nguyên tắc sau.

## 1. Visual-Sim Truth (Không bao giờ để hình ảnh nói dối)

- **Vòng báo tầm vợt & điểm ngọt (`shuttle_view.gd`):** Phải đọc trực tiếp từ hàm chân lý duy nhất `m.contact_cue(i)` (gọi `Stroke.pose()`), tuyệt đối không dùng bán kính hay công thức chất lượng riêng.
- **Vòng ngắm hồng (`court_markers.gd`):** Chỉ **hướng** đánh, không phải điểm rơi: ngang theo `Command.aim`, độ sâu cố định giữa sân (`Stroke.RING_DEPTH`), lúc giao cầu nằm ở `Stroke.serve_target()`; lấy từ `m.plan_shot()`. Chữ trên vòng là cú mà chuột trái sẽ đánh. Kích thước cố định; hiển thị sai số chưa làm, xét trong P3 (`docs/UPGRADE-PLAN.md`).
- **Cung trạng thái dưới chân (`court_markers.gd`):** Không bao giờ vẽ một thanh/cung HUD tĩnh làm đồ trang trí. Mọi thanh đo đều phải nối vào state thật (`steps.balance`, tiến trình hồi dậy `down`).
- **Dấu rơi `X` & vòng thu nhỏ:** Vòng co phải bám theo độ cao cầu khi đang rơi xuống (không co khi cầu còn đang bay lên), đủ tương phản trên cả nền gỗ (Gym) lẫn nền cam sáng (Nationals), và có bán kính/alpha tinh tế không lấn thô ra ngoài biên sân.

## 2. Physics Interpolation 120 Hz → Render FPS

- Simulation bước 120 Hz, render nội suy bằng `Engine.get_physics_interpolation_fraction()` giữa `prev_*` và state hiện tại (với `common/physics_jitter_fix = 0.0` trong `project.godot`).
- Khi `state != State.PLAY`, ép `alpha = 1.0`.
- Mọi lần dịch chuyển tức thời (`reset_serve()`) bắt buộc snap `prev_shuttle = shuttle` và `prev_pos = pos` để không bao giờ xuất hiện vệt trượt ngang sân.
- Lớp hiển thị **chỉ đọc**, tuyệt đối không ghi ngược giá trị nội suy vào state của `Match` hay `Athlete`.

## 3. Camera Discipline (Góc nhìn sau lưng cầu lông)

- **Bất biến số 1:** Nhân vật người chơi (**0 frame bị cắt chân hoặc đầu**) và nửa sân nhà luôn phải nằm gọn trong khung hình để người chơi định vị và di chuyển.
- **Ưu tiên Smooth Dolly-Out thay vì Pitch-Up / FOV lớn:**
  - Khi cầu cao hoặc sâu về sân nhà: lùi `BACK` mượt và nâng nhẹ `HEIGHT`, giữ góc nhìn sân ổn định và `FOV` ít biến động (tránh méo phối cảnh).
  - Dùng **damping bất đối xứng** (lùi ra nhanh vừa đủ, thu về chậm êm) để tránh hiện tượng "camera thở" trong các pha phông qua phông lại.
  - Khi cầu vọt quá cao (`> 6,0 m`) vượt mép trên khung hình: giữ nguyên bất biến camera, để **bong bóng chỉ báo ngoài màn hình (`_bubble`) + dấu `X` trên sân** làm nhiệm vụ dẫn hướng.
  - Mọi chuyển ngưỡng độ cao (ví dụ nhìn xuống cầu thấp gần người) phải dùng chuyển tiếp mượt (`smoothstep`), tuyệt đối không gây giật góc đột ngột.

## 4. Hitstop, Squash/Stretch & Âm thanh Procedural

- **Thời lượng và ngưỡng hitstop đang đóng băng** (`docs/UPGRADE-PLAN.md`, P2.5): đổi là đổi nhịp bấm.
- **Hitstop cục bộ không bao giờ được nuốt input:**
  - Trong thời gian `hitstop_left > 0`, tạm dừng `m.tick()` nhưng **giữ nguyên pulse trong `cmd`**, không ghi đè cú bấm trước bằng cú bấm sau, không làm mất hướng di chuyển khi người chơi đang `dive`, và không can thiệp `Engine.time_scale` (tránh xung đột slow-mo cuối điểm).
- **Squash/Stretch cầu (`shuttle_view.gd`):** Biến dạng ngắn theo trục bay khi smash/kill để tăng cảm giác lực nổ rồi hồi mượt theo hàm mũ.
- **Âm thanh (`sfx.gd`):** 100% procedural (giữ gói web nhẹ), phân biệt rõ ngữ nghĩa gameplay: `hit_sweet` vs `hit_dull`, `smash`, `whiff` (vung hụt), `squeak` (rít giày khi `plant`, có cooldown chống spam), và `crowd_cheer` (rally dài / smash ăn điểm).

## 5. UI trong trận sạch sẽ, không che sân

- Gợi ý phím điều khiển chỉ hiện ở 1–2 điểm đầu trận, tự ẩn khi đã vào nhịp rally.
- Chữ 3D trong sân chỉ dành cho khoảnh khắc nổi bật (`SMASH!`, `NICE!`), đặt cao/lệch nhẹ để không che mặt hay thân nhân vật. Thông tin chi tiết từng cú thuộc về hộp Practice ở góc màn hình.
- **Kỷ luật chỉnh cảm giác chơi:** Mỗi thay đổi cảm giác tay chỉ đổi **một** nhóm rõ ràng rồi để người chơi thật test trước khi đổi tiếp.
