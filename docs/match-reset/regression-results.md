# Kết quả kiểm thử (Godot 4.8 stable, macOS, nhánh feat/v1.1 trên `9d98a4d`, chưa commit)

## Test có sẵn: trước và sau khi sửa

| Bộ test | Trước | Sau |
|---|---|---|
| `tests/verify.gd` | 102 kiểm tra, 0 lỗi | 102 kiểm tra, 0 lỗi |
| `tests/v2/accept.gd` | 822, 0 lỗi | 822, 0 lỗi |
| `tests/v2/sim.gd` | 25, 0 lỗi | 25, 0 lỗi |
| `tests/v2/paths.gd` | 144, 0 lỗi | 144, 0 lỗi |
| `tests/v2/input.gd` | 35, 0 lỗi | 35, 0 lỗi |
| `tests/v2/flow.gd -- --v2` | 19, 0 lỗi | 19, 0 lỗi |
| `tests/v2/cases.gd` | 14/24 khớp | 14/24 khớp (output giống hệt) |

10 ca không khớp của `cases.gd` đã có từ trước và không thay đổi.

## Chân trượt (`tests/gait.gd`, mới)

`planted_foot_ratio` = tốc độ của chân đang chạm sàn theo hướng đi chia cho tốc độ thân (0 = chân đứng yên, 1 = bị kéo theo thân). Ngưỡng đạt: ≤ 0,10, áp cho cả `mean_slip`.

| Cấu hình (cả hai bên sân, phía gần) | Phím | Trước | Sau |
|---|---|---|---|
| V1 đi bộ | W | 1,61 | 0,00 |
| V1 chạy nhanh | W | 2,00 | 0,00 |
| V2 chạy | W | 1,98 | 0,00 |
| Cả ba | A / D | 1,41 đến 1,67 | 0,00 |
| Cả ba | S | 0,00 đến 0,39 | 0,00 |

Toàn bộ: trước sửa 36/36 kiểm tra lỗi, sau sửa 36/36 đạt, `planted_foot_ratio` và `mean_slip` đều 0,00.

Phép đo chạy ở vận tốc không đổi, nên không đo lúc tăng tốc, đổi hướng hay đứng lại. Khi đi ngang, hai chân bắt chéo và giày chồng lên nhau trong thoáng chốc.

## Log reset (`tests/reset.gd`, mới)

| Chế độ | Trước khi thêm log | Sau |
|---|---|---|
| V1 | 7 lỗi | 50/50 đạt |
| V2 | 7 lỗi | 50/50 đạt |

Lần chạy đỏ có 10 kiểm tra (các kiểm tra theo từng trường chỉ chạy khi đã có dòng log). Hai kiểm tra "phím gameplay giữ nguyên trận" và "không ghi reset" **đạt ngay từ đầu**, vì lỗi không tái hiện được. Chúng là chốt chặn hồi quy, không phải bằng chứng đã sửa lỗi.

Đã sửa thêm hai lỗi do chính phần mới này gây ra, mỗi lỗi có lần chạy đỏ trước khi sửa:

- `tests/reset.gd` phụ thuộc số điểm đã lưu trên máy: với `points=21`, kiểm tra nút PLAY AGAIN bị lỗi.
- Test chạy headless ghi vào đúng file log mà người chơi cần gửi. Giờ bản headless ghi vào `match-reset-headless.jsonl`.

Lần chạy cuối dùng `HOME` tạm, cả khi có `points=21` lẫn khi chưa có file cài đặt.

### R phải bấm hai lần khi đang trong trận

Test viết trước, chạy đỏ 7 kiểm tra ở mỗi chế độ (một lần R vẫn reset), sau khi sửa đạt hết. Phủ: một lần R không reset, giữ R không tính hai lần, quá 2 giây thì phải bấm lại, lần R đầu không lưu sang trận mới, đang tạm dừng vẫn cần hai lần, màn hình kết thúc chỉ cần một lần.

## Ma trận tái hiện (`tests/reset_matrix.gd`)

6 tiến trình: V1 và V2 ở 30, 60, 120 FPS. Chi tiết từng case: [reproduction-matrix.csv](reproduction-matrix.csv).

| | Số case | Reset |
|---|---|---|
| Tổ hợp Shift/Q/E, không bấm R | 3.384 | 0 |
| Đối chứng: tổ hợp rồi bấm R hai lần | 36 | 36 |

Phủ 6 thứ tự bấm; cách nhau 0, 1, 2, 4, 8, 16 tick; giữ 0,1 / 0,5 / 1 / 3 / 5 giây; 6 thứ tự nhả; có và không có key echo; có và không có WASD; 9 trạng thái (serve, rally, jump, lunge, recovery, shot pending, contact, point awarded, between points). Mọi case đều đạt đúng trạng thái yêu cầu. Ở V1, "lunge" là dive, và ở "contact" cú giao được đánh sau khi nhân vật đứng dậy, trong lúc phím vẫn giữ. Đây là tổ hợp chọn lọc, không phải tích đầy đủ của mọi yếu tố.

Chạy lại:

```bash
godot --headless --fixed-fps 60 --path . --script tests/reset_matrix.gd -- --fps=60 --csv=/duong/dan/tuyet/doi.csv [--v2]
```

## Restart hợp lệ

R (hai lần giữa trận, một lần khi hết trận), PLAY AGAIN và MENU vẫn hoạt động, mỗi lần restart ghi đúng một dòng với `reset_reason` tương ứng.

## Giới hạn

- Phím và chuột là sự kiện giả lập, chưa thử bàn phím vật lý, ghosting phần cứng, IME hay layout khác.
- Các test chạy cảnh game thật đọc và ghi thư mục `user://` của máy, gồm việc ghi đè `gameplay_v2_log.csv` (hành vi có sẵn của game). Để giữ dữ liệu của mình, đặt `HOME` sang một thư mục tạm khi chạy test.

## Web

Bản export release (không threads) từ working tree này, chạy trong Chrome headless ở 1280×720. Phím gửi qua Chrome DevTools Protocol nên đi qua trình xử lý phím thật của game. Chi tiết: [reproduction-matrix-web.csv](reproduction-matrix-web.csv).

| Chế độ | Case không bấm R | Reset | Bấm R một lần giữa trận | Bấm R hai lần | Lỗi console |
|---|---|---|---|---|---|
| V1 (mặc định) | 60 | 0 | 0/6 reset, ghi `key_R_unconfirmed` | 6/6 reset, ghi `key_R` | 0 |
| V2 (`?v2=1`) | 60 | 0 | 0/6 reset, ghi `key_R_unconfirmed` | 6/6 reset, ghi `key_R` | 0 |

Phủ 6 thứ tự bấm; cách nhau 0, 8, 16, 33, 130 ms; giữ 0,1 / 0,5 / 1 / 3 / 5 giây (từ 0,5 giây có key repeat); có và không có W+D. Không dàn dựng riêng từng trạng thái trận như bản native. Dòng log trên web có `stack_trace` và `caller` rỗng vì là bản release.

Ở V2, phím E cũng giao cầu, nên qua 60 case CPU có thể thắng hết trận, và khi đó một lần R chơi lại là đúng thiết kế. Vì vậy driver mở trận mới trước khối "một lần R".

Chưa thử trên Firefox, Safari hay bản deploy thật.
