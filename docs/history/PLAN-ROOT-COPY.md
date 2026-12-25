> **Lưu trữ (25/12/2026).** Bản sao cũ của kế hoạch từng nằm ở gốc repo (`UPGRADE-PLAN.md`). Kế hoạch hiện hành: `docs/UPGRADE-PLAN.md`.

# Just Badminton — Kế hoạch Nâng cấp & Hoàn thiện Best-Practice

Tài liệu này là đặc tả triển khai chi tiết để nâng cấp **Just Badminton** từ nền tảng simulation 120 Hz hiện tại lên mức độ mượt, trung thực thị giác (visual-sim truth), giàu cảm giác tay ("game feel") và sẵn sàng mở rộng về sau theo chuẩn game thể thao indie trên Steam (tham chiếu triết lý trải nghiệm của *just volleyball*).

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
| P2.2 | Một phần | chờ Long điền | Đã gỡ Assist (chặng B) và xong ngắm tự do 2D, bỏ hạ cấp, mắc lưới thật, Net Cord, AI aim 2D, bỏ `Q` cho bỏ nhỏ/gài lưới (chặng C); ngắm 2D và AI aim 2D đã bị P2.5 chặng 1 thay. Còn sai số thực thi, vòng bán kính động và nhãn nguyên nhân Practice (chặng D). |
| P2.3 | Đã có | chờ Long điền | Đã thêm `src/drill.gd`, hàng `TRAINING` (`SMASH DEFENSE`, `4 CORNERS`, `SERVE`) trong `src/hud.gd`, vùng đích trên sân (`src/court_markers.gd`), và nối vào `src/game.gd` + `--drill=<id>`. |
| P2.4 | Chưa làm | Long đã duyệt (24/12/2026) | Đặc tả đã chốt; chỉ code sau khi P2.3 xong, chơi thử và commit. |
| P2.5 | Một phần (chặng 1) | đặc tả đã duyệt (24/12/2026), sai số phương án A; chặng 1 chờ Long chơi thử | Ngắm một trục ngang, độ sâu theo kỹ thuật. `12/12 PASS`, chưa commit. Audit 24/12: **NO-GO** (`NET`, Net Cord, `OUT` không còn xảy ra với người chơi; `smash`/`half`/`kill` đảo ngược chất lượng; vượt trần tốc độ). Đề xuất ở mục 5 chờ Long duyệt. |
| Đỡ giao ngắn (AI) | Đã có | chờ Long điền | Đã thêm `SERVE_REACTION := 0.17` trong `src/ai.gd`; gate `12/12 PASS` (commit `39f4ef3`). |

Các đoạn 'Vấn đề hiện tại' của mục đã có trong code mô tả tình trạng trước khi sửa.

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

## 1. Giai đoạn P0 — Sửa lệch Visual-vs-Sim, Nội suy Render & Tối ưu WebGL

> **Mục tiêu:** Mọi tín hiệu hình ảnh trên màn hình phải phản ánh đúng 100% sự thật từ simulation, loại bỏ giật cục ở mọi tần số quét / slow-mo, và triệt tiêu nguy cơ tụt FPS (frame spike) trên bản WebGL single-thread.

### P0.1 — Đồng bộ vòng báo tầm vợt & điểm ngọt (`shuttle_view.gd` ↔ `stroke.gd`)

**Vấn đề hiện tại:**
- `src/shuttle_view.gd` (`_update_halo`) quyết định bật/tắt vòng trắng và màu xanh lơ điểm ngọt bằng `m.in_reach(0)` và `m.quality_of(0)` trong `src/match_sim.gd`.
- `m.in_reach()` dùng `Athlete.REACH = 1.5 m`, trong khi lớp đánh thật `Stroke.pose()` (`src/stroke.gd`) chỉ cho chạm tối đa `Rig.REACH_MAX = 1.18 m` (cộng `Rig.LEAN = 0.125 m`) và loại các trường hợp cầu sau lưng (`behind`) hoặc nhân vật đang nằm sàn (`down`).
- Hệ quả: Người chơi thấy vòng sáng quanh cầu ở khoảng `1.2–1.5 m` hoặc cầu hơi sau lưng, bấm chuột nhưng bị hụt (`reach` / `behind`).

**Thiết kế triển khai:**
1. Trong `src/match_sim.gd`, thêm hàm duy nhất làm nguồn chân lý cho visual cue:
   ```gdscript
   ## Trả về trạng thái tiếp xúc thực tế tại tick hiện tại cho lớp hiển thị (halo).
   ## Không có tác dụng phụ lên simulation.
   func contact_cue(i: int) -> Dictionary:
   ```
   - Khi `phase == Phase.TOSS`: chỉ hợp lệ khi `i == server`, `vel.y < 0.0` và `shuttle.y <= Rig.SERVE_MAX_Y` (trả `{"reachable": true, "sweet": true, "q": 1.0}`).
   - Khi `phase == Phase.RALLY`: chỉ hợp lệ khi `last_hitter != i` và `pending.is_empty()`. Gọi thẳng:
     ```gdscript
     var a: Athlete = ath[i]
     var local := Rig.to_local(shuttle, a.side)
     if local.z <= 0.04:
         return {"reachable": false, "sweet": false, "q": 0.0}
     var p := Stroke.pose(a.steps, local, 1, true)
     return {"reachable": p.error == "", "sweet": p.error == "" and p.q >= 0.82, "q": p.q}
     ```
2. Trong `src/shuttle_view.gd` (`_update_halo`):
   - Thay `m.can_hit(0) and m.in_reach(0)` và `m.quality_of(0) > 0.82` bằng `var cue := m.contact_cue(0)`.
   - Chỉ hiện `_halo` khi `playing and cue.reachable`; bật màu xanh lơ nhấp nháy khi `cue.sweet`.
3. Dọn dẹp code thừa: Kiểm tra xem `in_reach()`, `quality_of()` trong `src/match_sim.gd` và `REACH`, `strike_point()` trong `src/athlete.gd` còn được file nào (kể cả `tests/` và `ai.gd`) sử dụng không; nếu không còn dùng thì xóa sạch để tránh tồn tại 2 nguồn chân lý song song.

**Kiểm thử & Nghiệm thu:**
- Thêm test vào `tests/regressions.gd`:
  - Đặt cầu cách vai `1.38 m` (nằm giữa `1.18 + 0.125` và `1.5`): khẳng định `contact_cue(0).reachable == false` khớp với `Stroke.pose().error == "reach"`.
  - Đặt cầu ở sau lưng (`behind`) và lúc `steps.phase == "down"`: khẳng định `contact_cue(0).reachable == false`.
  - Đặt cầu ở trước mặt trong tầm đẹp: khẳng định `contact_cue(0).reachable == true` và `sweet == true`.

---

### P0.2 — Đồng bộ công thức điểm rơi giữa Vòng ngắm hồng và `Stroke.launch`

**Vấn đề hiện tại:**
- `src/match_sim.gd` (`plan_shot`) tính tọa độ ngang bằng `aimv.x * (Court.HALF_W - 0.1) * 0.9`, trong khi `src/stroke.gd` (`launch`) tính bằng `clampf(aim.x, -1, 1) * (Court.HALF_W - 0.10) * (0.68 + 0.32 * q)` kèm drift biên khi `absf(aim.x) > 0.82`.
- Ngoài ra, `plan_shot` chỉ mô phỏng ý đồ `"safe"` (chuột trái) và không phản ánh trạng thái giữ `Q` (cắt cầu / đập nửa lực) khi cầu đang tới.

**Thiết kế triển khai:**
1. Trong `src/stroke.gd`, tách phần tính tọa độ đích khỏi `launch()` thành một hàm thuần `resolve_target(kind: String, aim: Vector2, q: float, hand: String, cut: bool, service_side := 0) -> Vector3`. (P2.2 đã bỏ hàm này và cờ `cut`: điểm rơi = con trỏ, `Q` chỉ còn đổi cú đập.)
2. Cả `Stroke.launch()` lẫn `Match.plan_shot()` đều gọi đúng `Stroke.resolve_target(...)` — đảm bảo không bao giờ lệch công thức.
3. Trong `Match.plan_shot(i: int, cursor: Vector3, mod_held := false)`:
   - Nếu đang trong `RALLY` và `Stroke.pose()` hợp lệ, dùng chính `s.q`, `s.hand` để truyền vào `Stroke.resolve_target`.
   - Truyền `binder.q_held` từ `game.gd` / `court_markers.gd` để khi người chơi giữ `Q`, nhãn trên vòng ngắm phản ánh đúng cú đập nửa lực.
   - Giữ gọn hiển thị (không nhồi 3 vòng ngắm cùng lúc lên sân gây rối mắt): vòng hồng chính vẫn thể hiện đích của cú chuẩn (`safe`), chỉ cập nhật nhãn khi trạng thái thực sự thay đổi.

