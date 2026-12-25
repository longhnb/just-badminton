> **Lưu trữ (tách khỏi `docs/UPGRADE-PLAN.md` ngày 25/12/2026).** Nguyên văn đặc tả P2.2 (ngắm tự do, sai số có nhiễu) và toàn bộ quá trình P2.5 cho tới khi Long chốt bản chơi thử. Nhiều chỗ đã bị thay. Đặc tả đang hiệu lực: `docs/UPGRADE-PLAN.md`. Không dùng file này làm căn cứ cho code hiện tại.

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

### P2.5 — Ngắm một trục ngang & độ sâu theo kỹ thuật

**Long chốt ngày 24/12/2026:** người chơi chỉ quyết định đi đâu, đánh sang hướng nào (trái/phải), dùng cú gì và lúc nào. Độ sâu do cú đánh, tư thế và chất lượng chạm quyết định. Cầu vẫn bay theo vật lý sau khi chạm: không sửa quỹ đạo giữa không trung, không tự nhắm vào chỗ trống, không sai số ngẫu nhiên vô lý.

**Trạng thái:** Long duyệt đặc tả ngày 24/12/2026. **Chặng 1 đã code, chờ Long chơi thử.** Long yêu cầu làm ngay khi P2.3 chưa commit; mốc P2.3 giữ ở `../just-badminton-p23.patch`. `SENS` và công thức độ sâu là giá trị khởi đầu, chỉnh sau khi chơi thử.

**Kết quả chặng 1 khác giả định của mục 2:** ở ca không có độ sâu `clean`, đường bay bắn ra luôn qua lưới, nên `NET` trong rally gần như không còn (AI đấu AI: 5–13% → 0%). Audit (`docs/generated/aiming-audit.md`) còn thấy: tư thế xấu riêng lẻ gần như không đổi đường cầu; `smash`/`half`/`kill` mất trụ cắm hơn đứng vững; đường dự phòng vượt trần tốc độ (đã sửa 24/12, xem A1). Cách sửa phần còn lại ở mục 5.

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

Công thức, một hàm trong `src/stroke.gd`, không thêm class (**quyết định 1 ở mục 5 đã bỏ phần phụ thuộc `q`**; `src/` còn giữ công thức này cho tới khi tích hợp sai số):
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

**Trạng thái (24/12/2026):** Long duyệt hai quyết định dưới đây. A1 đã code. Bản thử sai số đã đo ngoài repo (Phase B) và **chưa đạt**; `src/` chưa có sai số. Bằng chứng: `docs/generated/aiming-audit.md`, `docs/generated/physics-review.md`.

**Long đã duyệt:**
1. Bỏ nội suy độ sâu theo `q`. Độ sâu chuẩn phụ thuộc kỹ thuật và hình học tiếp xúc. Chất lượng thực hiện ảnh hưởng lực, góc phóng và hướng; điểm rơi do vật lý quyết định.
2. Bỏ tự chuyển `smash`/`jump_smash` → `half` vì `q` thấp. Half Smash là lựa chọn chủ động `Q` + `E`. Giữ việc chọn kỹ thuật phù hợp khi cầu quá thấp. Quyết định này phải đi cùng mô hình sai số: bỏ một mình thì chạm xấu được cú mạnh hơn.

**Công thức đề xuất trước đó bị rút:** sai số bằng 0 với từng lỗi đơn (chạy, muộn, rướn, trái tay, bấm muộn), phạt trùng khi gộp, phạt theo độ dài rally, và áp ngay trong vòng 3 độ sâu nên vẫn cứu cú.

Nguyên tắc giữ nguyên (đã duyệt, phương án A): cùng tư thế và input thì sai y như nhau; không RNG; không kẹp điểm rơi vào sân; không ép tỷ lệ `NET`/`OUT`, chỉ đo và ghi.

**A1. Trần tốc độ — đã làm 24/12, trong repo, chưa commit.** `Solver.refly()` nhận trần của cú trong `PROFILE`. Test `no_shot_leaves_faster_than_its_cap()`; gate `12/12 PASS`, `cases 14/24`. Lưới đo không đổi hàng nào. CPU đấu CPU **có** đổi (bản cũ có 112 cú vượt trần, `push` tới 78 m/s); câu "không đổi số nào" của bản đề xuất trước là sai.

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

