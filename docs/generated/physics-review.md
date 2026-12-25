# P2.5 — Physics & Shot Execution Review

> **Báo cáo theo thời điểm, không phải đặc tả.** Kết luận `NO-GO` ở đây là của bản thử Phase B, đã bỏ. Đặc tả đang hiệu lực: [UPGRADE-PLAN](../UPGRADE-PLAN.md).

Ngày 24/12/2026. **Phase A đã sửa trong repo, chưa commit. Phase B là bản thử ngoài repo, chưa tích hợp gì.** Tự review, không độc lập. Chưa có người thật chơi thử bản nào trong B–E.

## Kết luận

| Việc | Kết quả |
|---|---|
| Phase A: trần tốc độ | **PASS**. Không cú nào rời vợt vượt trần. |
| C: đường chuẩn không phụ thuộc `q` | Chạy được. **Có đổi cân bằng**: smash/jump smash/half đổi tốc độ, độ sâu; CPU Hard đấu Hard từ 22,0 còn 10,2 cú/điểm. |
| D: bỏ tự đổi smash → half | Chạy được. Đứng một mình thì chạm xấu được cú mạnh hơn (+36% đến +64% tốc độ), nên **phải đi cùng mô hình sai số**. |
| E: sai số thực thi deterministic | **NO-GO với bộ hằng số này.** Cú chạm nhẹ vào lưới 41–50% trên lưới đo; đánh lệch không ra cầu yếu/thiếu sâu mà ra lỗi mất điểm. |
| Hiệu năng WebGL | **NOT RUN**. |

## 1. Phase A — trần tốc độ (đã làm trong repo)

**Nguyên nhân:** khi không có đường bay qua lưới ở độ dốc đang thử, `Solver.refly()` cho phép tốc độ tới hằng số chung `FULL = 78 m/s` thay vì trần của cú trong `PROFILE`.

**Sửa:** `refly()` nhận trần của cú; bỏ `FULL`. Không đổi thông số nào khác ([src/solver.gd](../../src/solver.gd)).

**Test:** `no_shot_leaves_faster_than_its_cap()` trong [tests/regressions.gd](../../tests/regressions.gd), đo vận tốc thật rời vợt qua `rally_strike`. Trước sửa: 514 check, 3 fail. Sau sửa: 0 fail.

**Gate:** trước sửa `12/12 PASS`, `cases 14/24`; sau sửa `12/12 PASS`, `cases 14/24`.

| Nguồn | Số ca | Vượt trần trước | Sau | Ghi chú |
|---|---|---|---|---|
| Lưới fixtures (A so với B) | 13.200 hàng | 0 | 0 | 0 hàng khác nhau |
| Tiếp điểm cực đoan | 4.352 | 300 (`half`, tối đa +17,9 m/s) | 0 | Kết quả cú đánh không đổi |
| `solve()` ngẫu nhiên, mọi `PROFILE` | 6.000 | 1.327 (tối đa +60 m/s) | 0 | 0 cú `clean` bị đổi; 337 cú không `clean` đổi kết quả |
| CPU Hard đấu Hard | 7.378 → 7.893 cú | 109 (`push` 78 m/s so trần 18; `lift` 78 so 48) | 0 | |
| CPU các cặp khác | | 3 | 0 | |

337 ca đổi kết quả: `IN→OWN SIDE` 159, `NET→IN` 96, `IN→NET` 61, `NET→OWN SIDE` 20, `IN→OUT` 1. Đích ngẫu nhiên có những ca game thật không hỏi tới (ví dụ `net` nhắm sâu).

**Đính chính:** plan mục 5 A1 từng ghi "không đổi số nào trong AI đấu AI". **Sai.** CPU có vượt trần (112 cú ở bản cũ), nên trận đấu cùng seed rẽ khác đi sau cú đầu tiên bị sửa. Tỷ lệ `OUT`/`NET` tổng gần như không đổi.

Chi tiết: [speed-cap-regression.csv](speed-cap-regression.csv).

## 2. Nguồn dữ liệu — tách riêng, không trộn

| Nguồn | Cỡ | Dùng để | Không dùng để |
|---|---|---|---|
| Log chơi thật 2D cũ | 5 phiên | Không dùng | Mọi kết luận về game 1D |
| Log chơi thật 1D | 2 phiên, 38 cú trúng, 14 điểm ngắm khác nhau | Chỉ mô tả | Chỉnh hằng số |
| Lưới tổng hợp | 12.240 cú đo được (cả hai bên) | So A–E cùng fixtures | Tỷ lệ lỗi khi chơi thật |
| CPU đấu CPU | 20 trận × 5 cặp, seed cố định | So A–E | Cảm giác chơi |

