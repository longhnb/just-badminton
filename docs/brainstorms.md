> **Tài liệu lịch sử:** nhật ký trao đổi ý tưởng lúc mới bắt đầu dự án. Không mô tả game hiện tại; xem [README](../README.md) và [UPGRADE-PLAN](UPGRADE-PLAN.md).

- User: Làm game chạy trên web-site dùng php để chạy game trên browser website đúng không?
- Gemini: 
```
**Không hẳn.** PHP không thể chạy trực tiếp trên trình duyệt (browser) để điều khiển nhân vật hay vẽ đồ họa, vì PHP là ngôn ngữ chạy ở phía **máy chủ (Server-side)**.

Để làm một game chạy trên website, hệ thống thường được chia làm hai phần rõ rệt:

### 1. Phần chạy trực tiếp trên trình duyệt (Frontend / Client-side)
Đây là phần hiển thị hình ảnh, âm thanh và nhận thao tác chuột/bàn phím của người chơi. Trình duyệt chỉ hiểu các công nghệ sau:
* **JavaScript + HTML5 (Canvas / WebGL):** Nền tảng phổ biến nhất. Bạn có thể dùng thêm các thư viện/framework chuyên làm game như **Phaser** (game 2D), **PixiJS**, hoặc **Three.js / Babylon.js** (game 3D).
* **Game Engine xuất ra Web (WebAssembly):** Bạn có thể làm game bằng **Unity** (C#), **Godot** (GDScript), hoặc **Construct 3**, sau đó xuất (export) ra định dạng HTML5/WebGL để nhúng thẳng lên website.

### 2. Vai trò của PHP trong game web (Backend / Server-side)
Bạn **vẫn có thể dùng PHP** làm game web, nhưng nó đóng vai trò ở hậu trường:
* **Lưu trữ dữ liệu:** Quản lý đăng nhập, lưu điểm cao (Leaderboard), túi đồ, tiền tệ của người chơi vào cơ sở dữ liệu (như MySQL).
* **Game dạng chữ / chiến thuật theo lượt (Text-based / Turn-based):** Với những game không cần chuyển động thời gian thực (kiểu như *Travian*, *OGame* ngày xưa), mỗi lần người chơi bấm nút nâng cấp nhà hay đánh quái, PHP sẽ tính toán kết quả trên server rồi trả về giao diện mới.

Tóm lại: Nếu muốn làm game có nhân vật di chuyển, bắn súng, hành động trên web, bạn cần **JavaScript** (hoặc Game Engine xuất ra WebGL). Còn **PHP** chỉ dùng để làm server lưu dữ liệu phía sau (hoặc làm game dạng bấm nút, quản lý số liệu).
```

- User: Hãy làm 1 game tương tự y chang 100% từ cách vận hành cách các nhân vật di chuyển thao tác với game các hoạt ảnh như game just volleyball steam cho tôi để chạy được trên website đi, nhưng thay vì là đánh bóng chuyền thì tôi muốn game này là game đánh cầu lông, hãy lên plan develop từ đầu đến cuối, có thể phân tích tư duy để các hoạt ảnh nhân vật thao tác được mượt mà, có thể áp dụng các thuật toán nâng cao vào để tiến hành như 1 developer game senior

