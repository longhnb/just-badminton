# Just Badminton

Game cầu lông 3D chibi chạy trên trình duyệt (Godot 4.8, GL Compatibility / WebGL2, single-thread), lấy cảm hứng trực tiếp từ cách chơi và giao diện của *just volleyball* (temkosoft): camera cao sau lưng nhìn chếch xuống, **ngắm bằng chuột**, **giữ để tích lực – thả để vung**, nhảy tích lực + BAM jump, stamina, lao người cứu cầu.

> Đây là tác phẩm cầu lông riêng với nhân vật, sân và âm thanh riêng; không dùng tài sản của game gốc. Phân tích chi tiết và lý do thiết kế: [docs/JV-ANALYSIS.md](docs/JV-ANALYSIS.md).

## Chơi

Mở `project.godot` bằng Godot 4.8 → **F5**. Hoặc xem build web ở phần dưới.

| Thao tác | Phím / chuột |
|---|---|
| Di chuyển | `W A S D` hoặc mũi tên |
| Nước rút (tốn stamina) | `Shift` / `Ctrl` hoặc **nhấn đôi W** |
| **Ngắm** | Di chuột chọn **bên nào và sâu/nông**; game luôn đưa cầu **vào sân đối phương** (chuột ở sân mình hay ngoài sân cũng không bị lỗi). Vòng hồng = điểm cầu sẽ rơi, chữ trên vòng = cú sẽ đánh |
| **Đánh** | **Giữ chuột trái** để tích lực, **thả** để vung: tap = bỏ nhỏ/gài lưới · giữ ngắn = phông (clear/lift) · giữa = đập nửa lực · đầy = **smash** |
| Nhảy | Giữ `Space` (vòng xanh dưới chân đầy dần), thả để nhảy. Thả khi vòng **nhấp nháy trắng** = **BAM jump** (siêu cao, hết stamina) |
| Smash | Cầu ở cao và trước vai; nhảy (`Space`) rồi thả chuột gần **đỉnh nhảy** = jump smash (mạnh hơn đứng đập) |
| Đổi kiểu cú (giữ lúc chạm) | `W` tấn công (drive, đẩy, vồ) · `S` mềm (bỏ nhỏ, gài lưới, chặn) · `A` `D` chém cầu tạo xoáy |
| Lao người | Chuột phải hoặc `Q` (nằm 0.5 s sau đó) |
| Giao cầu | Click = tung, click lần nữa = đánh. Tap = giao ngắn, giữ = giao cao sâu. Ngắm vào ô chéo (vòng xanh = hợp lệ, đỏ = lỗi) |
| Bảng thống kê | giữ `Tab` |
| Tạm dừng / chơi lại | `P` hoặc `Esc` / `R` hai lần trong 2 giây (hết trận: một lần) |

### Các cú đánh

Cú được chọn từ **độ cao cầu, khoảng cách tới lưới, lực tích, phím WASD** và cầu đang ở bên nào người (thuận tay / trái tay / choàng đầu – tự động, nhân vật đổi tư thế vợt):

| Cú | Khi nào |
|---|---|
| Giao ngắn / giao cao | Tap / giữ khi giao |
| Smash, **jump smash** | Cầu cao (≥ 1.85 m) trước người, lực đầy (đang nhảy = mạnh hơn) |
| Đập nửa lực (half smash) | Cầu cao, lực giữa |
| Chém cầu (slice) | Cầu cao + `A`/`D` |
| Clear / phông cao (lob) | Cầu ở tầm ngực–đầu, lực nhẹ–vừa |
| Lift | Cầu thấp (dưới ~1 m), đánh sâu về cuối sân |
| Bỏ nhỏ (drop) | Tap hoặc `S` khi cầu cao/ngang |
| Gài lưới (net shot) | Tap/`S` khi cầu thấp sát lưới |
| Drive | `W` khi cầu ngang vai, đánh phẳng nhanh |
| Đẩy (push) | `W` khi cầu thấp ở gần lưới, đẩy phẳng về cuối sân |
| Vồ (kill) | Cầu ở trên mép lưới, đứng sát lưới, giữ chuột (không tap, không `S`) |
| Chặn / đỡ đập (block) | Khi đối phương smash/drive nhanh: tap = chặn ngắn, giữ đầy = lift cứu cầu |
| Backhand / choàng đầu | Tự động theo vị trí cầu so với người; lực thấp hơn chút (backhand không smash trọn lực) |

Menu chọn độ khó (Easy/Medium/Hard), số điểm (7/11/21; thắng cách 2 điểm, trần 30) và sân; lựa chọn được nhớ giữa các lần chơi (`user://settings.cfg`). Đối thủ hiện là máy; chưa có online/2P.

