# F03: trận đấu đôi lúc về 0–0 khi giữ Shift + Q + E

## Kết luận: NOT REPRODUCED

Chưa tái hiện được, nên **chưa xác định được nguyên nhân** và **không có bản sửa nào được coi là đã sửa F03**. Cái đã có: mọi lần khởi tạo lại trận đều để lại bằng chứng, và có bản chẩn đoán để chơi.

Số liệu từng lần chạy nằm ở [regression-results.md](regression-results.md).

## Trace mọi đường có thể reset trận

Chỉ có một chỗ tạo trận mới: `new_match()` ([src/game.gd:271](../../src/game.gd#L271), `Match.new` ở dòng 273).

| Đường được yêu cầu trace | Kết quả |
|---|---|
| `start_play()` | [src/game.gd:341](../../src/game.gd#L341). Ba nơi gọi: nút PLAY / PLAY AGAIN (dòng 143), phím R (dòng 521), chế độ demo từ dòng lệnh (dòng 156) |
| `Match.new()` | Chỉ trong `new_match()`. Ngoài ra chỉ test gọi |
| rematch / restart | Phím R ([src/game.gd:515](../../src/game.gd#L515)): hai lần trong 2 giây khi trận chưa xong, một lần ở màn hình kết thúc. PLAY AGAIN ([src/hud.gd:247](../../src/hud.gd#L247)) |
| score initialization | `Match._init` ([src/match_sim.gd:71](../../src/match_sim.gd#L71)). `reset_serve()` (dòng 82) giữ nguyên tỷ số |
| debug shortcuts | Không có phím debug. Công cụ dev chỉ là tham số dòng lệnh (`--demo`, `--shots`, `--pose`...) |
| UI shortcuts | Mọi nút HUD đặt `FOCUS_NONE` ([src/ui_kit.gd:73](../../src/ui_kit.gd#L73)) nên Space/Enter không bấm được. Không có InputMap tự định nghĩa, `_unhandled_input` hay `shortcut` |
| scene reload | Không có `reload_current_scene` / `change_scene_to_*`. Trên web, tải lại trang tạo `session` mới trong log |
| network state synchronization | Không có mạng: không `multiplayer`, RPC, HTTPRequest hay WebSocket. `JavaScriptBridge` chỉ đọc tham số URL |
| invalid state recovery | Không có đoạn nào phát hiện trạng thái hỏng rồi khởi tạo lại trận |

MENU ([src/hud.gd:248](../../src/hud.gd#L248)) cũng gọi `new_match()` (qua `show_menu`), và đưa về màn hình menu.

## Instrumentation

Mỗi dòng log ([src/reset_log.gd](../../src/reset_log.gd), [src/game.gd:301-333](../../src/game.gd#L301-L333)) có:

| Yêu cầu | Trường |
|---|---|
| match instance ID | `match_instance_id`, `previous_match_instance_id`, `match_id` |
| scene instance ID | `scene_instance_id`, `active_scene` |
| previous / new score | `previous_score`, `new_score` |
| previous / new phase | `previous_phase`, `new_phase` (kèm `previous_match_state`, `new_match_state`) |
| input event | `input_event`: `keycode`, `physical_keycode`, `shift_pressed`, `echo`, `location` |
| physics tick | `physics_tick`, `render_frame` |
| caller, stack trace | `caller`, `stack_trace` (rỗng ở bản web release) |
| reset reason | `reset_reason` |
| lịch sử phím | `input_history` (10 giây), `pressed_keys` |

Instance ID ghi dưới dạng chuỗi để không mất chữ số khi đọc JSON. Watchdog mỗi physics tick bắt cả trường hợp `Match` bị thay hoặc tỷ số bị giảm mà không qua `new_match()`.

## Giả thuyết (chưa được chứng minh)

1. **Phím R.** Ở bản `9d98a4d`, đường bàn phím duy nhất đưa trận đang đấu về 0–0 là một lần R, nằm sát E, nhận cả khi đang giữ Shift. Có thể do chạm nhầm, phím ảo khi giữ nhiều phím, hoặc layout khác QWERTY (game đọc `keycode` theo layout). Working tree hiện bắt bấm R hai lần (theo yêu cầu trước của Long), nên một R lạc giờ chỉ để lại dòng `key_R_unconfirmed`.
2. **Click trúng PLAY AGAIN.** Ngay sau điểm kết thúc trận, một click định đánh cầu nếu rơi vào nút PLAY AGAIN sẽ mở trận mới. Log sẽ là `play_button` với `previous_score` đã đạt điểm thắng.

Log từ một lần lỗi thật sẽ xác nhận hoặc loại cả hai.

## Bản chẩn đoán cho Long

```bash
tools/diagnostic-play.command          # gameplay mặc định
tools/diagnostic-play.command --v2     # gameplay_v2
```

Hoặc double-click file trong Finder (chạy mặc định). Đây là bản chạy từ mã nguồn (debug), nên log có stack trace. Mỗi phiên tạo một file trong `build/diagnostics/` (đã gitignore), ghi thêm ngay khi sự kiện xảy ra, không gửi đi đâu.

Khi tỷ số tự về 0–0: thoát game, gửi file mà script in ra. Dòng cần xem là dòng cuối có `reset_reason` khác `ready`, `ready_menu`, `scene_exit`.

`match-reset-debug.jsonl` trong thư mục này là **mẫu đối chứng do test tạo ra**, không phải log của lỗi thật.

## Chưa kiểm tra

- Bàn phím vật lý, ghosting phần cứng, IME, layout khác QWERTY. Máy chạy test không cấp quyền gửi phím ở mức hệ điều hành (`CGPreflightPostEventAccess` trả về false), nên mọi phím đều là sự kiện đưa vào engine hoặc vào Chrome.
- Firefox, Safari, bản deploy thật.
- Máy và hệ điều hành đã xảy ra lỗi, nếu khác macOS.