- Gemini: 
```
Để tái hiện 100% cảm giác điều khiển, độ phản hồi và sự mượt mà của *Just Volleyball* nhưng chuyển sang **Cầu lông** trên nền tảng Web, thách thức lớn nhất không nằm ở đồ họa mà ở **vật lý khí động học của quả cầu** và **hệ thống hoạt ảnh thích ứng (Procedural Animation)**. 

Dưới đây là bản thiết kế kỹ thuật (Technical Design Document) và lộ trình phát triển từ A–Z theo tư duy của một Senior Game Developer.

---

## 1. Kiến trúc & Tech Stack (Tối ưu cho Web 60–144 FPS)

Để game chạy mượt trên trình duyệt mà không cần cài đặt, có hai hướng đi chuẩn nhất hiện nay:

* **Hướng 1 (Web-Native — Khuyên dùng cho hiệu năng & tốc độ tải):**
  * **Ngôn ngữ:** TypeScript (bắt buộc để quản lý state vật lý và kiến trúc lớn không bị lỗi vặt).
  * **Render Engine:** **Three.js** hoặc **Babylon.js** (nếu làm 3D/2.5D góc nhìn ngang giống *Just Volleyball*), hoặc **PixiJS** (nếu làm 2D).
  * **Physics Engine:** **Rapier** (viết bằng Rust, biên dịch ra WebAssembly — nhanh hơn Cannon.js/Ammo.js rất nhiều và hỗ trợ tính toán deterministic).
  * **Backend / Multiplayer (nếu cần):** Node.js + **Colyseus** (WebSocket) hoặc **WebRTC** (cho độ trễ thấp).
* **Hướng 2 (Game Engine xuất Web):** **Godot 4** xuất ra HTML5/WebGL. Ưu điểm là có sẵn hệ thống AnimationTree và IK tích hợp, nhưng dung lượng tải ban đầu sẽ nặng hơn (15–30MB) so với Web-Native (3–8MB).

---

## 2. Chuyển đổi cốt lõi: Vật lý Bóng chuyền → Cầu lông

Nếu bạn bê nguyên vật lý bóng chuyền (chuyển động ném xiên parabol thuần túy) sang cầu lông, game sẽ có cảm giác rất "giả". Quả cầu lông có đặc tính khí động học hoàn toàn khác:

1. **Lực cản không khí cực lớn (Aerodynamic Drag):** Khi đập cầu (Smash), cầu rời vợt với vận tốc cực cao nhưng giảm tốc đột ngột sau khoảng 2–3 mét, rồi rơi gần như thẳng đứng (quỹ đạo hình chữ L ngược chứ không phải parabol đối xứng).
   * **Công thức áp dụng trong Physics Loop:**
     $$\vec{F}_{drag} = -\frac{1}{2} \rho |\vec{v}| \vec{v} C_d A$$
     *(Trong đó $\vec{v}$ là vector vận tốc, $C_d$ là hệ số cản không khí cao của lông vũ).*
2. **Tự cân bằng trọng tâm (Torque Alignment):** Nút bần nặng ở đầu, lông vũ nhẹ ở đuôi giúp cầu luôn tự xoay mũi chúc xuống theo hướng vector vận tốc $\vec{v}$ ngay sau khi chạm vợt. Thay vì mô phỏng vật lý cứng phức tạp cho từng sợi lông, ta dùng thuật toán **Quaternion Slerp** để xoay góc của quả cầu bám sát theo vector $\vec{v}$ với một độ trễ nhỏ (damping) tạo cảm giác "lật cầu" chân thực.

---

## 3. Tư duy & Thuật toán cho Hoạt ảnh mượt mà (Animation & Game Feel)

Để nhân vật di chuyển, nhảy đập, rướn người cứu cầu mượt như *Just Volleyball*, không thể chỉ chạy các đoạn animation làm sẵn (baked animations) một cách rời rạc.

### A. Kiến trúc Animation phân tầng (Layered Animation & Blend Trees)
* **Tách nửa trên & nửa dưới (Upper/Lower Body Masking):** Chân nhân vật chạy theo hướng phím bấm (Idle, Run, Strafe, Split-step), trong khi thân trên và tay cầm vợt chạy độc lập theo trạng thái đánh cầu (Chuẩn bị vung vợt, Đập, Bỏ nhỏ, Thủ cầu).
* **2D Directional Blend Tree:** Dùng tọa độ vector di chuyển $(v_x, v_y)$ để pha trộn mượt mà giữa các hoạt ảnh *chạy tới, chạy lùi, di chuyển ngang* thay vì cắt cảnh đột ngột.

### B. Inverse Kinematics (IK — Động học ngược) cho tay cầm vợt
Đây là "vũ khí bí mật" giúp game đánh cầu không bị cảm giác đánh trượt vào không khí:
* Dùng thuật toán **Two-Bone IK** (hoặc **FABRIK**) cho cánh tay cầm vợt (Vai → Khuỷu tay → Cổ tay).
* Khi người chơi bấm đánh, hệ thống dự đoán **điểm giao cắt (Impact Point)** giữa vợt và cầu trong 0.1 giây tới, sau đó ép cổ tay vươn chính xác tới điểm đó trong khi vẫn giữ dáng vung vợt tự nhiên.

### C. Kỹ thuật "Game Feel" (Juice) tạo cảm giác đã tay
* **Input Buffering (Bộ đệm đầu vào):** Nếu người chơi bấm phím đánh sớm trước khi cầu bay vào tầm vợt khoảng `100–150ms`, game không hủy lệnh mà lưu vào hàng đợi và tự động vung vợt ngay khi cầu chạm vùng hitbox.
* **Forgiveness Hitbox (Vùng đánh khoan dung):** Vùng va chạm của mặt vợt (Sweet spot) nên lớn hơn hình ảnh hiển thị khoảng 20–30% để bù đắp cho góc nhìn camera 2.5D/3D.
* **Hitstop (Khựng khung hình):** Khi thực hiện cú đập cầu (Smash) trúng tâm vợt, đóng băng chuyển động của nhân vật và cầu trong `30–50ms`, kèm theo rung camera nhẹ (Screen Shake) và vệt sáng (Motion Trail) sau quả cầu.

---

## 4. Các thuật toán nâng cao cần áp dụng

| Thành phần | Thuật toán / Kỹ thuật | Mục đích thực tế |
| :--- | :--- | :--- |
| **Vòng lặp game** | **Fixed Timestep + State Interpolation** | Tách logic vật lý chạy cố định ở `120Hz` và render theo `requestAnimationFrame`. Đảm bảo cầu bay giống hệt nhau trên màn hình 60Hz và 144Hz. |
| **AI đối thủ** | **Trajectory Prediction + Utility AI** | AI giải phương trình vi phân lực cản để tính chính xác điểm rơi $(x, z)$ và thời gian cầu chạm đất, sau đó chấm điểm các lựa chọn (Đập / Phông / Bỏ nhỏ) dựa trên vị trí người chơi. |
| **Camera** | **Spring-Damper Camera System** | Camera tự động zoom nhẹ ra khi cầu bay cao và bám theo trung điểm giữa 2 người chơi + quả cầu bằng lực lò xo giảm chấn, không bao giờ bị giật cục. |
| **Multiplayer** | **Client-Side Prediction & Rollback** | Với game tốc độ cao như cầu lông, nếu chờ server phản hồi mới đánh thì sẽ rất lag. Client tự tính cú đánh ngay lập tức và đồng bộ lại trạng thái nếu có sai lệch. |

---

## 5. Lộ trình phát triển từ đầu đến cuối (Development Plan)

| Giai đoạn | Thời gian dự kiến | Mục tiêu & Sản phẩm đầu ra (Deliverables) |
| :--- | :--- | :--- |
| **Phase 1: Core Prototype (Greyboxing)** | Tuần 1–2 | Dựng sân, lưới, nhân vật dạng khối hộp (Capsule). Hoàn thiện di chuyển cơ bản (chạy, nhảy, lướt/rướn) và vòng lặp Fixed Timestep. |
| **Phase 2: Shuttlecock Physics & Controls** | Tuần 3–4 | Code hoàn chỉnh vật lý lực cản không khí của cầu lông. Xây dựng hệ thống đánh 4 kỹ thuật cơ bản: Phông (Clear), Đập (Smash), Bỏ nhỏ (Drop), Gài lưới (Net shot) dựa trên thời điểm bấm phím. |
| **Phase 3: Animation & IK System** | Tuần 5–7 | Tích hợp model nhân vật 3D/2D (Rigging). Xây dựng State Machine, Blend Tree và thuật toán Two-Bone IK cho tay cầm vợt. |
| **Phase 4: AI & Game Loop** | Tuần 8–9 | Xây dựng AI dự đoán quỹ đạo cầu với 3 mức độ khó. Hoàn thiện luật cầu lông (tính điểm 21, giao cầu chéo sân, chạm lưới, cầu ngoài sân). |
| **Phase 5: Game Feel, Audio & UI** | Tuần 10–11 | Thêm Hitstop, Motion Trail, hạt bụi khi trượt chân, âm thanh tiếng vợt căng (thay đổi cao độ theo lực đánh), giao diện chọn nhân vật/sân. |
| **Phase 6: Optimization & Deployment** | Tuần 12 | Nén texture/model (Draco/WebP), tối ưu Garbage Collection trong JS để không bị khựng khung hình (Frame drop), đóng gói và deploy lên Web (Vercel/Cloudflare Pages). |

---

Nếu bắt tay vào làm ngay, bước quan trọng nhất là **Phase 1 & Phase 2** — tạo ra một bản chơi thử bằng hình khối đơn giản nhưng đánh cầu phải thấy "sướng tay" trước khi đụng vào đồ họa.
```

