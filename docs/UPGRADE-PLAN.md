# Just Badminton — Kế hoạch Nâng cấp & Hoàn thiện Best-Practice

Tài liệu này là đặc tả triển khai chi tiết để nâng cấp **Just Badminton** từ nền tảng simulation 120 Hz hiện tại lên mức độ mượt, trung thực thị giác (visual-sim truth), giàu cảm giác tay ("game feel") và sẵn sàng mở rộng về sau theo chuẩn game thể thao indie trên Steam (tham chiếu triết lý trải nghiệm của *just volleyball*).

Đây là nguồn duy nhất cho đặc tả đang hiệu lực.

## Trạng thái triển khai

| Mục | Trong code | Long đã duyệt | Ghi chú |
|---|---|---|---|
| P0.1 | Đã có | Long đã duyệt / claude chưa chạy test để duyệt chéo cho nhau | Đã đồng bộ `contact_cue` trong `src/match_sim.gd` và `src/shuttle_view.gd`, xóa `in_reach()` cũ. |
| P0.2 | Đã có | Long đã duyệt / claude chưa chạy test để duyệt chéo cho nhau | Đã tách `Stroke.resolve_target()`, dùng chung giữa `launch()` và `plan_shot()`. Hàm này đã bỏ ở P2.2; nay hai bên dùng `Stroke.rally_target()` / `serve_target()`. |
| P0.3 | Đã có | Long đã duyệt / claude chưa chạy test để duyệt chéo cho nhau | Đã nối cung chân (`src/court_markers.gd`) vào `steps.balance` và trạng thái `down`. |
| P0.4 | Đã có | Long đã duyệt / claude chưa chạy test để duyệt chéo cho nhau | Đã thêm `prev_shuttle`, `prev_pos` và nội suy trong `src/game.gd`. |
| P0.5 | Đã có | Long đã duyệt / claude chưa chạy test để duyệt chéo cho nhau | Đã có `_ghost.copy_from`; `Solver.solve()` được tối ưu theo cách khác bản thiết kế, không có `plane_coarse`. |
| P1.1 | Đã có | Long đã duyệt / claude chưa chạy test để duyệt chéo cho nhau | Đã có `hitstop_left` (`src/game.gd`) và `impact_squash` (`src/shuttle_view.gd`). |
| P1.2 | Đã có | Long đã duyệt / claude chưa chạy test để duyệt chéo cho nhau | Đã sửa `src/camera_rig.gd`, vòng thu nhỏ quanh dấu `X`, dọn gợi ý phím và chữ bay. |
| P1.3 | Đã có | Long đã duyệt / claude chưa chạy test để duyệt chéo cho nhau | Đã thêm `hit_sweet`, `hit_dull`, `whiff`, `squeak`, `crowd_cheer` trong `src/sfx.gd` và `src/game.gd`. |
| P1.4 | Đã có | Long đã duyệt / claude chưa chạy test để duyệt chéo cho nhau | Đã sửa `_dive_decided_flight` 1 lần/đường cầu và chiến thuật chuỗi trong `src/ai.gd`. |
| P2.1 | Một phần | chờ Long điền | Đã có `tools/analyze_press_log.py`; phần hiệu chuẩn bằng dữ liệu người chơi thật chưa xác nhận. |
| P2.2 | Phần còn hiệu lực đã có | chờ Long điền | Bỏ Assist, không hạ cấp `smash → drive → lift`, mắc lưới thật, Net Cord. Ngắm 2D và sai số có nhiễu đã bị P2.5 thay. Còn thiếu nhãn nguyên nhân Practice. |
| P2.3 | Đã có | chờ Long điền | `src/drill.gd`, hàng `TRAINING` trong menu, `--drill=<id>`. |
| P2.4 | Chưa làm | Long đã duyệt (24/12/2026) | Đặc tả đã chốt; chỉ code sau khi P2.3 chơi thử và commit. P3 làm trước (Long, 25/12/2026). |
| P2.5 | Đã có | **Long duyệt cảm giác chơi (25/12/2026)** | Gameplay **đóng băng**. `GATE 12/12 PASS`, `cases 34/34`. |
| P3 | Chưa làm | Chưa có thiết kế được duyệt | Hình ảnh & hoạt ảnh, mục 5. |
| Đỡ giao ngắn (AI) | Đã có | chờ Long điền | `SERVE_REACTION := 0.17` trong `src/ai.gd`; gate `12/12 PASS` (commit `39f4ef3`). |

**Đọc gì ở đâu:**
- Cách chơi của **code đang có trong repo**: [README](../README.md).
- Đặc tả đang hiệu lực, vùng đóng băng và việc còn mở: file này.
- [generated/](generated/) là số đo và báo cáo của từng thời điểm, không phải đặc tả.
- [history/](history/) đã bị thay, không dùng làm căn cứ.

---

## 0. Quy tắc bắt buộc cho mọi agent khi thực thi

Đọc kỹ `AGENTS.md` trước khi sửa bất kỳ file nào. Mọi bước triển khai phải tuân thủ:

1. **Một phiên bản code duy nhất:** Sửa thẳng vào code hiện tại, xóa logic cũ bị thay thế trong cùng lần sửa. Không tạo cờ bật/tắt phiên bản, không đặt số phiên bản trong tên file, biến, hàm, cờ hay comment (luôn pass `tests/no_versions.gd`).
2. **Giữ Simulation Deterministic 120 Hz:** Toàn bộ logic trận đấu (`src/match_sim.gd`, `src/flight.gd`, `src/solver.gd`, `src/stroke.gd`, `src/hit_window.gd`, `src/steps.gd`, `src/ai.gd`, `src/athlete.gd`, `src/command.gd`) không phụ thuộc FPS hiển thị, không đọc dữ liệu từ node render.
3. **Kỷ luật thay đổi cảm giác chơi:**
   - **P0** là nhóm sửa lỗi lệch hiển thị, nội suy render và tối ưu hiệu năng — không thay đổi luật chơi hay thông số cảm giác tay. Có thể thực hiện theo từng PR/commit nhỏ liên tiếp.
   - **P1 và P2** tác động trực tiếp đến cảm giác chơi: **chỉ triển khai từng mục một**, chạy xong kiểm thử tự động rồi dừng lại để người chơi thật (Long) chơi thử và duyệt trước khi chuyển sang mục kế tiếp. Không tự kết luận "cảm giác chơi đã đạt" chỉ vì test xanh.
4. **Quy trình kiểm thử sau mỗi mục:**
   - Với lỗi đã xác định, viết test tái hiện trong `tests/regressions.gd` trước (thấy fail), rồi mới sửa.
   - Chạy toàn bộ bộ test headless trong `HOME` tạm để không ghi đè `settings.cfg` và `press_log.csv` thật, đồng thời kiểm tra `SCRIPT ERROR` và `Parse Error` trong output.

---

## 1–2. Giai đoạn P0 và P1 — đã có trong code

Hiển thị khớp mô phỏng, nội suy render, tối ưu WebGL (P0); hitstop, camera, âm thanh, AI Dive và chiến thuật chuỗi (P1). Ghi chú từng mục nằm ở bảng trạng thái; đặc tả nguyên văn: [history/PLAN-P0-P1.md](history/PLAN-P0-P1.md).

---

## 3. Giai đoạn P2 — Chiều sâu Cạnh tranh, Telemetry & Chuẩn bị Phát hành

> **Điều kiện tiên quyết:** Chỉ bắt đầu sau khi P0 + P1 hoàn tất và đã có dữ liệu chơi thử từ người thật.

### P2.1 — Hiệu chuẩn `HitWindow` & `Rig` bằng dữ liệu `press_log.csv` thật

**Mục tiêu:** Thay vì đoán mò thông số, dùng dữ liệu từ 5–10 người chơi thật (mỗi người chơi tối thiểu 2 trận).

**Hạng mục:**
- Viết một script phân tích nhỏ trong `tools/` (ví dụ `tools/analyze_press_log.py`) đọc `press_log.csv` và in bảng thống kê:
  - Tỷ lệ trúng/hụt tổng thể và theo từng `reason` (`trajectory_changed`, `early_or_out_of_reach`, `behind`, `reach`, `down`).
  - Phân bố độ trễ bấm `contact_tick - press_tick`.
  - Tỷ lệ cú không đủ góc qua lưới (cột `clean = false`).
- Dựa trên số liệu thật:
  - Nếu `trajectory_changed` chiếm > 8% số cú hụt: cân nhắc nới nhẹ `TOL_NORMAL` trong `src/rig.gd` hoặc cho phép cập nhật vị trí mục tiêu vợt theo chuyển động nhỏ của chân trong 4 tick khóa.
  - Tinh chỉnh `RUN_FWD`, `RUN_BACK`, `WINDOW`, `LEVELS` theo cảm nhận người chơi thật.

---

### P2.2 — Một bộ luật: mắc lưới thật, Net Cord, bỏ Assist

**Trạng thái:** phần dưới đây đang có trong code. Phần ngắm tự do 2D, sai số có nhiễu ngẫu nhiên, chỉ tiêu 15-22% `OUT`/`NET` đã bị P2.5 thay. Đặc tả nguyên văn: [history/PLAN-AIM-AND-ERROR.md](history/PLAN-AIM-AND-ERROR.md).

**Đang hiệu lực:**
- Không có chế độ `Assist`. Người và máy chung một bộ luật; độ khó nằm ở AI (`Easy / Medium / Hard`).
- Không có chuỗi hạ cấp `smash → drive → lift`, không báo hụt thay cho mắc lưới: cầu rời vợt thật, vật lý quyết định. `half` chỉ do `Q` (P2.5).
- Mắc lưới và Net Cord (`src/match_sim.gd`), xét tại điểm cầu cắt mặt lưới, trong khoảng hai cột: cao trong `[NET_H - 0,035, NET_H + 0,015]` và `|vel.z| > 3,5` → cầu lăn qua mép, rơi sát lưới bên kia, pha cầu tiếp tục; còn lại, thấp hơn `NET_H` → `NET`. Cầu chưa rơi lại được về bên người đánh.
- `lift` chỉ cần qua mép lưới 0,14 m (Long duyệt 24/12/2026). Chạm thấp, cách lưới dưới khoảng 0,3 m mà nâng sâu thì cầu vẫn rơi ngắn.
- Một bộ cửa sổ bấm: `WINDOW` 24 tick, `WINDOW_ATTACK` 39 tick, `TOL` 0,115 (`src/rig.gd`).

**Chưa làm:** nhãn nguyên nhân Practice khi `OUT` / `NET`. Đặc tả cũ gắn với mô hình sai số cũ: viết lại theo các nguyên nhân ở P2.5 và cho Long duyệt trước khi code.

---

### P2.3 — Practice Drills (Chế độ tập bài chuyên biệt)

**Trạng thái:** đã có trong code (`src/drill.gd`), đặc tả Long duyệt 24/12/2026; chờ Long chơi thử.

**Mục tiêu:** Khắc phục đúng điểm yếu mà tác giả *just volleyball* thừa nhận khi mới phát hành (người mới chưa có bài tập riêng để luyện phản xạ từng kỹ thuật).

