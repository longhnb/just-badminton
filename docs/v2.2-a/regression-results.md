# V2.2-A: kết quả kiểm thử

Godot 4.8 stable, macOS, nhánh `feat/v1.1` trên `9d98a4d`, chưa commit. Mọi tiến trình game chạy với `HOME` tạm. Log thô nằm trong [evidence/](evidence/).

| Mục | Trạng thái |
|---|---|
| F03 reset giữa trận | **NOT REPRODUCED**, chưa có bản sửa được chứng minh. Đã có instrumentation và bản chẩn đoán |
| F08 bộ đếm FPS | Đã sửa, có control dương |
| F09 đo chân trượt | Đã bổ sung chỉ số, rồi sửa: chân trên sàn không còn xê dịch |
| F10 rally bằng WASD | Đã đếm tách riêng, có rally thật |
| F11 sprint latch của V1 | RED → GREEN |

## F03: ma trận native

[tests/reset_matrix.gd](../../tests/reset_matrix.gd), 9 tiến trình: default, `--v1`, `--v2` ở 30, 60, 120 FPS. Từng case: [reset-reproduction.csv](reset-reproduction.csv).

| Khối | Số case | Mất trận |
|---|---|---|
| Tổ hợp Shift/Q/E, không restart | 5.076 | 0 |
| Một trận liên tục, không gọi `start_play()` (9 trận, tổng 1.000 tổ hợp ngẫu nhiên, mỗi trận tới 28 điểm) | 9 | 0 |
| Đối chứng: tổ hợp rồi R hai lần | 54 | 54 (đúng kỳ vọng) |
| Đối chứng: tổ hợp rồi PLAY AGAIN | 54 | 54 (đúng kỳ vọng) |

"Mất trận" là một trong các điều: đối tượng `Match` khác, `match_seq` đổi, scene khác, tỷ số giảm, hoặc log có mục reset. Mọi case đạt đúng trạng thái yêu cầu trước khi bấm tổ hợp.

- 6 thứ tự bấm; cách nhau 0, 1, 2, 4, 8, 16 tick; giữ 0,1 / 0,5 / 1 / 3 / 5 giây; 6 thứ tự nhả; có và không có echo; có và không có WASD.
- Trạng thái: serve, rally, jump, lunge, recovery, shot pending, contact, point awarded, between points. Ở default/V1, "lunge" là dive, và ở "contact" cú giao được đánh sau khi đứng dậy, phím vẫn giữ.
- Tỷ số khởi đầu 3–2. Mọi sự kiện mang cờ Shift như bàn phím thật.
- Đây là tổ hợp chọn lọc, không phải tích đầy đủ của mọi yếu tố.
- `game.start_play()` chỉ dùng để mở case, không gọi giữa các input.

## F03: ma trận web

[tests/web/reset-web.mjs](../../tests/web/reset-web.mjs), bản export release, Chrome headless, ba URL (không query, `?v2=0`, `?v2=1`). Từng case: [reset-reproduction-web.csv](reset-reproduction-web.csv). Tỷ số khởi đầu khác 0–0.

| Khối (mỗi bản) | Số case | default | V1 | V2 |
|---|---|---|---|---|
| Tổ hợp Shift/Q/E, không R | 60 | 0 mất trận | 0 | 0 |
| Bấm R một lần: chỉ ghi log, không restart | 6 | 6/6 | 6/6 | 6/6 |
| Đối chứng: R hai lần, restart | 6 | 6/6 | 6/6 | 6/6 |
| Đối chứng: PLAY AGAIN sau khi trận kết thúc | 1 | đạt | đạt | đạt |

Lỗi console: 0. Bản release không có stack trace (`get_stack()` rỗng), nên log web chỉ có `reset_reason`. Raw: [web-summary.json](evidence/reset/web-summary.json), `evidence/reset/web-log-*.jsonl.gz`.

## Instrumentation

`tests/reset.gd` được thêm kiểm tra cho instance ID, phase và mã phím: **đỏ 12 lỗi** ở mỗi chế độ trước khi sửa log, **62/62 đạt** sau khi sửa (V1 và V2).

