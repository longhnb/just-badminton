# Audit: từ phím bấm tới đường cầu (P2.5)

> **Báo cáo theo thời điểm, không phải đặc tả.** Đo code ngày 24/12/2026. Đặc tả đang hiệu lực: [UPGRADE-PLAN](../UPGRADE-PLAN.md).

24/12/2026. Người làm: Claude, **tự review, không độc lập**. Không sửa `src/`, `tests/`, thông số; không commit. Mọi phép đo chạy trên bản sao ngoài repo.

Bốn bản được so:

| Tên | Là gì |
|---|---|
| trước P2.5 | ngắm 2D, một lần `solve()` đúng đích |
| hiện tại | working tree: ngắm ngang, thử lần lượt 3 độ sâu |
| bỏ vòng thử | hiện tại, chỉ lấy độ sâu đầu tiên (tương đương trước P2.5 với cùng đích) |
| công thức thử | hiện tại + công thức mục 5 cũ (`H=0,18 S0=0,2 FZ=0,5 LAT=0,5`), chưa hề có trong repo |

## 0. Kết luận: NO-GO

1. **Trong rally, người chơi không còn đánh hỏng được.** 6120 cú dựng sẵn và 195 cú thật của Long phát lại: 0 `NET`, 0 Net Cord, 0 `OUT`.
2. **Phần lớn tư thế xấu không đổi gì cả.** Chạy ngang, lùi, chạm muộn, rướn, trái tay, bấm muộn (xét riêng từng cái) cho đường cầu như đứng vững; ngoại lệ đáng kể duy nhất là `kill` chạm muộn thành `clear`. Lý do: `clamp((q − 0,45) / 0,40)` bão hòa từ `q = 0,85`, mà một lỗi đơn không kéo `q` xuống dưới mức đó.
3. **Không thể chỉ xóa vòng thử 3 độ sâu.** Xóa thì 44% cú trên lưới đo mắc lưới, AI đấu AI kết thúc bằng `NET` 48–90%. Gốc: 7/11 kỹ thuật có đích "chạm tốt" không đánh được ngay cả từ tư thế hoàn hảo.
4. **Chất lượng bị đảo ngược** ở `smash`, `half`, `kill`: mất trụ rơi cắm hơn đứng vững. Riêng khi bỏ vòng thử, tư thế xấu còn an toàn hơn tư thế tốt.
5. **Trần tốc độ bị bỏ qua** khi solver không tìm được đường: `lift` 78 m/s, trần 48.
6. **Rút công thức sai số tôi đề xuất trước.** Nó cho sai số bằng 0 với từng lỗi đơn, phạt trùng khi gộp, phạt theo độ dài rally, và vẫn nằm trong vòng cứu.

## 1. Đường đi của một cú

| Bước | Vị trí | Việc làm |
|---|---|---|
| Input | `input_map.gd`, `game.gd:584` | J/chuột trái = `safe`, K/chuột phải = `soft`, E = `attack`, Q = biến thể; `aim = clamp(aim + dx/rộng*2*SENS, −1, 1)` |
| Command | `command.gd` | mang `aim` (float) và nút bấm |
| Nhận cú | `match_sim.gd` `_rally_contacts` | kiểm lý do từ chối, gọi `HitWindow.tick` |
| Thời điểm | `hit_window.gd` `preview` (l.84–112), `tick` (l.122–160) | game chọn tick chạm tốt nhất trong cửa sổ; khóa `aim`; bấm muộn trừ `q` tối đa 0,14 |
| Tư thế | `stroke.gd` `pose` (l.10–40) | `q = clamp(balance − 0,42·max(0, radius−1,04) − 0,34·max(0, 0,16−front) − 0,06·abs(front−0,42), 0,3, 1)` |
| Chọn cú | `stroke.gd` `choose` (l.43–64) | theo nút, độ cao, `q` |
| Đích | `stroke.gd` `depths` (l.82–88), `rally_target` (l.97–98) | `x = aim*(HALF_W − 0,10)`; độ sâu theo `q` |
| Bắn | `stroke.gd` `launch` (l.105–123) | thử tối đa 3 độ sâu, lấy lần `clean` đầu tiên |
| Giải | `solver.gd` `solve` (l.106–131), `refly` (l.94–104) | tìm góc và tốc độ; không được thì bắn đường dự phòng |
| Bay | `flight.gd` `advance` | `v·(1 − 0,12·abs(v)·dt) + g·dt`, dùng chung cho trận, solver, AI, dấu rơi |
| Kết quả | `match_sim.gd` `_play`, `_net_cord`, `_landing` | lưới, chạm băng, vào/ra |