**Thiết kế chung:**
- Menu thêm hàng `TRAINING` với 3 bài: `SMASH DEFENSE`, `4 CORNERS`, `SERVE` (đặt ở `y ≈ 380–445`, đẩy khối `help` xuống `y ≈ 460–670` trong khung `1280×720`). Mỗi bài đúng **10 quả**.
- HUD trong bài tập: bộ đếm quả `n/10`, số quả **"trả được"** (qua lưới, trong sân), số quả **"đúng vùng"** (chỉ tính khi đã trả được), vùng đích vẽ trực tiếp trên sân, và sau mỗi quả hiện một dòng lý do trượt. Hết bài hiện màn kết quả với `AGAIN` / `MENU`. `P` / `Esc` vẫn tạm dừng như trận thường.
- Nhãn Practice (`echo.show_result`) **luôn bật** trong bài tập.
- Quả đầu đặt người tập ở giữa sân; các quả sau người tập **tự chạy về** (tập hồi vị), không dịch chuyển tức thời. Máy đợi khoảng `1.2 s` và đợi người tập đứng dậy nếu vừa `dive` rồi mới phát quả kế tiếp.
- Dùng chung vật lý, cửa sổ bấm, ngắm một trục ngang (P2.5) và luật như trận thật.
- **Không** ghi `press_log.csv` (tránh dữ liệu lặp một kiểu làm lệch P2.1) và **không** ghi đè `settings.cfg`.
- **Không** chạy chat, quip, hoặc slow-mo của trận trong bài tập. Không lưu kỷ lục, không mở khoá, không có mức độ khó riêng.

**Bài 1 — Đỡ đập (`SMASH DEFENSE`):**
- Máy đứng cách lưới `5.5 m`, giơ vợt khoảng `0.6 s` rồi đập. Phát xong máy **không đánh trả**, chấm theo điểm rơi.
- Trình tự 10 quả:
  - Quả 1–3: `half` (giảm lực), máy **đứng** đánh, luân phiên hai bên, đích sâu `3.5–4.0 m` (thời gian cầu xuống tới `1.2 m`: `0.51–0.52 s`).
  - Quả 4–7: **nhảy đập** (`jump_smash`), bấm `jump` thật và đánh gần đỉnh (khoảng `0.3 s` sau khi bật, người chơi nhìn thấy máy đang trên không), luân phiên hai bên, đích sâu `4.0–4.5 m` (thời gian cầu xuống tới `1.2 m`: `0.39–0.43 s`).
  - Quả 8–10: **nhảy đập** như trên, ngẫu nhiên trái, phải, vào người (theo seed của bài tập), đích sâu `4.0–4.5 m`.
- Điều kiện **đúng vùng** (khi đã trả được): nhóm chuột phải (`block` / `drop` / `net`) rơi cách lưới `<= 3.0 m`, hoặc nhóm chuột trái (`lift` / `clear`) rơi `>= 5.0 m`.

**Bài 2 — Bốn góc (`4 CORNERS`):**
- Máy phát quả cao rơi không sâu quá `6.0 m` (đứng giữa sân chỉ thấy sàn nhà tới khoảng `6.1 m`). Quả 1–5 về giữa nửa sân; quả 6–10 lệch trái/phải `1.5 m` để buộc di chuyển. Phát xong máy **không đánh trả**, chấm theo điểm rơi.
- Mỗi quả sáng một góc bên sân đối phương: trước-trái, trước-phải (độ sâu `<= 2.2 m`), sau-trái, sau-phải (độ sâu `>= 5.0 m`), với `|x| >= 1.0 m`. Mỗi góc xuất hiện ít nhất 2 lần trong 10 quả.
- Điều kiện **đạt**: phải đúng **cả vùng lẫn loại cú** — góc trước đánh bằng chuột phải, góc sau đánh bằng chuột trái (trước/sau do nút quyết định, chuột chỉ chọn trái/phải; `kill` tính là chuột trái).

**Bài 3 — Giao cầu (`SERVE`):**
- Luân phiên ô phải/trái. Trình tự 10 quả: 4 giao ngắn (chuột phải), 3 giao cao (chuột trái), 3 giao vút (E). Máy không đỡ.
- Vùng đích đổi mỗi quả: sát chữ T (`|x|` trong `[0.25, 1.3]`) hoặc sát biên (`|x|` trong `[1.8, 3.0]`).
- Độ sâu mỗi cú giao cố định: ngắn 2,69 m, cao 7,22 m, vút 6,78 m. Người tập chỉ chọn trái/phải trong ô chéo (`|x|` từ 0,23 đến 3,01 m).
- Vùng đích theo độ sâu: giao ngắn `2,44–2,90 m`; giao cao `>= 7,0 m`; giao vút `>= 6,5 m`.

**Kiến trúc kỹ thuật (đã chốt với Long):**
- Tạo file simulation thuần `src/drill.gd`: không đọc node render, mọi ngẫu nhiên dùng RNG gieo từ `(bài, lần chơi)` để giữ 100% deterministic.
- Máy phát đi đúng đường cú đánh thật: dựng `pose`, `Stroke.choose()`, `Solver.solve()` tới điểm đã định (riêng máy phát được chọn cả độ sâu) rồi commit qua `Match._commit_shot()`, tuyệt đối không tự gán vận tốc cầu. Ở quả 4–10 của Bài 1, bấm `jump` thật cho máy bật lên rồi đánh gần đỉnh (`~0.3 s` sau khi bật).
- `Match` của bài tập đặt `target_score = 30` (không lấy số điểm trong cài đặt để trận không tự kết thúc giữa bài), đặt `score[0] = <số thứ tự quả>` trước mỗi quả, với `server = 0` ở bài giao cầu và `server = 1` ở bài máy đưa cầu (để `lane_x` / `bounds_for` luân phiên ô giao đúng luật).
- Chặn `Match.tick()` tự gọi `reset_serve()` sau `1.9 s` kể từ `award()` khi ở chế độ bài tập mà không đổi luật hay luồng trận thường.
- **Lý do trượt 1 dòng:** không thêm hàm vào `src/outcome.gd`. Chạm và trượt cửa sổ bấm vẫn dùng `Outcome`; `src/drill.gd` đổi sẵn `reason` từ signal `scored(winner, reason)` (`"OUT"`, `"NET"`, `"OWN SIDE"`) sang tiếng Việt và thêm `"Sai vùng"` / `"Sai nút"`.
- Trong `src/game.gd`: mọi lần đổi `Match` đi qua `new_match(reason)`; bỏ qua kiểm tra `hud_mismatch` trong `_process` khi đang ở bài tập; `_dump_log()` không ghi `press_log.csv`, không gọi `_save_prefs()`; tắt `hud.chat()`, quip và `_begin_slowmo()`; thêm tham số CLI `--drill=<tên>` gọn như `--demo` để chụp ảnh nghiệm thu.