**Kiểm thử & Nghiệm thu:**
- Test trong `tests/regressions.gd`: với cùng `pose`, `aim`, `cmd = "safe"`, `mod = false`, vị trí `plan_shot().tgt` (đổi sang local) phải trùng với `Stroke.launch().target` (sai số `< 1e-4 m`) khi không bị downgrade.

---

### P0.3 — Kết nối cung xanh lá dưới chân (`court_markers.gd`) vào `steps.balance`

**Vấn đề hiện tại:**
- Trong `src/court_markers.gd` (`_draw_foot`), cung xanh lá bao ngoài vòng chân luôn vẽ cứng `span := TAU * 0.78`, không phản ánh trạng thái nào của nhân vật.

**Thiết kế triển khai:**
1. Trong `src/court_markers.gd` (`_draw_foot`):
   - Đọc `var st := a.steps`.
   - Tính tỷ lệ hiển thị `ratio`:
     - Nếu `st.phase == "down"`: hiện tiến trình hồi dậy `ratio = clampf(1.0 - float(st.down) / float(Rig.DOWN_TICKS), 0.05, 1.0)` với màu cam đỏ `Color("ff6b6b")` để người chơi nhìn rõ khi nào nhân vật đứng dậy đánh tiếp được.
     - Các trạng thái khác: `ratio = clampf(inverse_lerp(0.45, 1.0, st.balance), 0.08, 1.0)`.
   - Chiều dài cung: `var max_span := TAU * 0.78`, vẽ nền tối `INK` cho toàn bộ `max_span`, rồi vẽ cung sáng với `cur_span := max_span * ratio`.
   - Đổi màu theo ngưỡng `st.balance`:
     - `>= 0.79` (đủ điều kiện choàng đầu / giữ trụ tốt): xanh lá `Color("52e86f")`.
     - `0.60 .. 0.79` (đang phanh / hồi phục): vàng `Color("ffd23f")`.
     - `< 0.60` (mất trụ nặng / đang bay cứu): cam đỏ `Color("ff6b6b")`.

**Kiểm thử & Nghiệm thu:**
- Chạy capture demo (`--demo --shots=...`) kiểm tra trực quan vòng chân khi đứng yên (xanh đầy) và khi phanh/bay cứu (thu ngắn + đổi màu). Không ảnh hưởng bất kỳ test simulation nào.

---

### P0.4 — Thêm Physics Interpolation 120 Hz → Render FPS

**Vấn đề hiện tại:**
- Simulation chạy ở 120 Hz (`_physics_process`), nhưng `src/game.gd` (`_process`) truyền trực tiếp `m.shuttle` và `m.ath[i].pos` (rời rạc theo tick) xuống `shuttle_view.gd`, `char_view.gd`, `court_markers.gd` và `camera_rig.gd`.
- Khi hiển thị ở 60 Hz / 144 Hz, trên WebGL, hoặc khi bật slow-mo (`Engine.time_scale = 0.32`), cầu và nhân vật có hiện tượng rung/giật cục nhẹ (micro-stutter).

**Thiết kế triển khai:**
1. Trong `src/match_sim.gd`:
   - Thêm `var prev_shuttle := Vector3.ZERO`.
   - Ngay đầu `tick()`, ghi `prev_shuttle = shuttle`.
   - Trong `reset_serve()`, gán `prev_shuttle = shuttle` sau khi đặt cầu vào tay người giao (tránh nội suy vệt cầu bay ngang sân lúc reset điểm).
   - Khi cầu đổi vị trí tức thời (nếu có), đồng bộ `prev_shuttle`.
2. Trong `src/athlete.gd`:
   - Thêm `var prev_pos := Vector3.ZERO`.
   - Trong `step()`, gán `prev_pos = pos` trước khi cập nhật `pos` từ `steps.feet`.
   - Trong `Match.reset_serve()`, sau khi gán `s.pos` và `r.pos`, gán luôn `s.prev_pos = s.pos` và `r.prev_pos = r.pos`.
3. Trong `src/game.gd` (`_process(dt)`):
   - Tính hệ số nội suy: `var alpha := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)`.
   - Tính vị trí hiển thị (chỉ dùng cho render, **không ghi ngược vào `m`**):
     - `var shuttle_vis := m.prev_shuttle.lerp(m.shuttle, alpha)`
     - `var ath_vis := [m.ath[0].prev_pos.lerp(m.ath[0].pos, alpha), m.ath[1].prev_pos.lerp(m.ath[1].pos, alpha)]`
   - Cập nhật chữ ký `update(...)` của `char_view.gd`, `shuttle_view.gd`, `court_markers.gd` và `camera_rig.gd` (dùng tham số mặc định hoặc truyền vị trí render) để mọi node hiển thị đều bám `shuttle_vis` và `ath_vis`.
   - Lưu ý: khi `state != State.PLAY` (đang PAUSE/MENU), đặt `alpha = 1.0` để hình ảnh đứng yên hoàn toàn.

**Kiểm thử & Nghiệm thu:**
- Thêm test vào `tests/regressions.gd`: sau `reset_serve()`, khẳng định `m.prev_shuttle == m.shuttle` và `m.ath[i].prev_pos == m.ath[i].pos`.
- Chạy `--demo --fx` kiểm tra slow-mo: cầu và nhân vật trượt mượt, không có vệt nhảy từ điểm cũ sang điểm giao mới.

---

### P0.5 — Tối ưu hiệu năng CPU cho WebGL single-thread (`solver.gd`, `hit_window.gd`, `steps.gd`)

**Vấn đề hiện tại:**
- `Solver.solve()` (`src/solver.gd`) chạy tối đa `24 attempts × 17 bisections × 520 ticks` ≈ **212.000 bước tích phân GDScript** cho *một* phương án; nếu trượt xuống chuỗi downgrade (`smash -> drive -> lift -> short_lift`), số bước lặp trong đúng 1 tick có thể gây spike frame rõ rệt trên WebGL (WASM single-thread).
- `HitWindow.preview()` (`src/hit_window.gd`) gọi `m.forecast_copy()` cấp phát `Steps` mới mỗi tick 120 Hz trong suốt thời gian chờ chạm.

**Thiết kế triển khai:**
1. **Tái sử dụng `_ghost` không cấp phát mới (`steps.gd`, `hit_window.gd`):**
   - Thêm hàm `copy_from(src: Steps) -> void` trong `src/steps.gd` sao chép toàn bộ 14 field tại chỗ. (Giữ `forecast_copy()` gọi `c.copy_from(self)` nếu test còn dùng).
   - Trong `src/hit_window.gd`, thêm `var _ghost := M.new()` và trong `preview()` gọi `_ghost.copy_from(m)` thay vì `m.forecast_copy()`.
2. **Tối ưu 2 pha cho `Solver.solve()` (`src/solver.gd`):**
   - Thêm hàm nội bộ `plane_coarse(h: float, u: float, slope: float, d: float) -> float` dùng bước `4 * H` (30 Hz, tối đa 130 bước — giảm 4× số vòng lặp).
   - Trong vòng lặp `attempt in 24`:
     - Bước 1 (lọc nhanh): gọi `plane_coarse(p.y, high, slope, d)`. Nếu `< -0.25` (chắc chắn không tới đích kể cả sai số bước thô), bỏ qua ngay không chạy bisection.
     - Bước 2 (khoanh vùng nhanh): chạy 9 bước chia đôi bằng `plane_coarse` để thu hẹp khoảng nghiệm `[low, high]`.
     - Bước 3 (tinh chỉnh chuẩn 120 Hz): mở rộng nhẹ `[maxf(0.0, low - span), minf(high_cap, high + span)]` rồi chạy **8 bước chia đôi bằng `plane()` chuẩn 120 Hz** (tổng độ phân giải vẫn tương đương `2^-17`).
     - Bước 4: kiểm tra `plane(p.y, high, slope, n) >= margin` bằng đúng bộ tích phân 120 Hz để bảo toàn 100% tính khớp giữa solver và trận đấu thật.
   - Ghi chú: Kiểm tra thật kỹ sai số trên tập 1.134 ca của `tests/accept.gd` / `tests/verify.gd` — nếu bất kỳ ca nào sai lệch quá `0.5 mm` hoặc đổi quyết định `ok/fail` so với trước, tăng biên mở rộng ở Bước 3 lên `2 * span`.

**Kiểm thử & Nghiệm thu:**
- Toàn bộ test hiện có (`verify.gd`, `accept.gd`, `sim.gd`, `cases.gd`, `paths.gd`) phải pass 100% với **cùng kết quả xác định**.
- Viết micro-benchmark nhỏ (chạy tạm qua CLI) đo thời gian `Solver.solve()` trung bình và worst-case trước/sau bằng `Time.get_ticks_usec()`: mục tiêu giảm tối thiểu **5×–10×** thời gian worst-case.