Sau khi cầu rời vợt không có chỗ nào lái lại đường bay, ngoài phản xạ ở lưới và Net Cord.

## 2. Mọi chỗ game tự điều chỉnh

| Chỗ | Làm gì | Loại | Đề xuất |
|---|---|---|---|
| `launch`, vòng 3 độ sâu | đổi độ sâu cho tới khi qua lưới | **cứu cú** | bỏ, sau khi sửa đích chuẩn (mục 3.3) |
| `solve` → `refly` | ngửa góc tới `slope 0,9`, tốc độ tới 78 m/s bất kể cú | **cứu cú** | kẹp trần của cú |
| `choose` l.56, l.63 | `smash`/`jump smash` thành `half` khi `q` thấp | **cứu cú** | Long quyết |
| `choose` l.58–59 | `E` với cầu thấp thành `lift`/`block` | đổi cú theo tình huống | giữ |
| `rally_target`, bảng `DEPTH` | đích luôn cách biên dọc 0,10 m, sâu tối đa 7,80 < 8,04 | chặn `OUT` khi không có sai số | giữ đích trong sân, `OUT` đến từ sai số |
| `solve` quét góc, tìm tốc độ, sàn góc (l.117) | tính đường bay lý tưởng tới đích | tính toán, không phải cứu | giữ; bỏ đi thì không cú nào đánh được |
| `hit_window.preview` | chọn khung chạm tốt nhất | trợ giúp thời điểm (mục 8) | ghi nhận, chưa đổi |

Đếm trên 28 050 tình huống chạm ngẫu nhiên (`inv.gd`, seed 5), bản hiện tại:

- Độ sâu được dùng: đúng ý 23 374; giữa 3 694; đầu dễ 714; không độ sâu nào `clean` 268.
- Trong 4 408 cú được vòng thử đổi độ sâu: độ sâu đầu tiên đáng lẽ `NET` 3 122, Net Cord 230, vẫn vào 1 056.
- Góc phóng bị nâng trên góc danh nghĩa để qua lưới ở 14 807 cú không tấn công, trung bình +16,2°. Đây là phép tính đường lý tưởng, không phụ thuộc `q`.
- Đổi cú tự động: `E` cầu thấp → `lift` 2 513, → `block` 1 026; `smash` → `half` 206; `jump smash` → `half` 54.

`README.md` dòng 52 ("Game không đổi cú giúp bạn…") vì vậy không đúng hẳn. Chưa sửa.

## 3. Lỗi đã xác nhận

### 3.1 Vượt trần tốc độ (`repro.gd`)

`Solver.solve(Vector3(0.32, 0.60, 0.21), Vector3(-1.34, 0, -6.36), "lift")` → `clean=false`, **78,0 m/s** (trần 48), góc 80,8°, vẫn rơi vào sân ở sâu 5,02 m. Trong 28 050 ca: `block` 159 (tệ nhất 21/18), `half` 29 (54/43), `lift` 67 (78/48). Có từ P2.2 chặng C. Chỉ kẹp trần không đổi số nào trên lưới đo, 195 cú phát lại và AI đấu AI, nên sửa riêng được.

### 3.2 Chất lượng bị đảo ngược

Thiết kế: `smash`, `half`, `kill` chạm tốt thì cắm hơn (ngắn hơn). Thực đo (mục 4): `smash` đứng vững 6,36 m, mất trụ 5,93; `half` 6,60 → 5,93; `kill` 2,40 → 1,73. Đích của cú tốt không đánh được nên rơi về đầu dễ (sâu nhất), còn cú kém có đích vừa phải nên lọt ở bước giữa. Đây là lỗi có hệ thống, không phải "đôi khi" như `known-issues.md` ghi.

### 3.3 Đích "chạm tốt" không đánh được (`feas.gd`, `q ≈ 1`)

