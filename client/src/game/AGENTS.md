# Module `src/game`

Trạng thái: có contract và hàm tạo.

## Làm gì

Mô phỏng và vẽ cảnh, cử chỉ, tự đánh, và ghép dữ liệu cho các bảng cần luật chơi (túi đồ, cửa hàng, cường hóa...).

## Contract cung cấp

Hàm tạo: `static func make() -> Game`. `Game` là Node, có ba phần:

| Phần | Việc | Tần suất |
|---|---|---|
| `Simulation` | `open`, `change_region`, `step(Frame)` ra ô nền cần, `draw(ảnh)` ra `Scene` | `step`, `draw` mỗi khung |
| `Controls` | Nhận chạm và thao tác; ra hàng đợi `Order` (lệnh gửi server) và `View` (bảng) | hàng đợi lấy mỗi khung, thường rỗng |
| `Loads` | Phiếu tải ra, dữ liệu vào | lấy mỗi khung, thường rỗng |

Không cần port nào. `Surface` là những gì game cần biết về màn hình, gốc chép từ ui. `Surface.calm` là lựa chọn giảm chuyển động.

## Contract dùng

`libs/gamedata`: `Frame`, `Assets`. Module con `camera`: `Camera`; `tutorial`: `Tutorial`.

## Cài đặt

`game_node.gd` dựng và nối các phần, `game_simulation.gd` giữ thứ tự một khung hình, `desk.gd` giữ dữ liệu khung hình và ba
hàng đợi đi ra. Mỗi file `*_desk.gd` nhận một nhóm thao tác và ghép dữ liệu cho bảng của nhóm đó; `field.gd` giữ mô phỏng.

