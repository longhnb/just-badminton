# v2.1 · Phím sáng, nhật ký cú đánh, audit mã thật

Viết cho Long. Trạng thái 23/12/2026: **mã và test chạy được; Long chưa thử cảm giác.** Không có dòng nào dưới đây là "PASS cảm giác". Làm theo [Just-Badminton-V2-Review.md](../Just-Badminton-V2-Review.md) mục 4 (P0) và một phần P1. Không đổi gameplay, tạo hình hay số chỉnh (trừ một lỗi đồng bộ vợt, xem mục 6). Chưa commit, push hay deploy.

## 1. Dùng thế nào

| Việc | Cách |
|---|---|
| Chạy v2 | `godot --path . -- --v2` (hoặc `GAMEPLAY_V2=1`, `?v2=1` trên web) |
| Phím sáng | Mặc định **bật** trong v2, góc trái dưới. Nhấn `H` để ẩn/hiện. Bắt đầu ẩn: `--nokeys` hoặc `?keys=0` |
| Nhãn kết quả (chế độ tập) | Mặc định tắt. Nhấn `T`, hoặc `--practice`, `PRACTICE=1`, `?practice=1`. Hiện dưới cụm phím 750 ms |
| Nhật ký | `user://gameplay_v2_log.csv`, ghi khi tạm dừng, hết trận hoặc thoát. macOS: `~/Library/Application Support/Godot/app_userdata/Just Badminton/` |
| Giữ nguyên | Bảng gợi ý bên phải. Chat được đẩy lên trên cụm phím. Dòng nhắc giao cầu dịch sang phải 50 px để không đè |

Cụm phím: W A S D, Shift, Space, E, Q và hai nút chuột. Mũi tên sáng ô WASD. **J sáng ô L, K sáng ô R** (cùng ý đồ với chuột trái/phải). Ô còn sáng khi còn *bất kỳ* nguồn nào đang giữ. Giữ S + D + chuột phải sáng cả ba, nhả D thì S và chuột phải vẫn sáng. Giữ = xanh + gạch dưới. Tap = vàng đến đủ 90 ms kể từ lần nhấn dù đã nhả.

Cụm phím chỉ **quan sát**: đọc sự kiện cục bộ qua cùng bộ chuyển đổi với game ([input_map.gd](../../src/v2/input_map.gd) `feed`), không ghi Command, không `set_input_as_handled`. Không nhận lệnh bot hay người online. Tắt khi menu, tạm dừng, màn kết thúc, mất focus. Game chưa có ô nhập chat nên không có trường hợp đó. Khi quay lại sau tạm dừng, trạng thái phím được đọc lại từ thiết bị.

## 2. Những chỗ gói mẫu và review không khớp thực tế (đã xử lý hoặc cần biết)

1. **JB-Input chạy 16/17 một lần trong ba lần**, không phải luôn 17/17. Ca "tap expires, hold remains" phụ thuộc thứ tự `process_frame` và `_process` của Control. Bản của game tính hết hạn theo mốc thời gian lúc vẽ, test của game dùng đồng hồ cố định, nên không còn ca phụ thuộc khung hình.
2. **Mẫu dùng `physical_keycode`, game đọc `keycode`** (`Input.is_key_pressed(KEY_W)`). Trên bàn phím AZERTY, phím in chữ W (vị trí vật lý Z) mới là phím game coi là W. Cụm phím theo `keycode` để sáng đúng phím game thật sự dùng. Có test.
3. **Game không dùng InputMap.** Mọi phím là mã phím cứng trong `game.gd`/`input_map.gd`. Vì vậy "xác minh InputMap cho Q" không áp dụng; đã xác minh đường thật bằng sự kiện (mục 4).
4. **Q trước đây được đọc muộn.** `_poll_keys` đọc `Input.is_key_pressed(KEY_Q)` ở mỗi tick vật lý, nên Q nhả trước tick tiêu thụ cú bấm sẽ mất. Nay Q được chốt ở cạnh nhấn và đi cùng lệnh (`Command.hit_mod`, xóa cùng `hit`).
5. **Chế độ hỗ trợ luôn bật.** `Window.relaxed = true` là mặc định và không có chỗ nào đặt `false` trong game. Vậy clip của Long gần như chắc chắn chạy với hỗ trợ (cửa sổ 325 ms sau cú đập, dung sai 0,115 m). Số "47/61" là số của Long; "35/61" chỉ có khi tắt hỗ trợ trong test. Cột `assist` của CSV ghi cờ này ở mỗi dòng. Chưa có nút tắt, vì chưa ai yêu cầu.
6. **Hoạt ảnh vợt muộn 75 ms** so với tick chạm (mục 6).