**Kết quả Phase B (bản thử ngoài repo, 24/12).** Chi tiết và số đo: `docs/generated/physics-review.md`.
- Đường chuẩn không theo `q` chạy được, nhưng đổi cân bằng: `jump_smash` tới người nhận 0,42 → 0,29 s; CPU Hard đấu Hard 22,0 → 10,2 cú/điểm.
- Sai số bộ đầu **NO-GO**: `drop`/`net`/`block` vào lưới 41–50% và đánh lệch không ra cầu yếu; smash gần như không đập vào lưới (chỉ có lỗi ngửa, chưa dựng lỗi cụp trong bảng trên); ngưỡng rướn bắt cả chạm cao bình thường; `launch()` p99 2 → 6 ms; WebGL chưa đo.
- AI ngắm vượt `[-1, 1]` (tới 1,19): toàn bộ `OUT` của CPU hiện đến từ đó.

**Long duyệt vòng đo tiếp (24/12), chỉ trên bản sao ngoài repo, giữ Phase A làm baseline:**
- Ngắm chuột một trục ngang. Người và AI dùng chung miền `aim` `[-1, 1]`, đo thay đổi AI bằng bản đối chứng riêng; chưa chỉnh difficulty, reaction.
- Thử nâng khoảng hở trên lưới cho `drop`, `net`, `block`; không dùng một hệ số sai số chung cho mọi cú.
- Thử ba bộ vận tốc danh nghĩa Half / Smash / Jump Smash: A 20/28/32, B 22/30/36 (ưu tiên, chưa chốt), C 24/32/40 m/s.
- Vòng ngắm chỉ báo hướng ngang và độ ổn định, không báo điểm rơi; chưa sửa UI.
- Bốn nhóm quỹ đạo dùng chung `Flight` và luật va chạm: lực (smash, jump smash, half, kill), đặt cầu (drop, slice, net), thủ (clear, lift, block), phẳng (drive, push). Sai số đổi lực, góc phóng (cả cụp lẫn ngửa), hướng; không solver cứu cú, không RNG, không phạt theo rally, không phạt phẳng trái tay, không phạt trùng.
- Sửa đánh giá tầm với theo từng trục; không nới radius toàn cục, không đổi hitbox và cửa sổ bấm. Không đổi 120 Hz, drag, gravity.

**Kết quả vòng đo từng bước: NO-GO, `src/` không đổi.** Số đo, phân loại test và hiệu năng: `docs/generated/shot-model-research.md`.
- Toàn bộ `OUT` của baseline đến từ CPU ngắm ngoài `[-1, 1]`.
- `NET`, Net Cord xuất hiện lại nhưng hai cực: mất trụ thì gần như luôn mắc, cú nhẹ không bao giờ nổi.
- Phanh rồi nhảy đang bị tính mất trụ (jump smash `NET` 19%).
- Nâng khoảng hở của `net` làm cú net xa đỡ được chỉ bằng chạy: mâu thuẫn với thiết kế bay cứu.
- `clear`/`lift` khi lao tới luôn ra ngoài cuối sân.
- Ngoài phạm vi, cần hỏi riêng: Net Cord hiện không thể rơi lại bên người đánh.

**Sáu câu dưới đây Long đã trả lời ở mục 7:**
1. Phanh thường có tính là mất trụ không (đề xuất: không).
2. Khoảng hở `net` giữ 0,075 m, hay chấp nhận đỡ được bằng chạy.
3. Cú nhẹ sai có cần ra cầu nổi (thiết kế lại bảng lỗi cú nhẹ) không.
4. `clear`/`lift`: hạ độ sâu danh nghĩa 7,8 m, hay bỏ phần cộng lực khi lao tới.
5. Bộ tốc độ đập A hay B.
6. Vận tốc danh nghĩa cho `kill`.