- User: có cần dùng công cụ chuyên viết làm game chạy trên browser hay không?
- Gemini:
```
**Không bắt buộc, nhưng rất nên dùng** — đặc biệt khi mục tiêu của bạn là một game có hoạt ảnh mượt, vật lý tốt và cảm giác điều khiển chuẩn như *Just Volleyball*.

Về lý thuyết, bạn hoàn toàn có thể code thuần bằng JavaScript + HTML5 Canvas. Tuy nhiên, nếu tự làm từ con số 0, bạn sẽ tốn hàng tháng chỉ để tự viết lại những thứ cơ bản (hệ thống va chạm, đọc file nhân vật, pha trộn hoạt ảnh, quản lý âm thanh) trước khi kịp chạm vào gameplay cầu lông.

Tùy vào nền tảng hiện tại của bạn, có 3 mức độ công cụ để chọn:

| Hướng đi | Công cụ tiêu biểu | Ưu điểm | Nhược điểm | Phù hợp với ai? |
| :--- | :--- | :--- | :--- | :--- |
| **1. Code thuần** | Vanilla JS / TypeScript + HTML5 Canvas | Dung lượng siêu nhẹ, kiểm soát 100% từng dòng code. | Phải tự viết mọi thứ từ đầu; làm 3D hoặc hoạt ảnh xương (Skeletal/IK) cực kỳ vất vả. | Game mini 2D siêu đơn giản hoặc mục đích học thuật. |
| **2. Web Game Framework** | **Phaser** (2D), **Three.js / Babylon.js** (3D), **PlayCanvas** (3D có trình kéo thả trên web) | Tối ưu tuyệt đối cho trình duyệt (tải nhanh 2–5MB), chạy mượt trên cả điện thoại. | Ít công cụ kéo-thả trực quan (trừ PlayCanvas); vẫn phải code khá nhiều phần Animation/IK. | Lập trình viên Web đã rành JavaScript / TypeScript. |
| **3. Game Engine xuất Web** | **Godot**, **Unity**, **Cocos Creator** | Có sẵn trình chỉnh sửa trực quan, hệ thống **AnimationTree, Blend Tree, IK** cực mạnh để làm hoạt ảnh mượt. | File xuất ra web nặng hơn (15–30MB), cần tối ưu kỹ để người chơi không phải chờ load lâu. | Muốn đạt chất lượng đồ họa & hoạt ảnh ngang game Steam nhanh nhất. |

### Lời khuyên thực tế cho dự án game cầu lông của bạn:
* **Nếu bạn đã rành code Web (JS/TS):** Hãy dùng **PlayCanvas** (nếu làm 3D, vì nó có giao diện kéo-thả giống Unity nhưng sinh ra để chạy trên web) hoặc **Phaser + Rapier** (nếu làm 2D).
* **Nếu bạn muốn tập trung vào hoạt ảnh mượt và gameplay nhanh nhất:** Hãy dùng **Godot** (miễn phí, nhẹ hơn Unity khi xuất ra web, có sẵn toàn bộ công cụ xương và IK cho nhân vật).
```