---

## 2. Giai đoạn P1 — Nâng cấp Game Feel ("Juice") & AI

> **Nguyên tắc:** Triển khai **từng mục độc lập**, mỗi mục xong để Long tự chơi thử trước khi sang mục kế tiếp.

### P1.1 — Hitstop cục bộ & Squash/Stretch cầu khi Smash / Kill

**Vấn đề hiện tại:**
- Khi đập cầu (`smash`, `kill`), game chỉ có `cam.kick()` và chữ bay — thiếu cảm giác "nặng tay" và lực nổ tại khoảnh khắc mặt vợt ép vào nút bần.

**Thiết kế triển khai:**
1. Trong `src/game.gd`:
   - Thêm `var hitstop_left := 0.0` (tách biệt với `slow_left` của điểm kết thúc rally).
   - Trong `_on_hit()`:
     - `smash` với `q >= 0.78` hoặc `kill`: đặt `hitstop_left = 0.032` (32 ms, ~2 frame ở 60 FPS).
     - `half_smash` hoặc `drive` tốc độ cao (`speed > 26.0`): đặt `hitstop_left = 0.016`.
   - **Quan trọng (không nuốt input):** Trong `_physics_process`, khi `hitstop_left > 0.0`:
     - Giảm `hitstop_left -= Flight.DT` và tạm không bước `m.tick()`, **NHƯNG** vẫn giữ nguyên trạng thái `cmd` (không gọi `cmd.clear_pulses()` trong lúc hitstop!) để bất kỳ cú bấm phòng thủ nào của người chơi trong 32 ms đó được xử lý ngay ở tick đầu tiên sau hitstop.
     - Không đổi `Engine.time_scale` bằng hitstop để tránh xung đột với `_update_slowmo()`.
2. Trong `src/shuttle_view.gd`:
   - Thêm hàm `impact_squash(strength: float)` được gọi từ `game.gd._on_hit()`.
   - Khi kích hoạt, biến dạng `bird.scale` nhẹ trong `0.07 s` (nén ngắn theo trục bay lúc mới chạm rồi giãn dài `Vector3(0.82, 1.32, 0.82) * 1.35` và hồi về `Vector3.ONE * 1.35` theo hàm mũ).

**Kiểm thử & Nghiệm thu:**
- Viết test trong `tests/regressions.gd` kiểm tra input bấm trong lúc hitstop không bị mất pulse.
- Long chơi thử 1 trận để duyệt độ dài hitstop (nếu thấy khựng quá thì giảm xuống `0.020 s`).

---

### P1.2 — Camera lùi mượt, vòng thu nhỏ quanh dấu `X` và dọn chữ che tầm nhìn

**Vấn đề (theo clip chơi thật):**
- Cầu phông cao làm camera ngửa gắt (`look.y += lift * 4.6`, `fov += lift * 8.0`): nhân vật và nửa sân nhà bị cắt mất.
- Dấu `X` hồng chỉ cho biết *vị trí* rơi, không cho biết *bao lâu nữa* cầu tới.
- Dòng gợi ý phím và chữ tên cú bay trong sân che người chơi.

**Thiết kế:**
1. `src/camera_rig.gd`: khi cầu cao hoặc sâu về sân nhà, camera lùi `BACK` thêm tối đa `3.0 m` và nâng `HEIGHT` thêm tối đa `1.0 m`; `FOV` chỉ mở tối đa `+2.0°`, `look.y` chỉ ngẩng tối đa `1.3`. Lùi ra nhanh (`4.5`), thu về chậm (`2.2`) để camera không "thở" khi phông qua lại.
2. `src/court_markers.gd`: vòng đồng tâm quanh dấu `X`, co từ `2.2` (cầu cao từ `4.5 m` trở lên) về `0.55` (cầu sát sàn), đậm dần khi cầu xuống; có viền tối để thấy rõ trên sân cam.
3. `src/hud.gd`: dòng gợi ý phím chỉ hiện ở hai điểm đầu trận.
4. `src/game.gd`: chữ bay trong sân chỉ còn `SMASH!` và `NICE!`, đặt trên đầu và lệch về phía vợt. Tên cú nằm ở hộp Practice.

**Kiểm thử & Nghiệm thu:**
- `tests/regressions.gd`: dùng `cam.unproject_position()` xác nhận chân và đầu người chơi luôn trong khung, kể cả khi cầu ở đỉnh cao.
- `tests/verify.gd` giữ hai bất biến trong bài rally: **0 frame** nhân vật người chơi bị cắt khỏi khung hình, và **0 frame** mất cầu khi cầu cao từ `6.0 m` trở xuống. Cao hơn thì cầu được phép vượt mép trên, miễn là chỉ báo cầu ngoài màn hình đang bật. Camera không vượt các giới hạn ở trên để đuổi theo cầu (Long đã chốt; cú phông đỉnh 9–13 m ra khỏi mép trên tới ~1.9 s).
- Long chơi thử các pha phông-đập và phông-bỏ nhỏ.

---

### P1.3 — Nâng cấp âm thanh procedural đậm chất cầu lông (`sfx.gd`, `game.gd`)

**Vấn đề hiện tại:**
- `src/sfx.gd` mới có các âm cơ bản (`hit`, `hit_soft`, `smash`, `jump`, `land`, `toss`, `net`, `floor`, `point`, `lose`, `tick`). Chưa có tiếng rít giày, tiếng gió khi vung hụt, tiếng dây vợt phân biệt sweet spot vs lệch tâm, và phản hồi khán giả.

**Thiết kế triển khai:**
1. Trong `src/sfx.gd` (`build()`), bổ sung các âm thanh procedural mới (vẫn 100% không dùng file asset ngoài để giữ gói web nhẹ):
   - `hit_sweet`: tiếng dây vợt căng đanh (tần số cao ~2100 Hz + harmonic ~3400 Hz + transient ngắn, đuôi vang nhẹ kiểu nhà thi đấu).
   - `hit_dull`: tiếng cầu lệch tâm / tư thế xấu (tần số thấp ~750 Hz + noise ngắn, tắt nhanh `exp(-55 * t)`).
   - `whiff`: tiếng gió vút khi vung vợt hụt (filtered noise quét biên độ hình chuông `sin(PI * t / dur)`, thời lượng `0.14 s`).
   - `squeak`: tiếng đế giày rít trên sàn gỗ (chirp tần số cao `2800 -> 3600 -> 2400 Hz`, thời lượng `0.09 s`, âm lượng nhỏ `-10 dB`).
   - `crowd_cheer`: tiếng khán giả ồ lên/vỗ tay nhẹ (noise đi qua bao hình phồng lên rồi tắt dần `0.75 s`, âm lượng vừa phải `-9 dB`).
2. Trong `src/game.gd`:
   - Phát `squeak` khi `m.ath[0].steps.phase` chuyển sang `"plant"` (kèm cooldown `0.28 s` để không lặp liên tục).
   - Phát `whiff` khi người chơi đánh hụt (khi `a.swinging and not a.swing_hit` vượt qua `Athlete.SWING_FWD` lần đầu trong cú vung).
   - Trong `_on_hit()`: chọn `hit_sweet` khi `q >= 0.85` (với cú clear/lift/drive), `hit_dull` khi `q < 0.60`, giữ `smash` cho cú đập nhưng biến thiên pitch & âm lượng rõ hơn theo `q`.
   - Trong `_on_scored()`: phát `crowd_cheer` khi `m.rally >= 10` hoặc thắng điểm bằng `smash`/`kill`.

**Kiểm thử & Nghiệm thu:**
- Long nghe thử trực tiếp (cả desktop và bản export web) để cân chỉnh `volume_db` từng kênh không bị chói tai.

---

### P1.4 — Sửa bug xác suất Dive theo tick & nâng cấp AI có chiến thuật chuỗi (`ai.gd`)

**Vấn đề hiện tại:**
- Trong `src/ai.gd` (`_rally()`), dòng:
  ```gdscript
  if not dived and a.grounded and plan_t < 0.35 and short_by > 0.35 and dist < DIVE_REACH and rng.randf() < cfg.dive * 0.015:
  ```
  tung xúc xắc ở **mỗi tick 120 Hz** — khiến xác suất thực tế phụ thuộc vào thời gian điều kiện đúng và tick rate, rất khó cân chỉnh.
- AI hiện chọn cú đánh độc lập từng quả bằng xác suất cố định, chưa biết phối hợp chuỗi 2 nhịp (ép sâu → bỏ nhỏ, gài lưới → nhảy đập).

