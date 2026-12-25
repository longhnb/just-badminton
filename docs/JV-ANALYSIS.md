# Just Volleyball → Just Badminton: phân tích & quyết định thiết kế

> **Cách đọc:** mục 1–2 là nghiên cứu game tham chiếu (tả *just volleyball* và các bản thử đầu, không phải repo này). Mục 4 và 6 tả code trong repo. Cách chơi: [README](../README.md). Đặc tả và việc còn mở: [UPGRADE-PLAN](UPGRADE-PLAN.md). Mục 3, 5, 7 (ghi chép cũ) đã chuyển sang [history/JV-ANALYSIS-OLD.md](history/JV-ANALYSIS-OLD.md); số mục giữ nguyên.

Tài liệu này ghi lại những gì **đã quan sát được** ở *just volleyball* (temkosoft, Steam) và cách chúng được chuyển sang cầu lông trong repo này. Mục đích: lần sau ai (người hay agent) đụng vào dự án đều hiểu *vì sao* game ngắm bằng chuột, và vì sao camera/sân/HUD trông như hiện tại. (Prototype đầu tiên đã được gỡ khỏi repo.)

## 1. Vì sao các bản trước "không giống"

Prototype đầu tiên (đã xóa) chạy được nhưng sai trọng tâm:

| Prototype đầu | Just Volleyball thật |
|---|---|
| Camera cao nhìn từ **bên cạnh/trên** kiểu truyền hình | Camera **sau lưng** người chơi, cao ~35° nhìn xuống (mục 1c đo từ video gameplay) |
| Phím J/K/L chọn **sẵn** loại cú đánh | **Con trỏ chuột quyết định điểm rơi** của mọi lần chạm; WASD lúc chạm chỉ **đổi kiểu** cú (lực / xoáy / giả) |
| Bấm là đánh | **Giữ chuột để tích lực, thả để vung**; thả đúng đỉnh nhảy mới tối đa |
| Nhảy cố định | **Giữ Space để tích lực nhảy** (vòng xanh quanh chân), thả sớm = nhảy thấp, thả khi vòng **nhấp nháy trắng** = *BAM jump* (siêu cao, hết sạch stamina) |
| Không có stamina | **Stamina** (cung xanh quanh chân): chạy nước rút, lao người, BAM đều tốn; hết = đứng khựng |
| Nhân vật có tay/xương cố mô phỏng | Nhân vật **chibi, đầu to, tay là hai quả tròn rời** (không có cánh tay) → không cần IK, không bao giờ "giãn tay" |
| Không có dấu hiệu timing | Vòng sáng quanh bóng báo vùng chạm / điểm ngọt; **vệt ribbon xanh** sau bóng sau cú đánh mạnh |

## 1b. Giải phẫu hình ảnh (phóng to từng nhân vật trong 3 ảnh Steam)

> Phần nhân vật vẫn đúng; phần sân và camera đã được mục 1c (video gameplay thật) thay thế.

Vòng 2 của dự án viết lại hoàn toàn nhân vật và sân sau khi so từng chi tiết:

- **Tô phẳng 2 tông + viền đen dày (~4 px ở 1080p), hơi lệch tay**; không có bóng bẩy/specular. (`toon.gdshader`, `outline.gdshader`)
- **Đầu hộp bo góc** rộng hơn thân (≈ 45% chiều cao), **mặt nhỏ nằm thấp** (mắt chấm, nốt mũi, miệng "ω", má hồng), tai nhỏ nhọn. (`toon.gd: blob_mesh` – superellipsoid)
- **Tóc là mảng low-poly góc cạnh**, tô tối hơn ở phía sau, mái nhọn, tóc mai; đổi kiểu: ngắn / dựng gai / dài / bob. (`char_view.gd: _build_hair`, normal theo mặt tam giác)
- **Thân = áo ba lỗ ống loe** có số trước/sau và viền cổ, quần ngắn, **đùi tròn + cẳng nhỏ**, **đệm gối đen**, tất, **giày bẹt to**. **Không có cánh tay**: hai bàn tay tròn cùng màu da lơ lửng.
- **Sân gym sáng, nhạt như phủ sương**: sàn gỗ, vạch trắng, đệm tường xanh mint, cửa thoát hiểm, khán đài xanh, dàn giàn thép + ống gió. **Đấu trường**: sân cam viền xanh ngọc, bảng quảng cáo xanh, khán giả chibi nhiều màu.
- Lưới lưới đen to, băng trắng dày. Bóng đổ mềm. Vệt ribbon xanh lơ rộng sau cú đánh nhanh.

Lưu ý: đây là nhân vật/sân **tự dựng lại theo cùng ngôn ngữ thiết kế**, không lấy asset hay logo của game gốc (không thể và không nên rip). Màu tóc, số áo, màu áo là của dự án.

