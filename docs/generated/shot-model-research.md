# Mô hình cú đánh P2.5: đo từng bước

> **Báo cáo theo thời điểm, không phải đặc tả.** Kết luận `NO-GO` là của vòng đo này; sau đó Long chốt tám quyết định cho bản chơi thử và duyệt bản đó ngày 25/12/2026. Đặc tả đang hiệu lực: [UPGRADE-PLAN](../UPGRADE-PLAN.md).

**Trạng thái: NO-GO cho tích hợp.** `src/` không đổi. Toàn bộ chạy trên bản sao ngoài repo. Cảm giác chơi: chưa ai thử.

## 0. Kết luận

1. Nominal mới cộng sai số thực thi chạy được, tất định, không RNG, không cứu cú sau sai số. Cú sạch đúng nominal từng bit và không NET/OUT.
2. **Toàn bộ OUT của baseline là do CPU ngắm ra ngoài [-1, 1].** Kẹp miền aim thì OUT của baseline về 0.
3. NET và Net Cord xuất hiện lại, nhưng **hai cực**: tư thế mất trụ thì đập, bỏ nhỏ, chặn mắc lưới gần 100%; cú nhẹ không bao giờ "nổi".
4. **Phanh rồi nhảy (footwork bình thường) đang bị tính là mất trụ** → Jump Smash mắc lưới 19%.
5. **Nâng khoảng hở lưới của Net Shot làm cú net xa đỡ được chỉ bằng chạy**, không cần bay (`dive` hỏng ở mọi mức thử).
6. Pha cầu khó (hard-hard) ngắn từ 22 xuống khoảng 8 cú. Nguyên nhân chính là tốc độ đập danh nghĩa, không phải sai số.
7. `launch()` p99 6 ms: đã tìm ra nguyên nhân và hạ được (trên lưới 5,6 → 2,7 ms), nhưng vẫn cao hơn baseline 2,0 ms. **WebGL: NOT RUN.**

## 1. Cách đo

- Baseline: commit `39f4ef3` cộng thay đổi chưa commit (sau sửa trần vận tốc), 57 tệp có sha256 trong gói.
- Mỗi bước = bước trước + một thay đổi, có patch riêng.

| Bước | Thay đổi |
|---|---|
| `s1_baseline` | Phase A |
| `c_baseline_aim` | Đối chứng: baseline chỉ kẹp aim CPU và người vào [-1, 1] |
| `s2a_depth` | Độ sâu định trước theo cú, không theo chất lượng chạm |
| `s2b_no_downgrade` | Bỏ tự hạ đập thành đập nhẹ |
| `s2c_pace` | Smash, Jump Smash, Half đánh ở vận tốc định trước (30 / 36 / 22 m/s) |
| `s2d_clearance` | Khoảng hở trên mép lưới: drop 0,25, net 0,18, block 0,25 m (trước: 0,14 / 0,075 / 0,14) |
| `s3_reach` | Đánh giá tầm với theo từng trục (chưa đụng quỹ đạo) |
| `s4_error_touch` | Sai số cho drop, net, block |
| `s5a_error_power` | Thêm smash, jump smash, half, kill |
| `s5b_error_all` | Thêm drive, push, clear, lift |
| `s7_aim` | CPU ngắm trong [-1, 1] |
| `s8_cost` | Chỉ tối ưu chi phí, kết quả giống hệt `s7_aim` |

Bước 6 của bạn (ba bộ tốc độ) nằm ở mục 8. Slice: **NOT RUN**, source chưa có cú này.

- Lưới tư thế: 8040 đường cầu mỗi bản (11 kỹ thuật × 14 tư thế × vị trí × 5 aim), bay trong `Match` thật.
- CPU: 100 trận mỗi bản (5 cặp × 20 trận, seed cố định).
- "Đối phương với tới / tấn công được" là **mô hình**: đứng sẵn ở giữa vạch giao, phản ứng 0,25 s, không nhảy, không bay. Không phải người chơi.

## 2. CPU đấu CPU theo từng bước

Mỗi ô: số cú mỗi điểm / % điểm kết thúc NET / % điểm kết thúc OUT.