**Hiển thị (chặng riêng, sau khi Long chơi thử A2 + B):** vòng hiện tại gợi độ sâu trong khi chuột chỉ có một trục. Thay bằng dải cảnh báo ngang tại `aim`: vững thì gọn; đang chạy mở rộng; mất trụ đổi màu; rướn cứu viền đứt; có ký hiệu nguy cơ lưới. Kèm nhãn nguyên nhân Practice của P2.2 mục 7.

**Test viết trước:** tư thế sạch ra đúng đường lý tưởng; từng nguyên nhân riêng lẻ lệch đúng đại lượng và đúng chiều; `smash`/`half`/`kill` tư thế xấu không cắm hơn tư thế tốt; không tốc độ nào vượt trần; `NET`, Net Cord, `OUT` đều tái hiện được ở cả hai bên sân; cùng input cho cùng kết quả. Test cũ đòi rơi đúng đích thì dựng tư thế sạch, không nới ngưỡng; không làm được thì dừng và hỏi.

**Phạm vi:** `solver.gd` (A1), `stroke.gd`, `hit_window.gd`, `match_sim.gd`, test, README. Không đụng tốc độ chạy, tầm với, cửa sổ bấm, độ khó AI, nút bấm.

#### 6. Thứ tự làm (hết mỗi chặng dừng cho Long chơi thử)
Chặng 1 đã code. P2.5 xong trước P2.4 (replay ghi `Command`), không làm song song.

**Đề xuất, chờ Long duyệt:** A1 (xong) → Long quyết các câu ở mục 5 (trước hết 1, 2, 4) → đo lại ngoài repo từ bước đánh giá tầm với và duyệt số → A2 + B → chơi thử → hiển thị → đổi nút (mục 3) → đồng bộ hoạt ảnh.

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

#### 7. Bản chơi thử — Long chốt ngày 24/12/2026

Kết thúc giai đoạn nghiên cứu mở rộng. Dựng **một** bản chơi thử gồm A2 + B trên bản sao `../just-badminton-candidate/`; `src/` của repo giữ nguyên tới khi Long duyệt. Mục này thay các chỗ trái với nó ở mục 1–6.

1. Giữ ngắm chuột một trục ngang.
2. `aim` của người và AI nằm trong `[-1, 1]`.
3. Khoảng hở trên băng: `drop` 0,25 m, `net` 0,18 m, `block` 0,25 m.
4. Tốc độ danh nghĩa: `half` 20, `smash` 28, `jump_smash` 32, `kill` 16 m/s.
5. `clear`, `lift`: giữ độ sâu danh nghĩa 7,8 m; bỏ riêng phần tự cộng lực khi lao tới. `OUT` cuối sân vẫn phải xảy ra được từ sai số thực thi hợp lý.
6. Phanh để chuẩn bị nhảy không tính là mất trụ. Tách: phanh, đổi chiều, điều khiển trên không, hồi trụ. Không bỏ hết `balance`.
7. Thiết kế lại sai số cú nhẹ (`drop`, `net`, `block`): tùy tình huống tiếp xúc mà cầu nổi, cầu dài, thiếu lực hoặc mắc lưới.
8. Giữ phần tối ưu solver của bản thử `s8_cost`.

**Test:** giữ bài cứu net cũ (`Solver.solve`, đích 0,97 m) làm số đối chứng. Thêm bài đi qua `Stroke.pose` + `Stroke.launch` + `Match.tick` và kiểm kết quả trả cầu hợp lệ: ở 5,5 m chạy là cứu được; ở 6,5 m có tình huống chỉ bay cứu mới cứu được. Không viết luật bắt buộc bay. Sửa fixture hết phù hợp (`Stroke.depths()`, pose thiếu trường, 10/24 ca ngoài tầm với, assertion theo thiết kế cũ); ca ngoài tầm giữ làm ca từ chối; không nới ngưỡng cho qua.

**Bàn giao:** đủ 12 bộ gate, không `SCRIPT ERROR` / `Parse Error`; đo lại 8040 quỹ đạo; CPU đấu CPU; hiệu năng WebGL; bản web chơi thử được; danh sách vấn đề còn lại. Dừng ở đó cho Long chơi thử.