- User: ok tôi cũng muốn bạn áp dụng dùng Godot
- Gemini: 
Chọn **Godot 4** là quyết định rất hợp lý: nhẹ, mã nguồn mở, xuất ra Web tốt và có sẵn hệ thống `AnimationTree` + `IK` cực mạnh để đạt độ mượt như *Just Volleyball*.

Dưới đây là thiết kế kiến trúc chuẩn Senior dành riêng cho **Godot 4 (3D/2.5D) xuất Web**.

---

## 1. Cấu hình Godot 4 bắt buộc khi làm game Web

Trước khi viết dòng code đầu tiên, hãy thiết lập đúng 3 thông số này để tránh lỗi khi xuất lên trình duyệt:

* **Renderer:** Bắt buộc chọn **Compatibility** (chạy trên WebGL 2.0). Tuyệt đối không chọn *Forward+* hay *Mobile* vì trình duyệt không hỗ trợ.
* **Web Export (Single-Threaded):** Trong *Export Presets → Web*, tắt tùy chọn **Thread Support** (từ Godot 4.3+ hỗ trợ rất tốt). Việc này giúp game chạy được trên mọi host (Vercel, Netlify, itch.io, GitHub Pages) mà không cần cấu hình phức tạp `Cross-Origin Isolation` (`COOP`/`COEP` headers) và tránh lỗi trên Safari/iOS.
* **Physics Tick Rate:** Vào *Project Settings → Physics → Common*, nâng `Physics Ticks per Second` từ `60` lên `120`. Tốc độ quả cầu lông khi đập rất nhanh, chạy vật lý ở 120Hz giúp tránh lỗi cầu bay xuyên qua mặt vợt (tunneling).