Log 1D thật: `lift` 14, `drive` 7, `high_serve` 5, `drop` 5, `short_serve` 3, `jump_smash` 2, `clear` 1, `net` 1; `q` p10/50/90 = 0,83/0,99/1,00. Log thiếu thăng bằng và vận tốc lúc chạm nên **không phát lại được cho bản E**. Quá ít để kết luận gì. Dữ liệu thô không nằm trong gói gửi đi.

## 3. Năm bản đối chứng

| Bản | Gồm |
|---|---|
| A | Trạng thái trước Phase A (chặng 1) |
| B | A + trần tốc độ. **Đây là repo hiện tại** |
| C | B + đường chuẩn khả thi, bỏ thử độ sâu theo `q` |
| D | C + bỏ tự đổi smash/jump smash → half khi `q` thấp |
| E | D + sai số thực thi |

Năm bản là năm bản sao mã nguồn riêng, không có cờ hay nhánh chạy song song trong `src/`.

**C — đường chuẩn** (độ sâu tính theo mét sân chuẩn, nhân 1,2 trong game):
- Cú đặt cầu có một độ sâu định trước: `clear`/`lift` 6,5; `drive` 6,2; `push` 4,5; `drop` 1,3; `net` 0,5; `block` 1,4; `kill` 2,0.
- Điểm chạm không bay được độ sâu đó thì lấy độ sâu `clean` **gần nhất** về phía đầu dễ (chia đôi 4 lần). Phần này vẫn là một phép tìm độ sâu, nhưng chỉ phụ thuộc hình học, không phụ thuộc `q`.
- Smash đánh bằng lực cố định theo đường dốc nhất còn qua lưới, độ sâu là đầu ra: `smash` 30, `jump_smash` 36, `half` 22 m/s.

**E — sai số** (áp một lần sau khi có đường chuẩn, không tìm lại đường an toàn, không RNG, không đọc `q`):

| Nguyên nhân (mức tối đa) | Mất lực | Ngửa (độ) | Lệch ngang (độ) |
|---|---|---|---|
| Chạm muộn/sau vai | 15% | 5 | 0 |
| Rướn quá tầm | 20% | 3 | 4 |
| Mất trụ | 15% | 3 | 0 |
| Đang lùi | 20% | 2 | 0 |
| Đang chạy ngang | 0 | 0 | 5 |
| Bấm muộn | 10% | 2 | 0 |

Mất lực nhân dồn; góc ngửa chỉ lấy nguyên nhân nặng nhất; lệch ngang cộng hai thành phần. **Mọi số ở C và E là giá trị đặt thử, chưa hiệu chuẩn.**

**Bản E khác đề xuất ở plan mục 5:** plan có lỗi **cụp** (mất trụ, chạm sau ở cú dưới tay và sát lưới, cầu sát sàn). E chỉ có lỗi **ngửa** và mất lực. Vì vậy E mới đo được "cầu nổi, yếu", chưa đo được "đánh cắm vào lưới".

## 4. Vì sao 6.600 tổ hợp mà chỉ đo 6.120

Mỗi bên sân: 11 cú × 10 tư thế × 4 vị trí ngang × 3 độ lệch sâu × 5 điểm ngắm = 6.600. Thiếu 480:

| Số ca | Tổ hợp | Lý do |
|---|---|---|
| 420 | `sat_san` × 7 cú trên đầu (`clear`, `drive`, `push`, `smash`, `jump_smash`, `half`, `kill`) | Fixture không tồn tại: không đánh được cú đó khi cầu sát sàn |
| 60 | `lift` × `cham_muon` | `Stroke.pose()` từ chối: ngoài tầm vợt |

Hai bên sân: 12.240 đo được, 960 có ghi lý do trong CSV thô. Ở A–E, **không cặp nào** khác kết quả hoặc độ sâu giữa hai bên sân.

## 5. Vì sao Smash 29, Jump Smash 21, Half 30, Clear 27 m/s

Bản A và B không có khái niệm "lực của cú". Tốc độ chỉ là đáp số của `solve()` cho độ sâu được yêu cầu: đích xa thì nhanh.