## 3. Bảng audit: từng kỹ thuật trong mục 2 của review

Mức: **chưa có** · **có logic** (hàm có, test lớp quyết định) · **gọi được trong trận** (có ca đi qua `InputEvent` → adapter → `Command` → `Match.tick` → đổi vận tốc → dòng log, [paths.gd](../../tests/v2/paths.gd)) · **nhìn rõ động tác** (người xem phân biệt được bằng hoạt ảnh).

Chung cho mọi hàng: chọn cú ở [stroke.gd](../../src/v2/stroke.gd) `choose` (dòng 37), `launch` (68); xếp hàng và khóa ở [window.gd](../../src/v2/window.gd) `press`/`tick`; giải vận tốc ở [solver.gd](../../src/v2/solver.gd) `solve`; áp dụng ở [match_sim.gd](../../src/match_sim.gd) `_v2_commit`. **Clip:** tôi không tạo và không có clip nào cho từng cú; chỉ có pha 06,46–07,78 trong clip 40 s của Long mà review mô tả là jump smash (tôi chưa xem clip đó).

| Kỹ thuật | Điều kiện trong `choose` | Phím | Test qua input thật (ca) | Giới hạn | Mức |
|---|---|---|---|---|---|
| Clear | trái, cầu cao (rel.y ≥ 1,86), không đập nhanh | trái / J | `clear` | Hoạt ảnh chung với mọi cú thuận tay | gọi được trong trận |
| Lift | trái, cầu thấp hoặc đỡ đập | trái / J | `lift`, `lift (safe vs smash)` | cùng | gọi được trong trận |
| Drop | phải, xa lưới | phải / K | `drop` | Vung ngắn (char_view.gd:269) là khác biệt duy nhất | gọi được trong trận |
| Net | phải, trong 1,98 m từ lưới | phải / K | `net` | cùng | gọi được trong trận |
| Block | phải (hoặc E thấp) khi đối thủ đập | phải / K | `block (soft vs smash)`, `block keeps priority with Q` | Q không đổi block. Cờ `fast` lấy từ dự báo của window | gọi được trong trận |
| Drive | E, không đủ điều kiện đập/đẩy | E | `drive` | Phân biệt "drive chủ động" và "đập đổi thành drive": cột `wanted` ≠ `kind`, `downgrade` | gọi được trong trận |
| Smash đứng | E, cao ≥ 1,86, còn trụ | E | `smash` | Cú vung giống các cú khác | gọi được trong trận |
| Jump smash | trên không, p.y > 2,30, trước người; trái hoặc E | Space rồi E / trái | `jump smash (attack)`, `jump smash (safe)` | Bật nhảy nhìn rõ (hoạt ảnh nhảy v1), cú vung chung | gọi được trong trận; nhìn rõ phần nhảy theo review (pha 06,90) |
| Half smash | Q + E, hoặc chất lượng tư thế < 0,72 | Q + E, Q + trái khi nhảy | `half (attack+Q)`, `half in the air (safe+Q)`, cặp Q | Q đổi cú và đường cầu. Mất trụ cũng tự giảm lực (không phải Q): xem cột `modifier` và `q` | gọi được trong trận |
| Kill / vồ | trái, cao > 1,84, trong vùng lưới, trước người | trái / J | `kill` | | gọi được trong trận |
| Push / đẩy | E, trong vùng lưới | E | `push` | Cùng điểm với kill, chỉ khác phím (trái → vồ, E → đẩy) | gọi được trong trận |
| Giao cao / ngắn / flick | sau tung: trái / phải / E | cùng | `serve safe/soft/attack` | Lần bấm tung ghi `status=toss`, không phải cú | gọi được trong trận |
| Thuận tay / ve / choàng đầu | `Stroke.pose`: side, độ cao, `prepared`, thăng bằng | tự chọn | `backhand clear` (BH), `around the head` (ATH) | `prepared` = 9 tick kể từ lúc bấm. Hoạt ảnh chọn tay thuận/ve/choàng theo `last_stroke` ở char_view.gd:228 (chưa kiểm hình) | gọi được trong trận |
| Ve phông | BH + trái | trái | `backhand clear` | | gọi được trong trận |
| Ve cắt | BH + Q + phải | Q + phải | `BH + soft + Q` | Cắt chỉ đổi quỹ đạo, chưa có xoáy hay hoạt ảnh | gọi được trong trận |
| Cắt bỏ nhỏ, vê lưới | Q + phải | Q + phải | `cut drop`, `cut net`, cặp Q | Chưa có tư thế mặt vợt riêng | gọi được trong trận |
| Chém đập (slice smash) | — | — | — | Không có nhánh riêng. Half **không phải** slice smash | **chưa có** |
| Rướn | Shift + hướng | Shift | `tests/v2/accept.gd` (bảng rướn) | Chưa có hoạt ảnh riêng, chỉ là bước chạy nhanh; chưa qua adapter sự kiện trong `paths.gd` | có logic |