| Cú | Đích muốn (m) | Nông nhất qua được lưới (m, theo chỗ chạm) |
|---|---|---|
| drop | 0,96 | 1,25 – 1,35 |
| net | 0,24 | 0,30 – 0,75 |
| block | 0,72 | 1,20 – 1,45 |
| smash | 2,40 | 4,65 – 5,50 |
| jump_smash | 1,80 | 2,30 – 2,80 |
| half | 3,00 | 5,05 – 5,95 |
| kill | 0,60 | 1,15 – 1,65 |

`clear`, `lift`, `drive`, `push` đánh được. Ghi chú "mọi khoảng đều đánh được" trong plan là sai.

## 4. Từng kỹ thuật theo từng tư thế (`bystate.gd`)

Ô = độ sâu rơi (m) / tốc độ rời vợt (m/s), ngắm giữa, lệch 0,6 m. Tư thế: **vững** (`front 0,42`, thăng bằng 1); **ngang** / **lùi** (chân 4 m/s); **muộn** (`front 0`); **mất trụ** (0,6); **rướn** (`radius ≥ 1,16`); **sát sàn** (cầu cao 0,2 m); **trái** (trái tay); **bấm muộn** (`q − 0,14`); **gộp** (muộn + mất trụ + rướn).

### Hiện tại

| Cú | vững | ngang | lùi | muộn | mất trụ | rướn | sát sàn | trái | bấm muộn | gộp |
|---|---|---|---|---|---|---|---|---|---|---|
| clear | 7,80/27 | 7,80/27 | 7,80/27 | 7,80/27 | 7,20/25 | 7,80/27 | — | 7,80/27 | 7,80/27 | 6,88/24 |
| lift | 7,80/19 | 7,80/19 | 7,80/19 | — | 6,90/17 | 7,80/19 | 7,80/20 | 7,80/19 | 7,80/19 | 6,42/16 |
| drive | 7,44/27 | 7,44/27 | 7,44/27 | 7,44/27 | 5,79/21 | 7,44/27 | — | 7,44/27 | 7,44/27 | 4,92/17 |
| push | 5,40/12 | 5,40/12 | 5,40/12 | 5,40/12 | 3,90/9 | 5,40/12 | — | 5,40/12 | 5,40/12 | 3,10/7 |
| drop | 1,56/12 | 1,56/12 | 1,56/12 | 1,56/12 | 1,71/12 | 1,56/12 | 2,16/15 | 1,56/12 | 1,56/12 | 2,10/14 |
| net | 0,60/5 | 0,60/5 | 0,60/5 | 0,60/5 | 0,69/4 | 0,60/5 | 0,60/7 | 0,60/5 | 0,60/5 | 0,93/4 |
| block | 1,68/9 | 1,68/9 | 1,68/9 | 1,68/9 | 1,92/9 | 1,68/9 | 1,68/10 | 1,68/9 | 1,68/9 | 2,56/10 |
| smash | 6,36/29 | 6,36/29 | 6,36/29 | 6,36/29 | half 5,93/27 | 6,36/29 | — | 6,36/29 | 6,36/29 | half 6,43/30 |
| jump_smash | 3,78/21 | 3,78/21 | 3,78/21 | 3,78/21 | half 5,43/22 | 3,78/21 | — | 3,78/21 | 3,83/21 | half 6,43/26 |
| half | 6,60/30 | 6,60/30 | 6,60/30 | 6,60/30 | 5,93/27 | 6,60/30 | — | 6,60/30 | 6,60/30 | 6,43/30 |
| kill | 2,40/8 | 2,40/8 | 2,40/8 | clear 7,80/15 | 1,73/6 | 2,40/8 | — | 2,40/8 | 2,40/8 | clear 6,88/14 |

### Bỏ vòng thử (≈ trước P2.5 cùng đích)

`drop`, `net`, `block`, `smash`, `jump_smash`, `half`, `kill` **mắc lưới ở mọi tư thế kể cả đứng vững**, và **không mắc lưới khi mất trụ hoặc gộp**. `clear`, `lift`, `drive`, `push` giống bảng trên.

### Công thức thử