| Bước | easy | medium | hard | novice-easy | novice-medium |
|---|---|---|---|---|---|
| s1 baseline | 12,5 / 0 / 43 | 8,1 / 0 / 17 | 22,0 / 0 / 0 | 5,9 / 0 / 16 | 7,9 / 0 / 16 |
| đối chứng aim | 15,0 / 0 / 0 | 7,9 / 0 / 0 | 22,0 / 0 / 0 | 6,5 / 0 / 0 | 7,8 / 0 / 0 |
| s2a | 11,0 / 0 / 43 | 7,9 / 0 / 15 | 22,8 / 0 / 0 | 5,5 / 0 / 14 | 7,2 / 0 / 15 |
| s2b | 11,0 / 0 / 43 | 7,8 / 0 / 15 | 21,8 / 0 / 0 | 5,5 / 0 / 14 | 7,2 / 0 / 15 |
| s2c | 11,0 / 0 / 43 | 7,2 / 0 / 12 | **9,6** / 0 / 0 | 5,5 / 0 / 15 | 7,5 / 0 / 15 |
| s2d (và s3) | 11,4 / 0 / 37 | 7,8 / 0 / 15 | 13,5 / 0 / 0 | 5,6 / 0 / 17 | 7,9 / 0 / 13 |
| s4 | 11,9 / 15 / 34 | 7,1 / 11 / 14 | 10,3 / 23 / 0 | 5,5 / 5 / 20 | 7,6 / 13 / 13 |
| s5a | 11,9 / 15 / 34 | 6,8 / 36 / 12 | 9,6 / 33 / 0 | 5,8 / 10 / 15 | 6,8 / 32 / 11 |
| s5b | 8,2 / 8 / 41 | 6,6 / 31 / 14 | 7,7 / 34 / 0 | 5,8 / 7 / 20 | 7,5 / 26 / 14 |
| s7 (và s8) | 11,9 / 9 / 13 | 6,7 / 36 / 2 | 7,7 / 34 / 0 | 6,2 / 10 / 4 | 7,1 / 24 / 2 |

- Net Cord: 0 ở mọi bản chưa có sai số; 39–46 lần mỗi 100 trận khi có sai số.
- OUT dọc (cuối sân) chỉ xuất hiện từ s5b (clear / lift).
- AI không đổi difficulty hay reaction. Tỷ lệ trên phản ánh AI cũ chơi với luật mới, nó chưa biết tránh tư thế xấu.

## 3. Từng kỹ thuật (lưới mọi tư thế)

Baseline → nominal mới (s2d) → đủ sai số (s5b). Tốc độ m/s, thời gian tới đối phương s, khoảng hở và độ sâu m.