**Thiết kế triển khai:**
1. **Sửa logic quyết định Dive 1 lần/đường cầu:**
   - Thêm biến `var _dive_decided_flight := -1`.
   - Khi `not dived and a.grounded and plan_t < 0.35 and short_by > 0.35 and dist < DIVE_REACH and m.flight_id != _dive_decided_flight`:
     - Gán `_dive_decided_flight = m.flight_id`.
     - Chỉ tung xúc xắc **1 lần duy nhất**: `if rng.randf() < cfg.dive: cmd.dive = true; dived = true`.
2. **Nâng cấp chọn cú theo bối cảnh 2 nhịp (áp dụng rõ cho Medium/Hard, không làm khó Easy):**
   - Trong `_choose_shot(m, a, o)`:
     - Nếu `cfg.tricks >= 0.1` và đối thủ đang đứng rất sâu (`depth > 0.62`, vừa phải lùi đỡ phông): tăng xác suất chọn `drop` về góc chéo đối diện `o.pos.x`.
     - Nếu `cfg.attack >= 0.2` và đối thủ đang đứng sát lưới (`depth < 0.32`): tăng xác suất `push` / `clear` sâu ra góc trống sau lưng đối thủ thay vì đánh thẳng vào mặt vợt.
     - Tránh AI đánh lặp đúng 1 góc quá 3 lần liên tiếp trừ khi đối thủ bỏ trống góc đó.

**Kiểm thử & Nghiệm thu:**
- Chạy `tests/verify.gd` và bài hiệu chuẩn AI vs AI (`hard` vẫn thắng `easy` cả hai chiều, cùng seed cho ra cùng kết quả 100% deterministic).
- Kiểm tra lại tỷ lệ thắng của `novice` bot với `easy`/`medium`/`hard` đảm bảo `easy` không bị tăng độ khó ngoài ý muốn.

---

## 3. Giai đoạn P2 — Chiều sâu Cạnh tranh, Telemetry & Chuẩn bị Phát hành

> **Điều kiện tiên quyết:** Chỉ bắt đầu sau khi P0 + P1 hoàn tất và đã có dữ liệu chơi thử từ người thật.

### P2.1 — Hiệu chuẩn `HitWindow` & `Rig` bằng dữ liệu `press_log.csv` thật

**Mục tiêu:** Thay vì đoán mò thông số, dùng dữ liệu từ 5–10 người chơi thật (mỗi người chơi tối thiểu 2 trận).

**Hạng mục:**
- Viết một script phân tích nhỏ trong `tools/` (ví dụ `tools/analyze_press_log.py`) đọc `press_log.csv` và in bảng thống kê:
  - Tỷ lệ trúng/hụt tổng thể và theo từng `reason` (`trajectory_changed`, `early_or_out_of_reach`, `behind`, `reach`, `down`).
  - Phân bố độ trễ bấm `contact_tick - press_tick`.
  - Tỷ lệ các cú bị `downgrade` (`smash -> drive -> lift`).
- Dựa trên số liệu thật:
  - Nếu `trajectory_changed` chiếm > 8% số cú hụt: cân nhắc nới nhẹ `TOL_NORMAL` trong `src/rig.gd` hoặc cho phép cập nhật vị trí mục tiêu vợt theo chuyển động nhỏ của chân trong 4 tick khóa.
  - Tinh chỉnh `RUN_FWD`, `RUN_BACK`, `WINDOW`, `LEVELS` theo cảm nhận người chơi thật.

---

### P2.2 — Ngắm tự do 2D, Sai số thực thi & Cơ chế Đâm lưới / Net Cord (Một hệ thống duy nhất)

> **P2.5 thay các phần sau (Long duyệt 24/12/2026):** mục 1 (ngắm 2D, rơi đúng con trỏ); phần bỏ `Q` ở mục 2; mục 4 (sai số có nhiễu ngẫu nhiên); phần điểm ngắm của AI ở mục 6; chỗ đặt vòng ngắm ở mục 7; mục 8 (chỉ tiêu 15-22% `OUT`/`NET`); các test và cột log của chặng D gắn với những phần trên. Chặng D chuyển thành P2.5 chặng 3. Vẫn giữ: bỏ Assist, bỏ chuỗi hạ cấp, mắc lưới thật, Net Cord, nhãn nguyên nhân ở mục 7.

**Nguyên tắc kiến trúc (cập nhật sau brainstorm):**
- **Bỏ hẳn chế độ `Assist: ON / OFF`:** Không tạo hai bộ luật song song qua nhánh `if assist` (vi phạm nguyên tắc một phiên bản duy nhất của `AGENTS.md` và làm phình logic ở `stroke.gd`, `solver.gd`, `hit_window.gd`, `match_sim.gd`, `court_markers.gd`, `ai.gd`, `hud.gd`, `settings.gd`).
- Gỡ bỏ hoàn toàn nút `ASSIST` khỏi Menu, `settings.cfg`, và xóa sạch các công tắc cứng cũ (`q < 0.72` ép `OUT`, `TAPE_SAG = 0.5`). Độ dễ/khó của game do **mức AI (`Easy / Medium / Hard`)** quyết định, còn luật ngắm và vật lý cầu chỉ có **một hệ thống duy nhất** áp dụng đồng nhất cho cả người lẫn máy.

**Đặc tả chi tiết (toạ độ hitter-local: sân đối phương có `z < 0`; độ sâu = `-z`, đơn vị mét):**
1. **Ngắm:**
   - `Rig.aim_point(world_aim, side)` trả `Vector3`: `x` kẹp trong `±(HALF_W + 0,65)`; độ sâu kẹp trong `[0,10 ; HALF_L + 0,65]`.
   - Trỏ về sân nhà được kẹp thành `0,10 m` sau lưới.
   - Điểm rơi = con trỏ, giống nhau cho cả 3 nút. Bỏ `DEPTH` và hệ số ngang `0,68 + 0,32q` với cú rally.
   - Giao cầu giữ nguyên `serve_target`: vẫn dùng `DEPTH` của 3 cú giao, vẫn vào đúng ô chéo, không có sai số.
2. **Chọn cú:**
   - `Stroke.choose()` giữ nguyên. Bỏ chuỗi hạ cấp `smash -> drive -> lift` và `short_lift`.
   - `Q` chỉ còn tác dụng với cú đập (đập nửa lực). Bỏ cú cắt của `drop` và `net` (cờ `cut`, cột `cut` trong CSV, nhãn "Ve cắt" / "Cắt bỏ nhỏ" / "Vê lưới"): khi điểm rơi = con trỏ, ngắm ngắn (dưới 3 m) thì có `Q` hay không cầu bay gần như trùng nhau; ngắm sâu thì `Q` chỉ làm cầu bổng và chậm hơn, việc của chuột trái. Long duyệt ngày 24/12/2026.
3. **`Solver.solve()` và `refly()`:**
   - `Solver.solve()` dò góc phóng từ phẳng lên, bước `0,32/d` (`d` = khoảng cách ngang tới đích):
     - Góc đầu = `max((rise - p.y)/d, (margin - p.y)/n)` như hiện nay, nhưng không vượt góc tối đa.
     - Góc tối đa:
       - `smash`, `jump_smash`, `half`, `kill` = `0` (không đánh ngửa lên);
       - `drop`, `net`, `block`, `push`, `drive` = `max(góc đầu, (rise - p.y)/d) + 3,5/d`;
       - `lift`, `clear` và các cú giao = như trên nhưng `+ 7,36/d`.
     - `"half"` luôn phóng ở góc `0` (thiếu luật này thì `Q + E` ra đúng đường bay của `E`).
     - Góc đầu tiên vượt lưới với đủ `margin` → `clean = true`.
     - Không góc nào vượt → vẫn phóng ở góc tối đa tới đúng con trỏ, `clean = false`. Vật lý sẵn có trong `src/match_sim.gd` quyết định `NET`, `Net Cord` hay qua. Không báo hụt, không đổi cú.
   - `refly(p, target, slope)`: giữ góc phóng, tìm tốc độ để rơi đúng `target`, không xét lưới, trần `78 m/s`. Ngoài tầm thì tăng góc `0,1` mỗi lần tới `0,9`; vẫn không tới thì đánh hết lực. Tốc độ không bao giờ âm.
   - Tốc độ tính: thử góc đầu, rồi góc tối đa (hỏng thì thoát ngay), rồi mới dò ở giữa. Khi tìm tốc độ, dừng ngay lúc độ cao qua lưới thấp hơn `margin`. Không đổi sang dò nhị phân theo góc (đã thử, chậm hơn).
   - **Cơ chế Net Cord (đã có trong `src/match_sim.gd`):** Tại điểm cắt lưới `cr` trong `_play()`, nếu `absf(cr.x) <= POST_X`, `cr.y` nằm trong vùng mép trên băng lưới (`[NET_H - 0.035, NET_H + 0.015]`) và tốc độ tiến đủ mạnh (`absf(vel.z) > 3.5`), cầu bật nhẹ qua mép lưới với vận tốc bị hãm mạnh, đặt vị trí vượt qua mặt lưới để không dính lặp ở tick kế tiếp, phát `net_touched`, cập nhật lại dự đoán cho bên nhận và cho rally tiếp tục.