| Cú (một điểm chạm, đứng vững) | Độ sâu muốn | `clean` từ | Thực đánh | Tốc độ |
|---|---|---|---|---|
| `smash`, cầu cao 1,9 m, cách lưới 4,1 m | 2,0 | 4,5 | 5,3 | 29 |
| `jump_smash`, cầu cao 2,4 m, cách lưới 4,1 m | 1,5 | 2,5 | 3,15 | 21 |
| `half`, cao 1,9 m, cách lưới 4,1 m | 2,5 | 4,5 | 5,5 | 30 |
| `clear`, cao 1,9 m, cách lưới 6,1 m | 6,5 | 0,5 trở xuống | 6,5 | 27 |

`smash` muốn cắm nhưng từ 1,9 m không qua được lưới, nên lùi về đầu sâu 5,3. `jump_smash` chạm cao hơn nên bay được đường ngắn hơn, và đường ngắn thì chậm. `half` lùi về 5,5, sâu hơn `smash`, nên nhanh hơn `smash`. Thứ tự này ngược với ngoài đời.

Số đo ở tư thế tốt (trung bình nhiều vị trí và điểm ngắm, A = B):

| Cú | Rời vợt | Qua lưới | Tới người nhận | Thời gian tới | Góc phóng | Góc rơi | Đỉnh | Độ sâu |
|---|---|---|---|---|---|---|---|---|
| clear | 28,1 | 10,0 | 7,7 | 1,83 s | 33,9° | 71,8° | 5,8 m | 6,5 |
| lift | 20,1 | 11,5 | 7,2 | 1,68 s | 42,6° | 70,5° | 4,6 m | 6,5 |
| drive | 28,7 | 17,4 | 9,6 | 0,60 s | 6,8° | 35,5° | 1,7 m | 6,2 |
| push | 12,1 | 10,0 | 6,5 | 0,74 s | 19,3° | 49,8° | 2,0 m | 4,5 |
| drop | 13,4 | 6,6 | 6,7 | 0,97 s | 21,0° | 55,9° | 2,7 m | 1,3 |
| net | 5,9 | 3,6 | 4,5 | 0,79 s | 48,8° | 68,0° | 2,0 m | 0,53 |
| block | 9,8 | 5,5 | 5,8 | 0,84 s | 29,9° | 56,5° | 2,1 m | 1,4 |
| smash | 32,4 | 18,6 | 12,7 | 0,41 s | −0,7° | 29,2° | 1,9 m | 5,2 |
| jump_smash | 22,5 | 13,1 | 11,0 | 0,42 s | −4,8° | 34,4° | 2,4 m | 3,15 |
| half | 32,5 | 18,6 | 12,2 | 0,44 s | 0° | 30,1° | 1,9 m | 5,4 |
| kill | 8,1 | 7,0 | 6,7 | 0,36 s | −3,4° | 48,6° | 1,9 m | 1,5 |

Ở C, chỉ mấy cú này khác đáng kể:

| Cú | Rời vợt | Tới người nhận | Thời gian tới | Độ sâu |
|---|---|---|---|---|
| smash | 30,0 | 12,6 | 0,39 s | 4,75 |
| jump_smash | 36,0 | 16,3 | **0,29 s** | 4,2 |
| half | 22,0 | 10,1 | 0,48 s | 3,7 |
| kill | 10,9 | 8,5 | 0,28 s | 2,0 |

`jump_smash` tới người nhận nhanh hơn 0,13 s. Đây là thay đổi độ khó lớn, chưa ai chơi thử.

Chi tiết: [shot-speed-analysis.csv](shot-speed-analysis.csv).

## 6. Quỹ đạo nào bay được từ điểm chạm nào

Đứng vững, quét theo độ cao và khoảng cách tới lưới:

Độ sâu và tốc độ là trung vị theo ca (`out/feas_A.csv`, `feas_C.csv` trong gói); CSV dưới đây là trung bình theo từng ô độ cao × khoảng cách.