| Cú | Tốc độ | Tới đối phương | Hở lưới | Độ sâu | s5b: NET / Cord / OUT ngang / OUT dọc / ngắn % |
|---|---|---|---|---|---|
| clear | 24,1 → 24,5 → 22,5 | 1,80 → 1,80 → 1,72 | 3,27 → 3,26 → 3,11 | 7,65 → 7,80 → 7,12 | 0 / 0 / 6 / 8 / 52 |
| lift | 19,7 → 20,3 → 17,8 | 1,67 → 1,68 → 1,56 | 1,59 → 1,53 → 1,47 | 7,50 → 7,80 → 6,76 | 0 / 0 / 5 / 8 / 52 |
| drive | 25,4 → 26,8 → 24,9 | 0,59 → 0,60 → 0,58 | 0,15 → 0,15 → 0,07 | 7,06 → 7,44 → 4,72 | 17 / 18 / 6 / 0 / 45 |
| push | 11,3 → 11,8 → 11,0 | 0,72 → 0,74 → 0,68 | 0,19 → 0,19 → 0,16 | 5,06 → 5,40 → 4,90 | 0 / 0 / 5 / 0 / 44 |
| drop | 13,6 → 13,1 → 12,7 | 0,95 → 1,02 → 1,03 | 0,20 → 0,30 → 0,07 | 1,66 → 1,59 → 1,04 | 25 / 4 / 3 / 0 / 0 |
| net | 5,8 → 6,0 → 5,7 | 0,78 → 0,83 → 0,78 | 0,14 → 0,22 → 0,04 | 0,69 → 0,65 → 0,41 | 30 / 0 / 2 / 0 / 0 |
| block | 9,9 → 9,7 → 9,3 | 0,84 → 0,91 → 0,90 | 0,21 → 0,31 → 0,08 | 1,78 → 1,68 → 1,00 | 31 / 8 / 4 / 0 / 9 |
| smash | 31,4 → 30,0 → 28,1 | 0,41 → 0,39 → 0,42 | 0,16 → 0,11 → 0,07 | 6,10 → 5,71 → 4,11 | 21 / 4 / 5 / 0 / 16 |
| jump smash | 22,3 → 36,0 → 33,9 | 0,42 → 0,28 → 0,31 | 0,17 → 0,11 → 0,08 | 3,77 → 5,05 → 3,96 | 17 / 3 / 8 / 0 / 6 |
| half | 30,3 → 22,0 → 20,6 | 0,46 → 0,47 → 0,51 | 0,26 → 0,14 → 0,08 | 6,21 → 4,43 → 3,14 | 20 / 7 / 4 / 0 / 18 |
| kill | 7,9 → 11,2 → 10,7 | 0,35 → 0,27 → 0,31 | 0,10 → 0,10 → 0,08 | 1,81 → 2,40 → 2,17 | 1 / 10 / 4 / 0 / 10 |

Tỷ lệ ở cột cuối là trên lưới tư thế (tư thế xấu chiếm phần lớn), **không phải tỷ lệ trong trận**. Đủ 18 chỉ số (góc phóng, góc rơi, đỉnh, lần với tới đầu tiên, độ dài cửa sổ, cơ hội bị tấn công, cầu nổi...) theo kỹ thuật, tư thế: `shot-model-metrics-by-technique.csv`, `shot-model-metrics-by-stroke.csv`; bản theo tư thế nằm trong gói.

## 4. Theo tư thế (s5b)

| Tư thế | Kết quả đáng chú ý |
|---|---|
| đứng vững | NET, OUT, ngắn: 0% mọi cú |
| mất trụ | drop, smash, jump smash, half NET 100%; drive 82%, block 80%; clear / lift / push ngắn 100% |
| chạy ngang | OUT ngang 20% đều mọi cú (trừ net) |
| lao tới | clear, lift **OUT cuối sân 100%** |
| đang lùi | smash, half, drive, clear, lift ngắn 100%; net NET 33% |
| với xa | drop NET 30%, net 60%; drive, push, clear, lift ngắn 81–90% |
| sát sàn | drop NET 100% |
| bay cứu | net NET 93%, block 97%; lift ngắn 100% |

- Kết quả gần như nhị phân: một tư thế hoặc luôn an toàn hoặc luôn hỏng, vì sai số tất định và lề an toàn hẹp.
- **Clear / lift khi lao tới luôn ra ngoài:** độ sâu danh nghĩa 7,8 m chỉ cách vạch cuối 0,24 m, tăng 3,1% tốc độ là OUT, trong khi lỗi lao tới cộng tới 8%.
- **Cầu nổi:** cú nhẹ gần như không bao giờ nổi. Lỗi nhẹ toàn làm mắc lưới, không tạo cơ hội cho đối phương đập.

## 5. Tầm với

Nguyên nhân cú cao bình thường bị tính rướn: đo khoảng cách 3D từ vai, nên **chỉ riêng độ cao** đã vượt ngưỡng.

Người đứng yên, cầu trước người 0,25–0,6 m, lệch ngang ≤ 0,2 m: % điểm chạm bị coi là rướn.

| Cao (m) | 1,70 | 1,86 | 1,95 | 2,05 | 2,10 | 2,15 |
|---|---|---|---|---|---|---|
| đo cũ (3D) | 0 | 0 | 33 | 100 | 100 | 100 |
| đo theo trục | 0 | 0 | 0 | 0 | 0 | 0 |

