# P0: trận đấu đôi lúc tự về 0–0 khi giữ Shift + Q + E

> Bản mới hơn: [docs/v2.2-a/](../v2.2-a/root-cause-reset.md). Số dòng code trong file này là của trước đợt V2.2-A.

## Kết luận: NOT REPRODUCED

Chưa tái hiện được, nên **chưa biết nguyên nhân**. Đã làm hai việc:

- Ghi log mọi lần khởi tạo lại trận, để lần sau lỗi xảy ra trên máy thật thì biết nguồn kích hoạt.
- Theo yêu cầu, khi trận chưa kết thúc phải bấm **R hai lần trong 2 giây** mới chơi lại. Đây là biện pháp phòng ngừa cho nghi vấn bên dưới, chưa được chứng minh là đã sửa lỗi.

Kết quả thử:

- Native (headless): 3.384 case tổ hợp Shift/Q/E, không case nào reset. 36/36 case đối chứng (cùng tổ hợp rồi bấm thêm R hai lần) bị reset và bộ test nhận ra.
- Web (Chrome headless, bản release): 120 case không bấm R, không case nào reset; bấm R một lần giữa trận thì 0/12 reset; bấm hai lần thì 12/12 reset với `reset_reason = key_R`. Xem [regression-results.md](regression-results.md).
- Mọi phím trong các test là sự kiện giả lập. Chưa thử bàn phím vật lý, ghosting phần cứng hay bộ gõ (IME).

## Những đường có thể đưa tỷ số về 0–0

