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
| **Ngắm** | Di chuột chọn **bên nào và sâu/nông**; khi `Assist` bật, game luôn đưa cầu **vào sân đối phương** (chuột ở sân mình hay ngoài sân cũng không bị lỗi). Vòng hồng = điểm cầu sẽ rơi, chữ trên vòng = cú sẽ đánh |
| Đánh sâu (phông / nâng) | Chuột trái hoặc `J` |
| Đánh ngắn (bỏ nhỏ / chặn) | Chuột phải hoặc `K` |
| Tấn công (đập / drive / đẩy) | `E` |
| Cắt cầu / nửa lực | Giữ `Q` khi bấm cú đánh |
| Giao cầu | Bấm để tung, bấm lần nữa để đánh: trái = giao cao, phải = giao ngắn, `E` = giao vút. Ngắm vào ô chéo |
| Bảng thống kê | giữ `Tab` |
| Cụm phím sáng góc trái dưới | `H` ẩn/hiện |
| Chế độ tập (hiện kết quả từng lần bấm) | `T`, hoặc `godot --path . -- --practice`, hoặc `?practice=1` trên URL bản web |
| Tạm dừng (có nút `PLAY AGAIN` và `MENU`) | `P` hoặc `Esc` |

Chỉ **lúc bấm xuống** mới có tác dụng: giữ phím hay nhả chuột không làm gì. Bấm sớm một chút cũng được, game tự chọn điểm chạm tốt nhất trong 0,2 giây (khoảng 0,33 giây khi đỡ cú tấn công).

Trên sân: **dấu `X` hồng** đánh dấu điểm cầu sẽ rơi, vòng quanh nó co lại khi cầu xuống thấp. Khi cầu bay cao hoặc sâu về sân mình, camera lùi ra. **Vòng sáng quanh cầu** chỉ hiện khi cầu đang trong tầm đánh (xanh ngọc = điểm chạm đẹp, trắng = đánh được). **Cung ngoài cùng dưới chân** là thế trụ: càng dài càng vững; xanh = đủ để đánh choàng đầu, vàng = đang phanh hoặc hồi, cam đỏ = mất trụ hoặc đang bay người; khi nằm sàn, cung đầy dần đến lúc đánh lại được. Vòng ngắm tính theo thế người hiện tại (giữ `Q` thì đổi theo); lúc cầu chưa tới tầm, vòng tạm theo một cú phông sạch.

### Các cú đánh

Cú được chọn từ **nút bạn bấm, độ cao chạm cầu, khoảng cách tới lưới** và cầu đang tới nhanh hay chậm. Thuận tay / trái tay / choàng đầu là tự động.

| Nút | Tình huống | Cú |
|---|---|---|
| Trái / `J` | Sát lưới, cầu trên mép lưới | Vồ (kill) |
| | Đang nhảy, cầu cao trước người, không phải trái tay | **Jump smash** (tư thế xấu: nửa lực) |
| | Cầu cao | Phông (clear) |
| | Cầu thấp, hoặc đang đỡ cú nhanh | Nâng (lift) |
| Phải / `K` | Đang đỡ cú nhanh | Chặn (block) |
| | Sát lưới | Gài lưới (net shot) |
| | Còn lại | Bỏ nhỏ (drop) |
| `E` | Cầu rất thấp | Lift, hoặc chặn nếu cầu nhanh |
| | Sát lưới | Đẩy (push) |
| | Cầu cao trước người, không phải trái tay | **Smash** (tư thế xấu: nửa lực) |
| | Còn lại | Drive |

Giữ `Q` khi bấm: đập thành đập nửa lực, bỏ nhỏ/gài lưới thành cú cắt. Cú nào không thể đánh được từ vị trí đó thì game hạ xuống drive hoặc lift.

### Assist (bật / tắt trên menu)

`Assist: ON` (mặc định) giữ mọi cú trong sân và qua lưới. `Assist: OFF` đổi được ăn lấy rủi ro, chỉ cho bạn (máy luôn bật):

- Cửa sổ bấm sau cú tấn công còn 0,2 giây, và cầu phải ở sát điểm đã tính hơn.
- **Ra ngoài:** mất thăng bằng (chất lượng chạm dưới 0,72) mà ngắm sát biên dọc thì cầu có thể ra ngoài; ngắm sát biên cuối sân cũng vậy với phông, nâng, drive. Vòng hồng cũng chạy ra ngoài vạch theo.
- **Mắc lưới:** chất lượng chạm dưới 0,65 thì gài lưới và vồ bay thấp hơn, game không đổi chúng thành cú nâng (vài vị trí rất thấp sát lưới vì thế sẽ đánh hụt). Càng mất thăng bằng càng thấp, nhưng phải xuống khoảng 0,55 (vồ) hoặc 0,50 (gài lưới) cầu mới chạm tới băng lưới, nên khi chơi hiếm gặp.

