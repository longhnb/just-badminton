# Just Badminton · Review gameplay v2 cho Long và Claude

**Quyết định ngày 23/12/2026 — Giữ v2 để chơi thử. Chưa duyệt đủ kỹ thuật, hoạt ảnh hoặc phát hành web.** Giữ cờ v2, giao diện, sân và nhân vật hiện tại. Long đã chơi và thấy dễ hơn. Mục tiêu vòng tiếp theo là để Long chủ động đánh được cú mình muốn và biết vì sao một pha hụt.

Căn cứ gồm clip chơi 40 giây lúc 16.53.08, ảnh tham chiếu lúc 16.54.29, báo cáo của Claude và mã mẫu của gói Gameplay trước đó. Chưa có mã tích hợp của Claude, CSV của trận hoặc bản web để kiểm chứng độc lập. Các số đo ghi “Claude” do Claude báo cáo. Clip là cửa sổ Godot DEBUG, chưa xác định được chế độ hỗ trợ đang bật.

## 1. Những pha nên xem cùng nhau

| Mốc trong clip | Quan sát | Việc cần làm |
|---|---|---|
| 06,46–07,78 | Người chơi dịch phải ở cuối sân, bật lên, hiện SMASH! và lên 2–8. | Giữ nhịp này làm mẫu. Ghi lại nút, độ cao chân, kiểu cú cuối và khung chạm để xác nhận jump_smash. |
| 10,34 | Hướng dẫn tung cầu rồi đánh, trái giao cao, phải giao ngắn, E giao flick. | Chạy riêng ba kiểu. Kiểm tra lần bấm tung không tự sinh cú đánh. |
| 20,69–21,60 | CPU giao ngắn. Cầu đã xuống gần vạch giao bên trái khi người nhận còn khá sâu. Hiện ACE, 2–10. | Tái tạo pha giao. So sánh đi tới, rướn đúng hướng và đứng yên. Ghi tick sớm nhất và muộn nhất còn đánh được. |
| 34,48–37,23 | Rally từ 10 lên 11. Ở 36,98 hình cầu chồng lên người, X hồng sau chân. Kết thúc 2–11. | Điểm rơi trên sàn và điểm đón trên quỹ đạo là hai vị trí khác nhau. Trong tập luyện, chỉ thêm dấu đón khi có dự báo hợp lệ. Xem lại cả trường hợp không bấm. |

Không thể kết luận Long bấm trễ, game nuốt phím, hay tầm với sai chỉ từ hai pha mất điểm. Nếu thiếu snapshot trận gốc, ghi rõ đang tái tạo tình huống tương tự. Không gắn input dựng lại cho Long.

## 2. Đã có kỹ thuật nào?

Bảng dưới là cách thử theo **mã mẫu**. Với cú đánh, cần tách nút đã bấm, lựa chọn theo tình huống, đường cầu thực sự phóng ra và động tác nhìn thấy. Mỗi hàng có mức bằng chứng riêng.

