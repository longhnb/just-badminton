---
name: gameplay-verification-and-review
description: Dùng khi sửa bug, viết hoặc chạy test, đọc press_log.csv, đo hiệu năng, review diff, hoặc trước khi báo đã xong một việc trong Just Badminton.
---

# Gameplay Verification & Review — Kỷ luật kiểm chứng trung thực

Không có "có vẻ ổn" trong kỹ thuật làm game. Mọi khẳng định về độ đúng, độ mượt, hiệu năng hay cân bằng đều phải có bằng chứng kiểm chứng cụ thể và báo cáo **NO-GO trung thực** cho mọi điểm chưa đạt hoặc chưa kiểm được.

## 1. Quy trình Regression-First

- Khi sửa bất kỳ bug nào (hoặc khi vòng review phát hiện lỗi):
  1. Viết test tái hiện trong `tests/regressions.gd` trước.
  2. Chạy và xác nhận test **FAIL** trên code hiện tại.
  3. Sửa lỗi và xác nhận test **PASS**.
- Khi thêm hàm sao chép state (như `Steps.copy_from`) hoặc chuyển đổi dữ liệu: ưu tiên viết test dùng reflection (`get_script_property_list()`) để khóa chặt mọi field trong tương lai.
- Khi tối ưu thuật toán (như `Solver.solve`): viết test đối chiếu trực tiếp với thuật toán gốc trên hàng trăm/hàng nghìn ca hỗn hợp để chứng minh không đổi kết quả ngoài ngưỡng cho phép.

## 2. Bộ cổng 12 test Headless bắt buộc

```sh
bash tools/gate.sh                    # đủ 12 bộ: bắt buộc sau mỗi bước triển khai và trước khi báo cáo
bash tools/gate.sh regressions sim    # chỉ vài bộ, dùng trong lúc đang sửa
```

- Mỗi bộ có `HOME` riêng, chạy 4 bộ một lúc. PASS chỉ in dòng tổng kết; FAIL in tên bộ, các dòng lỗi và thư mục log. Mã thoát khác 0 nếu có bộ nào hỏng.
- `cases` thoát mã 0 miễn là đọc đủ 24 ca, kể cả khi kết quả lệch. Phải đọc con số `"x/24"` và so với trước khi sửa (mốc hiện tại `14/24`). `PASS` của bộ này không chứng minh gì.
- `paths` và `cases` ghi đè `docs/generated/sample-log.csv` và `shot-cases.csv`; script tự trả lại bản cũ. Muốn cập nhật hai file này thì chạy riêng từng bộ, không qua script.
- Không chạy `tests/audit/run.sh ... focus` khi chưa hỏi người dùng (vì mở cửa sổ thật và chiếm focus).

## 3. Phân tích Telemetry & Cân bằng dựa trên dữ liệu

- Dùng `python3 tools/analyze_press_log.py` để phân tích `press_log.csv` (chỉ tính `actor == "human"`).
- **Cảnh giác dữ liệu nhiễu:** Trước khi đề xuất chỉnh hằng số theo log, luôn kiểm tra xem log đó có phải là phiên chơi thật không (ví dụ kiểm tra phân bố nút bấm và độ đa dạng điểm ngắm). Nếu dữ liệu chỉ là phiên bấm thử 1 nút, nói thẳng **không dùng để chỉnh hằng số**.
- Khi cân bằng tỷ lệ `OUT`/`NET`/Net Cord hay độ khó AI: chạy mô phỏng AI vs AI nhiều trận với **seed cố định** để đo số liệu lặp lại được, đồng thời đối chiếu với bản trước khi sửa.

## 4. Vòng Review độc lập trước khi bàn giao

Trước khi báo cáo hoàn tất một mốc (P0 / P1 / P2), thực hiện một lượt review bằng một agent/subagent có context mới, chỉ đưa diff của các file thuộc mốc đó (`git diff HEAD -- <file>`), nội dung các file chưa được git theo dõi (`??`) thuộc mốc đó, mục tương ứng trong `docs/UPGRADE-PLAN.md` và `AGENTS.md`. Nếu không có subagent thì ghi rõ `"tự review, không độc lập"`. Soi 5 câu hỏi bắt buộc:

1. Có chi tiết nào lệch với `docs/UPGRADE-PLAN.md`, hoặc có tự ý thêm mode/flag/task ngoài plan không?
2. Có còn logic cũ / biến thừa / hàm dư nào chưa xóa sạch không?
3. Có nguy cơ mất determinism, nuốt input trong hitstop, rò rỉ bộ nhớ mỗi tick, hoặc lỗi ở ca biên (`reset_serve`, `pause`, `focus_out`, `net cord`) không?
4. `bash tools/gate.sh` có báo `GATE 12/12 PASS` không, và số `x/24` của `cases` có giảm so với trước khi sửa không?
5. Những điểm nào **chưa kiểm chứng được** (ví dụ chưa đo WebGL thật, chưa nghe âm thanh thật, chưa test tay)?

## 5. Định dạng báo cáo bàn giao

Mọi báo cáo gửi người dùng phải ngắn gọn, thẳng thắn, gồm đúng 4 phần:
1. **Tóm tắt thay đổi** (bảng mục ↔ file).
2. **Kết quả review độc lập** (lỗi đã bắt & sửa, và lỗi/nợ kỹ thuật còn mở — nếu có).
3. **Kết quả 12 bộ test**: dòng `GATE` và số `x/24`, thêm chi tiết cho bộ bị FAIL + số đo/benchmark nếu liên quan.
4. **Checklist test tay 1–2 phút** cho người chơi thật (không bao giờ tự đánh dấu PASS cảm giác chơi thay người dùng).