4. **Sai số (luật liên tục, áp dụng như nhau cho người và máy):**
   - `e = q - (0,10 nếu cầu tới nhanh) - clamp((rally - 12) * 0,01, 0, 0,10)`
   - `r = 1,60 * clamp((0,85 - e) / 0,40, 0, 1)` (mét, bán kính vòng; liên tục về `0` khi `e >= 0,85`).
   - `late = clamp((0,42 - front) / 0,42, 0, 1)`
   - `bias.x = 0,8 * late`, về phía tay vợt (trái tay: ngược dấu).
   - `bias.y = -0,35 - 0,45 * late`, trái tay thêm `-0,35` (âm = ngắn).
   - Cầu tới nhanh: `bias.y = +0,9` với `"safe"`, `-0,35` với hai nút kia. Kẹp độ dài `bias <= 1`.
   - `noise` = điểm đều trong hình tròn bán kính `1`, RNG gieo bằng `hash(Vector2i(match_seed, flight_id))`.
   - `lệch = (0,7 * bias + 0,3 * noise) * r`; `đích thật = con trỏ + lệch`, độ sâu tối thiểu `0,05`.
   - Cú có `r > 0`: giải `solve()` cho con trỏ, rồi `refly()` tới đích thật với **cùng góc phóng**.
   - `Match._init` nhận thêm `match_seed = 0`. `game.gd` tạo seed một lần mỗi trận và ghi vào log.
5. **Cửa sổ bấm:**
   - Một bộ duy nhất: `WINDOW_ASSIST` (`39`) → `WINDOW_ATTACK`, `TOL_EASY` (`0,115`) → `TOL`, xóa `TOL_NORMAL`.
6. **AI (`src/ai.gd`):**
   - Giữ cách chọn cú và biến `t`; chỉ đổi cách ra điểm ngắm.
   - `AIM_DEPTH`: `clear 6,15`; `lift 5,88`; `drop 1,52`; `net 0,81`; `block 2,10`; `push 3,55`; `drive 5,55`; `kill 2,20`; `smash 4,85`; `short_smash 4,19`.
   - `ay = (lerp(0,6, HALF_L - 0,4, t) - 3,35K) / 3,35K`
   - `độ sâu = min((AIM_DEPTH + ay * (0,24 nếu net, còn lại 0,78)) * K, HALF_L - 0,45) + rand(±hand) * 0,5`; tối thiểu `0,3`.
   - Ngang: thay `rand(±err) * 0,7` bằng `rand(±hand)`, kẹp `±(HALF_W + 0,65)` ở cả 3 chỗ tính `tx`.
   - `hand` (m), thêm vào `LEVELS`: `easy 1,25`; `medium 0,95`; `hard 0,60`; `novice 1,05`. `err` giữ cho các việc khác.
7. **Hiển thị & Nhãn Practice:**
   - Vòng hồng nằm đúng con trỏ đã kẹp (lúc giao cầu: `serve_target`).
   - Bán kính vẽ = `max(cỡ vòng hiện nay, r)`.
   - `plan_shot` trả thêm `radius`. Cầu chưa vào tầm: dùng `q = steps.balance`. Trong tầm: dùng `q` của `pose`.
   - Bấm muộn còn bị trừ `q` tối đa `0,14` nên `r` thật có thể lớn hơn vòng vẽ trước khi bấm tối đa `0,56 m`.
   - Nhãn Practice khi `OUT`/`NET` (đặt trong `src/outcome.gd`), lấy lý do đầu tiên đúng:
     - `OUT`: con trỏ ngoài vạch → `"Ra ngoài: ngắm quá vạch"`.
     - `NET`: `clean = false` → `"Mắc lưới: ngắm quá sát lưới"`.
     - Còn lại: `"Ra ngoài: "` hoặc `"Mắc lưới: "` + `đỡ cú nhanh` / `bấm muộn` / `chạm muộn` / `trái tay` / `mất trụ` / `đuối sức`.
8. **Mục tiêu:**
   - `medium-medium` và `hard-hard` có **15–22%** số điểm kết thúc bằng `OUT`/`NET`, **không** tính điểm kết thúc ngay ở cú giao.
   - Bản thử (48 trận mỗi cặp): `17,4%` và `17,0%`; Net Cord `1,5–3,8` lần mỗi 100 điểm.
9. **Giới hạn đã biết:**
   - Nâng cầu (`lift`) chỉ cần qua mép lưới `0,14 m` như `drop`/`block` (trước là `0,74`). Trước đó nâng từ sát lưới bị đẩy lên quá cao: rơi ngắn `1–2 m`, hoặc `2,1–2,8 s` mới xuống lại tầm đập, trong khi ngoài đời khoảng `1,6 s`. Long duyệt 24/12/2026.
   - Chạm cầu cách lưới dưới khoảng `0,3 m` mà nâng rất sâu thì cầu vẫn rơi ngắn: chạm càng thấp, càng sát lưới thì càng ngắn.

**Thứ tự làm (hết mỗi chặng phải dừng, báo cáo, chờ Long trả lời):**

Bản tham chiếu đã chạy được, chỉ đọc, có thể đã bị máy dọn: `/private/tmp/claude-501/s/491440436875/scratchpad/p22/`. Không chép nguyên file (còn sót `relaxed`, `set_assist`, comment cũ). Nếu mất, làm theo đặc tả trên.

**Chặng B: gỡ Assist (chỉ làm khi Long đã duyệt đặc tả)**

- Giữ đúng hành vi Assist ON hiện nay. Xoá trong settings.gd, hud.gd (nút, signal, câu trợ giúp), game.gd,
  match_sim.gd, hit_window.gd, stroke.gd, solver.gd (sag), rig.gd (RISK_*, TAPE_SAG), telemetry.gd,
  tools/analyze_press_log.py, README.md. settings.cfg cũ còn khoá assist vẫn phải đọc được.
- Xoá các test chỉ kiểm Assist OFF hoặc nút Assist; giữ test Net Cord. tests/accept.gd bỏ vòng lặp assist.
- Đổi cột CSV: xem telemetry xử lý file có header cũ thế nào. Không được làm mất press_log.csv cũ của Long.
- Nghiệm thu: các dòng tỷ số AI mà tests/verify.gd in ra phải GIỐNG HỆT trước khi sửa. Ghi lại trước khi bắt đầu.
- `grep -rni assist src tests tools README.md` không còn kết quả nào thuộc tính năng này. DỪNG.

**Chặng C: mục 1, 2, 3, 6 và vị trí vòng ngắm**

Viết test trong tests/regressions.gd trước và cho thấy nó fail, rồi mới sửa:
- q >= 0,85, nhiều vị trí chạm cách lưới từ 0,6 m, cả 3 nút: cầu qua lưới thì rơi cách con trỏ dưới 0,01 m;
- trỏ ngoài vạch -> OUT;
- đập từ z = 6,5, cao 2,2, trỏ sâu 1,0 -> rời vợt, kind vẫn là smash, kết quả NET;
- Q + E và E cùng điểm ngắm có đường bay khác nhau; không cú nào bay về sân nhà.
Test cũ phải đổi theo luật mới:
- tests/paths.gd, test_downgrade_is_reported_as_what_happened: 3 kiểm tra "smash -> drive" đổi thành smash thật và NET.
- tests/paths.gd, `test_q_pairs`: hai cú nay có cùng điểm rơi, nên dòng "Q changes the flight" so vận tốc `m.vel` ngay lúc đánh thay cho `landing`. Chỉ cặp `E` / `Q + E` phải khác nhau; hai cặp chuột phải (`drop`, `net`) phải giống hệt.
- accept.gd, cases.gd, regressions.gd: launch()/tick() nhận Vector3 thay Vector2, resolve_target không còn.
- accept.gd "every intent lands legally": đổi thành "rơi đúng con trỏ hoặc mắc lưới".
- Test so sánh solver: viết lại hàm đối chiếu theo luật mục 3.
Không nới ngưỡng hay xoá test nào khác chỉ để cho xanh; nếu thấy cần, dừng và hỏi.
Bỏ cột `downgrade` trong CSV, thêm `clean`; cập nhật tools/analyze_press_log.py. DỪNG để Long chơi thử.

**Chặng D: mục 4, bán kính vòng và nhãn ở mục 7**

Test trước:
- q < 0,85: cầu qua lưới thì rơi cách con trỏ không quá r + 0,01 m;
- cùng seed cho trận giống hệt; khác match_seed cho trận khác;
- plan_shot().radius bằng r lúc đánh khi cùng thế người và không bị phạt bấm muộn;
- mỗi nhãn nguyên nhân có một ca kiểm tra;
- 8 trận medium-medium và 8 trận hard-hard, seed cố định: tỷ lệ theo mục 8 nằm trong 10-27%
  (dải rộng hơn mục tiêu vì ít trận). Báo riêng số đo với ít nhất 24 trận mỗi cặp.