| Cú | Ca (khả thi) | A: `clean` / độ sâu | C: `clean` / độ sâu / m/s | Khoảng `clean` (min–max) |
|---|---|---|---|---|
| clear | 144 | 100% / 6,5 | 100% / 6,5 / 25,2 | 0,3–6,5 |
| lift | 180 | 100% / 6,5 | 100% / 6,5 / 24,4 | 0,3–6,5 |
| drive | 135 | 98% / 6,2 | 98% / 6,2 / 33,1 | 1,1–6,5 |
| push | 81 | 100% / 4,5 | 100% / 4,5 / 13,1 | 0,5–6,5 |
| drop | 180 | 100% / 1,3 | 100% / 1,3 / 11,2 | 1,0–6,5 |
| net | 81 (80) | 99% / 0,5 | 99% / 0,5 / 6,5 | 0,5–3,5 |
| block | 135 (126) | 83% / 1,4 | 83% / 1,4 / 11,5 | 1,3–4,4 |
| smash | 135 | 100% / 3,65 | 100% / 3,26 / 30,0 | 2,3–6,5 |
| jump_smash | 135 | 100% / 3,15 | 100% / 3,25 / 36,0 | 1,7–6,5 |
| half | 135 (133) | 93% / 2,5 | 100% / 2,47 / 22,0 | 2,1–6,5 |
| kill | 54 | 100% / 1,25 | 100% / 2,0 / 16,9 | 0,9–6,5 |

Còn nợ ở C: 3 ca `drive` và 14 ca `block` ra đường không `clean` dù có độ sâu `clean` khác (nằm ngoài khoảng định trước → đầu dễ). `smash` 12 ca và `half` 30 ca rơi ngoài khoảng `DEPTH` cũ.

Chi tiết: [trajectory-feasibility.csv](trajectory-feasibility.csv).

## 7. Kết quả trên lưới fixtures

| | A | B | C | D | E |
|---|---|---|---|---|---|
| `NET` | 0 | 0 | 0 | 0 | 14,28% |
| `OUT` | 0 | 0 | 0 | 0 | 4,22% |
| Rơi bên sân mình (`OWN SIDE`) | 0 | 0 | 0 | 0 | 358 ca |
| Chạm mép băng (Net Cord) | 0 | 0 | 0 | 0 | 1,01% |
| Cú bị đổi tên | 11,1% | 11,1% | 11,1% | 7,2% | 7,2% |

### E theo tư thế

| Tư thế | NET | OUT | OWN SIDE |
|---|---|---|---|
| vững | 0 | 0 | 0 |
| chạy ngang | 2,3% | 19,1% | 0 |
| đang lùi | 27,3% | 0 | 0 |
| chạm muộn | 18,0% | 4,7% | 0 |
| mất trụ | 27,3% | 1,2% | 0 |
| với xa | 25,3% | 10,9% | 1,8% |
| bấm muộn | 26,1% | 0,9% | 0 |
| gộp xấu | 7,9% | 2,7% | 25,3% |
| trái tay | 0 | 0 | 0 |
| sát sàn | 0 | 0 | 0 |

`trái tay` và `sát sàn` ra **y hệt** đứng vững: mô hình không có sai số riêng cho hai tư thế này. Trái tay là chủ ý (bản duyệt cấm phạt phẳng) nhưng phần "hạ trần lực `clear` trái tay từ cuối sân" trong plan chưa được dựng.

### E theo cú

| Cú | NET | OUT | OWN SIDE |
|---|---|---|---|
| clear | 0 | 5,7% | 0 |
| lift | 0 | 4,1% | 0 |
| drive | 0 | 5,0% | 0 |
| push | 0 | 3,5% | 0 |
| **drop** | **47,7%** | 1,8% | 10,0% |
| **net** | **50,0%** | 0,2% | 10,0% |
| **block** | **41,5%** | 2,0% | 9,8% |
| smash | 0,2% | 6,9% | 0 |
| jump_smash | 0 | 11,5% | 0 |
| half | 7,0% | 3,9% | 0 |
| kill | 0 | 2,8% | 0 |

### Đánh lệch nhưng vẫn vào sân (so cùng fixture, D → E)

| Cú | Tốc độ | Độ sâu (mét sân chuẩn) | Góc phóng | Còn vào sân / số ca bị đổi |
|---|---|---|---|---|
| clear | −15,7% | −1,22 | +2,3° | 778/840 |
| lift | −17,3% | −1,30 | +2,2° | 676/720 |
| drive | −15,6% | −0,66 | +2,2° | 786/840 |
| push | −15,8% | −0,73 | +2,3° | 802/840 |
| smash | −15,7% | −0,39 | +2,2° | 764/840 |
| jump_smash | −13,6% | −0,05 | +1,9° | 836/960 |
| half | −13,5% | −0,41 | +2,2° | 722/840 |
| kill | −15,9% | −0,78 | +2,3° | 810/840 |
| drop | −1,8% | −0,08 | +0,6° | **126/840** |
| net | −2,3% | +0,02 | +0,7° | **118/840** |
| block | −4,3% | −0,23 | +1,3° | **200/840** |