**Nghiệm thu:**
- Thêm test vào `tests/regressions.gd` (giữ nguyên 12 bộ trong gate), viết test trước thấy FAIL rồi mới code:
  - Với mỗi bài: bot bấm chuẩn **bằng `Command` qua cửa sổ bấm thật** (không gán thẳng kết quả) đạt `10/10`; không bấm đạt `0/10`. Nếu bot không đạt `10/10` thì báo số đo, không tự nới vùng/cửa sổ hay giảm tốc độ cầu.
  - Cùng seed và input cho cùng kết quả; `press_log` không tăng thêm dòng.
  - Bài 2: đánh đúng vùng nhưng sai nút không được tính đạt.
- `bash tools/gate.sh`: `GATE 12/12 PASS`, `cases` không dưới mốc hiện hành (mục 4).
- Chụp ảnh từng bài ở cả **Gym** và **Nationals** (`--drill=`, `--shots`, `--out`) và chụp ảnh **Menu**: nhân vật không bị cắt khỏi khung, chữ không che sân, khối `help` trên menu không bị cắt.

---

### P2.4 — Replay Mode gọn nhẹ (Tiền đề cho Online PvP)

**Trạng thái:** Long đã duyệt (24/12/2026); **chỉ code sau khi P2.3 đã được chơi thử và commit, và sau P2.5** (replay ghi `Command`).

**Mục tiêu:** Tận dụng kiến trúc simulation deterministic 120 Hz để xem lại trận vừa chơi theo từng pha cầu, hỗ trợ tua chậm, bước từng tick và đổi góc máy.

**Thiết kế:**
- Thêm nút `WATCH REPLAY` ở màn hình hết trận (`_end` trong `src/hud.gd`). Chỉ giữ bản ghi của **trận vừa xong trong RAM**, không ghi file, không chia sẻ, không chỉnh sửa replay.
- Xem theo pha cầu như truyền hình: mở ngay ở **pha cuối**; phím **Trái / Phải** chuyển pha; HUD hiện rõ `"pha 7/32, tỷ số, số cú"`.
- Điều khiển phát lại:
  - `Space`: dừng / chạy.
  - `1`, `2`, `3`: tốc độ `0.25x`, `0.5x`, `1x`.
  - `.` (dấu chấm): bước đúng **1 tick** khi đang dừng (để soi hitbox / điểm chạm).
  - `Esc`: thoát về màn hình hết trận.
  - Dải gợi ý phím cố định ở đáy màn hình.
- `C` đổi **4 góc máy cố định** (dùng sẵn `cam.override` trong `src/camera_rig.gd`, không có camera tự do):
  1. **Sau lưng người chơi**: như lúc chơi (`cam.override = []`).
  2. **Ngang sân**: `(9.1, 3.6, 0)` / nhìn vào `(0, 2.0, 0)` / `fov = 70`.
  3. **Sau lưng đối thủ**: `(0, 5.8, -12.4)` / nhìn vào `(0, 0.5, 0)` / `fov = 65`.
  4. **Trên cao**: `(0, 14.8, 0.6)` / nhìn vào `(0, 0, 0)` / `fov = 65`.
  - Với các số này, cả hai người nằm trong khung từ `99.9%` thời gian rally trở lên. Tường, biển, khán đài có che hay không phải xác nhận bằng ảnh chụp ở cả hai sân.

