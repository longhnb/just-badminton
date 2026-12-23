# Just Badminton

Game cầu lông 1 đấu 1, Godot 4.8 (GDScript, vật lý 120 Hz). Cách chơi và cấu trúc: [README.md](README.md).

```sh
godot --path . -- --practice      # mở game, có nhãn kết quả từng lần bấm
```

## Code chỉ chứa MỘT phiên bản

Nâng cấp là chuyển **cả code** sang phiên bản mới. Không bao giờ để hai phiên bản sống cạnh nhau.

- Sửa thẳng code đang có. Cách làm mới thay cách làm cũ thì xoá cách cũ trong cùng lần sửa.
- Không cờ chọn phiên bản (`--v2`, `?v2=1`, biến môi trường), không nhánh `if` cũ/mới.
- Không số phiên bản trong tên thư mục, file, hàm, biến, cờ, file log hay comment. `tests/no_versions.gd` kiểm việc này.
- Cần thử một hướng mới mà chưa chắc giữ: làm trên git branch, không làm trong code.
- Phiên bản cũ nằm trong git (commit, tag). Muốn so sánh thì checkout commit đó ra thư mục khác.
- Tài liệu và số đo của phiên bản cũ nằm ở `docs/history/`. Không dùng chúng làm căn cứ về code hiện tại.

## Cảm giác chơi

- Người chơi thật quyết định game hay hay dở. Test xanh không chứng minh được điều đó.
- Không đổi tốc độ, cửa sổ bấm, độ khó hay đường cầu nếu không được yêu cầu.
- Mỗi lần thay đổi cảm giác chơi chỉ đổi một thứ, rồi để người chơi thử trước khi đổi tiếp.
- Sửa lỗi: viết test tái hiện trong `tests/regressions.gd` trước, thấy nó fail, rồi mới sửa.

## Kiểm thử

Lệnh từng bộ ở README. Luôn chạy với HOME tạm để không đụng cài đặt và log thật của người chơi:

```sh
HOME="$(mktemp -d)" godot --headless --path . --script tests/verify.gd
```

Một số script thoát mã 0 dù lỗi cú pháp: tìm thêm `SCRIPT ERROR` và `Parse Error` trong output.
`tests/audit/run.sh ... focus` mở cửa sổ thật và giành focus: hỏi trước khi chạy.

## Git

Không commit, push hay deploy khi chưa được bảo.