Với cú sâu, yêu cầu "đánh kém thì cầu nổi, thiếu sâu, yếu" đạt. Với `drop`, `net`, `block` thì **không đạt**: đường chuẩn đã sát lưới, mất vài phần trăm lực là vào lưới, nên chỉ còn đúng hoặc hỏng.

Chi tiết: [shot-execution-comparison.csv](shot-execution-comparison.csv).

## 8. CPU đấu CPU

`NET% / OUT%` trên số điểm (20 trận mỗi cặp):

| Bản | easy | medium | hard | novice–easy | novice–medium | cú/điểm hard |
|---|---|---|---|---|---|---|
| A | 0 / 42,7 | 0 / 17,3 | 0 / 0 | 0 / 16,0 | 0 / 15,7 | 21,3 |
| B | 0 / 42,7 | 0 / 17,3 | 0 / 0 | 0 / 16,0 | 0 / 16,2 | 22,0 |
| C | 0 / 42,7 | 0 / 12,5 | 0 / 0 | 0 / 14,5 | 0 / 15,5 | 10,2 |
| D | 0 / 42,7 | 0 / 11,9 | 0 / 0 | 0 / 14,5 | 0 / 15,3 | 9,9 |
| **E** | 10,2 / 44,8 | 20,6 / 13,4 | **61,0** / 8,2 | 12,6 / 18,5 | 18,4 / 15,8 | **6,4** |
| E, lực sai số ×0,5 | 24,7 / 39,9 | 18,3 / 11,3 | 45,8 / 2,8 | 10,8 / 20,6 | 18,5 / 11,8 | 7,8 |
| E, ×1,5 | 3,5 / 53,7 | 30,9 / 16,6 | 60,4 / 9,9 | 9,8 / 20,9 | 26,8 / 12,7 | 5,9 |
| E, cú nhẹ chỉ mất 1/4 lực | 2,7 / 46,7 | 3,0 / 20,2 | 13,9 / 15,6 | 2,1 / 19,9 | 3,3 / 19,6 | 14,3 |

- Giảm một nửa cường độ **không** cứu được: Hard vẫn 45,8% `NET`. Nguyên nhân là độ nhạy của cú chạm nhẹ, không phải độ lớn chung.
- Giảm riêng phần mất lực của `drop`/`net`/`block` còn 1/4 thì Hard còn 13,9%.
- CPU Hard ở E mắc lưới nhiều nhất vì đánh nhiều cú nhẹ: `block` 99/262 và `drop` 96/225 cú là `NET`. "Đang chạy ngang" có mặt ở 54% số cú và 68% số cú `NET` của Hard. Đây là đi kèm, chưa phải nguyên nhân: trong bản E lỗi này chỉ lệch hướng.
- CPU chưa được chỉnh cho mô hình sai số (đúng yêu cầu), nên tỷ lệ này không dự báo được người chơi.

## 9. AI ngắm vượt [-1, 1]

`ai.gd` cộng lệch tay vào `aim` **không kẹp** (chú thích trong code: "past 1.0 = its hand carried it over the line"). `Stroke.rally_target()` cũng không kẹp; chỉ đường người chơi (`game.gd`) kẹp. Đo được: tối đa 1,19; ở easy 891/4.439 cú vượt 1.

| | Không kẹp (hiện tại) | Kẹp ở harness |
|---|---|---|
| B: `OUT` | 0–42,7% | **0%** mọi cặp |
| B: easy cú/điểm | 12,5 | 15,0 |

Ở A–D, **toàn bộ** `OUT` của CPU đến từ việc nó được ngắm ở miền người chơi không có.

**Đề xuất (chưa làm):** AI dùng chung miền `[-1, 1]` như người, đưa vào **cùng lúc** với mô hình sai số. Chỉ kẹp thôi thì CPU không bao giờ ra ngoài nữa. Không chỉnh gì ở AI trong đợt này.

## 10. Audit Net Cord