## 4. Q: đường đi đã kiểm

`KEY_Q` sự kiện → `Binder.q_held` (theo sự kiện, xóa khi mất focus, đọc lại từ thiết bị khi tiếp tục) → chốt vào `Command.hit_mod` đúng lúc phát `hit` → `Match._v2_rally` → `Window.press(…, mod)` → `Stroke.launch(…, mod)`.

Đối chiếu cùng tư thế, cùng mục tiêu, cùng cầu, chỉ thay Q ([test_q_pairs](../../tests/v2/paths.gd)): E → `smash` / `half`; phải → `drop` / `drop` cắt; phải gần lưới → `net` / `net` cắt. Chất lượng tư thế `q` bằng nhau ở hai lần; đường rơi khác. Chặn khi bị đập vẫn ưu tiên (`block keeps priority with Q`). Q nhả trước tick vẫn có hiệu lực (test trong [input.gd](../../tests/v2/input.gd)).

## 5. Nhật ký CSV

Một dòng cho mỗi lần bấm, ở trạng thái cuối, và một dòng `flight_end` cho mỗi pha cầu, kể cả khi không ai bấm. Nối bằng `match_id`, `flight_id`, `press_id`; `player` là 0/1; `actor` là `human` hoặc `bot`. Mẫu thật: [sample-log.csv](sample-log.csv) (trận AI đấu AI, chỉ để xem định dạng).

| Nhóm cột | Nội dung |
|---|---|
| Định danh | `event` (press / flight_end), `match_id`, `flight_id`, `press_id`, `actor`, `player`, `tick` |
| Lệnh | `binding` (LMB, RMB, J, K, E), `cmd` (safe / soft / attack), `modifier` (Q), `assist` |
| Trạng thái | `status`: `hit`, `miss`, `rejected`, `replaced`, `cancelled`, `toss`; `reason` |
| Thời điểm | `press_tick`, `lock_tick`, `contact_tick` (tick sim 120 Hz) |
| Cú | `incoming` (loại cú tạo ra pha cầu), `wanted`, `kind`, `downgrade`, `hand`, `cut`, `q` |
| Tọa độ (mét, theo người đánh: x phải, z từ lưới ra baseline của mình) | `press_foot_*`, `press_cork_*` lúc bấm; `foot_*`, `cork_*` lúc chạm hoặc hụt |
| Khoảng cách | `reach_radius` (vai → nút bần lúc chạm), `reach_error` (lệch so với điểm đã hẹn) |
| Kết quả | `aim`, `landing` (đích dự định), `landed` (điểm rơi thật, ở dòng flight_end), `result` |