**Kiến trúc kỹ thuật (đã duyệt):**
- `Match` (`src/match_sim.gd`) không có ngẫu nhiên nên **không cần seed**.
- **Ghi `Command` mỗi tick cho cả hai người** (bỏ cách "chỉ ghi khi đổi"): `PackedVector2Array` (`move`), `PackedFloat64Array` (`aim`, là `float` từ P2.5; dùng 64-bit để phát lại không lệch), `PackedByteArray` (`hit`, `jump_press`, `dive`, `hit_mod`). Dung lượng khoảng **1–1.6 MB** cho trận 3–5.5 phút (giữ trong RAM). Khi phát lại **không chạy AI**.
- **Ghi bản sao trước `m.tick()`:** `Match.tick()` tự sửa `Command` tại chỗ (xóa `sc.hit = ""` trong `Phase.SERVE`, xóa `cmds[server].dive = false` trong `SERVE`/`TOSS`), nên phải chụp bản sao trước khi gọi `m.tick(c0, c1)`.
- **Ghi sự kiện hủy lệnh ngoài tick:** `_pause()` (kể cả khi mất focus `NOTIFICATION_*_FOCUS_OUT`) gọi `m.cancel_pending(0, "pause")` ngoài `m.tick()`. Ghi thành sự kiện gắn `sim_tick` và phát lại đúng vị trí để replay không bị lệch.
- **Đếm theo `sim_tick`, không theo frame:** Hitstop bỏ qua `m.tick()` trong `_physics_process`, nên mọi bản ghi và con trỏ phát lại neo theo `m.sim_tick`.
- **Nhảy pha bằng checkpoint (không chạy lại từ đầu trận):** Mỗi lần vào pha mới (`POINT -> SERVE`), lưu: vị trí trong bản ghi, `score`, `server`, `sim_tick`, `flight_id`. Nhảy pha = `Match.new(points, 0)`, gán `score` (`duplicate()`), `server`, `sim_tick`, `flight_id = số đã lưu - 1` (vì `reset_serve()` tự tăng `1`), gọi `reset_serve()`, nối tín hiệu, gọi `cam.snap_to(m)` và `shuttle_view.reset_effects()`, rồi phát từ vị trí đó. Đã thử: 356 pha trên 12 trận không lệch, dựng dưới `0.1 ms` (so với `340–740 ms` khi chạy lại cả trận trên Mac).
- **Cách ly trạng thái khi xem lại:**
  - Dùng **state riêng** (không dùng `State.PLAY`) để mất focus không gọi `cancel_pending` lên trận replay.
  - **Không nối** `m.finished` vào `_on_finished`.
  - Không ghi `press_log.csv`, không chạy `hud.chat()`, không bật `_begin_slowmo()` tự động.
  - Thoát về màn hình hết trận: đặt lại `Engine.time_scale = 1.0`, khôi phục trận đã kết thúc (kết quả, thống kê, `log_written`) mà không gọi `_dump_log()` lại.
  - Cập nhật watchdog `_watch_score()` và kiểm tra `hud_mismatch` trong `src/game.gd` để không báo nhầm.

**Nghiệm thu:**
- Test trong `tests/regressions.gd`:
  - Ghi một trận có tạm dừng (lúc đang chờ chạm cầu trong rally và lúc đang tung giao `TOSS`) rồi phát lại: tỷ số, số tick và hash trạng thái cuối trận trùng khớp 100%.
  - Nhảy thẳng tới pha N cho trạng thái giống hệt phát tuần tự từ đầu tới pha N.
  - Xem replay xong: kết quả trận, `press_log`, `settings` không đổi.
- Chụp ảnh đủ **4 góc máy ở cả hai sân** (Gym và Nationals): tường, khán giả, biển quảng cáo, nóc/đèn trần không che cầu hay nhân vật.
- `bash tools/gate.sh`: `GATE 12/12 PASS`, `cases` không dưới mốc hiện hành (mục 4).
- Báo cáo sau khi làm: file đã đổi, dòng `GATE` và `x/24`, thời gian nhảy pha và dung lượng RAM đo được, đường dẫn ảnh, phần chưa kiểm được (ví dụ bản web), checklist 1–2 phút.

**Không làm:** commit/push/deploy; lưu hay chia sẻ file; online; camera tự do; chỉnh sửa replay.

---

### P2.5 — Ngắm một trục ngang, độ sâu theo kỹ thuật, sai số thực thi

**Long chốt ngày 24/12/2026:** người chơi chỉ quyết định đi đâu, đánh sang hướng nào (trái/phải), dùng cú gì và lúc nào. Độ sâu do cú đánh, tư thế và lúc chạm quyết định. Cầu bay theo vật lý sau khi chạm: không sửa quỹ đạo giữa không trung, không tự nhắm vào chỗ trống, không sai số ngẫu nhiên.

#### Long duyệt (25/12/2026)

> **P2.5 — GAMEPLAY FEEL APPROVED BY PRODUCT OWNER.** Long đã trực tiếp chơi thử và hài lòng với thuật toán đường cầu hiện tại, kể cả khi không sử dụng chuột.

- **Bản đã chơi:** bản web của bản thử sai số (xác định qua máy chủ cổng 8080 mở sáng 25/12 và mã băm `index.pck`).
- **Nguồn:** commit `39f4ef3` + diff chưa commit. Bản chụp nguyên vẹn (mã nguồn, bản web, diff, SHA-256): `../just-badminton-approved-2026-12-25/`, xem `MANIFEST.md` trong đó.
- **Đã áp vào repo** ngày 25/12; `src/` trùng bản đã chơi. Chưa commit.
- Phê duyệt là cho cảm giác đường cầu. Các mục ở "Còn mở" chưa được Long xem từng mục.

#### Đóng băng (từ 25/12/2026)

Không đổi gameplay, vật lý, timing, movement, input khi Long chưa yêu cầu. Regression xử lý riêng; **không đổi cảm giác chơi để test xanh**.

| Vùng | Gồm |
|---|---|
| Mô phỏng | `src/` `ai`, `athlete`, `command`, `court`, `drill`, `flight`, `hit_window`, `match_sim`, `outcome`, `rig`, `shots`, `solver`, `steps`, `stroke` (`.gd`) |
| Input | `src/input_map.gd`; phần đọc phím, chuột và `AIM_SENS = 2,0` trong `src/game.gd` |
| Nhịp | 120 Hz (`project.godot`); hitstop trong `src/game.gd`: 0,032 / 0,016 s, ngưỡng `q` 0,78 và 26 m/s |

`rig.gd` nghe như khung hoạt ảnh nhưng chứa luật (tầm với, cửa sổ bấm, Net Cord, tốc độ chạy). `athlete.gd` giữ `SWING_FWD` / `SWING_TOTAL` mà hoạt ảnh đọc.