| Cú | vững | ngang | lùi | muộn | mất trụ | rướn | sát sàn | trái | bấm muộn | gộp |
|---|---|---|---|---|---|---|---|---|---|---|
| clear | 7,80/27 | 7,80/27 | 7,80/27 | 7,80/27 | 6,82/24 | 7,80/27 | — | 7,80/27 | 7,80/27 | 5,97/21 |
| lift | 7,80/19 | 7,80/19 | 7,80/19 | — | 6,50/16 | 7,80/19 | 7,80/20 | 7,80/19 | 7,80/19 | 5,48/15 |
| drive | 7,44/27 | 7,44/27 | 7,44/27 | 7,44/27 | cord 0,99/20 | 7,44/27 | — | 7,44/27 | 7,44/27 | NET |
| push | 5,40/12 | 5,40/12 | 5,40/12 | 5,40/12 | 3,27/8 | 5,40/12 | — | 5,40/12 | 5,40/12 | 1,98/5 |
| drop | 1,56/12 | 1,56/12 | 1,56/12 | 1,56/12 | 1,30/11 | 1,56/12 | 2,16/15 | 1,56/12 | 1,56/12 | cord 0,99/11 |
| net | 0,60/5 | 0,60/5 | 0,60/5 | 0,60/5 | 0,45/5 | 0,60/5 | 0,60/7 | 0,60/5 | 0,60/5 | NET |
| block | 1,68/9 | 1,61/8 | 1,52/8 | 1,60/8 | 1,33/8 | 1,68/9 | 1,62/10 | 1,60/8 | 1,55/8 | 1,52/8 |
| smash | 6,36/29 | 6,36/29 | 6,36/29 | 6,36/29 | half 5,20/26 | 6,36/29 | — | 6,36/29 | 6,36/29 | half cord 0,99/26 |
| jump_smash | 3,78/21 | 3,78/21 | 3,78/21 | 3,78/21 | half 4,75/21 | 3,78/21 | — | 3,78/21 | 3,82/21 | half 5,03/23 |
| half | 6,60/30 | 6,60/30 | 6,60/30 | 6,60/30 | 5,20/26 | 6,60/30 | — | 6,60/30 | 6,60/30 | cord 0,99/26 |
| kill | 2,40/8 | 2,40/8 | 2,40/8 | clear 7,80/15 | cord 0,99/6 | 2,40/8 | — | 2,40/8 | 2,40/8 | clear 5,89/12 |

(`block` khác nhẹ vì đo ca đỡ cú nhanh.)

## 5. Tổng hợp lỗi trên ba tập đo

**Lưới đo** (`grid.gd`): 11 cú × 10 tư thế × 4 vị trí ngang × 3 độ sâu chạm × 5 hướng ngắm = 6120 cú.

| | bỏ vòng thử | hiện tại | chỉ kẹp trần | công thức thử |
|---|---|---|---|---|
| `NET` | 2698 (44,08%) | 0 | 0 | 149 (2,43%) |
| Net Cord | 82 (1,34%) | 0 | 0 | 229 (3,74%) |
| `OUT` ngang | 0 | 0 | 0 | 79 (1,29%) |
| `OUT` cuối sân | 0 | 0 | 0 | 0 |
| Cầu nổi (`drop`/`net`/`block` qua lưới cao ≥ 0,6 m) | 0 | 0 | 0 | 0 |
| Thiếu sâu (`clear`/`lift` ngắn hơn khoảng 0,2 m) | 0 | 0 | 0 | 96 (1,57%) |
| Vượt trần tốc độ | 0 | 0 | 0 | 0 |
| Đổi cú | 11,11% | 11,11% | 11,11% | 11,11% |

"Đổi cú" gồm cả phần do vị trí trên lưới đo (`push` ↔ `kill`). Công thức thử chỉ sinh lỗi ở tư thế mất trụ (`NET` 4,2%, chạm băng 7,6%) và gộp (18,3% / 27,1% / `OUT` ngang 12%).

**195 cú rally thật của Long** (log cũ: hướng suy từ ngắm 2D, tốc độ lấy trung bình; chỉ là ước lượng, log không đóng gói kèm):

| | `NET` | Net Cord | `OUT` ngang | `OUT` cuối | Vào |
|---|---|---|---|---|---|
| trước P2.5 (đích 2D thật) | 11 | 0 | 75 | 10 | 99 |
| hiện tại | 0 | 0 | 0 | 0 | 195 |
| bỏ vòng thử | 48 | 0 | 0 | 0 | 147 |
| công thức thử | 5 | 2 | 13 | 9 | 166 |