Thêm cột `radius` vào CSV. Cập nhật README, bảng trạng thái và đoạn P2.2 trong senior-game-architect/SKILL.md. DỪNG.

Sau chặng B, C, D: chạy `bash tools/gate.sh` đủ 12 bộ, báo thời gian `launch()` trung bình và p99 trước/sau, ghi rõ test nào đã đổi và vì sao. WebGL chưa đo thì ghi "chưa đo".

**Kiểm thử & Nghiệm thu:**
- Gỡ sạch code/UI/setting của `Assist ON/OFF`; kiểm tra không còn nhánh `if assist`.
- Test deterministic trong `tests/regressions.gd`:
  - Ngắm tự do 2D ở trạng thái đứng vững (`q >= 0,85`): cầu rơi đúng tâm vòng hồng (kể cả khi trỏ ra ngoài vạch → `OUT`).
  - Đứng cuối sân trỏ đập sát lưới: cầu rời vợt thật và chạm lưới (`NET`) thay vì bị hạ cấp thành `lift` hay báo hụt.
  - Net Cord: chạm thấp dưới băng lưới → `NET` fault; chạm đúng mép trên băng lưới → lăn qua sân đối phương, không dính lặp và rally tiếp tục.
  - Mô phỏng AI vs AI nhiều trận giữ 100% deterministic theo seed và đạt dải tỷ lệ lỗi mục tiêu.

---

### P2.3 — Practice Drills (Chế độ tập bài chuyên biệt)

**Trạng thái:** Đặc tả đã chốt đủ 3 bài (Long duyệt 24/12/2026), chuẩn bị triển khai.

**Mục tiêu:** Khắc phục đúng điểm yếu mà tác giả *just volleyball* thừa nhận khi mới phát hành (người mới chưa có bài tập riêng để luyện phản xạ từng kỹ thuật).

**Thiết kế chung:**
- Menu thêm hàng `TRAINING` với 3 bài: `SMASH DEFENSE`, `4 CORNERS`, `SERVE` (đặt ở `y ≈ 380–445`, đẩy khối `help` xuống `y ≈ 460–670` trong khung `1280×720`). Mỗi bài đúng **10 quả**.
- HUD trong bài tập: bộ đếm quả `n/10`, số quả **"trả được"** (qua lưới, trong sân), số quả **"đúng vùng"** (chỉ tính khi đã trả được), vùng đích vẽ trực tiếp trên sân, và sau mỗi quả hiện một dòng lý do trượt. Hết bài hiện màn kết quả với `AGAIN` / `MENU`. `P` / `Esc` vẫn tạm dừng như trận thường.
- Nhãn Practice (`echo.show_result`) **luôn bật** trong bài tập.
- Quả đầu đặt người tập ở giữa sân; các quả sau người tập **tự chạy về** (tập hồi vị), không dịch chuyển tức thời. Máy đợi khoảng `1.2 s` và đợi người tập đứng dậy nếu vừa `dive` rồi mới phát quả kế tiếp.
- Dùng chung vật lý, cửa sổ bấm, ngắm tự do 2D và luật như trận thật.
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
- Điều kiện **đạt**: phải đúng **cả vùng lẫn loại cú** — góc trước đánh bằng chuột phải, góc sau đánh bằng chuột trái (vì cú đánh đi đúng chỗ ngắm, chuột trái ngắm sát lưới vẫn rơi đúng góc trước nhưng ngoài đời sẽ biếu đối thủ đập).

**Bài 3 — Giao cầu (`SERVE`):**
- Luân phiên ô phải/trái. Trình tự 10 quả: 4 giao ngắn (chuột phải), 3 giao cao (chuột trái), 3 giao vút (E). Máy không đỡ.
- Vùng đích đổi mỗi quả: sát chữ T (`|x|` trong `[0.25, 1.3]`) hoặc sát biên (`|x|` trong `[1.8, 3.0]`).
- Độ sâu vùng đích:
  - Giao ngắn: `2.44–2.70 m` (dải `Stroke.serve_target` cho phép: `2.44–2.98 m`).
  - Giao cao: `>= 7.0 m` (dải `Stroke.serve_target` cho phép: `6.29–7.90 m`).
  - Giao vút: `>= 6.5 m` (dải `Stroke.serve_target` cho phép: `5.84–7.72 m`).
  - Biên ngang `Stroke.serve_target` cho phép: `|x|` trong `[0.23, 3.01] m` (`HALF_W - 0.10 = 3.008 m` với `K = 1.2`).

**Kiến trúc kỹ thuật (đã chốt với Long):**
- Tạo file simulation thuần `src/drill.gd`: không đọc node render, mọi ngẫu nhiên dùng RNG gieo từ `(bài, lần chơi)` để giữ 100% deterministic.
- Máy phát đi đúng đường cú đánh thật: dựng `pose`, gọi `Stroke.launch()` rồi commit qua `Match._commit_shot()` (giống `_serve_contact` trong `src/match_sim.gd`), tuyệt đối không tự gán vận tốc cầu. Ở quả 4–10 của Bài 1, bấm `jump` thật cho máy bật lên rồi đánh gần đỉnh (`~0.3 s` sau khi bật).
- `Match` của bài tập đặt `target_score = 30` (không lấy số điểm trong cài đặt để trận không tự kết thúc giữa bài), đặt `server = 0` và `score[0] = <số thứ tự quả>` trước mỗi quả (để `award()` không đổi quyền giao và `lane_x(0)` / `bounds_for(0)` luân phiên ô giao đúng luật mà không giảm điểm).
- Chặn `Match.tick()` tự gọi `reset_serve()` sau `1.9 s` kể từ `award()` khi ở chế độ bài tập mà không đổi luật hay luồng trận thường.
- **Lý do trượt 1 dòng:** không thêm hàm vào `src/outcome.gd` và không làm gì của P2.2 Chặng D. Chạm và trượt cửa sổ bấm vẫn dùng `Outcome`; `src/drill.gd` đổi sẵn `reason` từ signal `scored(winner, reason)` (`"OUT"`, `"NET"`, `"OWN SIDE"`) sang tiếng Việt và thêm `"Sai vùng"` / `"Sai nút"`.
- Trong `src/game.gd`: mọi lần đổi `Match` đi qua `new_match(reason)`; bỏ qua kiểm tra `hud_mismatch` trong `_process` khi đang ở bài tập; `_dump_log()` không ghi `press_log.csv`, không gọi `_save_prefs()`; tắt `hud.chat()`, quip và `_begin_slowmo()`; thêm tham số CLI `--drill=<tên>` gọn như `--demo` để chụp ảnh nghiệm thu.

**Nghiệm thu:**
- Thêm test vào `tests/regressions.gd` (giữ nguyên 12 bộ trong gate), viết test trước thấy FAIL rồi mới code:
  - Với mỗi bài: bot bấm chuẩn **bằng `Command` qua cửa sổ bấm thật** (không gán thẳng kết quả) đạt `10/10`; không bấm đạt `0/10`. Nếu bot không đạt `10/10` thì báo số đo, không tự nới vùng/cửa sổ hay giảm tốc độ cầu.
  - Cùng seed và input cho cùng kết quả; `press_log` không tăng thêm dòng.
  - Bài 2: đánh đúng vùng nhưng sai nút không được tính đạt.
- `bash tools/gate.sh`: `GATE 12/12 PASS`, `cases` không dưới `14/24`.
- Chụp ảnh từng bài ở cả **Gym** và **Nationals** (`--drill=`, `--shots`, `--out`) và chụp ảnh **Menu**: nhân vật không bị cắt khỏi khung, chữ không che sân, khối `help` trên menu không bị cắt.

---

### P2.4 — Replay Mode gọn nhẹ (Tiền đề cho Online PvP)

**Trạng thái:** Long đã duyệt (24/12/2026); **chỉ code sau khi P2.3 xong, đã được chơi thử và commit.**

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
- `bash tools/gate.sh`: `GATE 12/12 PASS`, `cases` không dưới `14/24`.
- Báo cáo sau khi làm: file đã đổi, dòng `GATE` và `x/24`, thời gian nhảy pha và dung lượng RAM đo được, đường dẫn ảnh, phần chưa kiểm được (ví dụ bản web), checklist 1–2 phút.

**Không làm:** commit/push/deploy; lưu hay chia sẻ file; online; camera tự do; chỉnh sửa replay.

---

### P2.5 — Ngắm một trục ngang & độ sâu theo kỹ thuật