Luật hiện tại (`_play` trong `src/match_sim.gd`): cầu cắt mặt lưới ở cao 1,515–1,565 m với vận tốc hướng lưới > 3,5 m/s thì chạm mép; thấp hơn 1,55 m thì mắc lưới.

| Câu hỏi | Trả lời |
|---|---|
| Va chạm trùng lặp? | Không. Mọi ca đúng 1 lần chạm. |
| Mất năng lượng | Mắc lưới giữ ~10% tốc độ. Chạm mép: tổng hợp giữ 8–54% (trung bình 27%), tốc độ sau luôn 1,98 m/s; trên lưới E giữ 20–42%. |
| Nảy | Chạm mép đặt lại vị trí trên mép, vận tốc cố định hướng sang bên kia. |
| Rơi lại bên mình sau khi chạm mép | **Không bao giờ xảy ra được.** 120/120 ca tổng hợp và 124 ca lưới E đều sang sân bên kia. |
| Cầu chậm (≤ 3,5 m/s theo hướng lưới) | Không bao giờ chạm mép: dưới 1,55 m là mắc, trên là qua. Nhị phân. |
| Điểm rơi sau chạm mép | Luôn 0,95–0,99 m sau lưới. |

Ba định nghĩa mép băng đang khác nhau: `NET` khi y < 1,55; cửa sổ chạm mép 1,515–1,565; `Solver.segment` ≤ 1,563 (dùng cho dự báo ở `hit_window.gd`).

So với ngoài đời, hai chỗ thiếu: cầu chạm mép rồi rơi lại, và cầu gài lưới chậm chạm mép rồi lăn qua. Chưa sửa gì; cần Long quyết có đưa vào phạm vi không.

Chi tiết: [net-cord-analysis.csv](net-cord-analysis.csv).

## 11. Chi phí tính toán (native headless, máy đang tải 4–8)

`Stroke.launch()` chạy một lần mỗi cú, không phải mỗi tick.

| Bản | `launch()` mean | p95 | p99 | `solve()` mean | p95 | p99 |
|---|---|---|---|---|---|---|
| A | 0,87 ms | 1,78 ms | 2,13 ms | 0,56 ms | 1,21 ms | 1,90 ms |
| B | 0,91 ms | 1,85 ms | 2,30 ms | 0,53 ms | 1,18 ms | 1,86 ms |
| C | 0,82 ms | 1,48 ms | **5,92 ms** | 0,52 ms | 1,15 ms | 1,72 ms |
| D | 0,80 ms | 1,41 ms | **5,77 ms** | 0,52 ms | 1,13 ms | 1,64 ms |
| E | 0,82 ms | 1,51 ms | **5,91 ms** | 0,53 ms | 1,17 ms | 1,74 ms |

Đo 30.600 lần `launch()` và 10.000 lần `solve()` mỗi bản. `solve()` không đổi giữa các bản; chênh lệch là số lần gọi.

p99 của C–E đến từ `drop` và `net` (p99 6–8 ms so với 2,2–2,5 ms ở A): khi độ sâu định trước không bay được, phép chia đôi gọi tới **6 lần** `solve()`, quá mức 4 lần plan ghi. Smash lại rẻ hơn (~0,2 ms so ~0,9 ms). Giá trị max có nhiễu lớn (tới 65 ms) nên không dùng.

**WebGL: NOT RUN.** WASM chậm hơn native; 6 ms native có thể thành đáng kể so với khung 16,7 ms.

## 12. Ảnh hưởng tích hợp: 12 bộ test trên từng bản

| Bản | Gate | `cases` | Bộ hỏng |
|---|---|---|---|
| B (repo hiện tại) | 12/12 | 14/24 | — |
| C | 9/12 | 14/24 | `accept`, `paths`, `regressions` |
| D | 9/12 | 14/24 | như C |
| E | 9/12 | 14/24 | như C |

- **`regressions`** ở C–E không chạy được: một test còn gọi `Stroke.depths()` đã bị bỏ. Đổi đúng dòng đó trên bản sao tạm rồi chạy: C và D fail 5/514, E fail 6/514.
  - 5 cái chung là "chạm tốt rơi sâu hơn / cắm hơn chạm yếu" của `clear`, `lift`, `drive`, `drop`, `block`. Đây đúng là hành vi quyết định 1 bỏ, nên phải viết lại test.
  - Cái thứ 6 của E: bot hoàn hảo ở bài `SMASH DEFENSE` chỉ đạt 9/10. Chưa tìm nguyên nhân.