Trước P2.5 có 11 cú vượt trần.

**AI đấu AI** (20 trận mỗi cặp, seed cố định), thứ tự: Easy / Medium / Hard / Novice–Easy / Novice–Medium.

| | trước P2.5 | hiện tại | bỏ vòng thử | công thức thử |
|---|---|---|---|---|
| Điểm kết thúc bằng `NET` (%) | 8,3 / 7,5 / 5,4 / 10,8 / 13,0 | 0 / 0 / 0 / 0 / 0 | 47,5 / 65,1 / 89,8 / 58,9 / 68,1 | 0 / 0 / 4,7 / 0 / 0 |
| `OUT` (%) | 42,0 / 11,8 / 0 / 12,7 / 13,0 | 42,7 / 17,3 / 0 / 16,0 / 15,7 | 29,8 / 5,0 / 0 / 9,4 / 3,6 | 44,3 / 14,8 / 0,6 / 18,4 / 14,0 |
| Net Cord / 100 điểm | 9,9 / 8,5 / 6,2 / 13,1 / 14,6 | 0 / 0 / 0 / 0 / 0 | 47,8 / 69,8 / 105,7 / 59,1 / 69,0 | 0,3 / 0 / 7,7 / 0,4 / 0 |

AI vẫn `OUT` được (sai số `hand` cho phép `aim` vượt ±1) còn người thì không (kẹp ±1). Đây là bất công giữa hai bên.

## 6. Phạt trùng, rally, trái tay (`pen.gd`, công thức thử)

Code hiện tại **không** có phạt rally hay trái tay; cả hai chỉ nằm trong công thức đề xuất.

- Rally: cùng cú, cùng tư thế, `r` = 0 ở quả 1 và 40 cm ở quả 22; `clear` 7,80 → 7,66.
- Trái tay phẳng 0,08: `r` = 32 cm, đích 7,58.
- Phạt trùng: chạm muộn, rướn, mất trụ vào `q` (→ `r`, độ cụp) rồi vào tiếp `bx`/`bz`. Chạy không nằm trong `q` nhưng được dùng ở cả `e` và `bx`/`bz`.
- Đơn lẻ lại không có tác dụng: `vững`, `ngang`, `muộn`, `rướn`, `trái`, `bấm muộn` đều `r = 0`. Mất trụ `r` = 1,00 m; gộp `r` = 1,53 m.

## 7. Độ nhạy của vector phóng (`sens.gd`, đứng vững)

Cần lệch bao nhiêu thì hỏng (`—`: không xảy ra trong khoảng quét).

| Cú | Rơi (m) | Cao hơn mép lưới (m) | Cụp → `NET` | Ngửa → `OUT` dài | Yếu → `NET` | Mạnh → `OUT` dài | Lệch hướng → `OUT` ngang (ngắm giữa / sát biên) |
|---|---|---|---|---|---|---|---|
| clear | 7,80 | 3,77 | 34° | — | 61% | 4% | 13° / 0,5° |
| lift | 7,80 | 1,49 | 26° | — | 64% | 4% | 17,5° / 1° |
| drive | 7,44 | 0,16 | 3,5° | 3° | 38% | 9% | 16,5° / 1° |
| push | 5,40 | 0,19 | 10° | — | 49% | 46% | 28° / 1° |
| drop | 1,56 | 0,23 | 3,5° | — | 5% | 131% | 31° / 1° |
| net | 0,60 | 0,15 | 27° | — | 5% | — | — / 11° |
| block | 1,68 | 0,23 | 6° | — | 7% | 145% | — / 1,5° |
| smash | 6,36 | 0,20 | 3,5° | 6,5° | 39% | 30% | 17,5° / 1° |
| jump_smash | 3,78 | 0,15 | 2,5° | 34° | 22% | 137% | 23,5° / 1° |
| half | 6,60 | 0,21 | 3,5° | 5° | 41% | 25% | 17° / 1° |
| kill | 2,40 | 0,11 | 7° | — | 30% | — | — / 2° |

Ba đại lượng (lực, góc phóng, hướng) đủ tạo ra mọi loại lỗi. Một độ lệch tính bằng mét thì không: cú nhẹ chỉ cần yếu 5% là mắc lưới, `clear`/`lift` chỉ cần mạnh 4% là ra ngoài, ngắm sát biên chỉ cần lệch 0,5–2°.