| Kỹ thuật | Thao tác trong mẫu khi đứng đúng vị trí | Bằng chứng ở v2 |
|---|---|---|
| Clear / phông cao sâu (lob theo cách gọi trong dự án) | Trái, cầu cao, đứng đất ở giữa hoặc cuối sân | HUD ghi deep. Chưa xác minh clear qua log. |
| Lift / nâng cầu | Trái, đón thấp hoặc đỡ đập | Claude báo lift khi đỡ đập. Cần thử cầu thấp thường. |
| Drop / bỏ nhỏ | Phải, cầu thường từ giữa hoặc cuối sân | HUD ghi short. Chưa tách được drop và net. |
| Net / gài lưới | Phải, gần lưới, cầu thường | Chưa xác minh. |
| Block / chặn đập | Phải khi nhận đập, kể cả khi cầu đã chậm | Claude báo đúng block ở các lần trả thành công. |
| Drive / tạt ngang | E, cầu ngang thân, xa lưới | Chưa xác minh. Phân biệt drive chủ động và đập bị đổi sang drive. |
| Smash đứng | E, cầu cao trước vai, còn trụ | Có bộ đếm smash trong trận. Chưa tách riêng đập đứng. |
| Jump smash | Nhảy rồi E hoặc trái khi cầu cao phía trước, đủ góc | Pha 06,90 nhìn đúng ý đồ. Chưa biết lệnh và tên cú thực tế. |
| Half smash / đập giảm lực | Q + E hoặc khi nhảy Q + trái, đủ góc đập | Chưa thấy Q trên HUD hay trong báo cáo. Mẫu còn tự giảm lực khi mất trụ. Phải kiểm tra khả năng chủ động. |
| Kill / vồ | Trái, cầu cao ngay trước lưới | Chưa xác minh. Hướng dẫn deep dễ làm người chơi bất ngờ. |
| Push / đẩy | E, gần lưới, đủ cao | Chưa xác minh. So sánh với vồ tại cùng tọa độ. |
| Giao cao, ngắn, flick | Sau khi tung, lần lượt trái, phải, E | Có hướng dẫn trong clip. Chưa thấy bằng chứng đủ cả ba. |
| Thuận tay, ve, choàng đầu | Tự chọn FH, BH, ATH theo phía cầu, độ cao, thời gian chuẩn bị và thăng bằng | Chưa xác nhận bộ chọn. Claude xác nhận chưa làm hoạt ảnh mới cho ve và choàng đầu. |
| Ve phông, ve cắt | BH + clear hoặc BH + drop có cắt | Cần đồng thời có tư thế, đúng đường cầu và mặt vợt phù hợp. |
| Cắt bỏ nhỏ, vê lưới, chém đập | Q + phải chỉ bật cut cho drop hoặc net trong mẫu | Mẫu có đổi quỹ đạo và hàm xoay hình cầu. Chưa có nhánh chém đập tạo xoáy riêng. Không tính half là slice smash. |
| Rướn | Shift + hướng, sau đó chọn cú trả | Claude có test di chuyển, chưa có hoạt ảnh rướn mới. |

Mẫu có 14 kiểu đường cầu gồm 11 trong pha và 3 giao. Tư thế tay và cắt là thuộc tính đi cùng, không cộng vào 14. Giữ ít nút. Khi tập, nên cho thấy kết quả thực như “Ve phông”, “Vồ”, “Đập → Tạt” thay vì bắt người chơi học thêm phím.

## 3. Đọc kết quả kỹ thuật

- **Tính nhất quán là cải tiến đáng giữ.** Claude ghi nhận v1 cùng thao tác phòng thủ ra block 3, net 3, drop 23, lift 14. Với v2, trong bài được báo cáo, phải chặn và trái nâng. Kiểm tra thêm cú thường sau cú đập để chắc nhãn đập được xóa đúng lượt.
- **Độ dễ phụ thuộc cấu hình.** Nếu cùng 61 mốc, v1 trả 43, v2 thường 35, hỗ trợ 47. Tức giảm 8 hoặc tăng 4 mốc. Đây là phép quét thời điểm bấm, không phải tỷ lệ đỡ của người thật. Ghi cờ hỗ trợ khi bắt đầu trận. Chưa đổi đồng loạt tốc độ 5,8 m/s hoặc cửa sổ bấm.
- **Đường cầu hợp lệ vẫn có thể sai ý người chơi.** Tôi chạy lại grid mẫu bằng Godot 4.8. Cả 1.134 ca đều xuống sàn, nhưng 18 trong 108 yêu cầu smash đổi thành drive. Grid này cố định FH, không bật modifier, không giao và không nhận đập. Claude báo 810 ca trên bộ khác. Cần biết các trục và đếm riêng từng chuyển đổi. Không suy ra v2 thiếu 324 ca hay mắc đúng 18 lỗi.
- **Tầm với 1,18 m chưa được đo theo người cầm vợt.** Trong bài mẫu, 3 m là tọa độ Z ban đầu của chân tính từ lưới. Cầu bắt đầu ở Z = 0,75 m. Đề nghị ghi khoảng cách nút bần đến tâm dây vợt ở tick chạm, kèm khung hình nhìn ngang. Đo cả vùng biên trúng và hụt trước khi chỉnh.
- **Giới hạn kiểm thử.** 280/280 thuộc bộ mẫu, 102/102 là hồi quy v1 khi tắt cờ, 25/25 là bài v2 Claude báo cáo. Bot thắng hoặc thua 33–0 theo cấp độ là tín hiệu cần kiểm tra cân bằng. Một trận 2–11 không đủ để chỉnh AI. Web, hai máy, đôi, các FPS và đổi focus còn mở.