Lý do `rejected`: `stale_flight`, `already_hit`, `contact_locked`, `repeat`, `after_deadline`, `not_receiver`, `net_fault`, `dead_ball`, `not_server`, `serve_not_ready`. Lý do `miss`: `behind`, `reach`, `angle`, `speed_or_tape`, `trajectory_changed`, `skipped_tick`, `early_or_out_of_reach`, `serve_*`. `cancelled`: `flight_ended` (cầu rơi khi lệnh còn chờ), `pause`.

**Giới hạn đã biết:** *khoảng cách nút bần đến tâm dây vợt* chưa đo được vì vợt không có trong mô phỏng: tiếp xúc là "nút bần trong tầm với của vai". Cột `reach_radius` là số thay thế gần nhất. `early_or_out_of_reach` là lý do duy nhất khi sim không phân biệt được hai trường hợp; nhãn tập hiển thị "Hết thời gian chờ", không bao giờ "bấm muộn". `rtt_ms` để trống (chưa có mạng).

## 6. Đồng bộ vợt với điểm chạm

Trước: cú vung bắt đầu ở đúng tick chạm (`swing_t = 0`), mà mặt vợt chỉ tới điểm chạm sau `SWING_FWD` = 75 ms, lúc cầu đã bay đi 1,5–4,5 m. Cầu không bị dịch về phía vợt (không có chỗ nào làm vậy); chính cú vung đến muộn.

Sau: cú vung bắt đầu khi kế hoạch khóa (4 tick trước chạm) với `swing_t = SWING_FWD − tick còn lại × DT`, nên khung cuối của cú đánh tới đúng điểm chạm đúng tick chạm. Nếu bấm sát tới mức không có pha khóa, vợt vào thẳng cuối cú đánh. Chỉ là dữ liệu hoạt ảnh; không đổi vận tốc, thời điểm hay kết quả (`sim.gd` cho đúng số cũ: easy 33:0, medium 13:33, hard 0:33). 19 ca trong `paths.gd` kiểm `swing_t` ở tick chạm.

Giới hạn: bốn tick (33 ms) là thời gian vung tối đa nhìn thấy trước chạm, nên cú vung nhìn như một cú bật ngắn trước điểm chạm. Dài hơn cần khóa kế hoạch sớm hơn hoặc tín hiệu "sắp chạm" không đổi ý được. Chưa quay video 0,25× để nhìn chân trụ, vai, khuỷu (xem mục 8).

## 7. 24 ca CSV của review

[shot-cases-v2.csv](shot-cases-v2.csv) (tạo bởi [cases.gd](../../tests/v2/cases.gd), dữ liệu vào [tests/v2/data/shot-cases.csv](../../tests/v2/data/shot-cases.csv)). Chạy bằng **mã v2 của game**, không dùng mã mẫu. Có `actual_kind`, `actual_wanted`, `actual_pose`, `actual_cut`, `actual_downgrade`, `pose_error`, `difference`.

**14/24 khớp. 10/24 khác, cùng một lý do:** điểm chạm của review nằm ngoài tầm với của nhân vật chibi (`pose_error = reach`). Tất cả chỉ vượt vài cm: cầu cao 2,20 m (ca 4, 6, 18), 2,22 m (9, 12), 2,75 m nhảy (10, 11, 13), 2,10 m ve (20, 21). Cột `reachable_at_y` cho thấy cao nhất chạm được là 2,18 m / 2,73 m nhảy / 2,01 m ve; ở độ cao đó **cú ra đúng như review mong đợi**. Tức bộ chọn cú khớp review; khác biệt là *tầm với* (REACH_MAX 1,18 m, vai 0,95 m so với 1,30 m, 1,41 m của mẫu). Không chỉnh số: review nói chỉ chỉnh khi có ca tái hiện và đo tầm với trên người cầm vợt. Đây chính là ca tái hiện để Long quyết định.