## 8. Giao cầu, hai bên sân, thời điểm bấm (`sides.gd`)

- Hai bên sân: 337 cú rally đối xứng, chênh vận tốc lớn nhất 0,000000 m/s.
- Giao: 60/60 `SERVICE IN` (hai người, hai ô, ba kiểu, năm hướng). `short` rơi 2,69 m (vạch 2,38), `high` 7,22, `flick` 6,78. Người không giao hỏng được (`q = 1` viết cứng; P2.2 chủ ý không có sai số giao).
- Thời điểm bấm (đỡ cầu bổng, đứng yên): bấm ở tick 56–74, khoảng 150 ms, ra cùng một điểm chạm (cao 2,14, `front` +0,35, `q` 0,96). Từ 74 tới 94 `q` tụt 0,93 → 0,74, `clear` thành `lift`. Sớm hơn: hụt tầm; muộn hơn: cầu qua người.

## 9. Trả lời từng điểm review

| Điểm | Kết luận |
|---|---|
| NO-GO cho thuật toán hiện tại; giữ ngắm một trục; chưa duyệt công thức | Đồng ý cả ba. |
| P0-01 phạt rally | Đồng ý bỏ (đã tái hiện). Chỉ có trong công thức đề xuất. |
| P0-02 phạt trùng | Đúng một phần: trùng khi gộp; đơn lẻ thì ngược lại, không phạt gì. |
| P0-03 phạt trái tay phẳng | Đồng ý bỏ. `choose()` vốn đã cấm trái tay đập. |
| P0-04 `lift` 78 m/s | Đồng ý, làm trước, độc lập. |
| P1-01 vòng báo sai | Đồng ý: chuột một trục nhưng vòng vẫn gợi độ sâu. Đổi hiển thị nên là chặng riêng. |
| 3 lớp ý định → thực thi → vật lý; lệch rồi không tìm lại đường an toàn | Đồng ý, đưa vào đề xuất. |
| Bỏ solver cứu cú ngầm | **Không bỏ một mình được** (mục 0.3). Phải sửa đích chuẩn trong cùng lần. Quét góc và tìm tốc độ không phải cứu cú. |
| Bảng rủi ro theo kỹ thuật | Khớp số đo mục 7; cú nhẹ rất nhạy với lực nên biên độ phải riêng theo nhóm. |
| Lỗi không phải lúc nào cũng mất điểm ngay | Đồng ý: thiếu lực ở `clear` ra cầu ngắn giữa sân, không phải lỗi trực tiếp. |

## 10. Đính chính số tôi báo trước

- "22 `OUT`" của công thức thử bị thổi phồng: 12/13 cú `OUT` ngang là do đích 2D cũ nằm ngoài biên (76/195 cú có `abs(x) > 3,108`) nên hướng ngắm bão hòa ±1. Không tính bão hòa còn 1 ngang, 8 dài (+1 sát biên).
- Công thức đó cho `r = 0` với từng lỗi đơn; tôi đã không nói.
- Nó cộng lệch ngay trong vòng 3 độ sâu nên vẫn cứu cú.
- Đảo ngược `smash`/`half`/`kill` là có hệ thống.
- "Mọi khoảng đều đánh được" là sai (mục 3.3).

## 11. Chưa kiểm chứng

- Chưa đo thời gian trên WebGL thật.
- Chưa có người chơi thử bất kỳ đề xuất nào.
- Lưới đo và cú ngẫu nhiên là tình huống dựng, không phải phân bố chơi thật.
- Mô hình sai số mới chưa dựng bản thử, chưa có số.

## 12. Chạy lại

Trong gói review, chép `audit/*.gd` ra gốc project (cạnh `project.godot`) rồi:

```sh
HOME="$(mktemp -d)" godot --headless --path . -s res://grid.gd   # hoặc bystate, feas, inv, sens, sides, repro, ai_vs_ai
```

Các bản so sánh: `patch -p1 < audit/noloop.patch` (hoặc `cap.patch`, `trial.patch`) trên một bản sao. `pen.gd` và cấu hình công thức thử cần `trial.patch` và `H=0.18 S0=0.2 FZ=0.5 LAT=0.5`.
