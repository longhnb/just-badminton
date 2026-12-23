# Just Badminton · Thiết kế điều khiển và mô phỏng cho Godot 4

**Bản thử dành cho Claude và Long · 23/12/2026**

Giữ giao diện, nhân vật, sân, góc nhìn và hiệu ứng đã được duyệt. Mục tiêu của thay đổi đầu tiên là để Long đỡ được ba quả liên tiếp, sau đó chủ động ép bạn mình lùi sân rồi bỏ nhỏ. Nếu người chơi phải dừng để nhớ phím ve cầu, thiết kế đã thất bại.

Đây là thiết kế tích hợp kèm mã GDScript chạy độc lập. Hai video là tài liệu tham chiếu của Just Volleyball. Chưa có mã nguồn hoặc clip gameplay của bản Claude hiện tại để kết luận chính xác lỗi của bản ấy. Các số dưới đây là thông số thử nghiệm của Just Badminton, không phải thông số trích từ mã của game tham chiếu.

## 1. Năm giây quyết định cảm giác chơi

Hãy cho người mới trải qua pha này ngay trong sân đang có.

1. Bạn đứng giữa sân. Đối thủ phông cầu về trái. Bạn lùi chéo bằng A + S, chuột vẫn chỉ góc phải sân bên kia. Bấm trái khi cầu sắp tới. Nếu đủ sớm nhân vật choàng đầu, nếu muộn nhân vật ve phông ngắn hơn. Cả hai tình huống đều dùng một nút.
2. Đối thủ nhảy đập. Bạn đã đoán đúng hướng, bấm phải ngay khi thấy cầu rời vợt. Nhân vật đưa vợt ra trước, không vung ra sau. Nếu cầu đi vào tầm, lực được hãm để chặn ngắn. Nếu bạn đọc sai hướng, vẫn hụt.
3. Đối thủ lao lên và buộc phải nâng cầu. Bạn có thể bấm trái để phông tiếp, phải để bỏ nhỏ, hoặc nhảy rồi bấm trái khi cầu ở trước vai để đập. Hướng vai chuẩn bị giống nhau trong pha đầu. Đối thủ chỉ thấy sự khác biệt khi khuỷu và mặt vợt tăng tốc.
4. Nếu bạn đập hụt, nhân vật vẫn vung, tiếp đất và tốn thời gian về vị trí. Cầu không đổi hướng. Thắng pha này nhờ đọc sân và chọn thời điểm.

### Điều giữ từ hai video