- Trục: ngang, trước, sau, thấp, trụ, lùi, lao, chạy ngang, bấm muộn, bay. Độ cao không còn là lỗi.
- Ngưỡng radius, hitbox và cửa sổ bấm không đổi.
- Trên toàn bộ dải quét, đo theo trục gắn cờ **nhiều hơn** (59% so với 35%), chủ yếu do "cầu sau người" (front < 0,16 m).

## 6. Khoảng hở lưới của cú nhẹ

Hở trên mép (drop / net / block) → thời gian tới đối phương khi sạch, và NET% trên lưới tư thế khi có lỗi cú nhẹ.

| Mức hở | cũ | +1 | đã dùng | +2 |
|---|---|---|---|---|
| hở drop / net / block (m) | 0,14 / 0,075 / 0,14 | 0,20 / 0,13 / 0,20 | 0,25 / 0,18 / 0,25 | 0,35 / 0,28 / 0,35 |
| drop: s / NET% | 0,97 / – | 1,00 / 27 | 1,02 / 25 | 1,06 / 23 |
| net: s / NET% | 0,77 / – | 0,79 / 39 | 0,81 / 30 | 0,86 / 17 |
| block: s / NET% | 0,84 / – | 0,87 / 39 | 0,89 / 31 | 0,94 / 19 |

Đánh đổi: hở cao hơn thì ít mắc lưới hơn nhưng đối phương có thêm thời gian. **Xung đột:** test `dive` ("chỉ chạy thì không đỡ được cú net xa") đạt ở hở net 0,075 và hỏng ở 0,13 (50 lần bấm đỡ được), 0,18 (54), 0,28 (62). Quyết định 2 của bạn và thiết kế cú bay cứu hiện mâu thuẫn.

## 7. Sai số thực thi

Mỗi nguyên nhân đổi vận tốc, pitch, yaw của vector danh nghĩa rồi để `Flight` quyết định. Hệ số **chưa hiệu chỉnh**. Bảng từng nguyên nhân ở mức tối đa: `shot-model-error-causes.csv`.

- Đã kiểm trên bản cuối (`shot-model-checks.csv`): dấu pace / pitch / yaw đúng như thiết kế (có cả úp và ngửa mặt vợt), không vượt trần vận tốc, cùng input cho cùng kết quả, mọi lần `accept` lệch đích (183) đều mang lỗi tư thế.
- **Không đạt:** 7 trường hợp "đang lùi" / "lao tới" trên net, block, smash, jump smash, half, kill làm cầu lệch dưới 0,3 m và dưới 1°, tức là người chơi không thấy.
- Lề an toàn (cú sạch): đập chỉ cần úp thêm khoảng 1,6° là mắc lưới; drop mất 5% tốc độ, net 4%, block 6% là mắc.
- **Phanh:** thân người phanh cho balance 0,784 → bị tính lỗi. 187/187 cú jump smash mắc lưới của CPU là do lỗi này. Bản nhạy cảm (không tính phanh): jump smash NET 19% → 0%, độ dài pha gần như không đổi.
- Thưởng tốc độ khi lift muộn: không lần nào xảy ra trong trận CPU.
- **Kill không phải kill:** ~11 m/s vì chưa có vận tốc danh nghĩa nào được duyệt cho nó.

## 8. Ba bộ tốc độ và Jump Smash

Cú sạch, lưới tư thế. A / B / C = Half 20/22/24, Smash 28/30/32, Jump 32/36/40.

| | A | B | C |
|---|---|---|---|
| smash tới đối phương (s) | 0,41 | 0,39 | 0,38 |
| jump smash tới đối phương (s) | 0,31 | 0,28 | 0,26 |
| jump smash độ sâu (m, lưới) | 4,74 | 5,10 | 5,42 |
| half độ sâu (m) | 4,06 | 4,47 | 4,86 |
| pha hard-hard (cú/điểm, s5b) | 10,2 | 7,7 | 6,7 |
| smash bị hãm lực vì quá sâu | 0% | 0% | ~31% |

144 đường Jump Smash mỗi bản (đang lên / đỉnh / đang rơi × trước, ngang, sau đầu × giữa, cuối sân × thẳng, chéo × đối phương đúng, sai phía):

