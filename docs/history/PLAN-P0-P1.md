> **Lưu trữ (tách khỏi `docs/UPGRADE-PLAN.md` ngày 25/12/2026).** Đặc tả P0 và P1, đã có trong code. Các đoạn "Vấn đề hiện tại" và tên hàm ở đây là của lúc viết. Không dùng làm căn cứ cho code hiện tại.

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
