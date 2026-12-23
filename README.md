# Just Badminton

Game cầu lông 3D chibi chạy trên trình duyệt (Godot 4.8, GL Compatibility / WebGL2, single-thread), lấy cảm hứng trực tiếp từ cách chơi và giao diện của *just volleyball* (temkosoft): camera cao sau lưng nhìn chếch xuống, **ngắm bằng chuột**, **giữ để tích lực – thả để vung**, nhảy tích lực + BAM jump, stamina, lao người cứu cầu.

> Đây là tác phẩm cầu lông riêng với nhân vật, sân và âm thanh riêng; không dùng tài sản của game gốc. Phân tích chi tiết và lý do thiết kế: [docs/JV-ANALYSIS.md](docs/JV-ANALYSIS.md).

## Chơi

Mở `project.godot` bằng Godot 4.8 → **F5**. Hoặc xem build web ở phần dưới.

| Thao tác | Phím / chuột |
|---|---|
| Di chuyển | `W A S D` hoặc mũi tên |
| Nước rút (tốn stamina) | `Shift` / `Ctrl` hoặc **nhấn đôi W** |
| **Ngắm** | Di chuột: vòng hồng trên sân = điểm cầu sẽ rơi (cầu cong/lệch chất lượng sẽ lệch khỏi vòng) |
| **Đánh** | **Giữ chuột trái** để tích lực, **thả** để vung. Tap nhanh = bỏ nhỏ / gài lưới |
| Nhảy | Giữ `Space` (vòng xanh dưới chân đầy dần), thả để nhảy. Thả khi vòng **nhấp nháy trắng** = **BAM jump** (siêu cao, hết stamina) |
| Smash | Nhảy lên, cầu ở cao và trước vai, thả chuột gần **đỉnh nhảy** |
| Đổi kiểu cú (giữ lúc chạm) | `W` power/drive · `S` bỏ nhỏ/gài lưới · `A` `D` cầu cong |
| Lao người | Chuột phải hoặc `Q` (nằm 0.5 s sau đó) |
| Giao cầu | Click = tung, click lần nữa = đánh. Tap = giao ngắn, giữ = giao cao sâu. Ngắm vào ô chéo (vòng xanh = hợp lệ, đỏ = lỗi) |
| Bảng thống kê | giữ `Tab` |
| Tạm dừng / chơi lại | `P` hoặc `Esc` / `R` |

Menu chọn độ khó (Easy/Medium/Hard), số điểm (7/11/21; thắng cách 2 điểm, trần 30) và sân; lựa chọn được nhớ giữa các lần chơi (`user://settings.cfg`). Đối thủ hiện là máy; chưa có online/2P.

Vòng quanh cầu khi cầu trong tầm vợt: **trắng** = chạm được, **xanh lơ nhấp nháy** = điểm ngọt.

## Kiểm thử

```sh
godot --headless --path . --script tests/verify.gd     # 55 kiểm tra, exit code 1 nếu lỗi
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

Chưa có online / 2P / đánh đôi / gamepad / cảm ứng. Cảm giác điều khiển, độ khó AI và các hằng số vật lý **cần người chơi thật chỉnh lại**; âm thanh và FPS trên web/mobile chưa được kiểm. Danh sách đầy đủ: [docs/JV-ANALYSIS.md](docs/JV-ANALYSIS.md) mục 6.

## Sân đấu

Menu có 2 sân: **Gym** (sàn gỗ, viền hồng, khán đài ghế đỏ) và **Nationals** (nền cyan, sân cam, khán đài tối + confetti), dựng lại theo video gameplay Just Volleyball trong `docs/`. Camera cao, nhìn chếch xuống từ sau lưng người chơi như game gốc.