Vòng quanh cầu khi cầu trong tầm vợt: **trắng** = chạm được, **xanh lơ nhấp nháy** = điểm ngọt.

## Điều khiển thử nghiệm `gameplay_v2`

Mặc định **tắt** (game chơi như cũ). Bật bằng `--v2` (`godot --path . -- --v2`), biến môi trường `GAMEPLAY_V2=1`, hoặc `?v2=1` trên URL bản web. Tắt lại bằng `--v1`/bỏ biến/bỏ query. Mỗi hành động là **một lần bấm**: chuột trái = phông/nâng, chuột phải = bỏ nhỏ/chặn, `E` = tấn công, `Q` giữ khi bấm = cắt/nửa lực, `Space` = nhảy, `Shift` + hướng = rướn. Trong v2 có cụm phím sáng ở góc trái dưới (`H` ẩn/hiện) và nhãn kết quả chế độ tập (`T`). Chi tiết, số đo và phần chưa kiểm chứng: [docs/GAMEPLAY-V2.md](docs/GAMEPLAY-V2.md); phím sáng, nhật ký CSV, bảng audit: [docs/v2/AUDIT-V2.1.md](docs/v2/AUDIT-V2.1.md).

## Kiểm thử

```sh
godot --headless --path . --script tests/verify.gd     # ~100 kiểm tra (gồm 3072 cú đánh thử mọi chuột/lực/phím), exit code 1 nếu lỗi
godot --headless --path . --script tests/v2/accept.gd  # gameplay_v2: rướn cứu 3 m, đỡ đập 61 thời điểm, lưới 810 cú
godot --headless --path . --script tests/v2/sim.gd     # gameplay_v2 qua Match thật: một lần bấm một cú, giao cầu, tính xác định, AI
godot --headless --path . --script tests/v2/paths.gd   # gameplay_v2 từng nhánh qua adapter thật, log CSV, đồng bộ vợt
godot --headless --path . --script tests/v2/input.gd   # cụm phím sáng + adapter + Q
godot --headless --path . --script tests/v2/flow.gd -- --v2   # cảnh game thật: phím, tạm dừng, focus
godot --headless --path . --script tests/v2/cases.gd   # 24 ca của review chạy trên mã game
godot --headless --path . --script tests/v2/compare.gd -- --out=docs/v2/compare-smash-defence.csv   # trước/sau trên cùng một cầu đập
```

Chụp hình có điều khiển (ổn định, không phụ thuộc cửa sổ):

```sh
mkdir -p /tmp/shots
godot --path . --resolution 1280x720 --write-movie /tmp/x.avi --fixed-fps 60 -- \
  --demo --level=hard --shots=2.4,3.5 --out=/tmp/shots     # thêm --pose=dive|bam|charge
```

## Xuất bản web

Cần Export Templates 4.8 (Editor → Manage Export Templates).

```sh
mkdir -p build/web
godot --headless --path . --export-release Web build/web/index.html
python3 -m http.server 8080 --bind 127.0.0.1 --directory build/web   # mở http://127.0.0.1:8080
```

`vercel.json` đã cấu hình sẵn (`outputDirectory: build/web`); chạy single-thread nên không cần header COOP/COEP (Vercel, Netlify, itch.io, GitHub Pages, Safari đều được). Gói game rất nhẹ (~80 KB, không có file ảnh/âm thanh); phần nặng là engine wasm (~32 MB, nén ~8 MB khi host bật gzip/brotli).

## Cấu trúc

```
main.tscn            cảnh gốc (chỉ gắn src/game.gd)
src/                 toàn bộ game (xem docs/JV-ANALYSIS.md mục 4)
assets/fonts/        Nunito (SIL OFL 1.1, kèm OFL.txt) – phông tròn cho toàn bộ UI
tests/verify.gd      hồi quy headless
docs/                phân tích thiết kế (JV-ANALYSIS.md), brainstorm
docs/reference-videos/  video gameplay tham chiếu (git bỏ qua, ~900 MB)
```

## Giới hạn đã biết

Chưa có online / 2P / đánh đôi / gamepad / cảm ứng. Cảm giác điều khiển, độ khó AI và các hằng số vật lý (tốc độ chạy, kích thước sân `src/court.gd`, độ khó `src/ai.gd`) **cần người chơi thật chỉnh lại**; âm thanh và FPS trên web/mobile chưa được kiểm. Danh sách đầy đủ: [docs/JV-ANALYSIS.md](docs/JV-ANALYSIS.md) mục 6.

## Sân đấu

Menu có 2 sân: **Gym** (sàn gỗ, viền hồng, khán đài ghế đỏ) và **Nationals** (nền cyan, sân cam, khán đài tối + confetti), dựng lại theo video gameplay Just Volleyball trong `docs/`. Camera cao, nhìn chếch xuống từ sau lưng người chơi như game gốc.
