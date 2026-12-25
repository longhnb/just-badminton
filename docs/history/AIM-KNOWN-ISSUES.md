> **Lưu trữ (25/12/2026).** Bản trước của `docs/generated/known-issues.md`; phần B là về một bản thử đã bỏ.

# P2.5 — Vấn đề còn mở

Cập nhật 24/12/2026 sau Phase A (trần tốc độ, đã sửa trong repo, chưa commit) và Phase B (bản thử ngoài repo, chưa tích hợp). Số liệu và cách đo: `physics-review.md`.

## A. Đang có trong repo

### 1. `NET`, Net Cord và `OUT` không còn xảy ra với người chơi

Trái triết lý "giống thực tế nhất". Lỗi trước chặng 1 đến từ chỗ người chơi ngắm; chặng 1 chọn độ sâu thay người chơi và kẹp hướng trong vạch, còn sai số do chạm cầu xấu thì chưa code. Mọi `OUT` của CPU hiện đến từ việc AI được ngắm vượt `[-1, 1]`.

### 2. Chạm tốt hơn lại rơi sâu hơn ở `block`, `drop`, `net`, `kill`, `half`, `jump_smash`, `smash`

Do thử độ sâu theo `q`. Long đã duyệt bỏ (24/12); bản thử C đã bỏ, repo chưa. Số đo: `aiming-audit.md` mục 3.2.

### 3. `smash`/`jump_smash` tự thành `half` khi chạm kém

Long đã duyệt bỏ (24/12); repo chưa. Bỏ một mình thì chạm xấu được cú mạnh hơn, phải đi cùng mô hình sai số.

### 4. AI ngắm vượt miền của người chơi

`aim` tới ±1,19. Đề xuất dùng chung `[-1, 1]` khi tích hợp sai số. Chưa chỉnh.

### 5. Net Cord không rơi lại được bên người đánh; cầu chậm không chạm mép

Ba định nghĩa mép băng khác nhau (1,55 / 1,515–1,565 / ≤ 1,563).

### 6. Độ khó đổi dù không chỉnh tham số AI

Pha cầu dài hơn; AI giao cao rơi ở 7,22 m (trước khoảng 7,9 m).

## B. Bản thử chưa đạt (chặn tích hợp)

- `drop`, `net`, `block` vào lưới 41–50% trên lưới đo; đánh lệch không ra cầu yếu hay thiếu sâu.
- Chưa có lỗi cụp: smash vào lưới 0,2%, `drive`/`clear`/`lift`/`push`/`jump_smash`/`kill` 0%.
- Ngưỡng rướn bắt cả chạm cao bình thường khi đứng yên (2,0 m, tầm với 1,13 > 1,12).
- Trái tay và cầu sát sàn không có tác động nào.
- `jump_smash` tới người nhận 0,42 → 0,29 s; CPU Hard cú/điểm giảm một nửa.
- `launch()` p99 2 → 6 ms (tối đa 6 lần `solve()`).
- Smash lệch điểm ngắm ngang tới 2,4 cm.
- Bot bài `SMASH DEFENSE` 9/10.
- Mọi hằng số lực smash và sai số chưa hiệu chuẩn.

## C. Chưa kiểm

- Người thật chơi thử bất kỳ bản nào trong B–E.
- Thời gian `launch()` trên WASM: `NOT RUN`.
- Ảnh/video trước/sau.
- Web: `Esc` nhả khoá chuột ở trình duyệt; chơi tiếp bằng phím có thể không khoá lại được chuột cho tới cú bấm đầu.
- Phạt trùng giữa "đang lùi" và "mất trụ" trong trận thật.
