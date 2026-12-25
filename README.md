# Just Badminton

Game cầu lông 3D chibi chạy trên trình duyệt (Godot 4.8, GL Compatibility / WebGL2, single-thread), lấy cảm hứng trực tiếp từ cách chơi và giao diện của *just volleyball* (temkosoft): camera cao sau lưng nhìn chếch xuống, **ngắm bằng chuột**, **mỗi cú đánh là một lần bấm**, nhảy để đập và bay người cứu cầu.

> Đây là tác phẩm cầu lông riêng với nhân vật, sân và âm thanh riêng; không dùng tài sản của game gốc. Phân tích chi tiết và lý do thiết kế: [docs/JV-ANALYSIS.md](docs/JV-ANALYSIS.md).

## Chơi

Mở `project.godot` bằng Godot 4.8 → **F5**. Hoặc xem build web ở phần dưới.

| Thao tác | Phím / chuột |
|---|---|
| Di chuyển | `W A S D` hoặc mũi tên |
| Bay người cứu cầu | `Shift` + hướng (bấm `Shift` sớm hơn hướng một chút vẫn tính; chỉ `Shift` thì bay lên lưới). Bấm chuột riêng để đánh; sau đó nằm sàn một nhịp rồi mới dậy |
| Nhảy | `Space` (bấm rồi đánh khi đang lên để đập) |
| **Ngắm** | Di chuột **sang trái / phải** để chọn hướng (lên xuống không tác dụng). Độ sâu do cú đánh quyết định; chạm cầu xấu thì cú đi lệch (nổi, dài, hụt, mắc lưới, ra ngoài). Vòng hồng chỉ hướng đánh, **không phải điểm rơi** |
| Đánh sâu (phông / nâng) | Chuột trái hoặc `J` |
| Đánh ngắn (bỏ nhỏ / chặn) | Chuột phải hoặc `K` |
| Tấn công (đập / drive / đẩy) | `E` |
| Đập nửa lực | Giữ `Q` khi bấm cú đập |
| Giao cầu | Bấm để tung, bấm lần nữa để đánh: chuột trái / `J` = giao cao, chuột phải / `K` = giao ngắn, `E` = giao vút. Di chuột sang trái / phải để chọn chỗ trong ô chéo; độ sâu cố định theo cú giao |
| Bảng thống kê | giữ `Tab` |
| Cụm phím sáng góc trái dưới | `H` ẩn/hiện; chạy với `-- --nokeys` (web: `?keys=0`) để ẩn từ đầu |
| Nhãn kết quả từng lần bấm (practice) | `T`, hoặc `godot --path . -- --practice`, hoặc `?practice=1` trên URL bản web |
| Bài tập | Menu, hàng `TRAINING` (xem [Bài tập](#bài-tập)) |
| Tạm dừng (có nút `PLAY AGAIN` và `MENU`) | `P` hoặc `Esc`; chuyển sang cửa sổ khác cũng tự tạm dừng |

Trong trận, game giữ chuột (ẩn con trỏ) cho tới khi tạm dừng. Bản web chỉ giữ được chuột sau một cú bấm vào game.

Chỉ **lúc bấm xuống** mới có tác dụng: giữ phím hay nhả chuột không làm gì. Bấm sớm một chút cũng được, game tự chọn điểm chạm tốt nhất trong 0,2 giây (khoảng 0,33 giây khi đỡ cú tấn công).

Trên sân: **dấu `X` hồng** đánh dấu điểm cầu sẽ rơi, vòng quanh nó co lại khi cầu xuống thấp. Khi cầu bay cao hoặc sâu về sân mình, camera lùi ra. **Vòng sáng quanh cầu** chỉ hiện khi cầu đang trong tầm đánh (xanh lơ nhấp nháy = điểm chạm đẹp, trắng = đánh được). **Cung ngoài cùng dưới chân** là thế trụ: càng dài càng vững; xanh = đủ để đánh choàng đầu, vàng = đang quay ngược hướng hoặc đang hồi (phanh không mất trụ), cam đỏ = mất trụ hoặc đang bay người; khi nằm sàn, cung đầy dần đến lúc đánh lại được. Khi cầu đang tới gần, chữ trên vòng ngắm là cú mà **chuột trái** sẽ đánh ở thế người hiện tại (giữ `Q` thì đổi theo). Lúc giao cầu, vòng nằm trong ô chéo, ở độ sâu giao cao cho tới khi bạn bấm cú đánh.

### Các cú đánh

Cú được chọn từ **nút bạn bấm, độ cao chạm cầu, khoảng cách tới lưới** và cầu đang tới nhanh hay chậm. Thuận tay / trái tay / choàng đầu là tự động. Với mỗi nút, lấy dòng đầu tiên khớp.

| Nút | Tình huống | Cú |
|---|---|---|
| Trái / `J` | Sát lưới, cầu trước người và cao trên 1,84 m, không phải đang đỡ cú nhanh | Vồ (kill) |
| | Đang nhảy, cầu cao trước người, không phải trái tay hay đỡ cú nhanh | **Jump smash** |
| | Cầu cao | Phông (clear) |
| | Cầu thấp, hoặc đang đỡ cú nhanh | Nâng (lift) |
| Phải / `K` | Đang đỡ cú nhanh | Chặn (block) |
| | Sát lưới | Gài lưới (net shot) |
| | Còn lại | Bỏ nhỏ (drop) |
| `E` | Cầu rất thấp | Lift, hoặc chặn nếu cầu nhanh |
| | Sát lưới | Đẩy (push) |
| | Cầu cao trước người, không phải trái tay hay đỡ cú nhanh | **Smash**, đang nhảy là **Jump smash** |
| | Còn lại | Drive |

Giữ `Q` khi bấm: đập thành đập nửa lực. Các cú khác không đổi. Game không đổi cú giúp bạn. Chạm cầu gọn thì cú đi đúng ý, gạt chuột hết sang một bên vẫn trong vạch; chỗ nào cần qua lưới thì độ sâu xê dịch trong khoảng của cú. Chạm cầu muộn, với xa, mất trụ, đang lùi hay đang lao tới thì lực, góc và hướng lệch đi, và cầu có thể mắc lưới hoặc ra ngoài. Đập, đập nhảy, nửa lực và vồ có tốc độ đặt sẵn (28 / 32 / 20 / 16 m/s khi chạm gọn; chỉ tự giảm khi tốc độ đó đưa cầu rơi quá độ sâu tối đa của cú).

### Bài tập

Ba bài ở hàng `TRAINING` trong menu (hoặc `godot --path . -- --drill=smash_defense`, `corners`, `serve`). Mỗi bài 10 quả; bảng trên đầu đếm số quả trả được và số quả đúng yêu cầu, sai thì ghi lý do. `T` không dùng được trong bài tập.

| Bài | Yêu cầu |
|---|---|
| `SMASH DEFENSE` | Đỡ cú đập: chuột phải đặt ngắn (rơi trong 3 m từ lưới) hoặc chuột trái đẩy sâu (từ 5 m) |
| `4 CORNERS` | Đưa cầu vào ô được chỉ, đúng nút: phải cho góc gần lưới, trái cho góc cuối sân |
| `SERVE` | Giao đúng kiểu (ngắn, cao, vút) vào vùng được chỉ |

**Cầu chạm băng lưới:** cầu đi đủ nhanh (trên 3,5 m/s) mà cắt đúng mép băng (từ 3,5 cm dưới đến 1,5 cm trên) thì lăn qua, rơi sát lưới bên kia và pha cầu tiếp tục. Ngoài trường hợp đó, thấp hơn mép lưới là `NET`.

Menu chọn độ khó (Easy/Medium/Hard), số điểm (7/11/21; thắng cách 2 điểm, trần 30) và sân; lựa chọn được nhớ giữa các lần chơi (`user://settings.cfg`). Đối thủ hiện là máy; chưa có online/2P.

## Log

Hai file cục bộ trong `user://`, không gửi đi đâu: `press_log.csv` (mỗi lần bấm một dòng, ghi nối tiếp, cột `session` phân biệt các lần mở game) và `match-reset-debug.jsonl`. File quá 1 MB được đổi thành `.old` (trừ khi đường dẫn được chỉ định bằng `MATCH_RESET_LOG`). Chạy headless (test) thì ghi vào file `_headless` riêng.

```sh
python3 tools/analyze_press_log.py                  # thống kê các lần bấm của người chơi (tự tìm press_log.csv trên macOS)
python3 tools/analyze_press_log.py <file.csv> ...   # hoặc chỉ đích danh file
```

## Kiểm thử

```sh
bash tools/gate.sh            # đủ 12 bộ, mỗi bộ một HOME tạm; ghi tên bộ để chỉ chạy vài bộ

# chạy tay từng bộ:
export HOME="$(mktemp -d)"    # chạy trong một terminal riêng: test không đụng cài đặt và log thật
godot --headless --path . --script tests/verify.gd     # luật, giao cầu, tên cú, trận AI, camera, HUD; exit code 1 nếu lỗi
godot --headless --path . --script tests/accept.gd     # lớp quyết định cú: bay cứu ở xa, đỡ đập 61 thời điểm, lưới 810 cú
godot --headless --path . --script tests/dive.gd       # bay người cứu cầu: quãng bay, nằm sàn, cứu được quả xa, hoạt ảnh
godot --headless --path . --script tests/sim.gd        # qua Match thật: một lần bấm một cú, giao cầu, tính xác định, AI
godot --headless --path . --script tests/paths.gd      # từng nhánh qua adapter thật, log CSV, đồng bộ vợt
godot --headless --path . --script tests/input.gd      # cụm phím sáng + adapter + Q
godot --headless --path . --script tests/flow.gd       # cảnh game thật: phím, tạm dừng, focus
godot --headless --path . --script tests/cases.gd      # 34 ca của review chạy trên mã game (10 ca ngoài tầm phải bị từ chối)
godot --headless --path . --script tests/gait.gd       # bàn chân không trượt khi chạy, đổi hướng, xoay
godot --headless --path . --script tests/reset.gd      # nhật ký reset trận
godot --headless --path . --script tests/regressions.gd   # các lỗi đã sửa, không cho quay lại
godot --headless --path . --script tests/no_versions.gd   # không số phiên bản nào trong tên file và code
```

Một số script thoát mã 0 ngay cả khi lỗi cú pháp, nên kiểm cả `SCRIPT ERROR` trong output. `cases` thoát mã khác 0 nếu có ca lệch (phải đủ 34/34). `tests/audit/` mở cửa sổ thật.

Chụp hình có điều khiển (ổn định, không phụ thuộc cửa sổ):

```sh
mkdir -p /tmp/shots
godot --path . --resolution 1280x720 --write-movie /tmp/x.avi --fixed-fps 60 -- \
  --demo --level=hard --shots=2.4,3.5 --out=/tmp/shots
```

## Xuất bản web

Cần Export Templates 4.8 (Editor → Manage Export Templates).

```sh
mkdir -p build/web
godot --headless --path . --export-release Web build/web/index.html
python3 -m http.server 8080 --bind 127.0.0.1 --directory build/web   # mở http://127.0.0.1:8080
```

`vercel.json` đã cấu hình sẵn (`outputDirectory: build/web`); chạy single-thread nên không cần header COOP/COEP (Vercel, Netlify, itch.io, GitHub Pages, Safari đều được). Gói dữ liệu game (`.pck`) khoảng 340 KB, phần lớn là phông Nunito, không có file ảnh/âm thanh; phần nặng là engine wasm (~32 MB, nén ~8 MB khi host bật gzip/brotli).

## Cấu trúc

```
main.tscn            cảnh gốc (chỉ gắn src/game.gd)
src/                 toàn bộ game, một phiên bản duy nhất (xem docs/JV-ANALYSIS.md mục 4)
assets/fonts/        Nunito (SIL OFL 1.1, kèm OFL.txt) – phông tròn cho toàn bộ UI
tests/               kiểm thử headless (tests/audit/ cần cửa sổ thật)
tools/               gate.sh (chạy test), phân tích log (Python 3), diagnostic-play.command
docs/UPGRADE-PLAN.md đặc tả đang hiệu lực, trạng thái và việc còn mở
docs/JV-ANALYSIS.md  nghiên cứu game tham chiếu và cấu trúc code
docs/generated/      file do test ghi ra, số đo và báo cáo theo thời điểm (không phải đặc tả)
docs/history/        đặc tả, review, số đo đã bị thay; không mô tả code hiện tại
docs/brainstorms.md, docs/Just-Badminton-Gameplay.md   ghi chép và đề xuất cũ
docs/reference-videos/  chỗ để video tham chiếu (git bỏ qua, không có trong repo)
```

## Giới hạn đã biết

Chưa có online / 2P / đánh đôi / gamepad / cảm ứng / replay. Cảm giác điều khiển, độ khó AI và các hằng số vật lý (tốc độ chạy, kích thước sân `src/court.gd`, độ khó `src/ai.gd`) **cần người chơi thật chỉnh lại**; âm thanh và FPS trên web/mobile chưa được kiểm. Danh sách: [docs/JV-ANALYSIS.md](docs/JV-ANALYSIS.md) mục 6. Menu, màn tạm dừng và màn hết trận chỉ bấm được bằng chuột.

Cảm giác đường cầu được duyệt ngày 25/12/2026 và gameplay đang đóng băng. Phần đóng băng và việc còn mở: [docs/UPGRADE-PLAN.md](docs/UPGRADE-PLAN.md), P2.5.

## Sân đấu

Menu có 2 sân: **Gym** (sàn gỗ, viền hồng, khán đài ghế đỏ) và **Nationals** (nền cyan, sân cam, khán đài tối + confetti), dựng lại theo video gameplay Just Volleyball (video không nằm trong git). Camera cao, nhìn chếch xuống từ sau lưng người chơi như game gốc.