## 4. Yêu cầu gửi Claude cho vòng v2.1

> Giữ v2 sau cờ hiện có. Không viết lại gameplay hoặc đổi tạo hình. Ưu tiên khả năng quan sát input, kiểm tra từng cú trong đường chạy thật và đồng bộ vợt với cầu. Chỉ chỉnh số khi có ca tái hiện. Không tự commit, push hoặc deploy.

### P0 · Phím sáng và phản hồi cú đánh

Yêu cầu mới thay đổi chỉ dẫn cũ “không thêm bảng nút lên sân”. Cho phép duy nhất một cụm bàn phím và chuột nhỏ, nền trong, góc trái dưới. Mặc định bật trong v2 cho Long thử, có tùy chọn ẩn. Giữ bảng gợi ý bên phải ở lần thử đầu. Tránh che chat, lời nhắc giao cầu và sân. Dùng đúng binding hiện tại. Ảnh tham chiếu dùng AZERTY, không chứng minh tính năng thuộc game hay phần mềm quay.

1. Hiện W A S D, Shift, Space, E và hai nút chuột độc lập. Giữ S+D và chuột phải phải sáng cả ba. Nhả D thì S và chuột phải vẫn sáng. Chỉ hiện Q khi có binding thật. Nút đang giữ sáng xanh và có gạch dưới. Tap nhanh để lại màu vàng đến đủ 90 ms kể từ lần nhấn.
2. Phím sáng khi nhận sự kiện cục bộ kể cả khi hụt. Không phát lại input, không đưa lệnh bot hoặc người online vào lớp này. Không để overlay thay đổi thời điểm phát lệnh. Tắt khi nhập chat, pause, rời trận hoặc mất focus. Xóa cả lệnh gameplay còn chờ theo chính sách focus của game.
3. Chỉ ở chế độ tập, cho hiện kết quả khoảng 750 ms sau khi game xác nhận. Ví dụ “Chặn đập”, “Ve cắt”, “Cầu sau người”, “Ngoài tầm”. Nếu chỉ biết hết hạn, ghi “Hết thời gian chờ”. Không gán lý do “bấm muộn” khi thiếu bằng chứng. Không hiện SMASH nếu cú cuối là drive.
4. Tách thông tin hướng dẫn khỏi lịch sử bấm. Khi một nút có nhiều kết quả, ưu tiên dạy bằng tình huống. Thử cùng quả cao sát lưới với trái rồi E để người chơi tự thấy khác biệt giữa vồ và đẩy.

### P0 · Audit mã thật và ghi nhận đường đi của lệnh

- Tạo bảng từng hàng mục 2 gồm vị trí file và hàm, điều kiện, phím, test đi qua input thật, clip, giới hạn. Dùng trạng thái chưa có, có logic, gọi được trong trận, nhìn rõ động tác. Không dùng một cột PASS chung.
- CSV cục bộ liên kết bằng match_id, player_id, flight_id, press_id. Ghi tick nhấn, binding, modifier, assist, accepted hoặc lý do từ chối, tick khóa và chạm, loại cầu đến, wanted, kind, downgrade, hand, cut, tọa độ chân và cầu, khoảng cách vợt và kết quả. Dòng kết thúc pha vẫn phải có nếu không bấm. Các lệnh bị đổi, hủy hoặc hết hạn phải có trạng thái cuối.
- Dùng 24 ca CSV đi kèm để kiểm tra bộ chọn. Sau đó tạo tình huống trong trận, bấm qua adapter thực, đi qua hàng đợi, tới lúc đổi vận tốc và ghi log. Mỗi nhánh cần ít nhất một ca ra đúng kết quả cuối. Bổ sung ca không đủ góc, quá tầm, cầu chạm đất trước lịch, giữ nút, đổi ý, hai người cùng đỡ. Chỉ một lần đổi vận tốc cho một lần chạm. Không để lệnh cũ lọt qua pha sau.
- Với Q, xác minh InputMap, lấy trạng thái ở cạnh nhấn, truyền qua Command đến cú cuối. Đối chiếu hai lần cùng tư thế, cùng mục tiêu, chỉ thay Q. Chặn khi bị đập vẫn ưu tiên. Nếu Q chưa nối, bổ sung và ghi cách dùng. Chém đập nếu làm cần biến thể riêng, có đường cầu và động tác so sánh được với half ở cùng điểm chạm.