| File | Nhóm |
|---|---|
| `touch_desk.gd` | Chạm, kéo, nút kỹ năng |
| `travel_desk.gd` | Đi lại, tư thế, bản đồ, nhiệm vụ |
| `target_desk.gd` | Mục tiêu, người xung quanh, NPC, gian hàng |
| `skill_desk.gd` | Kỹ năng, tự đánh, thuốc nhanh, thiết lập |
| `bag_desk.gd` | Túi, chi tiết món, ví, kho, mua bán |
| `forge_desk.gd` | Cường hóa, chế tạo, cửa sổ nhập đồ |
| `craft_delivery.gd` | Nhận ra món vừa chế được từ thay đổi của túi |
| `hero_desk.gd` | Bảng Nhân vật, tổ đội, bang, thư |
| `event_desk.gd` | Vỏ sò, vòng quay, cầu nguyện, quà bản đồ |
| `dojo_desk.gd` | Chuỗi tân thủ (KiemTheMobile#517): bảng chọn phái, dòng nhiệm vụ, nghi lễ bái sư |
| `guide_desk.gd` | Hướng dẫn người chơi mới: điền `Sight` cho module con `tutorial`, xin lưu tiến độ |

- Đổi thứ tự trong `game_simulation.gd` là đổi thứ tự lệnh gửi server. Chạy `scripts/test_game_module.gd` trên máy có
  `out/http/v2` để so từng lệnh, từng bảng với `main.gd` trước đợt 3b (`native/baseline.py` tách ra).
- Cảnh nằm dưới lớp của module con `camera/`; chỗ gắn là `place()` trong `game_node.gd`, mức hậu kỳ do `game_simulation.gd`
  đặt mỗi khung.
- Tự đánh khác Unity ở bảy chỗ (KiemTheMobile#402, #409, #543, #546). Thiết Lập Tự Đánh không có chiêu đánh nào dùng được thì đánh luân phiên
  các chiêu đánh trên vòng nút (`Quickbar.attacks`), Unity chỉ dùng nút chính. Buff trong danh sách chỉ dùng khi người chưa
  có buff đó, Unity dùng lại mỗi khi hồi xong. Mọi chiêu cùng hồi thì nút chính chỉ đánh thay lúc đó, Unity giữ tới hết lượt.
  "Không tìm thấy rượu!" báo một lần mỗi lượt bật, Unity báo lại mỗi 5 giây. Chiêu không dùng được trên ngựa thì tự đánh xin xuống
  ngựa khi đã qua 15 giây kể từ lần đổi trước (`Field.RIDE_WAIT`, bằng `TickHorseStateChange` trong `KiemThe/KTGlobal.cs` của server), Unity xin lại mỗi 0,5 giây
  và lần nào cũng bị server từ chối kèm một câu báo. "Không tìm thấy thức ăn!" chỉ báo khi đang tự đánh, một lần mỗi lượt; Unity báo mỗi 5 giây
  dù tự đánh tắt. Có thức ăn thì vẫn tự ăn cả khi tự đánh tắt, như Unity. Hết thuốc chọn sẵn thì mỗi loại báo một lần, kể cả khi tự đánh tắt;
  có lại rồi hết, đổi loại, hoặc bật lượt tự đánh mới thì báo lại. Unity báo mỗi 5 giây.
- Rớt mạng rồi nối lại vào đúng nhân vật, đúng bản đồ và còn sống thì tự đánh chạy tiếp (KiemTheMobile#441): `field.rejoin()`. Unity tắt hẳn mỗi khi
  nạp cảnh. Đổi bản đồ thì vẫn tắt như Unity. Đang đi bán đồ hoặc đang đánh theo nhiệm vụ thì không bật lại.
- `wardrobe.gd` giữ hình trang phục (KiemTheMobile#364). Dáng được hỏi trong 1 giây gần đây là đang vẽ và không bao giờ bị bỏ; cần chỗ thì bỏ
  dáng lâu nhất không dùng. Trần tính theo byte hình: 128 MiB, máy dưới 3,5 GiB RAM và bản web 64 MiB. Mọi dáng đều đang vẽ mà đã chạm trần
  thì không nạp thêm dáng của người khác, người đó hiện thân dựng sẵn tới khi có chỗ; nhân vật của mình không bị chặn. Hỏi hình cho người
  khác thì truyền `other` là true, nếu không dáng đó được giữ khi sang bản đồ như của mình.
- Vòng nút và bảng Thiết Lập Kỹ Năng cùng đọc `field.bar` (KiemTheMobile#480). Chuỗi gửi server ghép từ `field.sent_bar`, không ghép từ `bar`: ngay sau khi
  gán, ô chính trống vẫn gửi -1 như client Unity. "Đặt lại" gửi vòng sáng "1_0" mà 1 là đòn đánh thường, nên ô vòng sáng chỉ nhận chiêu có `IsArua`.
- Hai ô thuốc nhanh có bản riêng trong `skill_desk.gd`: đổi ô chỉ gửi server sau 5 giây, trong lúc đó `Frame` còn bản cũ.

- Kỹ Năng Sống (`crafting.gd`, KiemTheMobile#465, #492) luôn có một món được chọn: `seek()` tìm món nhiệm vụ đang cần, không có thì `arrange()` điền nốt
  các ô còn thiếu theo thứ tự bảng công thức. Không có món thì `choices.reason` nói vì sao, `status.hint` nói còn thiếu gì. Gói nội dung không có bảng
  hàng của NPC, nên `source()` lấy tên tiệm từ mô tả của món. Món nghề chưa đủ cấp chỉ xem được (`locked`), lõi không cho chọn nên `crafting.gd` tự giữ.
- Game đưa cả nghề một lần (`choices.rows`, tới 729 dòng), tìm và lọc là việc của ui. Hình, tên của dòng được nhớ lại trong `forge_desk.listed`.
- Chế theo đợt: `start(số lần)`, 0 là tới khi hết nguyên liệu. Đang chế thì không đổi món; đóng bảng thì làm nốt lần đang chế rồi mới đóng, vì server đã
  trừ nguyên liệu. Server không trả lời thì sau `PATIENCE` giây thôi chờ.
- Server không nói chế ra món nào. `craft_delivery.gd` so số lượng trong túi trước và sau để biết món thật, không thấy thì trả danh sách rỗng, không đoán.
- Server không cho chế cũng trả 50059, nội dung `-1`. `infra` đổi thành `craft_feedback.REFUSED` trong `events.production`, `crafting.gd` dừng Chế tất cả và không
  tính là chế xong (KiemTheMobile#485). Túi đầy thì không gửi yêu cầu, vì server luôn đòi 1 ô trống.

## Quy ước dữ liệu ra

- `View` mở bảng khi có thao tác hoặc server gửi; bảng đang mở (`Surface.panels`) thì gửi lại khi dữ liệu đổi. Không gửi mỗi
  khung hình nếu dữ liệu không đổi.
- Hiệu ứng có `PosType` là `head` nằm trên đầu nhân vật. Nhãn cao chạm tới thì nâng hình lên vừa đủ để đáy hình ở trên
  `Surface.label_heights`, không chạm thì giữ nguyên chỗ (KiemTheMobile#445). Loại hiệu ứng lấy từ gói nội dung, không ghi mã trong code.
- `Scene.state` dùng chung các danh sách với cảnh, chỉ lớp ngoài là bản riêng. Bên đọc không sửa và không giữ sang khung sau.

- Không sửa bảng nào trong `Frame`, kể cả `hero.auto_config`: cần đổi thì giữ bản riêng rồi gửi `Order`.

`guide_desk.gd` đánh dấu chỗ thuộc nhiệm vụ chính vào data của bảng để lời dẫn chỉ tới: `main`, `quest`, `goal`, `wearable`.
Ý nghĩa từng trường ghi ở `src/ui/AGENTS.md`, mục Hướng dẫn người chơi mới.

## Hiệu ứng map (KiemTheMobile#368)

Đã cài: cây che và mờ (`scenery.gd`), cây lay (`stage/props.gd`), nước (`world/water.gd`), khói,
đèn, cánh hoa (`stage/air.gd`).

Vật lay, nước, khói, đèn, cánh hoa viết theo loại, không theo map nào. Map không có gói lớp thì mọi thứ như cũ.

- Mức lấy từ ô "Chất lượng hiệu ứng" trong Thiết Lập (`display[14]`): 0 là tắt, 1 trở lên là bật đủ. Không thêm ô lưu mới, vì server và client
  cũ đều đọc đúng 15 số.
- Vào map mà đang bật thì ra phiếu `Load.Kind.SCENERY`. Có kết quả thì đặt `Wanted.bare`. Chỉ vẽ vật lay, nước, khói, đèn, cánh hoa ở khung có
  `Wanted.bare_shown`: ô nền còn cây mà vẽ thêm vật lay thì thành hai lớp cây, ngược lại thì mất cây.
- Tắt giữa chừng: đặt `bare` về false, vẫn vẽ tới khi `bare_shown` là false, rồi `close()` và bỏ `Prop`. Đổi map hay rời game thì bỏ ngay.
- `game` quyết định tán nào mờ (`Prop.faded`), chỉ theo nhân vật của người chơi, và không mờ khi nhân vật đang ẩn. Vật thuộc `Prop.COVERS`,
  nhân vật đứng sau chân cây, trong bề ngang của hình trừ 15 px mỗi bên, thấp hơn mép trên của hình ít nhất 20 px, và đầu (99 px trên chân)
  cao hơn mức một phần tư chiều cao hình tính từ chân cây.
- Đang được một tán mờ che thì nhân vật mình vẽ rõ, bỏ phần làm mờ của vùng khuất; tàng hình vẫn giữ. Người, quái, NPC khác không đổi.
- `Scene.map_props` cho bản đồ nhỏ: ô nền đã bỏ cây nên bản đồ nhỏ phải vẽ thêm vật, đứng yên.
- Số bay của chính nhân vật (KiemTheMobile#430) do `own_hits.gd` làm, không qua hàng đợi của ktmcore: nhiều quái cùng đánh thì cộng thành một số
  mỗi 300 ms. Server không gửi tin hồi máu, nên lượng hồi suy ra từ máu hiện tại; ngưỡng và lý do ghi ngay trong file. Vòng sáng ở `heal_ring.gd`
  theo tùy chọn ẩn hiệu ứng, số thì không.
  Số nằm giữa, ngay trên nhãn đầu, nhiều số thì xếp dọc: `rows()` chỉ trả độ cao `rise`, `ui/hit_labels.gd` đặt theo đỉnh nhãn. Cỡ, màu và nhịp
  đo từ video mẫu của Owner, đừng chỉnh bằng mắt.
- Trúng đòn thì cảnh rung vài px: `own_hits.jolt()` cộng vào `focus` trong `field.advance()`, chỉ của khung đang vẽ. Khung nhìn dời theo `sway` nên
  không gọi thêm ô map, `check_ground()` trừ lại nên tọa độ chạm không đổi. Thứ gì tính từ chỗ chạm ra tọa độ map cũng phải trừ `sway`.
  Quầng đỏ quanh thân ở `hurt_flush.gd`. Cả hai tắt khi giảm chuyển động (`Surface.calm`, `game_simulation.receive()` gán mỗi khung).
- Vệt đỏ báo đòn của boss (KiemTheMobile#517) ở `strike_warning.gd`: dòng của `World.zones` có `born` (gói 50050 có bán kính). Gói không có
  bán kính vẫn là vùng thường, vẽ hình và tên như cũ.
- Chữ "Né", "Hóa giải", "Miễn dịch" của mình cũng do `own_hits.gd` làm: mỗi loại nhiều nhất một chữ mỗi 300 ms, bay hai bên người, dưới chỗ của số.
  Chữ trên quái và trên người khác vẫn qua hàng đợi của ktmcore. `field.gd` hỏi `owns()` để không hiện hai lần.

## Điều cấm

- Không gọi mạng, không đọc file, không biết `ui` hay `infra`.
- Sau `watch()` không tạo `Order` nào.
- Không mở hộp thoại hệ thống (việc của flow).

Test: `scripts/test_module_contracts.gd`; tiêu chí xong ở `tests/criteria_test.gd`. Đổi `contract/` phải qua PR riêng và
owner duyệt (docs/architecture.md §3).