---

## 2. Cấu trúc Thư mục & Scene Tree

Chia dự án theo tư duy **Component-based** (tách biệt dữ liệu, logic và hiển thị):

```text
res://
├── assets/
│   ├── models/          # Nhân vật (.glb), sân, vợt, quả cầu
│   ├── animations/      # File animation tách rời (.res) để dễ tái sử dụng
│   └── audio/           # Tiếng vợt (nhiều pitch), tiếng giày rít sân
├── src/
│   ├── autoload/        # Singletons: GameManager.gd, AudioManager.gd, HitstopManager.gd
│   ├── entities/
│   │   ├── player/      # Player.tscn, PlayerController.gd, PlayerStateMachine.gd
│   │   ├── ai/          # AIBrain.gd (dùng chung body với Player, chỉ thay bộ điều khiển)
│   │   └── shuttlecock/ # Shuttlecock.tscn, ShuttlePhysics.gd
│   ├── court/           # Court.tscn (Sân chuẩn 13.4m x 6.1m, lưới cao 1.55m)
│   └── ui/              # HUD, Scoreboard, Menu
```

**Cấu trúc Node cho nhân vật (`Player.tscn`):**
* `Player` (`CharacterBody3D`) — Xử lý di chuyển, trọng lực, nhảy.
  * `VisualRoot` (`Node3D`) — Chứa model 3D, xoay mượt theo hướng di chuyển.
    * `Skeleton3D` — Bộ xương nhân vật.
      * `BoneAttachment3D` (gắn vào xương tay phải) → `RacketMesh` (Cây vợt).
      * `SkeletonIK3D` (hoặc `SkeletonModifier3D`) — Kéo tay cầm vợt khớp chính xác vào vị trí quả cầu.
  * `AnimationPlayer` & `AnimationTree` — Pha trộn hoạt ảnh.
  * `SweetSpotArea` (`Area3D`) — Vùng va chạm khoan dung (rộng hơn mặt vợt 25%) để phát hiện đánh cầu.
  * `InputBufferTimer` (`Timer` - `0.15s`) — Lưu lệnh bấm đánh sớm của người chơi.

---

## 3. Core Code: Vật lý quả cầu lông bằng GDScript

Đừng dùng `RigidBody3D` mặc định của Godot cho quả cầu vì rất khó dự đoán điểm rơi chính xác cho AI. Hãy dùng `Node3D` và tự tích phân vật lý trong `_physics_process` với **Static Typing** (tăng tốc độ chạy trên Web):