## F08: đếm Lunge/Dive trên mọi physics tick

[tests/audit/fps.gd](../../tests/audit/fps.gd), default / `--v1` / `--v2` ở 30, 60, 120, 144 FPS. Đếm cả press, hold, release, recovery.

| Kịch bản | Kỳ vọng | Đo được (cả 12 lần chạy) | Cách đếm cũ (48 tick sau khi nhả) |
|---|---|---|---|
| WASD (D, A, W, S) | 0 | 0 | 0 |
| Control dương: đúng một Lunge (V2 `Shift+D`) hoặc Dive (V1 `Q+D`) | 1 | 1, ở tick nhấn | **0, bỏ sót** |

Số tick lấy mẫu bằng số tick engine đã chạy. Raw: [evidence/fps/](evidence/fps/).

## F09: chân trượt

[tests/audit/anim.gd](../../tests/audit/anim.gd). Đã bổ sung abs, RMS, P95, max, stance max, trượt ngang, số mẫu chạm sàn, và đo trên match thật bằng phím thật. Metric cũ (signed) vẫn giữ để đối chiếu.

**Kết quả: chân đang chạm sàn không còn xê dịch.** Vận tốc không đổi (18 cấu hình) và match thật (default và V2, 30 / 60 / 120 / 144 FPS) đều đo được signed, abs, RMS, P95, max, stance max bằng 0,000.

### Cách sửa: khoá chân

Trong [src/char_view.gd](../../src/char_view.gd), bàn chân trên sàn được khoá vị trí và hướng mũi trong không gian thế giới. Muốn di chuyển phải nhấc lên bước: theo nhịp chạy, khi cách vị trí chuẩn quá 0,3 m, khi thân xoay quá 0,7 rad, hoặc khi đứng lại mà chân còn lệch. Nhảy, dive và nằm giữ tư thế cũ.

Lịch sử đo (match thật):

**default (V1), 120 FPS**

| Kịch bản | abs (m/s): `9d98a4d` → bản sửa trước → bây giờ | P95 (m/s) | Max (m/s) | Stance max (m) | Mẫu chạm sàn: `9d98a4d` → bây giờ |
|---|---|---|---|---|---|
| start | 1,47 → 0,71 → 0,00 | 5,89 → 2,04 → 0,00 | 6,56 → 3,66 → 0,00 | 0,56 → 0,21 → 0,00 | 113 → 83 |
| run | 2,35 → 0,48 → 0,00 | 6,35 → 1,60 → 0,00 | 6,56 → 3,66 → 0,00 | 0,60 → 0,18 → 0,00 | 147 → 118 |
| stop | 1,50 → 0,16 → 0,00 | 6,89 → 0,82 → 0,00 | 7,13 → 3,70 → 0,00 | 0,65 → 0,10 → 0,00 | 213 → 193 |
| reversal | 3,12 → 0,57 → 0,00 | 6,45 → 2,21 → 0,00 | 6,63 → 3,77 → 0,00 | 0,61 → 0,35 → 0,00 | 266 → 206 |
| diagonals | 4,19 → 0,71 → 0,00 | 13,53 → 2,96 → 0,00 | 14,37 → 5,00 → 0,00 | 0,77 → 0,34 → 0,00 | 241 → 209 |
| circle | 5,53 → 0,38 → 0,00 | 13,20 → 1,40 → 0,00 | 14,85 → 5,10 → 0,00 | 0,77 → 0,12 → 0,00 | 430 → 438 |
| sprint_reversal | 3,78 → 0,85 → 0,00 | 10,99 → 3,56 → 0,00 | 13,34 → 5,05 → 0,00 | 0,71 → 0,41 → 0,00 | 213 → 165 |

**V2, 120 FPS**