## 1c. Vòng 3 — đối chiếu với VIDEO gameplay thật (ground truth)

Người dùng cung cấp 2 video gameplay trong `docs/` (rank 35 Nationals 720p, và 2v2 ranked 1440p). Khung hình trích ra cho thấy
3 ảnh Steam trước đó **không đại diện cho gameplay thật** — đây là những điểm khác biệt đã sửa (số trong bảng là của lúc đó; giá trị hiện hành ở `src/`):

| Thành phần | Trước (từ ảnh Steam) | Video thật | Đã làm |
|---|---|---|---|
| Camera | thấp, sát nhân vật | **cao, sau lưng, nhìn chếch xuống ~35°**, nhân vật nhỏ, thấy cả sân | `CAM_H 5.6 / BACK 5.6 / AHEAD 4.8 / FOV 60` |
| Sân gym | sàn gỗ + viền mint, khán đài xanh | **sàn gỗ bóng, viền hồng, tường xám nhạt có vạch hồng + tấm đỏ + cửa đôi**, khán đài bậc thang ghế đỏ | `arena.gd: _build_gym` |
| Sân Nationals | tối, có khán giả khối 3D | **nền cyan, sân cam, bảng quảng cáo xanh chéo chữ, khán đài tối + confetti/que sáng** | `_build_arena`, `_confetti` |
| Khán giả | blob 3D | **sprite 2D phẳng kiểu anime** (đầu to, mặt, tóc nhiều màu, tay giơ) | `_crowd_atlas` (vẽ procedural) + MultiMesh billboard |
| Lưới | lưới dày | **lưới mảnh, băng trắng nét đứt, trụ hồng/xanh + ăng-ten sọc đỏ trắng** | `_net`, `TAPE_SHADER` |
| Dưới chân người chơi | không có | **vòng cyan + chấm giữa + cung xanh lá (thể lực)** | `_draw_foot` |
| Quả bóng | chỉ vệt xanh | **vệt dải theo màu đội (xanh = mình, hồng = địch), đường chấm thẳng xuống sàn, vòng đáp** | `_draw_trail`, `drop_line` |
| HUD | pill "YOU 00:00 CPU", thanh thể lực | **pill xanh "home" – khối điểm đen – pill hồng "away", dòng "set 1 … to 14"; chữ lớn magenta viền trắng ("break point!"); bảng phím bên phải** | `_build_hud` (you/cpu), toast, legend |
| Viền nhân vật | dày | **mỏng (~1–2 px)** | `outline.gdshader width 0.0048` |
| Bụi chân | không | **bụi trắng khi chạy** | `dust_t` |

Vòng 4 bổ sung phần còn thiếu: phông Nunito (OFL) giống phông tròn của game, chỉ báo cầu ngoài màn hình (bong bóng + mũi tên), slow-mo kèm vignette tập trung vào điểm quyết định (game point / rally ≥ 12 / smash thắng điểm), call-out kiểu "game point!", "deuce!", "ace!", bảng thống kê giữ `Tab`, khung chat (CPU nói chuyện), nhãn tên trên đầu nhân vật, dấu ngắm "vòng hồng + dấu +" và dấu "X" chỗ cầu rơi, khán giả vẽ độ phân giải gấp đôi, anisotropic 16x + MSAA 4x.
Chưa làm: bong bóng "x2" (chưa rõ nghĩa trong game gốc), chat gõ phím, cosmetic (tai/đuôi nhân vật "alien"), huy hiệu cấp bậc cạnh tên.

## 2. Nguồn đã dùng

