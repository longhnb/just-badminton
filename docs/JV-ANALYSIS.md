# Just Volleyball → Just Badminton: phân tích & quyết định thiết kế

> **24/12/2026:** các mục nói về điều khiển giữ-để-tích-lực, stamina, BAM jump, lao người, và việc chọn cú trong `shots.gd` mô tả bản V1 đã bị xoá. Cách chơi hiện tại: [README](../README.md). Ghi chép cũ: [history/GAMEPLAY-V2.md](history/GAMEPLAY-V2.md).

Tài liệu này ghi lại những gì **đã quan sát được** ở *just volleyball* (temkosoft, Steam) và cách chúng được chuyển sang cầu lông trong repo này. Mục đích: lần sau ai (người hay agent) đụng vào dự án đều hiểu *vì sao* game dùng ngắm bằng chuột + giữ/thả để vung thay vì phím J/K/L chọn sẵn cú đánh, và vì sao camera/sân/HUD trông như hiện tại. (Prototype đầu tiên đã được gỡ khỏi repo.)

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
3 ảnh Steam trước đó **không đại diện cho gameplay thật** — đây là những điểm khác biệt đã sửa:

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
- Bối cảnh dự án: `docs/Just-Badminton-Context-v1.md`, `docs/brainstorms.md`.

Không đo được: độ trễ/animation timing/FOV chính xác của game gốc, âm thanh. Các số trong code là **cân chỉnh của dự án**, không phải số đo từ game gốc.

## 3. Bản đồ chuyển đổi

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

## 4. Kiến trúc (và vì sao)

```
 mô phỏng (không biết gì về hiển thị, deterministic)
src/command.gd        ý định 1 tick: move, key(WASD), aim, swing/jump held + pulses
src/athlete.gd        di chuyển, stamina, nhảy tích lực/BAM, tích lực vung, dive
src/flight.gd         cầu + 2 bộ giải: solve_lob (chọn góc → giải tốc độ), solve_flat (chọn tốc độ → giải góc)
src/match_sim.gd      luật + máy trạng thái rally, chọn loại cú, thống kê (điểm/smash/ace/dive)
src/ai.gd             đối thủ: đọc quỹ đạo, đánh qua đúng Command như người

 hiển thị (mỗi module một trách nhiệm, đều đọc Match, không sửa nó)
src/game.gd           điều phối: input → Command, nhịp 120 Hz, nối tín hiệu → âm thanh/FX/HUD, slow-mo, capture
src/hud.gd            toàn bộ UI 2D: scoreboard, call-out, pop điểm, chat, bảng Tab, chỉ báo cầu ngoài màn hình, vignette, menu
src/ui_kit.gd         phông/kiểu chữ có viền, pill, keycap, nút (một nơi duy nhất)
src/camera_rig.gd     camera cao sau lưng, shake/FOV kick, bám cầu
src/shuttle_view.gd   mô hình cầu, bóng, halo, dải vệt, đường thả xuống sàn
src/court_markers.gd  vòng ngắm, dấu X, vòng chân + cung thể lực, cung nạp nhảy
src/fx.gd             vòng chạm, chữ bay, bụi chân
src/char_view.gd      nhân vật chibi dựng theo mô phỏng (không clip dựng sẵn), nhãn tên
src/arena.gd          2 sân (Gym, Nationals), lưới, khán giả sprite vẽ procedural, confetti
src/settings.gd       lưu/đọc lựa chọn menu (có kiểm tra dữ liệu hỏng)
src/toon.gd, *.gdshader, sfx.gd   vật liệu cel-shade + viền, âm thanh tổng hợp
```

Quyết định chính:

1. **Sim tách khỏi hiển thị và deterministic.** Người, AI (và sau này người chơi online) đều điều khiển bằng cùng `Command`. Test chạy không cần cửa sổ.
2. **Một bộ tích phân dùng chung** cho trận, bộ giải cú đánh, AI dự đoán và test → cầu rơi *đúng* chỗ con trỏ (sai số < 1e-5 m ở chất lượng tối đa; lệch chỉ do chất lượng chạm kém hoặc giới hạn tốc độ, không do noise ngẫu nhiên).
3. **Cú đánh thiết kế theo "hình dạng"**: lob (clear/lift/drop/net/giao) chọn góc theo mức tích lực rồi giải tốc độ; tấn công (smash/drive) chọn tốc độ theo mức tích lực rồi giải góc phẳng nhất qua được lưới. Nếu smash không qua nổi lưới (đứng quá xa lưới), tự hạ xuống drive → clear thay vì ăn lưới vô lý.
4. **Vợt đặt đúng vị trí cầu tại tick chạm** (tay rời nên không bị giãn).
5. **Tick 120 Hz** (`project.godot`), render tách riêng.
6. Chỉ chạm khi `swing_t` trong 0.15 s sau khi thả và cầu trong tầm với; chọn thời điểm cầu gần nhất (không "bắt cầu ở mép tầm").

## 5. Kiểm chứng đã làm

`godot --headless --path . --script tests/verify.gd` → 55 kiểm tra (36 cho mô phỏng + 19 cho HUD/chỉ báo/cài đặt/camera/thống kê):
giao 2 click, giao sai ô = lỗi, tích lực nhảy + cửa sổ BAM + nhảy tap, stamina/sprint/dive, luật (lưới/ngoài/trong/deuce), độ chính xác cú đánh trên 81 vị trí×hướng, 4 trận AI vs AI (hard thắng easy cả hai chiều, cùng seed ra cùng kết quả), camera giữ cầu trong khung **0 frame mất trong 1461 frame rally**.

Chụp hình: `godot --path . --resolution 1280x720 --write-movie /tmp/x.avi --fixed-fps 60 -- --demo --level=hard --shots=2.4,3.5 --out=/tmp/shots` (cũng có `--pose=dive|bam|charge`). Dùng Movie Maker vì cửa sổ bị che thì macOS ngừng vẽ.

Bản web xuất thành công và nạp được menu trong Chrome headless (WebGL, shader viền OK).

## 6. Chưa làm / chưa kiểm chứng

- **Chưa có người chơi thật** thử cảm giác chuột, BAM jump, độ khó AI. Mọi con số (tốc độ, thời gian tích lực, tầm với 1.32 m…) cần chỉnh theo cảm nhận.
- Chưa nghe âm thanh; chưa đo FPS trên web / mobile / Safari.
- Chưa có online, 2P, đánh đôi, gamepad, cảm ứng, tùy biến nhân vật, replay, practice drills.
- Chuyển động còn thủ tục đơn giản: chưa có chuyển chân cắt kéo, tư thế trái tay, v.v. Ảnh chân dung tay/vợt khi vung cần quay clip chậm để chốt.
- Stamina/AI/camera là phỏng theo mô tả guide, chưa đối chiếu từng khung với game gốc.


## 7. Vòng 5 — chỉnh gameplay (tự đánh giá sau khi chơi thử)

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