| Kịch bản | abs (m/s): `9d98a4d` → bản sửa trước → bây giờ | P95 (m/s) | Max (m/s) | Stance max (m) | Mẫu chạm sàn: `9d98a4d` → bây giờ |
|---|---|---|---|---|---|
| start | 2,42 → 0,65 → 0,00 | 11,06 → 1,73 → 0,00 | 12,95 → 5,55 → 0,00 | 0,70 → 0,19 → 0,00 | 110 → 80 |
| run | 4,30 → 0,39 → 0,00 | 12,76 → 1,22 → 0,00 | 13,00 → 5,55 → 0,00 | 0,70 → 0,14 → 0,00 | 142 → 105 |
| stop | 2,76 → 0,17 → 0,00 | 13,48 → 0,86 → 0,00 | 14,20 → 5,60 → 0,00 | 0,77 → 0,11 → 0,00 | 209 → 175 |
| reversal | 5,23 → 0,71 → 0,00 | 12,76 → 2,30 → 0,00 | 13,00 → 5,57 → 0,00 | 0,70 → 0,30 → 0,00 | 259 → 206 |
| diagonals | 4,82 → 0,51 → 0,00 | 13,06 → 1,97 → 0,00 | 14,14 → 5,49 → 0,00 | 0,77 → 0,18 → 0,00 | 239 → 192 |
| circle | 6,99 → 0,40 → 0,00 | 13,36 → 1,43 → 0,00 | 14,34 → 5,60 → 0,00 | 0,78 → 0,13 → 0,00 | 427 → 420 |

Số 30, 60, 144 FPS: [evidence/anim/](evidence/anim/).

**Đọc bảng này cho đúng:**
- Số 0 là hệ quả của thiết kế (chân khoá thì không trượt được). Nó không đo dáng chạy có đẹp hay không.
- Chân ở trên không nhiều hơn: số mẫu chạm sàn giảm tới khoảng 27% so với `9d98a4d` (circle gần như không đổi).
- Khi đảo chiều hoặc lunge, sẽ thấy thêm những bước nhấc nhanh.
- Đã xem ảnh chụp cận cảnh ([chạy](evidence/anim/frames-run.png), [đảo chiều](evidence/anim/frames-reversal.png), [đi vòng](evidence/anim/frames-circle.png), [dừng](evidence/anim/frames-stop.png)): không thấy chân bị kéo dài hay gãy. **Độ mượt khi chuyển động chưa được ai xem bằng mắt.**

[tests/gait.gd](../../tests/gait.gd) có 126 kiểm tra: khởi động, dừng, đảo chiều (kể cả đảo tức thì như lunge V2), đi vòng 8 hướng, lunge, xoay người tại chỗ. Chân trên sàn không được xê dịch quá 2 mm hay xoay quá 0,01 rad mỗi frame, chân giơ không được nhảy, và chân vẫn phải có thời gian chạm sàn. Trên bản trước khi khoá chân: **đỏ 90**, bây giờ **126/126 đạt**.

Điều kiện đo: trận được giữ ở phase POINT để nhân vật đi được toàn nửa sân (lúc giao cầu chỉ được đi trong ô giao cầu). Không mẫu nào chạm biên. "Chạm sàn" là khi giày ở độ cao sàn, không phải phép đo vật lý tiếp xúc.

## F10: WASD và số rally

[tests/audit/wasd.gd](../../tests/audit/wasd.gd), 60 FPS. Đơn vị là physics tick (120 tick = 1 giây).

| Cấu hình | Suite | Rally thật | Ép CPU giao | Serve | Toss | Cầu đang bay | Chuyển điểm | Hết trận | Cú dài nhất | Dive/Lunge |
|---|---|---|---|---|---|---|---|---|---|---|
| default | `serve_wait_30s` | 0 | 0 | 3600 | 0 | 0 | 0 | 0 | 0 | 0 |
| default | `cpu_serves_30s` | 7 | 1 | 568 | 421 | 1237 | 1374 | 0 | 1 | 0 |
| default | `rally_play_60s` | 6 | 0 | 405 | 437 | 5213 | 1145 | 0 | 7 | 0 |
| --v1 | `serve_wait_30s` | 0 | 0 | 3600 | 0 | 0 | 0 | 0 | 0 | 0 |
| --v1 | `cpu_serves_30s` | 7 | 1 | 644 | 460 | 1122 | 1374 | 0 | 1 | 0 |
| --v1 | `rally_play_60s` | 3 | 0 | 217 | 173 | 6123 | 687 | 0 | 13 | 0 |
| --v2 | `serve_wait_30s` | 0 | 0 | 3600 | 0 | 0 | 0 | 0 | 0 | 0 |
| --v2 | `cpu_serves_30s` | 7 | 1 | 710 | 392 | 895 | 1603 | 0 | 1 | 0 |
| --v2 | `rally_play_60s` | 11 | 0 | 972 | 616 | 3322 | 2290 | 0 | 3 | 0 |

