# P2.5 chặng 1 — Ngắm một trục ngang & độ sâu theo kỹ thuật

> **Báo cáo theo thời điểm, không phải đặc tả.** Ghi lại chặng 1 ngày 24/12/2026. Đặc tả đang hiệu lực: [UPGRADE-PLAN](../UPGRADE-PLAN.md).

Ngày 24/12/2026. Chưa commit, chưa push, chưa deploy. Chờ Long chơi thử.

## 1. Thay đổi

| Mục | File |
|---|---|
| `Command.aim` là số -1…+1; chỉ đọc chuột trục X, `SENS = 2,0` | `src/command.gd`, `src/athlete.gd`, `src/game.gd` |
| Bắt chuột khi chơi, trả khi menu / tạm dừng / kết quả; mất khoá thì tạm dừng | `src/game.gd` |
| Bảng độ sâu, thử 3 độ sâu, ô giao cầu | `src/stroke.gd` |
| Vòng hồng chỉ chạy ngang, ở `3,35 × K`; lúc giao nằm ở độ sâu cú giao | `src/match_sim.gd`, `src/court_markers.gd`, `src/char_view.gd` |
| AI chỉ chọn nút và `aim` ngang; bỏ `AIM_DEPTH` | `src/ai.gd` |
| Bỏ `aim_point`, `aim_vec` | `src/rig.gd`, `src/hit_window.gd` |
| Máy phát cầu bài tập tự giải đường bay; vùng giao ngắn nới tới `2,90` | `src/drill.gd` |
| Chữ hướng dẫn | `src/hud.gd`, `README.md` |

Không đổi: gán nút, tốc độ chạy, tầm với, cửa sổ bấm, tham số độ khó AI, sai số thực thi.

## 2. Review

Tự review, không độc lập.

Test đổi về kỳ vọng (không chỉ đổi kiểu dữ liệu):

| Test | Đổi |
|---|---|
| Smash không qua được lưới → `NET` | Nay chỉ kiểm vẫn là smash, không bị đổi cú. |
| Block từ vạch cuối → vào lưới | Nay kiểm vẫn là block ở độ sâu dễ nhất. |
| Trỏ ra ngoài vạch → `OUT`; rơi đúng con trỏ | Bỏ: thiết kế mới không còn. |
| AI chọn sâu / nông | Bỏ phần độ sâu: AI không còn chọn. |
| Trỏ nhầm ô giao | Nay là: gạt hết sang hai bên vẫn đúng ô. |
| Easy trả giao ngắn | Mẫu 10 → 100 cú, giữ ngưỡng 45% (10 cú quá nhiễu). |
| Bài `SMASH DEFENSE`, ca "Sai nút" | Bot đứng sớm hơn và bấm `E` để tạo đúng tình huống. |

## 3. Kết quả

`GATE 12/12 PASS`, `cases 14/24` (bằng mốc trước).

### PASS
- Chuột lên/xuống không đổi `aim`; trái/phải đúng chiều, dừng ở biên; cùng quãng chia theo 30/60/120/144 nhịp ra cùng `aim`.
- `WASD`, nhảy, camera zoom/pan không đổi `aim`.
- Giao ô chẵn và lẻ, cả hai người giao: chuột trái là bên trái người đánh, 60/60 cú hợp lệ (`aiming-regression.csv`).
- Mỗi cú `clean` rơi trong khoảng của nó; `clear` sâu hơn `drop`; gạt hết chuột vẫn trong vạch.
- Logic tạm dừng khi mất khoá chuột (test headless, không phải trình duyệt).

### FAIL
- **"Không ép mọi cú qua lưới":** cơ chế `NET` còn trong code nhưng trong rally gần như không xảy ra nữa. Xem `known-issues.md` mục 1.
- **"Chạm tốt thì ngắn hơn":** ở một số ca, chạm tốt hơn lại rơi sâu hơn. Xem mục 2.

### NOT RUN
- Trình duyệt thật: bắt chuột, `Esc`, `P`, mất focus.
- Ảnh và video trước/sau (cần mở cửa sổ game).
- Thời gian `launch()` trên bản web.
- Chơi thử / cảm giác chơi.

## Số đo

`launch()` trên cùng 1620 ca, máy Mac, headless, 3 lần chạy:

| | Trước | Sau |
|---|---|---|
| Trung bình | 0,56 ms | 0,82 ms |
| p99 | 1,27 ms | 2,1 ms |
| Lớn nhất | 1,4 ms | 2,4 ms |
| Ca không có đường bay `clean` | 104 | 9 |

`shot-depth-matrix.csv` (2160 ca): 26 ca không `clean` ở cả ba độ sâu (`block` 22, `half` 4). Xử lý: bắn ở độ sâu dễ nhất, không đổi cú, vật lý quyết định. Cả 26 ca đều qua lưới.

AI đấu AI, 20 trận mỗi cặp, seed cố định (cú/điểm, rồi tỷ lệ điểm kết thúc):

| Cặp | Cú/điểm | `OUT` | `NET` |
|---|---|---|---|
| Easy – Easy | 11,5 → 12,5 | 42,0 → 42,7% | 8,3 → 0,0% |
| Medium – Medium | 5,9 → 8,2 | 11,8 → 17,3% | 7,5 → 0,0% |
| Hard – Hard | 7,6 → 21,3 | 0,0 → 0,0% | 5,4 → 0,0% |
| Novice – Easy | 5,7 → 5,9 | 12,7 → 16,0% | 10,8 → 0,0% |
| Novice – Medium | 6,3 → 8,0 | 13,0 → 15,7% | 13,0 → 0,0% |

AI hụt cú giao ngắn (300 cú mỗi mức): Easy 29,0 → 26,7%; Medium và Hard 0 → 0%.

## 4. Chơi thử (1–2 phút)

`godot --path . -- --practice`

1. Đưa chuột lên/xuống: vòng hồng đứng yên. Trái/phải: quét hết sân trong khoảng nửa màn hình. `SENS` vừa tay chưa?
2. Giao ở cả hai ô: đẩy chuột trái thì cầu sang trái bạn.
3. Trong rally: chuột trái ra cầu sâu, chuột phải ra cầu ngắn.
4. `P` / `Esc` trả chuột; chơi tiếp thì chuột bị giữ lại. Chuyển sang app khác thì game tạm dừng.
5. Đánh vài điểm với Medium: pha cầu có dài quá, có thiếu lỗi vào lưới không?