Các ngưỡng `high ≥ 1,86`, `kill > 1,84`, `jump_smash > 2,30` vẫn là số tuyệt đối của mô hình tham chiếu trong khi vai thấp hơn 0,46 m. Chưa biết có làm vùng "cao" của người chơi hẹp hơn dự định không; cần Long chơi để thấy.

Lưới 1.134 ca và "18/108 smash đổi thành drive" trong review chạy trên mã mẫu, không phải mã game; tôi không chạy lại. Với game, `accept.gd` có lưới riêng 810 ca, đều hạ cánh hợp lệ, nhưng lưới đó không đếm chuyển đổi. Việc đổi smash → drive có thật trong game: E vào cầu cao 1,90 m cách lưới 3,0 m, con trỏ sát biên trái và gần lưới nhất, ra `drive` với `downgrade = angle`. Cột `wanted`/`kind`/`downgrade` của CSV đếm được từng chuyển đổi. Nhãn tập ghi "Đập → Tạt"; không có pop-up SMASH và bộ đếm smash không tăng (`test_downgrade_is_reported_as_what_happened`).

## 8. Chưa làm (cần người, thiết bị hoặc quyết định)

- **Quay video 1× có phím sáng và 0,25× có tick** cho rướn thấp, ve phông, ve cắt, choàng đầu, chặn, bật đập, đánh hụt; kiểm chân trụ, vai, khuỷu. Chưa có clip nào do tôi tạo. Cú vung dùng một hoạt ảnh chung; ve, choàng đầu và rướn **chưa có hoạt ảnh riêng**.
- **Web:** chưa mở bản v2.1 trong trình duyệt. Chuột phải: engine JS có `contextmenu → preventDefault` (đọc trong `build/web/index.js`, bản build cũ trước v2.1), chưa thử bằng thao tác thật. Chưa thử alt-tab lúc giữ phím trong cửa sổ thật (chỉ có test gọi `NOTIFICATION_APPLICATION_FOCUS_OUT`).
- **30/60/120 FPS:** mô phỏng chạy 120 Hz cố định tách khỏi khung hình; cụm phím tính theo thời gian thực. Chưa đo ở ba mức FPS thật.
- **Hai người chơi, đôi:** game chỉ có đơn một người. Ca "hai người cùng đỡ" được kiểm theo nghĩa "cả hai bấm cùng lúc, chỉ người nhận được đánh, lệnh người kia ghi `not_receiver`".
- **Bài tập ba ý đồ cho Long** (phông sâu rồi bỏ nhỏ; đỡ cùng cú đập bằng hai nút; vồ thay cho đẩy): chưa có chế độ tập có máy đưa cầu. Có thể thử trong trận thường với `T` bật nhãn; ba ý đồ trên đã có ca tự động ra đúng kết quả (`clear`/`drop`, `block`/`lift`, `kill`/`push`). Cảm giác điều khiển chỉ Long xác nhận được.
- **Chỉnh số** (tốc độ 5,8 m/s, cửa sổ 0,2 / 0,325 s, tầm với): không đổi.

## 9. Chạy lại

```bash
godot --headless --path . --script tests/verify.gd          # hồi quy v1: 102
godot --headless --path . --script tests/v2/accept.gd       # lớp quyết định: 822
godot --headless --path . --script tests/v2/sim.gd          # Match thật: 25
godot --headless --path . --script tests/v2/paths.gd        # từng nhánh qua adapter, log, vợt: 144
godot --headless --path . --script tests/v2/input.gd        # phím sáng, adapter, Q: 35
godot --headless --path . --script tests/v2/flow.gd -- --v2 # cảnh game thật: 19
godot --headless --path . --script tests/v2/cases.gd        # 24 ca, ghi docs/v2/shot-cases-v2.csv
```