**Long chốt ngày 24/12/2026:** người chơi chỉ quyết định đi đâu, đánh sang hướng nào (trái/phải), dùng cú gì và lúc nào. Độ sâu do cú đánh, tư thế và chất lượng chạm quyết định. Cầu vẫn bay theo vật lý sau khi chạm: không sửa quỹ đạo giữa không trung, không tự nhắm vào chỗ trống, không sai số ngẫu nhiên vô lý.

**Trạng thái:** Long duyệt đặc tả ngày 24/12/2026. **Chặng 1 đã code, chờ Long chơi thử.** Long yêu cầu làm ngay khi P2.3 chưa commit; mốc P2.3 giữ ở `../just-badminton-p23.patch`. `SENS` và công thức độ sâu là giá trị khởi đầu, chỉnh sau khi chơi thử.

**Kết quả chặng 1 khác giả định của mục 2:** ở ca không có độ sâu `clean`, đường bay bắn ra luôn qua lưới, nên `NET` trong rally gần như không còn (AI đấu AI: 5–13% → 0%). Audit (`docs/generated/aiming-audit.md`) còn thấy: tư thế xấu riêng lẻ gần như không đổi đường cầu; `smash`/`half`/`kill` mất trụ cắm hơn đứng vững; đường dự phòng vượt trần tốc độ. Cách sửa đề xuất ở mục 5; chờ Long duyệt.

#### 1. Ngắm
- Chỉ đọc chuột theo trục X. Di chuột trong trận: `aim = clamp(aim + dx / bề_rộng_viewport * 2 * SENS, -1, 1)`, không nhân `delta`.
- `-1` = trái, `+1` = phải, nhìn từ sau lưng người đánh. `Command.aim` đổi từ `Vector3` sang `float`, độc lập với camera, vị trí người và bên sân.
- Bắt chuột (`MOUSE_MODE_CAPTURED`) khi đang chơi, trả chuột ở menu / tạm dừng / kết quả. Mất focus hoặc mất khoá chuột khi đang chơi → tạm dừng.
- `SENS = 2,0`: quét hết sân bằng khoảng 640 px. `1,0` như mẫu cần 1280 px, chậm hơn nhiều so với hiện nay. Chỉnh sau khi chơi thử, chưa làm thanh chỉnh trong menu.
- Rally: `x đích = aim * (HALF_W - 0,10)`, luôn trong vạch. Gạt hết chuột sang một bên không được tự thành `OUT`.
- Giao cầu: `x = lerp(mép_trái, mép_phải, (aim + 1) / 2)` trong ô chéo (`0,23` đến `HALF_W - 0,10`). Không mirror, không `abs`. Độ sâu giao cầu cố định theo cú (`short 2,24`, `high 6,02`, `flick 5,65`, nhân `K`); người chơi không còn chỉnh nông/sâu khi giao.
- Vòng hồng ở độ sâu cố định giữa sân đối phương (`3,35 * K`), chỉ chạy ngang; lúc giao cầu nằm ở độ sâu của cú giao. Chữ trên vòng vẫn là cú mà chuột trái sẽ đánh. Vòng **không còn** là điểm cầu rơi.

#### 2. Độ sâu
Bảng khai một lần theo mét sân chuẩn và nhân `Court.K = 1,2` (= `HALF_L / 6,7`) ở đúng một chỗ, không nhân hai lần, như `DEPTH` và `AIM_DEPTH` cũ. Không nhân thì `clear 5,7-6,5` rơi giữa sân sau (vạch cuối ở `8,04`).

| Cú | Ngắn-sâu (chuẩn) | Trong game | Chạm tốt thì |
|---|---|---|---|
| clear | 5,7-6,5 | 6,84-7,80 | sâu |
| lift | 5,3-6,5 | 6,36-7,80 | sâu |
| drive | 4,0-6,2 | 4,80-7,44 | sâu |
| push | 2,5-4,5 | 3,00-5,40 | sâu |
| drop | 0,8-1,8 | 0,96-2,16 | ngắn |
| slice (`Q` + chuột phải) | 0,5-1,3 | 0,60-1,56 | ngắn |
| net | 0,2-0,8 | 0,24-0,96 | ngắn |
| block | 0,6-2,2 | 0,72-2,64 | ngắn |
| smash | 2,0-5,3 | 2,40-6,36 | ngắn (cắm hơn) |
| jump_smash | 1,5-4,8 | 1,80-5,76 | ngắn |
| half | 2,5-5,5 | 3,00-6,60 | ngắn |
| kill | 0,5-2,0 | 0,60-2,40 | ngắn |

Công thức, một hàm trong `src/stroke.gd`, không thêm class:
- `s = clamp((q - 0,45) / 0,40, 0, 1)`; `muốn = lerp(đầu_kém, đầu_tốt, s)`. `q` đã gồm mất trụ, đuối tầm, chạm sớm/muộn; không thêm hệ Perfect/Good riêng.
- Đầu dễ qua lưới: `clear`, `lift` là đầu ngắn; còn lại là đầu sâu.
- Thử `Solver.solve()` lần lượt ở `muốn`, giữa `muốn` và đầu dễ, đầu dễ; lấy lần `clean` đầu tiên. Không lần nào qua → bắn ở đầu dễ, vật lý quyết định `NET` / Net Cord. Không đổi cú.

Đã đo lại (audit mục 3.3): với `drop`, `net`, `block`, `smash`, `jump_smash`, `half`, `kill`, đầu "chạm tốt" **không** qua được lưới ngay cả từ tư thế hoàn hảo (ví dụ `smash` muốn 2,40 m, nông nhất đánh được 4,65–5,50 m). Bước thử ở trên che chỗ này và gây lỗi đảo ngược chất lượng. Đếm riêng các ca không có quỹ đạo `clean` ở cả ba độ sâu và ghi cách xử lý vào báo cáo.

#### 3. Chọn cú (chặng 2)
| Nút | Cú |
|---|---|
| Chuột trái | `clear` (cầu cao) / `lift` |
| Chuột phải | `block` (cầu nhanh) / `net` (sát lưới) / `drop` |
| `Q` + chuột phải | `slice` ở chỗ đáng lẽ là `drop` |
| `E` | `kill` (sát lưới, cầu cao) / `push` (sát lưới) / `smash` / `drive`; cầu thấp → `block` hoặc `lift` |
| Nhảy + `E` | `jump_smash` |
| `Q` + `E` | `half` |

Đổi so với hiện tại: `kill` chuyển từ chuột trái sang `E`; chuột trái khi đang nhảy không còn ra `smash`/`half`. (Hiện AI định `kill` thì bấm `E` và ra `push`; đổi này sửa luôn.) Không đủ điều kiện thì `choose()` chọn cú thay, chữ trên vòng và nhãn Practice ghi đúng cú đã đánh. Thêm gợi ý `Q` vào HUD.

#### 4. AI và bài tập
- AI dùng chung luật: chỉ chọn nút và `aim` ngang; bỏ `AIM_DEPTH` và phần tính độ sâu. Giữ `hand` (lệch ngang).
- `4 CORNERS`: trước/sau giờ do nút quyết định, vùng đích giữ nguyên; `kill` chuyển sang tính là nút `E` (chặng 2).
- `SERVE`: giao ngắn rơi `2,69` m mà vùng đến `2,70` m → nới mép sâu lên `2,90`.

#### 5. Sai số (chặng 3) — đường lý tưởng, rồi lệch lúc thực thi

**Trạng thái: đề xuất ngày 24/12/2026 sau audit, chờ Long duyệt. Chưa code.** Bằng chứng: `docs/generated/aiming-audit.md`.

**Công thức đề xuất trước đó bị rút:** sai số bằng 0 với từng lỗi đơn (chạy, muộn, rướn, trái tay, bấm muộn), phạt trùng khi gộp, phạt theo độ dài rally, và áp ngay trong vòng 3 độ sâu nên vẫn cứu cú.

Nguyên tắc giữ nguyên (đã duyệt, phương án A): cùng tư thế và input thì sai y như nhau; không RNG; không kẹp điểm rơi vào sân; không ép tỷ lệ `NET`/`OUT`, chỉ đo và ghi.

**A1. Trần tốc độ (làm trước, riêng).** Đường dự phòng của `Solver.solve()` không vượt trần trong `PROFILE`. Không đổi số nào trên lưới đo, 195 cú phát lại và AI đấu AI; chỉ đổi các ca hiếm không tìm được đường (`lift` 78 → 48 m/s), những ca đó sẽ ngắn hoặc mắc lưới. Test trước: ca `p=(0.32, 0.60, 0.21)`, đích `(-1.34, 0, -6.36)`, `lift`.

**A2 + B (làm trong cùng một lần; tách ra là vỡ game: chỉ bỏ vòng thử thì AI đấu AI 48–90% `NET`).**