**Không làm:** cờ bật/tắt gameplay; đổi tốc độ chạy, hitbox, cửa sổ bấm, độ khó AI; commit, push, deploy.

**Kết quả (25/12/2026) — chờ Long chơi thử; chưa ai duyệt cảm giác chơi.** Bản thử ở `../just-badminton-candidate/` (bản sao, không phải git), bản web ở `build/web/` trong đó. `GATE 12/12 PASS`, `cases 34/34` (24 ca cũ, 10 ca trong số đó chuyển thành ca từ chối, thêm 10 ca trong tầm), không `SCRIPT ERROR` / `Parse Error`. Tự review, không độc lập.

Ngoài tám quyết định trên có sửa thêm một lỗi: phép tính hướng của `Solver._steepest` dao động ở cú chéo gắt sát lưới, làm `kill`/đập vào lưới dù tiếp xúc sạch.

| Đo | Code trong repo | Bản thử |
|---|---|---|
| Lưới 8040 quỹ đạo: `NET` / Net Cord / `OUT` ngang / `OUT` dài (%) | 0 / 0 / 0 / 0 | 15,2 / 5,0 / 7,1 / 1,7 (tư thế sạch: 0 / 0 / 0 / 0) |
| CPU Easy đấu Easy: `OUT` / tổng điểm | 152 / 356 | 102 / 369 |
| CPU Medium đấu Medium: `OUT` / `NET` | 65 / 0 (376 điểm) | 21 / 5 (371 điểm) |
| CPU Hard đấu Hard: `OUT` / `NET` | 0 / 0 | 1 / 26 (375 điểm) |
| Web: việc mỗi khung p50 / p99 (ms), Chrome headless, M1 Pro | 4,7 / 7,4 · bóp CPU 4 lần: 6,6 / 14,2 | 4,7 / 7,4 · bóp CPU 4 lần: 6,8 / 13,8 |

Cứu net: ở 5,5 m chạy là trả được, ở 6,5 m chỉ bay cứu mới trả được.

**Còn mở:**
1. CPU Easy còn `OUT` 28%: 42/102 là `lift` dài do chạm quá trước, 38 là `lift` ra biên khi đang chạy ngang. Núm chỉnh: `FAULT.lob`.
2. Cửa sổ chạy cứu net ở 5,5 m hẹp đi: 48 → 25 nhịp bấm.
3. **Chưa đạt dòng test "tư thế xấu không cắm hơn tư thế tốt" (mục 5):** `jump_smash` chạm quá trước, 34/60 điểm lưới đo vẫn qua lưới, ngắn hơn cú sạch trung vị 0,47 m và chỉ chậm 0,9 m/s; `kill` 8/40 (0,29 m). Núm chỉnh: `FAULT.power.ahead`.
4. Lao tới vẫn cộng tới 5% lực cho cú đập (lưới đo thấy `jump_smash` 33,3 m/s); quyết định 5 chỉ bỏ phần này ở `clear`/`lift`.
5. 4/127 lỗi "lao tới" ở cú lực gần như không thấy được (điểm rơi đổi 0,12–0,29 m).
6. `lift` tính lâu nhất ~10 ms (native, giống `s8_cost`; code repo ~1,4 ms), một lần mỗi cú chạm. Chưa đo riêng trong WebAssembly.
7. `drop`/`net`/`block` tư thế xấu: `NET` 24–31%, `OUT` ngang 10–14% trong lưới đo.
8. Số tự chọn khi làm: ngưỡng "quá trước" riêng cho `clear` 0,55 m; `kill` rơi tới 3,6 m; đổi tiêu chí trong test (ngưỡng "cầu dài" của cú nhẹ, dải `kill`, độ cao điểm chạm; sai số 2 cm của `accept` chỉ áp cho tiếp xúc sạch).
9. Chưa kiểm: Safari, điện thoại, máy yếu, âm thanh, cảm giác chơi. Net Cord chưa rơi lại được bên người đánh (ngoài phạm vi).