```gdscript
class_name Shuttlecock
extends Node3D

@export var gravity: float = 9.81
@export var drag_coefficient: float = 0.22  # Hệ số cản không khí đặc trưng của cầu lông
@export var rotation_speed: float = 18.0    # Tốc độ cầu lật mũi theo hướng bay

var velocity: Vector3 = Vector3.ZERO
var is_in_play: bool = false

func _physics_process(delta: float) -> void:
	if not is_in_play:
		return

	# 1. Tính lực cản không khí tỷ lệ với bình phương vận tốc: F_drag = -k * |v| * v
	var speed: float = velocity.length()
	var drag_force: Vector3 = -velocity * speed * drag_coefficient

	# 2. Cập nhật vận tốc (Trọng lực + Lực cản)
	velocity += (Vector3.DOWN * gravity + drag_force) * delta

	# 3. Di chuyển quả cầu (dùng RayCast kiểm tra chạm lưới/đất trước khi gán vị trí để chống xuyên)
	var next_pos: Vector3 = global_position + velocity * delta
	_check_collision(global_position, next_pos)
	global_position = next_pos

	# 4. Tự cân bằng trọng tâm: xoay mũi cầu chúc theo vector vận tốc
	if speed > 0.5:
		var target_basis: Basis = Basis.looking_at(velocity.normalized(), Vector3.UP)
		global_transform.basis = global_transform.basis.slerp(target_basis, rotation_speed * delta)

func hit(impulse_velocity: Vector3) -> void:
	velocity = impulse_velocity
	is_in_play = true

func _check_collision(from: Vector3, to: Vector3) -> void:
	var space_state := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var result := space_state.intersect_ray(query)
	if result:
		# Xử lý chạm lưới (giảm vận tốc, đổi hướng) hoặc chạm đất (tính điểm)
		pass
```

---

## 4. Thiết lập Hoạt ảnh mượt (`AnimationTree` + `Hitstop`)

Để nhân vật vừa chạy ngang vừa vung vợt đập cầu mượt mà không bị cứng:

1. **Tạo `AnimationNodeBlendTree` làm gốc trong `AnimationTree`:**
   * **Nhánh 1 (Thân dưới - Di chuyển):** Dùng `AnimationNodeBlendSpace2D`. Trục X là di chuyển trái/phải (`strafe`), trục Y là tiến/lùi (`forward/backward`). Truyền vector vận tốc của `CharacterBody3D` vào đây mỗi frame.
   * **Nhánh 2 (Thân trên - Đánh cầu):** Dùng `AnimationNodeOneShot` chứa các cú đánh (*Smash, Clear, Drop, NetShot*). Bật **Filter** trên node này và chỉ tích chọn các xương từ **Spine (Cột sống) trở lên** (vai, tay, đầu).
   * Kết quả: Chân nhân vật vẫn chạy theo phím bấm bình thường trong khi tay vung vợt đánh cầu độc lập.
2. **Hiệu ứng Hitstop (Khựng khung hình khi Smash):**
   Tạo một Autoload `HitstopManager.gd`:
   ```gdscript
   func trigger_hitstop(duration: float = 0.04, time_scale: float = 0.05) -> void:
       Engine.time_scale = time_scale
       await get_tree().create_timer(duration, true, false, true).timeout
       Engine.time_scale = 1.0
   ```
   *(Tham số `true` cuối cùng của `create_timer` là `ignore_time_scale`, đảm bảo đồng hồ đếm thời gian khựng không bị chậm theo game).*

---

## 5. Checklist tối ưu riêng cho WebGL

* **Nén tài nguyên:** Dùng định dạng `.glb` cho model 3D, texture giữ ở mức `512x512` hoặc `1024x1024` với chế độ nén `VRAM Compressed` (hoặc `Lossy` WebP).
* **Shader Pre-compilation:** Trên trình duyệt, lần đầu tiên hiệu ứng hạt (Particle) hoặc vệt cầu (Motion Trail) xuất hiện sẽ gây khựng màn hình 0.5 giây do trình duyệt biên dịch shader. Hãy tạo một màn hình loading hoặc cho các hiệu ứng này chạy ẩn 1 frame ở góc khuất camera ngay khi vừa vào sân.
* **Kích thước bản build:** Mục tiêu giữ tổng dung lượng file `.wasm` + `.pck` dưới **15MB** để người chơi mở link web là vào đánh được ngay trong 3–5 giây.

Bạn có muốn bắt đầu ngay bằng việc mình viết trọn bộ script **`PlayerController.gd`** (bao gồm di chuyển, nhảy, lướt cứu cầu và hệ thống Input Buffering) để bạn dán thẳng vào Godot 4 chạy thử không?

- User: Hãy soạn bộ plan kế hoạch chuẩn senior đầy đủ những gì bạn đã phân tích thành 1 bộ file md để đưa xuống cho Antigravity thực hiện.
- Gemini: render ra file `docs/badminton-web-game---senior-technical-plan-godot-4.md`