1. **Đường lý tưởng** = cú mà người đứng hoàn hảo đánh được từ điểm chạm đó. Độ sâu **không phụ thuộc `q`**: `clear`, `lift`, `drive`, `push` lấy đầu sâu; `drop`, `net`, `block`, `smash`, `jump_smash`, `half`, `kill` lấy độ sâu `clean` nông nhất, không nông hơn đầu ngắn của bảng mục 2. Tối đa 4 lần `solve()`; đo trung bình và p99 trước/sau, vượt ngân sách thì dừng và báo.
2. **Thực thi:** lệch ba đại lượng của vector phóng — **lực** (nhân), **góc phóng** (độ), **hướng** (độ). Sau đó chỉ còn vật lý; **không gọi lại solver**, không đổi độ sâu.
3. **Mỗi nguyên nhân tính một lần, không đi qua `q`:**

| Đo lúc chạm | Lực | Góc phóng | Hướng |
|---|---|---|---|
| Chạm sau vị trí lý tưởng (`front`), cú trên đầu | giảm | ngửa (bổng, thiếu sâu) | — |
| Như trên, cú dưới tay hoặc sát lưới | giảm | cụp | — |
| Mất trụ (`balance`) | giảm | cụp | — |
| Với quá tầm (`radius`) | giảm | — | về phía với |
| Đang chạy ngang | — | — | theo chiều chạy |
| Đang lùi / đang lao tới | giảm / tăng | — | — |
| Bay cứu | giảm mạnh | ngửa | — |
| Đỡ cú nhanh mà đẩy sâu | tăng | — | — |
| Cầu sát sàn | — | cụp (`net`, `drop`, `block`) | — |

- Trái tay: không phạt phẳng; chỉ hạ trần lực của `clear` trái tay từ cuối sân. Không có phạt theo rally.
- Cú nhẹ (`drop`, `net`, `block`) sai chủ yếu bằng góc: yếu 5% đã mắc lưới.
- Đứng vững (mọi đại lượng trong ngưỡng sạch) → trùng khít đường lý tưởng.
- Mỗi nguyên nhân riêng lẻ ở mức tối đa phải đổi điểm rơi ít nhất `0,3` m hoặc hướng ít nhất `1°` ở các cú nó tác động.
- Lỗi không nhất thiết mất điểm ngay (thiếu lực ở `clear` ra cầu ngắn giữa sân).
- Người và AI chịu cùng luật. Giao cầu chưa có sai số (giữ P2.2).

**Hằng số chưa chốt.** Dựng bản thử ngoài repo trước, nộp cho Long: bảng cú × tư thế, `NET` / Net Cord / `OUT` ngang / `OUT` dài / cầu ngắn, AI đấu AI, 195 cú phát lại, p99. Duyệt số xong mới đụng `src/`. Điểm cần canh: `clear`/`lift` lý tưởng rơi 7,80 m, cách vạch 0,24 m, nên chỉ mạnh 4% là `OUT`.

**Long cần quyết:**
1. Bỏ `muốn = lerp(đầu_kém, đầu_tốt, s)` ở mục 2: tư thế và chất lượng chạm tác động qua sai số thay vì chọn đích khác.
2. Bỏ đổi `smash`/`jump_smash` → `half` theo `q`. Giữ `Q` chủ động; `E` với cầu thấp vẫn thành `lift`/`block`.

**Hiển thị (chặng riêng, sau khi Long chơi thử A2 + B):** vòng hiện tại gợi độ sâu trong khi chuột chỉ có một trục. Thay bằng dải cảnh báo ngang tại `aim`: vững thì gọn; đang chạy mở rộng; mất trụ đổi màu; rướn cứu viền đứt; có ký hiệu nguy cơ lưới. Kèm nhãn nguyên nhân Practice của P2.2 mục 7.

**Test viết trước:** tư thế sạch ra đúng đường lý tưởng; từng nguyên nhân riêng lẻ lệch đúng đại lượng và đúng chiều; `smash`/`half`/`kill` tư thế xấu không cắm hơn tư thế tốt; không tốc độ nào vượt trần; `NET`, Net Cord, `OUT` đều tái hiện được ở cả hai bên sân; cùng input cho cùng kết quả. Test cũ đòi rơi đúng đích thì dựng tư thế sạch, không nới ngưỡng; không làm được thì dừng và hỏi.

**Phạm vi:** `solver.gd` (A1), `stroke.gd`, `hit_window.gd`, `match_sim.gd`, test, README. Không đụng tốc độ chạy, tầm với, cửa sổ bấm, độ khó AI, nút bấm.

#### 6. Thứ tự làm (hết mỗi chặng dừng cho Long chơi thử)
Chặng 1 đã code. P2.5 xong trước P2.4 (replay ghi `Command`), không làm song song.

**Đề xuất, chờ Long duyệt:** A1 → bản thử sai số và duyệt số → A2 + B → chơi thử → hiển thị → đổi nút (mục 3) → đồng bộ hoạt ảnh.

1. **Ngắm một trục + độ sâu theo cú** (mục 1, 2, 4). Chưa đổi nút, chưa thêm sai số.
2. **Đổi nút** (mục 3).
3. **Sai số** (mục 5) + nhãn nguyên nhân Practice của P2.2 mục 7.

**Không làm:** đổi tốc độ chạy, tầm với, cửa sổ bấm, giao diện tổng thể, nhân vật, sân; vẽ thêm điểm rơi dự đoán; thanh chỉnh độ nhạy; commit/push/deploy.

**Nghiệm thu** (test viết trước, thấy fail rồi mới sửa):
- `dx` âm thì `aim` giảm hoặc đứng ở biên; `dx` dương ngược lại; `dy = 1000 px` không đổi `aim`.
- Đi `WASD`, nhảy, camera zoom/pan không đổi `aim`; chia cùng quãng chuột theo nhịp 30/60/120/144 FPS ra cùng `aim`.
- Giao ô chẵn và lẻ, cả hai bên sân: chuột trái luôn đưa đích sang trái người đánh.
- Cùng `aim`, cùng tình huống đủ điều kiện: `clear` rơi sâu hơn `drop`; mỗi cú `clean` rơi trong khoảng của nó; cú không khả thi không xuyên lưới.
- Cả hai bên sân. Vẫn deterministic; `bash tools/gate.sh` đủ 12 bộ trong `HOME` tạm, soát `SCRIPT ERROR` / `Parse Error`; báo thời gian `launch()` trung bình và p99 trước/sau (tối đa 3 lần `solve()`).
- Bằng chứng trong `docs/generated/`: `aiming-regression.csv`, `shot-depth-matrix.csv`, `implementation-report.md`, `known-issues.md`. Video `aiming-before-after.mp4`, `shot-depth-comparison.mp4` cần mở cửa sổ game: hỏi Long trước hoặc Long tự quay; thiếu video thì dùng ảnh trước/sau.
- Web: khoá chuột cần một cú bấm, và `Esc` nhả khoá trước khi game kịp nhận phím. Thử bắt chuột, `Esc`, `P`, mất focus trên trình duyệt thật.
- Báo cáo tách riêng `PASS`, `FAIL`, `NOT RUN`. Dừng sau chặng 1 cho Long chơi thử; agent không tự duyệt cảm giác chơi. Không push, không deploy.

---

## Sửa lỗi: CPU Easy và Medium không đỡ được quả giao ngắn

**Hiện trạng & nguyên nhân (đã đối chiếu code):**
- Ở `src/match_sim.gd` (`reset_serve`), người đỡ đứng cách lưới `Court.SERVE_Z = 4.08 m`. Trong `src/ai.gd` (`think`), bên đỡ đứng yên suốt pha `SERVE`/`TOSS`, rồi khi cầu rời vợt vào `_rally()` lại tiếp tục chờ hết `cfg.reaction` (`Easy = 0.55 s`, `Medium = 0.32 s`) trong khi `_toward(a, hp)` vẫn giữ người ở `4.08 m`.
- Quả giao ngắn rơi ở `~2.44–2.98 m` sau lưới nên thời gian bay ngắn; hết độ trễ phản xạ, `Easy` (tốc độ `0.68`) và phần lớn trường hợp của `Medium` (`0.82`) không kịp chạy lên và trượt với `miss reach`.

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

Chạy `bash tools/gate.sh` (đủ 12 bộ). Cách đọc kết quả và mẫu báo cáo 4 phần nằm tại `.claude/skills/gameplay-verification-and-review/SKILL.md`.

Chụp hình đối chiếu trực quan khi sửa `court_markers.gd`, `shuttle_view.gd`, `camera_rig.gd` hoặc `game.gd`:

```sh
mkdir -p /tmp/shots
godot --path . --resolution 1280x720 --write-movie /tmp/x.avi --fixed-fps 60 -- \
  --demo --fx --level=hard --shots=2.4,3.5,5.0 --out=/tmp/shots
```