- 3 ảnh chụp chính thức trên Steam (app 5037200) – xem trực tiếp: sân cỏ, nhà thi đấu tối, sân tập trong nhà. Quan sát: toon shading + viền đen dày, tóc/áo chia mảng lớn, mặt rất ít nét, tay là khối tròn, bóng có vòng màu + ribbon cyan, bóng đổ dưới chân.
- RealSport101: [hướng dẫn giao cầu](https://realsport101.com/article/how-to-serve-in-just-volleyball-controls-jump-serves-curves-floats), [hướng dẫn đập](https://realsport101.com/article/just-volleyball-spiking-guide-how-to-hit-the-sweet-spot), [review](https://realsport101.com/article/just-volleyball-review-breakout-indie-game-serves-an-ace).
- SteamAH: [hướng dẫn di chuyển](https://steamah.com/just-volleyball-movement-guide-for-pc/).
- Bối cảnh dự án: `docs/brainstorms.md`.

Không đo được: độ trễ/animation timing/FOV chính xác của game gốc, âm thanh. Các số trong code là **cân chỉnh của dự án**, không phải số đo từ game gốc.

## 4. Kiến trúc (và vì sao)

```
 mô phỏng (không biết gì về hiển thị, deterministic)
src/command.gd        ý định 1 tick: move, aim (-1..+1), hit (safe/soft/attack), Q, Space, Shift
src/athlete.gd        một người chơi; di chuyển lấy từ steps.gd
src/steps.gd          di chuyển, thế trụ, bước nhảy, bay người
src/hit_window.gd     một lần bấm một cú: dự báo và chọn điểm chạm
src/stroke.gd         tư thế chạm → loại cú → điểm đích → vận tốc
src/solver.gd         giải vận tốc để cầu bay tới đích
src/flight.gd         cầu có lực cản bậc hai; một bộ tích phân dùng chung
src/rig.gd            đổi giữa mô hình chuẩn (mét sân thật) và toạ độ game
src/court.gd          kích thước sân (K = 1.2)
src/shots.gd          tên cú, thuận/trái tay, dùng chung cho trận, AI và hiển thị
src/match_sim.gd      luật + máy trạng thái rally
src/ai.gd             đối thủ: đọc quỹ đạo, đánh qua đúng Command như người
src/drill.gd          ba bài tập

 hiển thị (đọc Match, không sửa nó)
src/game.gd           điều phối: input → Command, nhịp 120 Hz, âm thanh/FX/HUD, slow-mo
src/input_map.gd      InputEvent → Command và đèn cụm phím
src/input_echo.gd     cụm phím sáng góc trái dưới; src/outcome.gd: chữ kết quả practice
src/hud.gd            scoreboard, call-out, chat, bảng Tab, bảng bài tập, menu
src/ui_kit.gd         phông/kiểu chữ có viền, pill, keycap, nút
src/camera_rig.gd     camera cao sau lưng, shake/FOV kick, bám cầu
src/shuttle_view.gd   mô hình cầu, bóng, halo, dải vệt, đường thả xuống sàn
src/court_markers.gd  vòng ngắm, dấu X, vòng và cung thế trụ dưới chân, vùng đích bài tập
src/fx.gd             vòng chạm, chữ bay, bụi chân
src/char_view.gd      nhân vật chibi dựng theo mô phỏng (không clip dựng sẵn), nhãn tên
src/arena.gd          2 sân (Gym, Nationals), lưới, khán giả sprite vẽ procedural, confetti
src/settings.gd       lưu/đọc lựa chọn menu; src/telemetry.gd, src/reset_log.gd: log cục bộ
src/toon.gd, *.gdshader, sfx.gd   vật liệu cel-shade + viền, âm thanh tổng hợp
```

Quyết định chính:

1. **Sim tách khỏi hiển thị và deterministic.** Người, AI (và sau này người chơi online) đều điều khiển bằng cùng `Command`. Test chạy không cần cửa sổ.
2. **Một bộ tích phân dùng chung** cho trận, bộ giải cú đánh, AI dự đoán và test. Không có noise ngẫu nhiên trong đường bay.
3. **Ngắm một trục ngang.** Người chơi chọn hướng; độ sâu do cú đánh, tư thế và lúc chạm quyết định ([UPGRADE-PLAN](UPGRADE-PLAN.md), P2.5).
4. **Không đổi cú để qua lưới.** Cầu rời vợt thật, vật lý quyết định; chỉ độ sâu xê dịch trong khoảng của cú. Chạm ở tư thế xấu thì vận tốc rời vợt bị lệch theo công thức tất định, không RNG.
5. **Một lần bấm một cú.** Bấm sớm được; game chọn điểm chạm tốt nhất trong 0,2 giây (khoảng 0,33 giây khi đỡ cú tấn công).
6. **Tick 120 Hz** (`project.godot`), render tách riêng.

## 6. Chưa làm / chưa kiểm chứng

- Phê duyệt ngày 25/12/2026 là cho cảm giác đường cầu; gameplay đóng băng theo bản đó ([UPGRADE-PLAN](UPGRADE-PLAN.md), P2.5). Độ khó AI chưa được duyệt riêng.
- Menu, màn tạm dừng và màn hết trận chưa bấm được bằng bàn phím.
- Chưa có đổi nút, hiển thị sai số, nhãn nguyên nhân Practice (P2.5), replay (P2.4).
- Chưa có online, 2P, đánh đôi, gamepad, cảm ứng, tùy biến nhân vật.
- Chưa đánh giá âm thanh; chưa đo FPS trên web / mobile / Safari.
- Camera và AI phỏng theo video và mô tả, chưa đối chiếu từng khung với game gốc.
- Lỗi còn mở: [generated/known-issues.md](generated/known-issues.md).