Chỉ có một chỗ tạo trận mới: `new_match()` ([src/game.gd:270](../../src/game.gd#L270)).

| Nơi gọi | Đi qua | Kích hoạt bởi |
|---|---|---|
| [src/game.gd:503-513](../../src/game.gd#L503-L513) | `start_play` | **Phím R**, hai lần khi đang trong trận (bản `9d98a4d`: một lần, dòng 423–425) |
| [src/game.gd:142](../../src/game.gd#L142) | `start_play` | Nút PLAY ([src/hud.gd:232](../../src/hud.gd#L232)), PLAY AGAIN ([src/hud.gd:247](../../src/hud.gd#L247)) |
| [src/game.gd:143](../../src/game.gd#L143) | `show_menu` | Nút MENU ([src/hud.gd:248](../../src/hud.gd#L248)), về màn hình menu |
| [src/game.gd:153-157](../../src/game.gd#L153) | `_ready` | Mở game |

Ngoài ra:

- Tỷ số chỉ được ghi ở `award()` ([src/match_sim.gd:236](../../src/match_sim.gd#L236), chỉ cộng 1). `reset_serve()` ([src/match_sim.gd:82](../../src/match_sim.gd#L82)) giữ nguyên tỷ số.
- Trong `src`, `main.tscn`, `project.godot` không có `reload_current_scene`, `change_scene_to_file`, autoload, InputMap, `_unhandled_input`, `_shortcut_input` hay phím tắt gắn vào nút.
- Các nút đặt `FOCUS_NONE` ([src/ui_kit.gd:73](../../src/ui_kit.gd#L73)) nên Space/Enter không bấm được chúng.
- Q/E/Shift chỉ dùng cho gameplay: V1 dive ở [src/game.gd:491](../../src/game.gd#L491), chạy nhanh ở [src/game.gd:541](../../src/game.gd#L541); V2 ở [src/v2/input_map.gd](../../src/v2/input_map.gd).

## Giả thuyết (chưa được chứng minh)

Ở bản `9d98a4d`, đường **bàn phím** duy nhất dẫn tới "về 0–0 và bắt đầu trận mới ngay" khi đang đấu là **R**: nhận cả khi đang giữ Shift/Ctrl, không hỏi xác nhận, và nằm sát phím E. Các khả năng cần log để xác nhận hoặc loại bỏ:

1. Chạm nhầm R khi đang giữ Q/E/Shift.
2. Bàn phím báo thêm phím ảo khi giữ nhiều phím (phụ thuộc phần cứng, chưa kiểm tra).
3. Layout khác QWERTY: game đọc `keycode` theo layout, ví dụ Colemak thì phím vật lý S báo là R (theo bảng layout, chưa chạy thử).

## Cách lấy bằng chứng

Log chỉ có trong **working tree này** (chưa commit), nên phải chơi bản chạy từ thư mục này.

1. Chơi bình thường: `godot --path .` (V1) hoặc `godot --path . -- --v2`.
2. Khi lỗi xảy ra, lấy file `~/Library/Application Support/Godot/app_userdata/Just Badminton/match-reset-debug.jsonl`. File chỉ được ghi thêm, reset không xoá. Test chạy headless ghi sang `match-reset-headless.jsonl` nên không lẫn vào đây.
3. Tìm dòng cuối có `reset_reason` khác `ready`, `ready_menu`, `scene_exit`.

Một lần R lẻ giờ không reset nhưng vẫn được ghi (`key_R_unconfirmed`). Nếu thấy dòng này mà bạn không cố ý bấm R thì giả thuyết được củng cố. Nếu trận vẫn về 0–0, log sẽ cho biết nguồn khác.

Trên web: mở DevTools, bật **Preserve log**, lọc `[match-reset]`.

| `reset_reason` | Ý nghĩa |
|---|---|
| `key_R` | Restart bằng R. Xem `input_event.key`, `input_event.physical` và `input_history` (10 giây trước đó) |
| `key_R_unconfirmed` | Nhận một lần R giữa trận, **không** reset |
| `play_button` | Bấm PLAY hoặc PLAY AGAIN |
| `menu_button` | Bấm MENU |
| `ready`, `ready_menu` với `session` mới | Game bị mở lại hoặc trang web bị tải lại, không phải reset trong trận |
| `untracked_new_match`, `score_decreased_in_place` | Tỷ số bị đổi ngoài `new_match()`: lỗi code, xem `caller` |
| `hud_mismatch` | Chỉ HUD hiển thị sai, dữ liệu tỷ số không đổi |

Bản export release không có `stack_trace` và `caller`; `reset_reason` vẫn đúng.

[match-reset-debug.jsonl](match-reset-debug.jsonl) trong thư mục này là **mẫu đối chứng** do test tạo ra (cố ý giữ Shift+Q+E rồi bấm R hai lần), **không phải** log của lỗi thật.

## Thay đổi với phím R

- Trận chưa kết thúc (kể cả đang tạm dừng): lần đầu hiện "R AGAIN TO RESTART", lần hai trong 2 giây mới chơi lại. Giữ phím R chỉ tính một lần.
- Màn hình kết thúc trận: một lần R như cũ.
- Q, E, Shift không đổi, không tổ hợp nào bị chặn riêng.
- Nếu nguyên nhân là phím ảo lặp lại hai lần trong 2 giây thì cách này không chặn được.

## File và dòng liên quan

| File | Nội dung |
|---|---|
| [src/reset_log.gd](../../src/reset_log.gd) (mới) | Ghi log JSONL, giữ lịch sử phím |
| [src/game.gd:270-321](../../src/game.gd#L270-L321) | `new_match` ghi log, watchdog cho reset đi đường khác |
| [src/game.gd:446-465](../../src/game.gd#L446-L465) | Ghi mọi phím/chuột, chuyển R sang `_press_restart` |
| [src/game.gd:501-513](../../src/game.gd#L501-L513) | Xác nhận R hai lần |
| [src/game.gd:641-644](../../src/game.gd#L641-L644) | Phát hiện HUD lệch dữ liệu |
| [src/hud.gd](../../src/hud.gd) | `score_text`, `score_mismatch`, `clear_call`, dòng trợ giúp `R R restart` |
| [tests/reset.gd](../../tests/reset.gd) (mới) | 50 kiểm tra cho log, R hai lần và nút restart |
| [tests/reset_matrix.gd](../../tests/reset_matrix.gd) (mới) | Ma trận tái hiện, kết quả ở [reproduction-matrix.csv](reproduction-matrix.csv) |