- **`paths`** (C–E): một kịch bản chờ smash từ cuối sân ra `clean=false`. Smash đánh bằng lực luôn chọn đường dốc nhất còn qua lưới, nên từ vị trí nào cũng qua lưới.
- **`accept`** (C, D): smash lệch điểm ngắm ngang tới 2,4 cm (ngưỡng 2 cm). Nợ độ chính xác của bản thử: `strike()` chỉ lặp 3 lần.
- **`accept`** (E): lệch tới 17,6 cm. 18/90 điểm chạm "đứng yên" trong test bị tính là rướn, vì ở cao 2,0 m tầm với là 1,13 m, quá ngưỡng 1,12 m. Đây là chạm bình thường, nên ngưỡng của E đang sai.

Bộ test trên bản sao không có `docs/` thật (chỉ có file CSV rỗng cho `paths` ghi vào), nên chỉ dùng để so giữa các bản.

## 13. NO-GO và việc chưa đạt

1. E: cú chạm nhẹ vào lưới 41–50%, còn lại rất ít ca "yếu nhưng vẫn vào sân".
   - E: ngược lại, **smash gần như không đập được vào lưới** (0,2%), `jump_smash`, `drive`, `clear`, `lift`, `push`, `kill` là 0%. Trái triết lý "đập không qua lưới vẫn phải xảy ra được". Cần lỗi cụp.
   - E: ngưỡng rướn bắt cả chạm cao bình thường khi đứng yên (xem mục 12).
2. E: có `OWN SIDE` (358 ca, chủ yếu cú nhẹ ở tư thế gộp xấu).
3. E: trái tay và cầu sát sàn không có tác động nào.
4. C/D: thời gian `jump_smash` tới người nhận 0,42 → 0,29 s; CPU Hard cú/điểm giảm một nửa.
5. C–E: `launch()` p99 gấp gần ba, tối đa 6 lần `solve()`.
6. Lực smash (30/36/22) và mọi hằng số sai số chưa hiệu chuẩn.
7. Net cord không thể rơi lại bên người đánh.
8. Chưa có người chơi thật; chưa có video; chưa đo WebGL.
9. "Phạt trùng": các fixture đặt từng nguyên nhân riêng. Trong trận thật, "đang lùi" và "mất trụ" có thể cùng xuất hiện khi hãm lại lúc đang lùi; chưa đo.

## 14. Cần Long quyết

0. **Thêm lỗi cụp như plan mục 5** rồi đo lại: đồng ý không. Mình đề nghị có, vì thiếu nó thì smash không đập vào lưới được.
1. **Cú nhẹ sai số thế nào:** (a) giảm độ nhạy lực cho `drop`/`net`/`block` (thử 1/4: Hard còn 13,9% `NET`); (b) cho đường chuẩn của cú nhẹ cao hơn mép lưới một khoảng, đổi lại cầu bổng hơn; (c) cả hai. Mình nghiêng về (b) rồi mới (a): (a) một mình làm cú nhẹ gần như không chịu tư thế.
2. **Lực smash:** 30 / 36 / 22 có chấp nhận làm điểm xuất phát, hay hạ `jump_smash` để giữ thời gian phản ứng gần hiện tại.
3. **AI chung miền ngắm** khi tích hợp sai số: đồng ý không.
4. **Vòng ngắm** hiển thị ý định (như hiện nay) hay dải dự đoán có sai số.

## 15. Chạy lại

Gói `just-badminton-p25-research.zip` (nằm cạnh thư mục repo; không chứa log chơi thật, nên tổng số của mục 2 về log không tái hiện được từ gói): `variants/A..E`, `patches/`, `harness/`, `run.sh`, `gate_variants.sh`, `analyze.py`, `out/`, `report/`.

```sh
sh run.sh /đường/dẫn/godot      # đo lại mọi thứ vào out/
python3 -I analyze.py out report
sh gate_variants.sh             # 12 bộ test trên B–E
```

Godot 4.8. Đã kiểm: giải nén ra thư mục sạch rồi chạy `run.sh`, 38/38 phép đo ổn, mọi CSV trong `out/` và `report/` trùng khớp (trừ thời gian chạy); gate bản C ra lại đúng `9/12`. Workspace này đã dựng lại một lần sau khi máy khởi động lại làm mất thư mục tạm; số đo lại của lưới và AI khớp số cũ.