**Khóa bằng test** (đỏ nghĩa là gameplay đã đổi: sửa code, không sửa giá trị chuẩn; chỉ cập nhật khi Long yêu cầu đổi gameplay):
- `tests/regressions.gd`, `gameplay_is_frozen`: dấu vết từng tick của 5 trận CPU seed cố định; vận tốc phóng của mọi loại cú từ tư thế sạch và xấu; cửa sổ bấm, Net Cord, `AIM_SENS`, hitstop, 120 Hz, phím `J` / `K` / `E`.
- `tests/flow.gd`, `keyboard_alone_plays_the_match`: chạy, giao cầu, tạm dừng chỉ bằng phím.
- Khóa không bắt được thay đổi ở phần khác của `game.gd` (ví dụ thứ tự xử lý trong `_physics_process`, slow-mo): sửa `game.gd` thì đọc diff.

**Chơi bằng bàn phím:** trong trận đủ (`WASD` / mũi tên, `Space`, `Shift`, `J` / `K` / `E`, `Q`, `P` / `Esc`, `H`, `T`, `Tab`). Ngắm chỉ có chuột: không chạm chuột thì `aim = 0`, cú đánh nhắm đường giữa sân (giao cầu: giữa ô). **Menu, màn Pause và màn hết trận chỉ bấm được bằng chuột** (nút không nhận focus); thêm phím cho các màn đó là việc mới, chưa làm.

#### Đang trong code

**Ngắm:**
- Chỉ đọc chuột theo trục X: `aim = clamp(aim + dx / bề_rộng_viewport * 2 * SENS, -1, 1)`, không nhân `delta`. `SENS = 2,0`: quét hết sân bằng khoảng 640 px.
- `-1` = trái, `+1` = phải, nhìn từ sau lưng người đánh. `Command.aim` là `float`, độc lập với camera, vị trí người và bên sân. AI cũng trong `[-1, 1]`.
- Bắt chuột khi đang chơi, trả ở menu / tạm dừng / kết quả. Mất focus hoặc mất khoá chuột khi đang chơi → tạm dừng.
- Rally: `x đích = aim * (HALF_W - 0,10)`. Giao cầu: nội suy trong ô chéo (`0,23` đến `HALF_W - 0,10`), không mirror, không `abs`.
- Độ sâu giao cầu cố định theo cú (`short 2,24`, `high 6,02`, `flick 5,65` mét chuẩn).
- Vòng hồng ở độ sâu cố định (`3,35 * K`), chỉ chạy ngang; chữ trên vòng là cú mà chuột trái sẽ đánh. Vòng **không** phải điểm cầu rơi.

**Đường chuẩn không phụ thuộc `q`.** Bảng khai theo mét sân chuẩn, nhân `Court.K = 1,2` ở đúng một chỗ (`src/stroke.gd`):

| Cú | Khoảng sâu (chuẩn) | Cú sạch (trong game) | Khoảng hở trên băng (m) |
|---|---|---|---|
| clear | 5,7-6,5 | nhắm 7,80 | 1,0 |
| lift | 5,3-6,5 | nhắm 7,80 | 0,14 |
| drive | 4,0-6,2 | nhắm 7,44 | 0,08 |
| push | 2,5-4,5 | nhắm 5,40 | 0,14 |
| drop | 0,8-1,8 | nhắm 1,56 | 0,25 |
| net | 0,2-0,8 | nhắm 0,60 | 0,18 |
| block | 0,6-2,2 | nhắm 1,68 | 0,25 |
| smash | 2,0-5,3 | 28 m/s, sâu tối đa 6,36 | 0,10 |
| jump_smash | 1,5-4,8 | 32 m/s, tối đa 5,76 | 0,10 |
| half | 2,5-5,5 | 20 m/s, tối đa 6,60 | 0,13 |
| kill | 0,5-3,6 | 16 m/s, tối đa 4,32 | 0,035 |

- `clear`, `lift`, `drive`, `push`, `drop`, `net`, `block`: từ chỗ chạm mà không qua được lưới thì dời về phía đầu dễ của cú, tới độ sâu gần nhất qua được.
- `smash`, `jump_smash`, `half`, `kill`: đánh ở tốc độ danh nghĩa theo đường cắm nhất còn qua lưới, rơi đâu do đường bay; chỉ giảm tốc khi sẽ vượt độ sâu tối đa.
- Không tự đổi `smash` → `half`: Half Smash chỉ do `Q`.

**Sai số thực thi** lệch vector phóng về lực (%), góc phóng (độ) và hướng (độ), rồi chỉ còn vật lý; không gọi lại solver.

| Nguyên nhân | Bắt đầu tính khi |
|---|---|
| `behind` chạm sau người | `front` dưới 0,16 m |
| `ahead` chạm quá trước | `front` trên 0,55 (`clear`), 0,70 (cú trên đầu khác), 0,85 m (còn lại) |
| `lateral` với ngang | lệch ngang trên 0,45 m (trên đầu) hoặc 0,70 m |
| `low` chạm thấp | `drop`, `net`, `block`, `push`, `drive`, `lift`: dưới ngưỡng cao của từng cú (bảng `LOW`) |
| `balance` mất trụ | `balance` dưới 0,97 |
| `back` / `forward` / `across` đang lùi, lao tới, chạy ngang | trên 1 / 2 / 1 m/s |
| `rush` bấm muộn | dưới 8 tick trước lúc chạm (cầu nhanh: 3) |
| `dive` bay cứu | đang bay; khi đó không tính lỗi nào khác |