| Mốc theo file Long gửi | Quan sát được | Quyết định cho cầu lông |
|---|---|---|
| [Rank 35, 02:27.5–02:29](https://www.youtube.com/watch?v=JZgoW37CJnU&t=147s) | Nhân vật bật sát lưới, vòng vị trí còn dưới chân. Có chớp tại điểm tranh bóng, quỹ đạo đổi rất nhanh và người chơi trở lại mặt sân. | Tách gốc dưới chân, độ cao bật và điểm chạm. Chỉ sinh hiệu ứng khi hệ thống xác nhận chạm. Cho phép bấm trước khi tới điểm đẹp. |
| [Rank 35, 08:38](https://www.youtube.com/watch?v=JZgoW37CJnU&t=518s) | Nhân vật trên không, thân và vị trí dưới sân tách rõ. | Nhảy tạo thêm góc đập. Không tự tạo cú đập chỉ vì nhân vật đã rời đất. |
| [Ranked 2v2, 01:47–01:48.5](https://www.youtube.com/watch?v=UJKY_C2Y_qU&t=107s) | Từ giữa sân người chơi lao về phía lưới, hạ thấp người và đứng dậy. Đồng đội cũng ở gần. | Dự đoán tầm vợt sau bước rướn, phanh và hồi phục. Hai người cùng bấm vẫn chỉ có một lần đổi vận tốc. |
| [Ranked 2v2, 03:36](https://www.youtube.com/watch?v=UJKY_C2Y_qU&t=216s) | Hai người đứng ở hai độ sâu khác nhau. | Đánh đôi mở ra cơ hội gài lưới và đẩy vào khoảng trống sau người đứng trước. Không hút hai người về cùng một vòng tròn. |

[Trang Steam của đội phát triển](https://store.steampowered.com/app/5037200/just_volleyball/) nêu rõ di chuyển thủ công và ngắm bằng con trỏ. Giữ hai quyền này cho người chơi. Có thể hỗ trợ họ tìm thời điểm vung trong tầm với. Một ảnh chụp hay mốc video không chứng minh được kích cỡ hitbox, độ trễ mạng, lực đánh hoặc thời gian giữ phím.

## 2. Hợp đồng điều khiển

Dùng InputMap hiện tại. Các phím dưới là đề xuất nếu chưa có binding tương đương. Không thêm bảng nút lên sân.

| Thao tác | Ý nghĩa người chơi học | Cách xử lý |
|---|---|---|
| WASD | Tự chạy | W lên lưới, S lùi. Tổ hợp chéo được chuẩn hóa. |
| Chuột | Chọn khoảng trống | Ngang chọn đường thẳng hoặc chéo, dọc điều chỉnh độ sâu trong giới hạn kỹ thuật. Mặc định giữa sân. |
| Trái hoặc J | Đưa cầu sâu, tận dụng cơ hội trên cao | Bình thường phông hoặc nâng. Khi nhảy đúng tư thế thì đập. Cầu nổi trên lưới thì vồ. |
| Phải hoặc K | Làm cầu rơi ngắn | Cuối sân bỏ nhỏ, gần lưới gài, bị đập thì chặn. Có thể đổi từ ý đồ khác sang đây trước khi khóa. |
| Space | Tự bật nhảy | Không tự đánh. Muốn đập, chờ thân người lên cao rồi bấm trái. |
| Shift + hướng | Bay người cứu cầu | Bay khoảng 2,5 m theo hướng bấm, giữ hướng sau khi xuất phát, rồi nằm sàn và đứng dậy. Bấm đánh riêng. Không hướng thì bay về trước. |
| E hoặc nút hông | Tấn công không cần nhảy | Đủ cao đập đứng, ngang thân tạt, ở trước lưới đẩy. |
| Q kèm E hoặc Q kèm trái khi nhảy | Đập giảm lực | Chỉ khi đủ góc đập. Q không tăng tầm với. |
| Q kèm phải | Chém | Cắt bỏ nhỏ hay vê sát lưới. Trước smash ưu tiên chặn. |

**Thứ tự dạy**. Cho thử trái và phải khi đứng, sau đó chạy và ngắm. Chỉ dạy nhảy sau khi đã có pha qua lại. E, Shift và Q là lựa chọn nâng cao. Không bắt buộc bấm đồng thời ba nút để trả một quả bình thường.

- Nhận cạnh nhấn, bỏ key repeat. Nhả không phát sinh cú thứ hai. Nếu muốn giữ thao tác tích lực ở bản hiện tại, đặt nó trong phiên bản đối chứng và không cho hai cơ chế cùng phát lệnh.
- Cửa sổ mặc định 24 tick tức 200 ms. Khi đối thủ vừa đập hoặc vồ và bật hỗ trợ, cho 39 tick tức 325 ms. Chỉ nhận lệnh sau khi đối thủ đã chạm, không cho giữ từ pha trước. Không hồi sinh cầu đã chạm đất.
- Lệnh phải có thể thay trái hoặc E trước khi khóa, giữ nguyên hạn cũ. Chỉ khóa khi còn tối đa 4 tick, khoảng 33 ms. Tại khóa chụp hướng ngắm. Thay hướng chạy sau khóa có thể dẫn tới hụt.
- Nút trái khi nhảy chỉ đập nếu cầu thực sự cao và phía trước. Nếu muốn phông chắc chắn, giữ chân trên sân. Khi giao, trái phát cao, phải phát ngắn, E phát nhanh ra sau. Phục vụ riêng theo trạng thái giao, tuyệt đối không dùng input thứ hai từ mouse-up.
- Với web, chặn menu chuột phải trong canvas đang chơi, bỏ event lặp giữa UI và gameplay. Mất focus thì xóa trạng thái phím và ý đồ chờ. Không chặn menu của toàn website.

## 3. Quy tắc phân loại tại thời điểm chạm

Tất cả dùng mét. X phải, Y lên, Z về cuối sân của mình. Người đối diện xoay 180° quanh Y cả vị trí, vận tốc và hướng ngắm. Đặt h bằng độ cao cầu trừ độ cao chân, f bằng Z chân trừ Z cầu. Gần lưới khi Z cầu ≤ 1,65. Đọc từ trên xuống trong từng nhóm.

| Tình huống | Trái | Phải | E |
|---|---|---|---|
| Bị đập nhanh | Nâng cao thoát ép | Block, chặn ngắn | Dưới 1,05 m chặn, cao hơn tạt phản công hoặc đẩy nếu ở gần lưới |
| Sát lưới, cầu cao hơn 1,84 m, f > 0,04 m | Vồ xuống nếu đủ góc | Gài về trước | Đẩy qua người chắn trước |
| Sát lưới, cầu thấp | Nâng | Gài hoặc vê | Dưới 1,05 m nâng, còn lại đẩy |
| Cao, h ≥ 1,86 m, ở trước người | Phông, hoặc đập khi đang bật và độ cao cầu > 2,30 m | Bỏ nhỏ hoặc chém | Đập đứng hay nhảy đập. Trái tay thuần chuyển tạt |
| Ngang thân | Nâng | Bỏ ngắn | Drive ngang, ưu tiên đường thẳng khi bị ép |
| Thấp hơn 1,05 m | Lift | Cố trả ngắn | Lift |

Bảng mô tả ý đồ. Mã xét thêm điều kiện hình học. Cầu đến nhanh xác định theo nhãn đập từ lần chạm trước hoặc vận tốc tiến tới > 12 m/s đồng thời đi xuống nhanh hơn 1,6 m/s. Chỉ nhãn lần chạm trước mở rộng bộ đệm. Nếu hồ sơ đập không thể qua lưới với góc đi xuống thì thử drive, sau đó lift. Nếu đỡ cực thấp sát lưới, thử lift ngắn lần lượt 73%, 48%, 30% của độ sâu yêu cầu. Ghi lại wanted, kind, downgrade và short_lift. Nếu vẫn không khả thi thì trả hụt, không sửa vị trí quả cầu.

### Tay đánh và cách chân quyết định chất lượng

- Chuẩn hóa phía thuận bằng (X cầu − X chân) nhân +1 cho tay phải hoặc −1 cho tay trái. Từ −0,16 m trở lên dùng thuận tay. Lệch hơn dùng trái tay.
- Nếu cầu lệch về phía trái tay trong đoạn từ −0,63 đến dưới −0,16 m, đủ cao, phía trước ít nhất 2 cm, chuẩn bị ≥ 9 tick và thăng bằng ≥ 0,79 thì choàng đầu. Chạy trễ hoặc đang phanh thì ve. Mốc thời gian tính từ lệnh đánh trong bản thử. Khi có animation chuẩn bị tự động, nên đo từ lúc thân bắt đầu xoay và kiểm tra lại với người chơi.
- Ve phông giảm độ sâu 0,36 m, ve cắt dùng Q + phải trong cùng tư thế trái tay. Không đổi tay cầm vợt giữa hoạt ảnh. Với bóng sát ngực cần kiểm thử riêng ve thủ thân và tránh xuyên vai.
- Chất lượng q đến từ thăng bằng, độ duỗi, vị trí trước thân, thời gian chuẩn bị. Khi vươn hết tầm, phông ngắn hơn và đập có thể hạ xuống nửa lực. Ngắm sát biên khi quá mất trụ có thể ra ngoài. Không gieo xúc xắc để quyết định trúng hay hụt.

## 4. Di chuyển, tiếp xúc và hoạt ảnh

### Chân và thân

Trong steps.gd, dùng vận tốc mục tiêu theo hướng điều khiển và tiến tới mục tiêu bằng gia tốc. Tốc độ tiến tối đa 5,8 m/s, lùi 4,55 m/s. Tăng tốc 42 m/s², phanh 59 m/s², chỉnh trên không 7 m/s². Bật với 4,55 m/s, gia tốc xuống 15 m/s² cho nhân vật. Đây là thông số nhịp chơi, khác với gia tốc 9,81 m/s² của cầu.

| Pha | Logic có trong bộ mã | Việc cần ghép vào rig của Claude |
|---|---|---|
| Đối thủ chạm | Mở split 14 tick, hướng mới có thể thoát ngay | Nhún trước khi đối thủ chạm nếu thấy chuẩn bị, hai mũi giày chạm sàn gần nhịp phát lực. Không khóa phím. |
| Di chuyển | Phân biệt chạy, bước ngang, lùi, phanh | Dưới hai bước dùng chasse, xa hơn dùng bước chéo. Ngực vẫn hướng cầu, hông xoay theo chân. |
| Đảo chiều | Khi vận tốc ngược hướng mới đủ lớn, phanh và giảm thăng bằng | Chân ngoài trụ, hông qua chân rồi đạp ngược. Chỉ khóa bàn chân chống trong thời gian chịu tải. |
| Bay cứu | 48 tick bay (vẫn đánh được), 60 tick nằm (không đánh), 26 tick đứng dậy | Cả người đổ theo hướng bay, hai tay vươn qua đầu, chân kéo theo sau. |
| Nhảy | Có bộ đệm bật 10 tick, tiếp đất hồi 13 tick | Thân nghiêng, vai không cầm vợt dẫn trước. Khi đập xoay vai, khuỷu đi trước đầu vợt, tiếp đất gối chùng và bước về. |

Khóa chân bằng cách lưu vị trí thế giới lúc chân chịu tải. Dùng IK hai đoạn cho hông–gối–cổ chân. Khi đế chân cần đi xa hơn chiều dài chân thì nhả khóa và bắt bước mới. Không kéo dài xương. Đồng bộ chu kỳ bước theo quãng đường đi được, tránh phát hoạt ảnh chạy ở tốc độ cố định. Không đẩy root từ cả animation và bộ điều khiển cùng lúc.

### Chọn điểm chạm thay vì đuổi điểm rơi

Một cú phông có thể rơi sát cuối sân nhưng điểm có thể đập nằm phía trước đó. Dấu rơi chỉ mô tả nơi cầu rơi nếu không ai đánh. Không dùng dấu đó làm đích chạy bắt buộc.

1. Khi có lệnh, sao chép trạng thái chân. Dự báo từng tick chân với hướng hiện tại và cầu với cùng hàm tích phân của trận. Ngừng ngay khi gặp sàn hoặc lưới. Không đọc hướng bấm tương lai.
2. Từng mẫu tính vai sau khi hạ gối và nghiêng thân. Độ nghiêng tối đa 12,5 cm. Khi đang bay cứu, vai tính ở cao 0,45 m, trước chân 0,55 m theo hướng bay; đang nằm sàn thì không đánh được. Giới hạn từ vai đã hiệu chỉnh tới tâm dây là 0,145–1,30 m. Không chạm bên kia lưới. Mẫu quá sau thân bị loại.
3. Chọn mẫu có q cao, gần trước thân khoảng 42 cm và không quá muộn. Phạt mạnh khi cầu dưới 65 cm để tránh chờ cầu xuống sát giày. Với phòng thủ bỏ phạt thiếu thời gian vung dài.
4. Tính lại khi còn xa. Khi khóa, cố định điểm chạm, tick và ý đồ. Ở tick chạm, kiểm tra lại cơ thể thật và khoảng cách tâm dây đến nút bần. Sai số tối đa 11,5 cm ở chế độ dễ, 7,5 cm ở chế độ thường. Một cầu đã đổi hướng dùng id mới.
5. Trường hợp hụt vẫn chạy hoạt ảnh hụt, không phát âm thanh trúng và không sửa vận tốc. Hủy lệnh chờ khi hết pha, kể cả khi cầu chạm đất trước hạn.

**Giới hạn quan trọng**. Bộ mã đang giải một tư thế có thể chạm bằng hình học ở tick đã hẹn. Nó chưa đo vị trí mặt vợt từ bộ xương thực của Claude. Khi ghép, ghi cả tâm dây mô phỏng và tâm dây sau IK. Hàm sweep trong contact.gd đo khoảng cách cực tiểu giữa hai tâm chuyển động trong một tick. Với d là chênh lệch hai tâm ban đầu và u là thay đổi chênh lệch, t = clamp(−d·u / max(u·u, ε), 0, 1). Chỉ công nhận va chạm khi độ dài d + t·u nằm trong bán kính và cùng phía lưới. Nếu dùng nó trong trận, so thứ tự thời gian với lưới và sàn, tích phân phần tick còn lại sau chạm. Không dùng cả hai bộ xử lý để cộng hai xung lực.

### Vợt, bả vai và nhận biết ý đồ

motion.gd trả trọng số hòa trộn, góc thân và điểm mục tiêu. contact.gd giải hai lần giao của các mặt cầu để tìm cổ tay và khuỷu, với tay trên 33,5 cm, cẳng tay 34,5 cm, cán tới tâm dây 62,5 cm. Quy đổi theo rig trước khi dùng. Đặt gốc tại vai thực sau xoay thân. Giữ hướng gập khuỷu liên tục giữa khung hình, tránh đổi dấu khi vợt qua đỉnh đầu.

| Cú | Chuẩn bị và vung | Sau chạm |
|---|---|---|
| Phông, bỏ nhỏ, đập | Dùng chung tư thế giơ khuỷu và tay còn lại định hướng. Đập chạm trước thân, tăng tốc cuối. Bỏ nhỏ giảm tốc cuối. | Phông theo đà dài. Đập vắt qua thân. Bỏ nhỏ thu gọn. |
| Ve và choàng đầu | Ve xoay lưng một phần, nâng khuỷu rồi mở cẳng tay. Choàng đầu nghiêng thân, tay thuận đi qua đầu. | Đưa vai trở lại trước khi chạy đổi hướng. |
| Gài, đẩy, vồ | Cùng tư thế vợt cao ở trước. Gài đỡ nhẹ, đẩy tiến tới, vồ gập xuống khi điểm chạm trên mép lưới. | Không vung xuyên lưới hoặc sang vai đối diện. |
| Chặn và tạt | Cổ tay ở trước thân. Chặn hấp thu, tạt tăng tốc ngắn theo phương ngang. | Vợt trở lại trước ngực ngay để sẵn sàng pha sau. |

Mã mẫu dùng nhịp chuẩn bị 75/135/210 ms và theo đà 120/165/240 ms tùy nhóm. Khi nhận lệnh trễ phải rút ngắn pha chuẩn bị từ tư thế hiện tại. Tuyệt đối không hoãn tick chạm để chờ clip. Động tác cuối phụ thuộc vào chất lượng rig và cần duyệt bằng quay chậm. [BWF, Lesson 17](https://www.badminton.org.au/wp-content/uploads/2022/11/2.-BWF-ST-Lesson-Plans_Inclusivity_ENGLISH.pdf#page=85) là căn cứ cho chuẩn bị chung của đập và phông, cùng chuyển động ngắn khi đỡ.

## 5. Quỹ đạo cầu và ngắm

### Mô hình có thể kiểm tra lại

Mỗi 1/120 giây cập nhật v mới bằng v cũ nhân (1 − 0,16 × độ lớn v cũ × dt) cộng trọng lực nhân dt. Rồi cộng v mới nhân dt vào vị trí. Hệ số 0,16 m⁻¹ là lựa chọn của bản chơi thử. Với mô hình liên tục, tốc độ rơi giới hạn xấp xỉ 7,83 m/s. Lực cản mạnh làm cầu mất vận tốc ngang nhanh rồi dốc xuống. [Cohen và cộng sự, The physics of badminton](https://doi.org/10.1088/1367-2630/17/6/063001) giải thích cơ chế khí động và quá trình đảo đầu.

- Dùng ray từ con trỏ xuống mặt sân đối phương khi chuột thực sự di chuyển. Giữ hướng ngắm khi chỉ camera đổi. Trục X chọn bề ngang, trục dọc chọn độ sâu tương đối trong nhóm cú đánh. Hàm aim_from_ray dùng tọa độ sân đã xoay về phía người chơi. Nếu giao diện đã có dấu đích, đưa tọa độ đích đã giải về đúng dấu đó, không thêm dấu mới. Không lừa người chơi bằng một dấu chính xác khi độ sâu thực tế bị giới hạn.
- Với điểm chạm P và đích T, chiếu bài toán xuống mặt phẳng thẳng đứng đi qua hai điểm. Từ khoảng cách ngang d và quãng tới lưới n, thử độ dốc xuất phát đủ vượt băng. Chia đôi 17 lần tìm tốc độ ngang sao cho độ cao tại d bằng 0. Kiểm tra lại ở n và giới hạn tốc độ. Tối đa 24 độ dốc. Hồ sơ đập buộc độ dốc ban đầu âm. Giá trị rise trong mã là tham số đường tiếp tuyến, không phải độ cao đỉnh.
- Chỉ giải lúc chạm. Sau khi rời dây không sửa vận tốc để bẻ cầu về đích. Không chạy bộ giải cho mọi điểm dự báo mỗi frame. Sàn và lưới dùng thời điểm cắt đoạn có thứ tự. Bản mẫu dùng lưới phẳng cao 1,55 m, bù nút bần 1,3 cm ở băng lưới và tính chạm lưới là kết thúc. Chưa giải chạm mép rồi lăn qua, lưới võng hay độ dày vạch.
- Chém thay đổi góc mặt vợt, giảm độ sâu còn 86%, giới hạn vận tốc còn 85% và thay độ dốc thử. Để hiển thị, hướng nút bần theo vận tốc rồi thêm quay quanh trục bằng orient. Truyền spin có dấu theo chiều cắt và asset. Mã không giả lập đầy đủ luồng khí, mô-men hay độ xoáy của cầu lông vũ. Không thêm đường cong ngang như bóng đá. [Tham khảo nghiên cứu về quay của cầu](https://doi.org/10.5802/crphys.174).

### Số đo từ tests/probe.gd

Mỗi hàng là một kịch bản, không phải hằng số bắt buộc cho mọi vị trí. Thời gian tính từ chạm đến sàn nếu không ai trả, làm tròn theo tick. Cột lưới là cao độ, không phải khoảng hở.

| Cú | Vận tốc đầu m/s | Cao độ ở lưới m | Đỉnh m | Thời gian s |
|---|---:|---:|---:|---:|
| Giao cao | 20,11 | 3,17 | 3,93 | 1,68 |
| Giao ngắn | 10,70 | 1,69 | 1,73 | 1,01 |
| Giao nhanh | 19,42 | 1,99 | 2,20 | 1,18 |
| Phông | 23,12 | 5,40 | 6,00 | 2,04 |
| Nâng | 19,57 | 2,93 | 4,64 | 1,89 |
| Bỏ nhỏ | 9,81 | 1,78 | 2,55 | 1,01 |
| Gài | 4,85 | 1,69 | 1,71 | 1,00 |
| Chặn | 10,23 | 1,73 | 2,05 | 1,12 |
| Đẩy | 8,46 | 1,74 | 1,81 | 0,92 |
| Tạt | 27,66 | 1,72 | 1,72 | 0,88 |
| Vồ | 9,83 | 1,62 | 2,00 | 0,51 |
| Đập đứng | 35,70 | 1,71 | 2,35 | 0,61 |
| Nửa lực | 24,96 | 1,85 | 2,35 | 0,73 |
| Nhảy đập | 43,09 | 1,81 | 2,88 | 0,49 |

Muốn kiểm tra người mới có kịp đỡ, hãy đo thời gian từ lúc họ nhìn thấy đối thủ vung đến lần cuối cầu còn trong tầm vợt. Thời gian rơi xuống sàn luôn là chỉ báo chưa đủ. Không giảm toàn bộ tốc độ trò chơi chỉ vì một ca đỡ đập khó.

## 6. Tích hợp vào Godot và đánh đôi

**Phạm vi bộ mã**. Dự án kiểm thử headless, không có Main Scene. Chạy sh run.sh từ thư mục giải nén với Godot trên PATH, hoặc dùng GODOT=/đường/dẫn/Godot sh run.sh. Để ghép vào dự án đang làm chỉ chép thư mục gameplay vào một namespace riêng, ví dụ res://experiments/shuttle/. Giữ tên tương đối nội bộ. Không ghi đè project.godot, scene, InputMap hay camera hiện có.

| File | Trách nhiệm |
|---|---|
| steps.gd | Trạng thái chân, phanh, bật, bay cứu và bản sao để dự đoán |
| window.gd | Một lệnh đang đợi cho mỗi người, tìm và xác nhận điểm chạm |
| stroke.gd | Tay, ý đồ, loại cú, chất lượng, đích và phương án khi thiếu góc |
| flight.gd | Tích phân, cắt lưới/sàn, giải vận tốc |
| contact.gd và motion.gd | IK hai đoạn, kiểm tra quét, tư thế, quay cầu, đổi con trỏ thành hướng |
| court.gd | Một chủ thể quản lý lượt cầu, giao chéo, phân xử hai người cùng chạm, điểm kết thúc pha |

### Thứ tự cập nhật bắt buộc của mô hình thử

1. Cố định 120 Hz, có thể dùng bộ tích lũy trong module nếu dự án đang chạy vật lý ở tần số khác. Không chạy flight theo FPS hiển thị. Khởi tạo mỗi người một Steps và Window, mỗi sân một Court. Dùng chung cờ doubles. Mỗi đội quy ước side = +1 hoặc −1. Thời gian t là số tick nguyên tăng dần.
2. Chỉ khi giao, lấy parity = +1 nếu điểm bên giao chẵn, −1 nếu lẻ, tính theo góc nhìn bên giao. Chọn điểm chạm thực trước người ở đúng bên và dưới 1,15 m theo luật thử. Gọi Stroke.launch với pose gồm point và q, truyền service_side = parity, rồi Court.start(side, parity, origin, shot). Kiểm tra chân, thứ tự người giao, người nhận và bảng điểm ở lớp luật hiện có. Court chỉ trả bên thắng pha, không quản lý cả set.
3. Sau mỗi lần giao hoặc commit thành công, gọi steps.opponent_contact() và window.incoming(court.id, is_attack) đúng một lần cho từng người đủ điều kiện bên nhận. is_attack đúng khi last là smash, jump_smash, half hoặc kill. Trong giao đôi chỉ kích hoạt người nhận chéo hợp lệ. Không cho đồng đội của bên vừa đánh nhận lại. Nếu tạo Court mới cần Window mới hoặc số id tăng liên tục.
4. Ở mỗi tick, đọc input đã xếp hàng theo thứ tự. steps.tick(stick, jump_edge, dive_edge) một lần cho mỗi người. Chỉ bên nhận gọi window.press(t, court.id, cmd, q_held) khi có cạnh nhấn. Sau đó gọi window.tick(t, court.id, steps, stick, Court.localize(court.p, side), Court.localize(court.v, side), aim). Không truyền vận tốc chuột vào stick.
5. Với prepare và locked, đưa pose dự kiến cho animation và dùng at để khớp thời gian. Với hit, thêm uid dạng số nguyên không âm và side, gom kết quả tất cả người chơi rồi gọi court.commit(events) đúng một lần. Nếu cùng tick, ưu tiên q lớn rồi uid nhỏ. Chỉ người thắng mới phát hiệu ứng. Nếu đã kết thúc pha, xóa hàng chờ. Không chạy đồng thời bộ đánh cũ.
6. Gọi court.step() đúng một lần sau khi phân xử. Nếu trả winner thì chuyển đến lớp tính điểm hiện tại. Khi render, nội suy snapshot, không nội suy ngược vào state. Xem tests/rally.gd để có chuỗi gọi chạy được.
7. Với web online, máy chủ tự tính các bước trên từ input, không nhận pose, q hay vận tốc từ client. Client được dự đoán nhún chân, vung vợt và hướng ngắm. Gắn input_seq, tick, flight_id, player_id. Chống trùng theo player_id và input_seq, bác id cũ. Đối soát bằng snapshot máy chủ. Không cho rewind vượt một lần chạm đã xác nhận. Chưa có transport hoặc rollback trong gói. Trước khi thêm bù trễ hãy đo RTT, jitter và chênh thời điểm hiển thị giữa hai máy.

### Phản hồi và giới hạn hiệu năng

- Chạm thật mới chơi âm thanh và hiệu ứng hiện có. Chặn nghe gọn, đập có tiếng bật mạnh, hụt chỉ có tiếng gió. Nếu cần nhấn lực thì giữ pose tay cục bộ một đến hai frame. Không dừng đồng hồ vật lý hay camera của cả phòng.
- Trong bản dùng thực tế nên tái sử dụng bộ nhớ dự báo thay cho tạo bản sao mỗi tick, đo chi phí chia đôi và tổng frame time trên Web trước khi tối ưu. Vòng lặp tệ nhất 24 độ dốc × 17 lần chia đôi × tối đa 420 bước cho mỗi nghiệm, chưa kể nhánh dự phòng. Có thể dùng bảng nghiệm làm giá trị khởi tạo và kiểm tra lại bằng mô phỏng chung. Không suy ra FPS web từ test headless.
- Bản thử dùng nhiều Dictionary để dễ quan sát. Khi hợp nhất, dùng kiểu dữ liệu cụ thể theo quy ước của repo. Nếu trò chơi đang dùng hệ tọa độ hoặc tỷ lệ khác, viết bộ đổi ở biên thay vì sửa lẻ tẻ các ngưỡng.

## 7. Kết quả thực chạy và tiêu chí duyệt

Kết quả Godot 4.8 stable trong verification.txt. Các kiểm tra lặp theo mẫu, không phải 280 kịch bản người dùng độc lập.

| Phép thử | Kết quả trên mô hình |
|---|---|
| check.gd | 280 lần kiểm tra, 0 thất bại. Có đổi ý trước khóa, hụt, tay trái/phải, IK, gương sân, bật và rơi, phòng thủ. |
| Đỡ nhảy đập | Cầu từ (0, 2,88, 4) về giữa sân sâu 4,5 m. Người nhận ở (0,25, 0, 3,45) theo trục cục bộ. Thử từng tick 0–60. Cửa sổ thường thành công từ tick 9–47, hỗ trợ từ 0–47. Hỗ trợ thêm 75 ms đầu, không thêm thời gian sau tick 47. Lệch ngang 2,55 m bấm ở tick 25 thì hụt. |
| footwork.gd | Cầu khởi đầu cao 1,01 m, cách lưới 0,75 m. Xuất phát cách lưới 3 m, chạy tới hụt, rướn chạm tick 12 ở cao độ 0,573 m. Từ 3,4 m rướn cũng hụt. |
| grid.gd | 6 độ sâu × 3 vị trí ngang × 7 độ cao × 3 ý đồ × 3 hướng = 1.134 trường hợp tổng hợp ở q = 0,95. Tất cả tới sàn, sai lệch tối đa so với **đích đã giải** dưới 0,12 mm. Có 18 đập chuyển tạt. Thử nghiệm này bỏ qua khâu chạy và tầm với. Sai số nhỏ vì dùng cùng mô hình để giải và kiểm tra, không thể hiện độ chính xác vật lý ngoài đời. |
| rally.gd | Giao cao, trả bỏ nhỏ ở tick 170. Hai yêu cầu đồng hạng, uid 6 thắng uid 8. Nộp lại bị bác. Cầu chạm sân và chỉ ghi nhận một bên thắng. Đây là kiểm tra phân xử, không phải hai máy thật. |

### Bài kiểm tra quyết định có thay gameplay cũ hay chưa

Giữ nguyên camera, HUD, sân và seed phát cầu giữa các lượt. Trước hết cho Long chơi A và B xen kẽ. Sau đó mời tối thiểu 5 người mới, đảo thứ tự A/B giữa các người để hạn chế lợi thế do đã học. Các ngưỡng sau là đề xuất thử nghiệm, chưa phải kết quả.

| Bài | Cách làm | Ngưỡng nên duyệt |
|---|---|---|
| Làm quen | 10 quả phông dễ luân phiên trái phải sau một phút học | Ít nhất 8/10 qua lưới, không cần E hay Q |
| Đọc hướng | Chạy sang phải, đánh chéo sang trái rồi đảo bên | Ít nhất 8/10 đúng nửa sân dự định. Camera di chuyển khi đứng yên chuột không làm trôi đích |
| Chặn đập | 10 quả vào thân và 10 quả xa ngoài tầm, xen kẽ | Chặn ≥ 6/10 quả trong tầm, không cứu được quả chắc chắn ngoài tầm khi đứng yên |
| Điều cầu | Từ một đường vào giống nhau đánh phông, bỏ, đập | Đích phông sâu > 5 m, bỏ < 2,2 m ở tình huống mẫu, đập xuống nhanh hơn phông. Quay chậm thấy ba pha đầu tương tự |
| Pha tự do | Hai người tự chơi 5 phút mỗi bản | Đếm số chạm hợp lệ liên tục, số lần hụt không hiểu lý do và ý đồ bị đổi sai. Hỏi trực tiếp bản nào muốn đấu tiếp, không lấy độ dài rally thay cho ý muốn chơi lại |
| Hồi quy | Góc nhìn hai bên, 1v1 và 2v2, chuột phải, alt-tab, 30/60/120 FPS, mạng giả lập | Không chạm hai lần, không lật hướng, không tự đánh khi lấy lại focus. Cùng input theo tick phải có cùng thứ tự sự kiện |

Ghi mỗi lần bấm ở dạng CSV. Các trường cần có gồm match_id, flight_id, player, press_tick, lock_tick, contact_tick, cmd, wanted, kind, hand, q, reach_error, aim, landing, miss_reason, frame_ms, RTT. Chỉ đo hiệu quả hỗ trợ trên các quả thực sự có ít nhất một mẫu trong tầm. Tách hụt do bấm sớm, muộn, đứng sai, cầu đã chết, tư thế xấu, kế hoạch bị đổi và lệnh stale. Không gửi dữ liệu thử nghiệm lên dịch vụ bên ngoài.

## 8. Lệnh giao cho Claude

> Đọc tài liệu này và chạy sh run.sh trong thư mục giải nén trước khi sửa repo. Giữ nguyên UX/UI, art, nhân vật, sân, camera và HUD đã được Long duyệt. Không thay toàn dự án bằng bộ kiểm thử. Đầu tiên tìm đường đi từ mouse-down đến lần đổi vận tốc trong code thật, ghi lại một pha hụt và một pha đỡ bằng log theo tick. Chỉ kết luận nguyên nhân khi có bằng chứng.
>
> Tạo feature flag gameplay_v2. Bật cờ thì dùng một pipeline duy nhất. Thứ tự triển khai là tách di chuyển và ngắm, lệnh một lần trên cạnh nhấn, dự báo chân và cửa sổ chạm, trả smash bằng phải, phông và bỏ nhỏ, sau đó mới ghép IK và các biến thể nâng cao. Hoàn thành trước bài xuất phát 3 m rướn cứu và bài đỡ đập 61 thời điểm. Nếu không đạt, sửa lớp quyết định và mô phỏng trước khi thêm hiệu ứng.
>
> Ghép thuật toán vào hệ tọa độ hiện tại. Dùng rig thật để đo sai số tâm dây ở khung chạm. Quay cùng một đường cầu ở tốc độ 1× và 0,25× cho phông, bỏ, nhảy đập, chặn, ve và rướn hụt. Có một clip chơi tự do bằng người thật, không chỉ replay. So sánh trước/sau bằng CSV và kèm cách bật lại bản cũ. Báo riêng các mục chưa chạy trên web, hai máy, đánh đôi và rig. Không tự ghi PASS cho cảm giác điều khiển khi Long chưa thử.