| Cầu trước đầu | baseline | A | B | C |
|---|---|---|---|---|
| vận tốc đánh (m/s) | 25,8 | 32 | 36 | 40 |
| vận tốc tới đối phương | 11,0 | 13,5 | 14,8 | 16,1 |
| thời gian tới (s) | 0,46 | 0,39 | 0,35 | 0,33 |
| độ sâu (m) | 3,78 | 4,27 | 4,63 | 4,96 |
| đối phương đúng phía với tới | 100% | 100% | 100% | 62% |
| đối phương sai phía với tới | 0% | 0% | 0% | 0% |

- Lên / đỉnh / rơi **chỉ khác ở độ cao chạm**: mô hình không có ảnh hưởng của vận tốc thẳng đứng.
- Cầu sau đầu 5 cm không còn là jump smash mà thành drive (luật chọn cú cần `front >= 0`).
- Giữa sân nhanh hơn cuối sân rõ rệt (0,25 s so với 0,44 s); thẳng nhanh hơn chéo chút ít.
- Bộ B vẫn là đề xuất, nhưng nó là nguyên nhân chính làm pha hard-hard ngắn đi.

## 9. Đồng bộ aim CPU

Trước: CPU mọi cấp ngắm tới 1,19, gây toàn bộ OUT của baseline (khoảng 1.500–1.900 cú mỗi 100 trận có \|aim\| > 1). Sau: 0 cú. Difficulty và reaction không đổi. Trên bản đủ sai số, OUT giảm từ 323 xuống 77 điểm mỗi 100 trận.

## 10. Hiệu năng

Đo trên Apple M1 Pro, Godot 4.8 headless, chạy từng tiến trình một. Lúc đo máy vẫn mở trình duyệt và VS Code, nên trị worst có nhiễu (vọt 12–25 ms xuất hiện cả ở baseline). Số bước tích phân không phụ thuộc tải máy.

**`launch()` trên lưới điểm chạm cố định (40.200 lần gọi mỗi bản), µs:**

| Bản | p50 | p95 | p99 | worst | drop p99 | net p99 |
|---|---|---|---|---|---|---|
| baseline | 685 | 1749 | 2006 | 12200 | 2299 | 2084 |
| Phase B (biến thể E) | 526 | 1347 | **5579** | 24812 | 6620 | 5994 |
| s2a (độ sâu định trước) | 1209 | 1833 | 3092 | 17014 | 3563 | 3234 |
| s2d (+ vận tốc, khoảng hở) | 1114 | 1877 | 3183 | 12123 | 3366 | 3385 |
| s5b (+ sai số) | 1118 | 1874 | 3172 | 3900 | 3360 | 3353 |
| s8 (tối ưu chi phí) | 532 | 1493 | 2708 | 15162 | 2977 | 2759 |

**Trong trận CPU đấu CPU, µs:**

| Bản | `launch` p50 / p95 / p99 / worst | `solve` p99 | `preview` p99 | AI dự đoán p99 | cả tick p99 |
|---|---|---|---|---|---|
| baseline | 706 / 1728 / 2032 / 4645 | 1497 | 142 | 60 | 146 |
| Phase B (E) | 529 / 1261 / 1506 / 25459 | 1489 | 158 | 51 | 149 |
| s5b | 1212 / 1895 / 3728 / 4104 | 1498 | 153 | 50 | 145 |
| s8 | 550 / 1426 / 3038 / 3720 | 1477 | 150 | 49 | 145 |

**Số lần gọi và số bước:**

| | baseline | s8 |
|---|---|---|
| lần gọi mỗi giây chơi: `launch` / `solve` / `preview` / AI | 0,71 / 0,91 / 12,3 / 8,7 | 0,61 / 0,55 / 10,0 / 7,4 |
| bước tích phân mỗi `launch` trong trận: p50 / p99 / tối đa | 5.330 / 14.729 / 36.203 | 4.030 / 21.368 / 22.414 |
| bước tích phân mỗi `launch` trên lưới: p99 / tối đa | 14.577 / 18.032 (Phase B E: 40.706 / 51.933) | 19.410 / 22.401 |