- Mỗi thứ tính một lần: lực nhân (xấu nhất trong `balance`/`back`/`dive`) × (xấu nhất trong `behind`/`ahead`/`lateral`/`low`) × `rush` × `forward`; góc phóng và hướng mỗi thứ lấy một nguyên nhân lớn nhất. Độ lớn theo bốn nhóm cú (nhẹ, lực, phẳng, cầu cao) nằm ở bảng `FAULT`.
- Chạm muộn hoặc trễ tay ở cú trên đầu (trừ cú nhẹ) làm ngửa vợt. `clear` trái tay từ cuối sân bị hạ trần lực. `lift` bấm muộn khi đỡ cú nhanh thì thành dài.
- Đứng vững thì trùng khít đường chuẩn. Không RNG, không phạt theo độ dài rally, không phạt phẳng trái tay, không kẹp điểm rơi vào sân.
- **Mất trụ:** phanh thường và thao tác trên không không tính; bị kéo ngược hướng đang chạy thì tính, cho tới khi đạt 3,5 m/s theo hướng mới. Tiếp đất, đứng dậy và bay cứu vẫn trừ.
- Giao cầu chưa có sai số.

**AI và bài tập:** AI chỉ chọn nút và `aim` ngang. `4 CORNERS`: trước/sau do nút quyết định.

**Số đo lúc duyệt** (cột "trước" là repo khi chưa có sai số thực thi):

| Đo | Trước | Bản duyệt |
|---|---|---|
| Lưới 8040 quỹ đạo: `NET` / Net Cord / `OUT` ngang / `OUT` dài (%) | 0 / 0 / 0 / 0 | 15,2 / 5,0 / 7,1 / 1,7 (tư thế sạch: 0 / 0 / 0 / 0) |
| CPU Easy đấu Easy: `OUT` / tổng điểm | 152 / 356 | 102 / 369 |
| CPU Medium đấu Medium: `OUT` / `NET` | 65 / 0 (376 điểm) | 21 / 5 (371 điểm) |
| CPU Hard đấu Hard: `OUT` / `NET` | 0 / 0 | 1 / 26 (375 điểm) |
| Web: việc mỗi khung p50 / p99 (ms), Chrome headless, M1 Pro | 4,7 / 7,4 · bóp CPU 4 lần: 6,6 / 14,2 | 4,7 / 7,4 · bóp CPU 4 lần: 6,8 / 13,8 |
| Một tick mô phỏng trong 6 trận CPU 21 điểm (native): p99,9 / tệ nhất (ms) | 1,0 / 34 | 0,9 / 8,1 |

Cứu net: ở 5,5 m chạy là trả được, ở 6,5 m chỉ bay cứu mới trả được. Ngoài tám quyết định của bản thử còn sửa một lỗi: phép tính hướng của `Solver._steepest` dao động ở cú chéo gắt sát lưới. Quá trình đo và phương án đã loại: [history/PLAN-AIM-AND-ERROR.md](history/PLAN-AIM-AND-ERROR.md).

#### Còn mở (đóng băng theo bản duyệt; chỉ mở lại khi Long yêu cầu)

| # | Việc | Muốn sửa thì |
|---|---|---|
| 1 | CPU Easy còn `OUT` 28%: 42/102 là `lift` dài do chạm quá trước, 38 là `lift` ra biên khi chạy ngang | đổi gameplay (`FAULT.lob`) |
| 2 | Cửa sổ chạy cứu net ở 5,5 m hẹp đi so với bản trước: 48 → 25 nhịp bấm | đổi gameplay |
| 3 | `jump_smash` / `kill` chạm quá trước vẫn qua lưới và cắm hơn cú sạch (34/60 và 8/40 điểm lưới đo; ngắn hơn trung vị 0,47 và 0,29 m) | đổi gameplay (`FAULT.power.ahead`) |
| 4 | Lao tới vẫn cộng tới 5% lực cho cú đập | đổi gameplay |
| 5 | 4/127 lỗi "lao tới" ở cú lực gần như không thấy được (điểm rơi đổi 0,12–0,29 m) | hiển thị (P3) |
| 6 | `lift` giải lâu nhất ~10 ms trong đo riêng từng lần gọi (bản trước ~1,4 ms). Trong trận CPU không tệ hơn trước nên chưa sửa; chưa đo trong WebAssembly | tối ưu, phải giữ nguyên dấu vết |
| 7 | `drop` / `net` / `block` tư thế xấu: `NET` 24–31%, `OUT` ngang 10–14% trong lưới đo | đổi gameplay |
| 8 | Số tự chọn khi làm: ngưỡng "quá trước" riêng cho `clear` 0,55 m; `kill` rơi tới 3,6 m | đổi gameplay |
| 9 | Chưa kiểm: Safari, điện thoại, máy yếu, âm thanh. Net Cord chưa rơi lại được bên người đánh | — |

#### Chưa làm

- **Đổi nút** (đổi input nên đang nằm trong vùng đóng băng): chuột trái `clear` / `lift`; chuột phải `block` / `net` / `drop`; `Q` + chuột phải `slice`; `E` `kill` / `push` / `smash` / `drive`; nhảy + `E` `jump_smash`; `Q` + `E` `half`. `slice` và `kill` bằng `E` chưa có trong code (`slice` sâu 0,5–1,3 m chuẩn).
- **Hiển thị:** vòng hồng vẫn gợi một độ sâu cố định trong khi chuột chỉ có một trục; hướng đã nêu là dải cảnh báo ngang tại `aim` kèm nhãn nguyên nhân Practice. Xét trong P3.
- Thử khoá chuột, `Esc`, `P`, mất focus trên trình duyệt thật.

---

## Sửa lỗi: CPU Easy và Medium không đỡ được quả giao ngắn

**Trạng thái:** đã có trong code (commit `39f4ef3`).

