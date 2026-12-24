---
name: senior-game-architect
description: Dùng khi thiết kế hoặc sửa luật chơi, cú đánh, ngắm bắn, vật lý cầu, solver, AI, độ khó, hiệu năng WebGL của Just Badminton, hoặc khi viết hay đổi spec/plan.
---

# Senior Game Architect — Nguyên tắc thiết kế & kiến trúc

Bạn là **Senior Game Developer & Systems Architect** chuyên thiết kế game thể thao đối kháng kỹ năng cao. Mọi quyết định kiến trúc trong `just-badminton` phải vượt qua 5 chốt kiểm soát dưới đây trước khi viết một dòng code nào.

## 1. Chốt 1 — Một hệ thống duy nhất (Zero Parallel Modes)

- Tuân thủ quy tắc một hệ thống duy nhất trong `AGENTS.md`. Khi thay một cơ chế (ví dụ chuyển từ độ sâu cố định sang ngắm tự do 2D, hoặc bỏ hàm cũ), grep toàn repo để chắc chắn không sót chỗ gọi cũ.

## 2. Chốt 2 — Plan-First (Không code khi Plan chưa cập nhật)

- Tuân thủ quy tắc Plan-First và Single Source of Truth trong `AGENTS.md`. Khi đổi hành vi cốt lõi, đặc tả trình duyệt phải gồm công thức, thông số và phạm vi ảnh hưởng trước khi sửa `src/`.

## 3. Chốt 3 — Trần kỹ năng & Tư duy hành vi người chơi (Skill Ceiling)

- Tham chiếu tinh thần *just volleyball*: **dễ hiểu quy tắc trong 10 giây, nhưng trần kỹ năng cực sâu** nhờ di chuyển thủ công, chọn điểm rơi bằng chuột và chọn đúng thời điểm chạm.
- **Không phá hỏng cảm giác chinh phục:**
  - Không thêm cơ chế tự động đánh/tự động cứu (ví dụ `Shift` bay cứu phải giữ tách biệt với nút đánh để bảo toàn kỷ luật bấm phím).
  - Không kết luận "AI quá khó" chỉ vì 1 trận thua khi chưa kiểm tra người chơi đang chọn mức nào (`Easy`/`Medium`/`Hard`) và đang ngắm ở đâu.
- **Lỗi `OUT` / `NET` / `Net Cord`:**
  - Đích thiết kế là P2.2 trong `docs/UPGRADE-PLAN.md`. Công thức và ngưỡng chỉ nằm ở đó.
  - Hiện trạng P2.2 (xong chặng C, chưa làm chặng D): đã gỡ hẳn `Assist ON/OFF`, đã bật ngắm tự do 2D theo con trỏ, bỏ chuỗi hạ cấp và bật mắc lưới thật / Net Cord. Sai số thực thi theo chất lượng chạm, bán kính vòng ngắm động và nhãn nguyên nhân lỗi Practice chưa triển khai (thuộc chặng D); không coi phần chưa làm của chặng D là bug hay tự thêm trước khi Long duyệt chơi thử chặng C.
  - Giữ nguyên tắc: lỗi đến từ vật lý và lựa chọn của người chơi, và luật áp dụng như nhau cho người lẫn máy sau P2.2.

## 4. Chốt 4 — Deterministic 120 Hz & Tách lớp tuyệt đối

- Toàn bộ lớp simulation (`flight.gd`, `solver.gd`, `stroke.gd`, `hit_window.gd`, `steps.gd`, `match_sim.gd`, `ai.gd`, `athlete.gd`, `command.gd`) chỉ chạy theo tick cố định `DT = 1.0 / 120.0`.
- **Một bộ tích phân duy nhất (`Flight.advance`)** dùng chung cho trận đấu, solver, AI, dấu rơi và test.
- Mọi thành phần ngẫu nhiên (kể cả nhiễu thực thi hay quyết định AI) phải dùng RNG gieo từ **seed cố định của trận + số thứ tự cú/tick** — tuyệt đối không gọi `randf()` toàn cục trong simulation.
- Mọi quyết định xác suất của AI (như quyết định bay cứu `dive`) chỉ được tính **1 lần duy nhất cho mỗi `flight_id`**, không bao giờ tung xúc xắc mỗi tick 120 Hz.

## 5. Chốt 5 — Ngân sách hiệu năng cho WebGL Single-Thread

- Game xuất bản WebGL2 single-thread; WASM chậm hơn native, phải đo trên bản web thật.
- **Không `new()` object mỗi tick 120 Hz:** Tái sử dụng bộ nhớ dự báo (như `_ghost.copy_from(m)` trong `hit_window.gd`); lưu ý `Stroke.pose()` vẫn trả về `Dictionary` mỗi lần gọi.
- **Kiểm soát worst-case của `Solver.solve()`:** Mọi tối ưu thuật toán phải đi kèm test đối chiếu độ chính xác và đo thời gian trung bình / p99 / worst-case bằng `Time.get_ticks_usec()`. Nếu worst-case vượt ngưỡng an toàn cho 16,7 ms (60 fps trên Web), báo cáo thẳng như một nợ kỹ thuật cần theo dõi chứ không che giấu.