- **Vì sao p99 của Phase B lên 6 ms:** cú phải tìm độ sâu (drop, net) gọi lại toàn bộ `solve()` tới 6 lần cho một lần đánh. Phase B chỉ chậm trên lưới, vì trong trận CPU ít khi rơi vào đường này.
- **Cách hạ (`s8`):** thử độ sâu muốn đánh trước; chỉ khi không qua lưới mới tìm, bằng `can_clear()` dừng sớm. Tối đa 2 `solve()` và 6 `can_clear()`. Kết quả cú đánh không đổi một số nào (CPU, 8040 đường cầu, dump 4000 cú).
- **Còn lại:** p99 vẫn cao hơn baseline khoảng 0,7 ms trên lưới và 1 ms trong trận. `solve()`, `preview()`, AI và cả tick không đổi đáng kể. Sai số thực thi không thêm chi phí đo được (s2d → s5b).
- **WebGL: NOT RUN.** Chưa có số nào cho bản web.
- Đủ mọi bản và từng loại cú: `shot-model-perf-grid.csv`, `shot-model-perf-cpu-matches.csv`, `shot-model-perf-solver-calls.csv`.

## 11. Test

Đủ 12 bộ của `tools/gate.sh` trên bản sao từng bước, `HOME` tạm. Test chỉ sửa đúng một chỗ: lời gọi `Stroke.depths()` (hàm bản thử đã bỏ) trỏ sang độ sâu dễ nhất (giá trị mong đợi trước và sau đều 2,64 m); không nới tolerance. Để nguyên dòng đó thì `regressions` không parse được và không chạy check nào; cổng vẫn 8/12.

| Bước | Cổng | Bộ fail | `cases` |
|---|---|---|---|
| s1 baseline, đối chứng aim | **12/12** | không | 14/24 |
| s2a, s2b, s2c | 10/12 | paths, regressions | 14/24 |
| s2d, s3 | 9/12 | dive, paths, regressions | 14/24 |
| s4, s5a, s5b, s7, s8 | **8/12** | accept, dive, paths, regressions | 14/24 |

| Test fail (bản cuối) | Từ bước | Loại | Bằng chứng |
|---|---|---|---|
| `dive`: "running alone cannot reach it" (54 lần bấm đỡ được) | s2d | **Regression thực sự** | Mục 6: hở net 0,075 đạt; 0,13 / 0,18 / 0,28 hỏng |
| `accept`: 183 lần lệch đích + 1 "grid accuracy" (s4, s5a: 57 + 1) | s4 | Phụ thuộc thiết kế cũ | Test đòi mọi tư thế trên lưới rơi đúng đích. `checks.gd`: cả 183 lần lệch đều mang lỗi tư thế. Chưa soát từng tư thế xem có đáng bị tính lỗi không |
| `paths`: "attack asked smash, flew smash with clean=false" | s2c | Phụ thuộc thiết kế cũ, **kèm đổi hành vi** | Đập từ rất sâu nay đánh ở vận tốc định trước và chọn góc vừa qua lưới, nên đường danh nghĩa không còn mắc lưới |
| `regressions`: 5 ca "good contact deeper / tighter than weak" (clear, lift, drive, drop, block) | s2a | Phụ thuộc thiết kế cũ | Bạn đã duyệt độ sâu không theo `q` |
| `regressions`: 316 `SCRIPT ERROR` (s4: 96, s5a: 192) | s4 | Sai assumption trong fixture | Pose dựng tay thiếu `dive`, `balance`, `side_off`, `move`, `rush`. Điền mặc định sạch trên bản chẩn đoán (`harness/diag.sh`): 514 check, 0 lỗi script, còn đúng 5 ca ở dòng trên |

Fail trung gian đã tự hết: "Q changes the flight" ở `paths` và `regressions` chỉ có ở s2a, s2b (smash và half chênh 0,44 m/s trước khi có vận tốc định trước).