### P1 · Hoạt ảnh và nghiệm thu

- Dùng cùng điểm chạm cho mô phỏng và hoạt ảnh. Quay ngang 0,25× và sau lưng 1× cho rướn thấp, ve phông, ve cắt, choàng đầu, chặn, bật đập, đánh hụt. Kiểm tra chân trụ, vai, khuỷu, tâm dây và hướng vợt khi thu tay. Không dịch cầu về phía vợt để che sai số.
- Test overlay bật và tắt trên cùng input ghi sẵn. So khớp tick chạm, loại cú, vận tốc và điểm. Kiểm tra 30/60/120 FPS, chuột phải trong canvas web, alt-tab lúc giữ phím, chat, pause, rematch, hai người chơi. Không để menu chuột phải bật trên sân hoặc làm mất menu ngoài canvas.
- Bàn giao mã v2 và test, cấu hình, CSV, video 1× có phím sáng và 0,25× có tick cùng một pha, danh sách nhánh chưa làm. Để Long kiểm tra ba ý đồ liên tiếp trong tập luyện gồm phông sâu rồi bỏ nhỏ, đỡ cùng cú đập bằng hai nút và vồ thay cho đẩy. Chỉ Long xác nhận cảm giác điều khiển.

## 5. Dùng gói kiểm tra đi kèm

Giải nén JB-Input-Godot4.zip ngoài repo. Từ thư mục vừa giải nén, chạy các lệnh bên dưới. Dòng đầu mở cửa sổ trống để thử phím. Đóng cửa sổ rồi chạy tiếp.

```bash
godot --path JB-Input
godot --headless --path JB-Input --script tests/check.gd
godot --headless --path cases --script check_shots.gd
```

- **JB-Input** là ví dụ độc lập. Tôi chạy được 17/17 kiểm tra trạng thái bằng Godot 4.8 headless. Chưa kiểm chứng phần vẽ trên màn hình, web hoặc trong game. Chỉ lấy InputEcho.gd gắn vào Control Full Rect dưới CanvasLayer trận đấu. Xem demo.tscn để đặt anchor. Không chép project.godot của demo đè lên dự án.
- Trong game đặt listen_directly = false và gọi observe(key, down) từ adapter cục bộ ở cả lúc bấm và nhả. Giá trị chuẩn của mẫu là W, A, S, D, Shift, Space, E, Q, L, R. Mẫu chưa tự đọc remap. Nếu đổi phím, cập nhật cả ánh xạ lẫn nhãn. Gọi set_active(false) khi tạm dừng và set_active(true) khi trở lại. Dùng bottom_offset để tránh chat. Chỉ bật show_modifier sau khi kiểm tra Q. Chỉ bật show_result khi tập và gọi show_outcome(label) từ kết quả.
- **cases** là bản đối chiếu dùng mã mẫu cũ, tuyệt đối không nhập làm đường đánh thứ hai. Tôi chạy 24/24 ca chọn cú và tư thế. Lệnh cuối ghi lại shot-cases.csv. Hệ tọa độ mét, chân X = 0, thuận tay phải, hướng về −Z, thăng bằng 1, ngắm giữa, đánh đơn. safe là trái, soft là phải, attack là E. Các ca giao kiểm tra chọn cú, chưa kiểm tra ô đứng hay luật giao. Cột template_pass chỉ thuộc bộ mẫu. Hãy tạo file kết quả v2 riêng với actual_kind, actual_pose, actual_cut và lý do sai khác.