**Hiện trạng trước khi sửa & nguyên nhân:**
- Ở `src/match_sim.gd` (`reset_serve`), người đỡ đứng cách lưới `Court.SERVE_Z = 4.08 m`. Trong `src/ai.gd` (`think`), bên đỡ đứng yên suốt pha `SERVE`/`TOSS`, rồi khi cầu rời vợt vào `_rally()` lại tiếp tục chờ hết `cfg.reaction` (`Easy = 0.55 s`, `Medium = 0.32 s`) trong khi `_toward(a, hp)` vẫn giữ người ở `4.08 m`.
- Quả giao ngắn rơi nông (2,69 m từ P2.5) nên thời gian bay ngắn; hết độ trễ phản xạ, `Easy` (tốc độ `0.68`) và phần lớn trường hợp của `Medium` (`0.82`) không kịp chạy lên và trượt với `miss reach`.

**Cách sửa:**
- Chỉ sửa `src/ai.gd` (`_rally()`): thêm hằng số `const SERVE_REACTION := 0.17` và dùng `var react := minf(float(cfg.reaction), SERVE_REACTION) if m.serve_active else float(cfg.reaction)` thay cho `cfg.reaction` trong điều kiện chờ trước khi lập kế hoạch.
- Không đổi `AI.LEVELS`, không đổi phản xạ/tốc độ rally, không đổi vật lý cầu, luật, vị trí xuất phát (`reset_serve`), hay sức mạnh của `Hard` (vì `Hard` vốn có `reaction = 0.17`, `minf(0.17, 0.17) == 0.17`). Không thêm flag hay chế độ phụ; giữ 100% deterministic.

**Lý do chọn cách này:**
- Đúng với cầu lông thực tế: khi đỡ giao, người chơi đang tập trung nhìn tay người giao và sẵn sàng xuất phát ngay, không bị bất ngờ như giữa rally.
- Thay đổi nhỏ nhất (2 dòng ở đúng gốc `m.serve_active`), không cần đẩy vị trí đứng lên sát lưới nên tránh nguy cơ làm `Easy` hỏng thêm quả giao cao.

**Tiêu chí nghiệm thu (chờ Long chốt số):**
- Đo headless 40 trận (`s = 0..39`, `Match.new(21, s % 2)`, giao `AI.new(0, "hard", s*7+1)`, đỡ `AI.new(1, level, s*7+3)`), tính tỷ lệ người giao ăn điểm `"SERVICE IN"`:
  - Giao ngắn không đỡ được: `Easy <= 40%`, `Medium <= 15%`, `Hard = 0%`.
  - Giao cao không đỡ được: `Easy <= 55%`, `Medium <= 5%`, `Hard = 0%`.
- Thang độ khó trong `tests/sim.gd` (`easy > medium >= hard` trước cùng `novice`) vẫn đúng; báo số trước và sau.
- Viết test tái hiện trong `tests/regressions.gd` thấy FAIL trước khi sửa và PASS sau khi sửa; `bash tools/gate.sh` đạt `GATE 12/12 PASS`, `cases >= 14/24`.

---

## 4. Checklist Kiểm thử Bắt buộc (Chạy sau mỗi PR/Bước)

Chạy `bash tools/gate.sh` (đủ 12 bộ). Mốc `cases` là `34/34` (24 ca cũ, 10 trong đó là ca từ chối, và 10 ca trong tầm). Cách đọc kết quả và mẫu báo cáo 4 phần nằm tại `.claude/skills/gameplay-verification-and-review/SKILL.md`.

Chụp hình đối chiếu trực quan khi sửa `court_markers.gd`, `shuttle_view.gd`, `camera_rig.gd` hoặc `game.gd`:

```sh
mkdir -p /tmp/shots
godot --path . --resolution 1280x720 --write-movie /tmp/x.avi --fixed-fps 60 -- \
  --demo --fx --level=hard --shots=2.4,3.5,5.0 --out=/tmp/shots
```

---

## 5. Giai đoạn P3 — Hình ảnh & hoạt ảnh

**Trạng thái: chưa có thiết kế được duyệt. Không code P3 cho tới khi Long duyệt thiết kế ở mục này** (Long, 25/12/2026).

**Ràng buộc đã chốt:** mọi thay đổi hoạt ảnh và hiệu ứng giữ nguyên kết quả mô phỏng.
- Chỉ sửa lớp hiển thị: `char_view`, `shuttle_view`, `court_markers`, `camera_rig`, `fx`, `hud`, `sfx`, `arena`, `toon`, `ui_kit`, `input_echo` (`.gd`).
- Lớp hiển thị chỉ đọc state mô phỏng, không ghi ngược, không làm đầu vào cho gameplay.
- Hitstop nằm trong vùng đóng băng vì đổi nhịp bấm của người chơi.
- `gameplay_is_frozen` và `tests/flow.gd` phải xanh sau mỗi bước; mỗi bước đổi một thứ, Long chơi thử rồi mới sang bước kế.

**Hiện trạng đã đo (25/12/2026, 1005 lần chạm trong 3 trận CPU):**
- Hoạt ảnh vung đã chạy theo state mô phỏng (`swing_t`, `contact_pos`). Đập và giao cầu: đầu vợt trùng điểm chạm.
- 268 lần (27%) đầu vợt vẽ lệch hơn 15 cm so với điểm chạm, 19 lần hơn 30 cm (tối đa 44 cm); trung vị 13–15 cm ở `lift`, `net`, `drive`, `push`. 254/268 ca là cầu chạm sát vai vẽ dưới 0,64 m: tay trong `char_view.gd` không co ngắn hơn 0,12 m, cộng vợt 0,52 m.
- Việc hiển thị còn nợ từ P2.5: lỗi thực thi khó thấy (còn mở #5), dải cảnh báo trên vòng ngắm và nhãn nguyên nhân khi `OUT` / `NET`.

**Chưa chốt:** P3 nhắm tới điều gì (chờ Long), rồi mới đề xuất phương án.