**10/24 ca `cases` chưa đạt** (cùng 10 ca ở mọi bước, baseline cũng vậy): sai assumption trong fixture. Cả 10 báo `pose error: reach` vì đặt cầu cao hơn tầm với 2–9 cm (2,20 so với 2,18; 2,22 so với 2,18; 2,75 so với 2,73 khi nhảy; 2,10 so với 2,01 trái tay). Hạ xuống độ cao với được thì cả 10 ra đúng cú và đúng tay mong đợi (cột `kind_at_that_y` trong `shot-cases.csv`). **14/24 không phải PASS**: 10 ca này chưa kiểm được điều nó muốn kiểm.

## 12. Cần bạn quyết

1. **Phanh có tính là mất trụ không?** Đề xuất: không, chỉ tính khi còn chưa hồi sau cú trước hoặc đổi hướng gấp.
2. **Khoảng hở lưới Net Shot so với cú bay cứu:** giữ net ở 0,075 (chỉ nâng drop, block), hay chấp nhận đỡ được bằng chạy?
3. **Sai số hai cực:** muốn lỗi nhẹ tạo cầu nổi (ngửa vợt) thay vì toàn mắc lưới thì phải thiết kế lại bảng cho cú nhẹ.
4. **Clear / lift:** hạ độ sâu danh nghĩa (7,8 m) hay bỏ phần cộng lực khi lao tới?
5. **Tốc độ đập** B (pha ngắn) hay A (pha dài hơn)?
6. **Kill:** cần một vận tốc danh nghĩa.

Đề xuất bước tiếp: chốt 1, 2, 4 rồi đo lại từ s3. Chưa đưa gì vào `src/`.

## 13. Chạy lại

Gói `../just-badminton-shot-research.zip` gồm `baseline/`, script dựng từng bước, patch, harness, CSV đầy đủ. `sh run.sh` dựng và đo lại tất cả; `sh run.sh build flights` chạy từng phần.

Đã kiểm trên bản giải nén vào thư mục trống: `sh run.sh build cpu` dựng lại source giống hệt bản đã đo, mọi file CPU khớp 0 ô lệch, và `tools/gate.sh` nguyên gốc trên `s8_cost` ra 8/12. **Chưa chạy lại từ gói:** `flights`, `checks`, `gate` cho mọi bước, `perf`.

## 14. Review

**Tự review, không độc lập.**

1. **Lệch plan:** `src/` không đổi (57 tệp khớp sha256). Không có cờ hay chế độ trong code; mỗi biến thể là một bản sao riêng. Ngoài bảy bước bạn yêu cầu, có thêm ba phép đo, chỉ nằm trong gói: `s8_cost` (hạ chi phí), quét khoảng hở lưới, bản nhạy cảm về phanh.
2. **Thừa, nợ:** bản thử có `Stroke.last_fault` (biến static chỉ để đo), phải bỏ trước khi tích hợp. Test của repo còn gọi `Stroke.depths()` đã bỏ.
3. **Determinism, ca biên:** bản thử chỉ đổi `ai.gd`, `hit_window.gd`, `solver.gd`, `stroke.gd`; không đụng `game.gd`, `match_sim.gd` (hitstop, pause, focus, `reset_serve`). Không thêm RNG; cùng input cho cùng kết quả trên 8040 ca. Net Cord ở cả hai bên sân: **chưa kiểm**.
4. **Gate:** bản cuối 8/12, `cases` 14/24, không giảm.
5. **Chưa kiểm:** WebGL; người thật chơi; hệ số sai số chưa hiệu chỉnh; "đối phương với tới" chỉ là mô hình; Slice chưa có; chưa soát bằng mắt đường cầu trong game.

**Muốn cảm thử bản mẫu** (không bắt buộc, chưa phải bản đề xuất tích hợp), chạy trong thư mục gói sau khi `sh run.sh build`:

```sh
HOME="$(mktemp -d)" godot --path work/s8_cost -- --practice
```

`HOME` tạm để không ghi đè cài đặt và `press_log.csv` thật. Thử 1–2 phút: đứng vững đánh từng cú (phải đúng chỗ); phanh rồi nhảy đập (xem có mắc lưới vô lý không); lao lên lift (xem ra cuối sân); trả net xa chỉ bằng chạy.