- `serve_wait`: người chơi giữ quyền giao và không đánh, nên không có rally nào.
- `cpu_serves`: trao quyền giao cho CPU. Số lần ép được đếm riêng, không tính là rally.
- `rally_play`: WASD đuổi theo cầu, đỡ bằng J hoặc click trái. Không bấm Shift, Q, E, chuột phải.
- AI dùng seed ngẫu nhiên nên số rally khác nhau giữa các lần chạy.

## F11: sprint latch (V1)

[tests/sprint.gd](../../tests/sprint.gd). Trước khi sửa: **8 lỗi** ở V1. Sprint còn lại sau khi nhả W lúc pause (P, Esc), ở menu và ở màn hình kết thúc. Sau khi sửa: **15/15** ở V1 và V2.

Đối chứng vẫn đúng: double-tap vẫn sprint, giữ W xuyên pause vẫn sprint.

## Mất focus (cửa sổ thật)

[tests/audit/focus.gd](../../tests/audit/focus.gd): giữ W, đưa Finder ra trước, không gửi key-up.

| Cấu hình | Mất focus | Pause | Trôi khi đang ở ngoài | Sprint khi đi D sau đó |
|---|---|---|---|---|
| default, `--v1`, `--v2` | có | có | 0,000 m | không |

Cửa sổ mở đầu tiên đôi khi bị ứng dụng khác giành focus. Harness báo INVALID và chạy lại, không tính là kết quả. Raw: [evidence/focus/](evidence/focus/).

## Bộ test hồi quy

| Bộ test | Kết quả |
|---|---|
| `tests/verify.gd` | 102 kiểm tra, 0 lỗi |
| `tests/v2/accept.gd` | 822, 0 lỗi |
| `tests/v2/sim.gd` | 25, 0 lỗi |
| `tests/v2/paths.gd` | 144, 0 lỗi |
| `tests/v2/input.gd` | 35, 0 lỗi |
| `tests/v2/flow.gd -- --v2` | 19, 0 lỗi |
| `tests/v2/cases.gd` | **14/24 khớp**, output giống hệt bản trước khi sửa |
| `tests/gait.gd` | 126, 0 lỗi |
| `tests/reset.gd` | 62, 0 lỗi (V1 và V2) |
| `tests/sprint.gd` | 15, 0 lỗi (V1 và V2) |

10 case không khớp của `cases.gd` đã có từ trước. Raw: [evidence/regression/](evidence/regression/).

## Thay đổi gameplay trong working tree

- **R phải bấm hai lần** khi đang trong trận: yêu cầu trước đó của Long, vẫn giữ.
- **F11:** nhả W ở bất kỳ màn hình nào đều tắt sprint.
- **Khoá chân:** chỉ đổi hình ảnh. Ma trận reset (native và web) chạy **trước** thay đổi này; các bộ test ở bảng trên chạy sau.

## Chạy lại

```bash
BEFORE=/duong/dan/checkout/9d98a4d tests/audit/run.sh out fps anim wasd
tests/audit/run.sh out focus
godot --headless --fixed-fps 60 --path . --script tests/reset_matrix.gd -- --fps=60 --csv=/duong/dan/tuyet/doi.csv [--v1|--v2]
godot --headless --path . --export-release "Web" /thu/muc/web/index.html
node --experimental-websocket tests/web/reset-web.mjs /thu/muc/web /thu/muc/ket-qua
```

## Giới hạn

- Không gửi được phím ở mức hệ điều hành trên máy này. Chưa thử bàn phím vật lý, ghosting, IME, layout khác.
- Web chỉ thử Chrome headless, bản export release local, không phải bản deploy.