**Cầu chạm băng lưới:** cầu đi đủ nhanh (trên 3,5 m/s) mà cắt đúng mép băng thì lăn qua, rơi sát lưới bên kia và pha cầu tiếp tục. Thấp hơn hoặc chậm hơn là `NET`; cú gài lưới thường chậm hơn mức đó. Chỉ cú đánh khi tắt Assist mới xuống tới tầm này.

Menu chọn độ khó (Easy/Medium/Hard), số điểm (7/11/21; thắng cách 2 điểm, trần 30), sân và Assist; lựa chọn được nhớ giữa các lần chơi (`user://settings.cfg`). Đối thủ hiện là máy; chưa có online/2P.

Vòng quanh cầu khi cầu trong tầm vợt: **trắng** = chạm được, **xanh lơ nhấp nháy** = điểm ngọt.

## Log

Hai file cục bộ trong `user://`, không gửi đi đâu: `press_log.csv` (mỗi lần bấm một dòng, ghi nối tiếp, cột `session` phân biệt các lần mở game) và `match-reset-debug.jsonl`. File quá 1 MB được đổi thành `.old` (trừ khi đường dẫn được chỉ định bằng `MATCH_RESET_LOG`). Chạy headless (test) thì ghi vào file `_headless` riêng.

```sh
python3 tools/analyze_press_log.py                  # thống kê các lần bấm của người chơi (tự tìm press_log.csv trên macOS)
python3 tools/analyze_press_log.py <file.csv> ...   # hoặc chỉ đích danh file
```

## Kiểm thử

```sh
export HOME="$(mktemp -d)"    # chạy trong một terminal riêng: test không đụng cài đặt và log thật
godot --headless --path . --script tests/verify.gd     # luật, giao cầu, tên cú, trận AI, camera, HUD; exit code 1 nếu lỗi
godot --headless --path . --script tests/accept.gd     # lớp quyết định cú: bay cứu ở xa, đỡ đập 61 thời điểm, lưới 810 cú
godot --headless --path . --script tests/dive.gd       # bay người cứu cầu: quãng bay, nằm sàn, cứu được quả xa, hoạt ảnh
godot --headless --path . --script tests/sim.gd        # qua Match thật: một lần bấm một cú, giao cầu, tính xác định, AI
godot --headless --path . --script tests/paths.gd      # từng nhánh qua adapter thật, log CSV, đồng bộ vợt
godot --headless --path . --script tests/input.gd      # cụm phím sáng + adapter + Q
godot --headless --path . --script tests/flow.gd       # cảnh game thật: phím, tạm dừng, focus
godot --headless --path . --script tests/cases.gd      # 24 ca của review chạy trên mã game
godot --headless --path . --script tests/gait.gd       # bàn chân không trượt khi chạy, đổi hướng, xoay
godot --headless --path . --script tests/reset.gd      # nhật ký reset trận
godot --headless --path . --script tests/regressions.gd   # các lỗi đã sửa, không cho quay lại
godot --headless --path . --script tests/no_versions.gd   # không số phiên bản nào trong tên file và code
```

Một số script thoát mã 0 ngay cả khi lỗi cú pháp, nên kiểm cả `SCRIPT ERROR` trong output.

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

`vercel.json` đã cấu hình sẵn (`outputDirectory: build/web`); chạy single-thread nên không cần header COOP/COEP (Vercel, Netlify, itch.io, GitHub Pages, Safari đều được). Gói game rất nhẹ (~80 KB, không có file ảnh/âm thanh); phần nặng là engine wasm (~32 MB, nén ~8 MB khi host bật gzip/brotli).

## Cấu trúc

```
main.tscn            cảnh gốc (chỉ gắn src/game.gd)
src/                 toàn bộ game, một phiên bản duy nhất (xem docs/JV-ANALYSIS.md mục 4)
assets/fonts/        Nunito (SIL OFL 1.1, kèm OFL.txt) – phông tròn cho toàn bộ UI
tests/               kiểm thử headless
tools/               phân tích log (Python 3, chỉ thư viện chuẩn)
docs/                phân tích thiết kế (JV-ANALYSIS.md), brainstorm
docs/generated/      file do test ghi ra
docs/history/        review và số đo của các phiên bản cũ, không còn mô tả code hiện tại
docs/reference-videos/  video gameplay tham chiếu (git bỏ qua, ~900 MB)
```

## Giới hạn đã biết

Chưa có online / 2P / đánh đôi / gamepad / cảm ứng. Cảm giác điều khiển, độ khó AI và các hằng số vật lý (tốc độ chạy, kích thước sân `src/court.gd`, độ khó `src/ai.gd`) **cần người chơi thật chỉnh lại**; âm thanh và FPS trên web/mobile chưa được kiểm. Danh sách đầy đủ: [docs/JV-ANALYSIS.md](docs/JV-ANALYSIS.md) mục 6.

## Sân đấu

Menu có 2 sân: **Gym** (sàn gỗ, viền hồng, khán đài ghế đỏ) và **Nationals** (nền cyan, sân cam, khán đài tối + confetti), dựng lại theo video gameplay Just Volleyball trong `docs/`. Camera cao, nhìn chếch xuống từ sau lưng người chơi như game gốc.
