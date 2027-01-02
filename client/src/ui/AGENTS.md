# Module `src/ui`

Trạng thái: có contract và hàm tạo. `ui.gd` lắp ráp ba cửa, bọc `view.gd` và các file có sẵn.

## Làm gì

Mọi thứ người chơi thấy trên lớp cảnh: màn khởi động, đăng nhập, HUD, bảng, hộp thoại; và hàng đợi thao tác.

## Contract cung cấp

Hàm tạo: `static func make() -> Ui`. `Ui` là Node, có ba phần:

| Phần | Việc | Tần suất |
|---|---|---|
| `Screen` | `update(Frame)`, `layout`, `draw(Scene)`; `open`, `decorate` | ba hàm đầu mỗi khung |
| `Panels` | Hiện bảng (`PanelView`), hộp thoại, dòng báo, trang tài khoản | theo sự kiện |
| `Actions` | Hàng đợi `Intent`; âm và nhịp rung cần phát; điểm chạm thuộc về đâu; `Surface` | `drain`, `take_sounds`, `take_vibration`, `surface` mỗi khung, `hit` theo chạm |

Không cần port nào.

## Contract dùng

`libs/gamedata`: `Frame`, `Assets`.

## Ghi chú cho người cài đặt

- Bảng có tên trong `PanelView.PANELS` chỉ vẽ theo `PanelView`. Bảng khác (gia tộc, bạn bè, phúc lợi, xếp hạng, chat, hồi
  sinh, câu hỏi của server...) đọc thẳng `Frame` trong `Screen.update()`.
- Ảnh, tên phái, chân dung lấy từ `Assets` đã nhận ở `open()`.
- Thao tác chỉ đổi giao diện không ra `drain()`: `top_function`, `bag_action`, `whisper`, `open_admin`, `token_remove`, xem hồ
  sơ người bên cạnh, và các dòng báo `token_notice`, `voice_notice`, `chat_warning`. Bảng tự gửi thao tác thật khi cần.
- Chạm vào radar ra `open_map`; bấm nút nói chuyện ra `talk_npc`; bấm nhãn gian hàng ra `visit_stall`.
- `Surface.label_heights` (KiemTheMobile#445) cho game biết nhãn trên đầu cao tới đâu. Lấy từ lớp nhãn đang vẽ (`name_plates.gd`, hoặc
  `role_headers.gd` khi dùng nhãn cũ), không tính lại số dòng ở chỗ khác.
- `read_only()` ẩn mọi nút thao tác của Túi đồ, Nhân vật, Kỹ năng.

- `swipe_scroll.gd` mở đường cho cú vuốt bắt đầu trên nút, dùng chung cho mọi vùng cuộn của `view.gd`. Bảng mới không cần
  tự đặt `scroll_deadzone` hay `MOUSE_FILTER_PASS`.
- `button_audio.gd` lo tiếng, rung và hiệu ứng nhấn của mọi nút, và hiệu ứng mở, đóng cửa sổ (KiemTheMobile#300, #416). Bảng mới không cần
  khai báo gì và không tự thêm hiệu ứng co, sáng. Loại nút lấy theo hình nút đang mặc (`PIECES` trong `motion_table.gd`, do `kit.gd` ghi lên nút).
  Hình lạ thì đoán: nút trong nhóm là `tab`, nút bật tắt là `bat`, còn lại là `menu`. Muốn khác thì đặt meta `loai`, `dang` như `hud_dress.gd`.
- Tiếng kêu ngay lúc chạm. Nút đóng, hủy (`muon`) và nút trong danh sách cuộn được thì kêu lúc bấm xong. Cửa sổ đóng theo cú bấm đó thì chỉ
  còn tiếng cửa sổ. Gói chưa có âm thì nút kêu `click`, thứ khác im. Chỉ cú chạm thật mới rung, code tự phát `pressed` thì không kêu, không rung.
- Mọi thời gian, màu, tên tiếng nằm ở `motion_table.gd`. `nut_phan_hoi.gd`, `nut.gdshader`, `muc-loang.gdshader` chép nguyên từ `UI/cong-cu/chuyen-dong`
  và `UI/ThuyMac/asset/chuyen-dong` của repo Sketch, sửa ở đó trước rồi chép lại. Phần riêng của client ở `press_motion.gd` và `ink_bloom.gd`.
  Hai file này dùng lại số vật liệu cố định, không tạo node hay Tween. Vệt mực là món `chuyen-dong/vet_muc`, gói chưa có thì mép loang trơn.
- Cửa sổ đang tan (`ink_bloom.gd`) đã ẩn thật: `visible` là false và không nhận chạm. Chỉ tầng vẽ giữ hình cũ thêm `tan_ms`.
- `ui` chỉ báo tên âm và số mili giây rung, không giữ loa và không gọi thiết bị (KiemTheMobile#416). Âm báo kết quả (ra chiêu, xong nhiệm
  vụ, nhận thưởng) đi theo dữ liệu thật trong `Frame`, không đi theo lúc bấm.
- Rung và giảm chuyển động nhận ở `Ui.feel()`. Đổi ở `settings.gd` thì áp dụng ngay và phát `save_feel`, không chờ nút Lưu. Không ghép vào 15 số của
  `save_settings` (mảng `controls`): chuỗi khác 15 phần làm
  client cũ mất hết thiết lập.
- `kit.gd` là chỗ duy nhất tra hình của bộ Thủy Mặc (KiemTheMobile#315) theo `nhóm/món` và biết lề, font, màu chữ. Bảng muốn dùng
  thì khai danh sách món cần (`ART`) và viết `dress(kit)`: `kit.ready(ART)` là false thì giữ nguyên bảng cũ, không trộn hai kiểu.
  `dress()` chỉ thay hình, font, màu; không đổi chỗ hay cỡ của nút, ô và vùng cuộn. Hộp có khung gỗ và biển tiêu đề dùng
  `kit.dialog()` với `kit.headline()`, thanh cuộn dùng `kit.scrollbar()`. Bảng vẽ thẳng theo điểm hiện dùng `kit.sheet()` làm nền, bảng đo
  theo khung 2230x1080 dùng `kit.backdrop()`. Màu server gửi thì qua `kit.shade()` khi nằm trên giấy, `kit.lift()` khi nằm trên nền mực.
- Bản Đồ và Phúc Lợi dựng từ prefab: hình thay theo tên sprite trong `skins`, chữ trong `inks`. Hình bản đồ, điểm và tên trên bản đồ giữ nguyên.
- Chân dung và icon kỹ năng thay theo từng món, thiếu món nào thì món đó giữ hình cũ. `Kit.install()` ghi chân dung mới vào bảng
  `textures` theo đúng `SpriteName`, nên bảng nào cũng cứ tra `textures` như cũ. Icon kỹ năng và hiệu ứng chỉ lấy qua
  `Kit.skill(textures, ô)`, không tự cắt `skill_icons`. Mỗi icon chỉ giải nén khi có chỗ vẽ.
- Icon trang bị và vật phẩm chỉ lấy qua `Kit.item(textures, ô)`, không tự cắt `items1`, `items2`. Icon mới giữ cạnh dài của icon cũ nên chỗ
  vẽ không phải đổi. Hình được thu nhỏ trước khi giữ, và bộ hình chỉ giữ `SHELF` icon hỏi gần nhất. Món ruột hỏng thì về hình cũ. Đồ rơi
  dưới đất do `game` vẽ bằng ảnh `MapSprite` riêng, không thuộc phần này.
- Biểu cảm chat lấy qua `kit.sticker(số, hình cũ)`: dòng chat hỏi khi vẽ tin có thẻ `<sprite=N>`, bảng chọn hỏi khi mở lần đầu. Số gửi lên
  server là vị trí trong bảng cũ, không đổi theo gói hình.
- Nhãn trên đầu kiểu mới (KiemTheMobile#335) nằm ở `name_plates.gd`, tạo ở màn chờ vào map đầu tiên, giữ qua mọi lần đổi map và
  đăng nhập lại; bản QA có nút trong Thiết Lập để tắt. Màn chờ đợi nhiều nhất `PATIENCE`, quá thì dùng nhãn cũ tới hết lần chạy. `monster_headers.gd`
  và `role_headers.gd` vẫn quyết định ai có nhãn và khi nào; bật thì hai node này ẩn đi chứ không ngừng tính. `nhan_lop.gd` và `hieu_ung.gd`
  chép từ `UI/cong-cu/nhan-ten` của repo Sketch, sửa ở đó trước rồi chép lại. Gói lỗi phần nào cũng bỏ cả bộ.
  Biển bày bán và tên đồ rơi cũng do lớp này vẽ. `stall_labels.gd` vẫn giữ nút (trong suốt), thời gian chờ và việc bấm; `settle()` đặt nút
  đúng vùng vừa vẽ. Dấu nhiệm vụ trên đầu NPC do `quest_marks.gd` vẽ bằng hai huy hiệu của gói nhan-ten; gói thiếu hình thì `game` phát hiệu
  ứng cũ. Hai bên cùng nhìn bộ hình của gói để quyết định, sửa một bên phải sửa cả bên kia.
- Nhịp phóng, quầng sáng, vòng lan và cú nảy của huy hiệu nằm hết trong `quest_marker.gd`; ba chỗ dùng (trên đầu NPC, `radar.gd`, `local_map.gd`)
  chỉ đưa danh sách dấu cho `Marker.paint()`. Vẽ theo từng hình chứ không theo từng NPC để GPU gộp lệnh vẽ. Bản đồ lớn có lớp `badges` riêng
  nên mỗi khung không phải vẽ lại nền; dấu của mình và đường đi cũng vẽ ở lớp đó để nằm trên huy hiệu.
- `kit.image()` trả ngay một hình trong suốt đúng cỡ, hình thật giải nén ở luồng nền rồi thay vào. Đừng đọc điểm ảnh của hình này. Màn
  hiện ngay trong khung hình đó thì gọi `kit.settle()` với các món nó cần.
- Hàm nào chạy ở nhiều luồng cùng lúc (`kit.decode()`) thì mọi giá trị phải khai kiểu và không nhận từ điển của luồng chính. Godot ghi đệm
  phép toán không kiểu ngay trong mã lệnh ở lần chạy đầu, hai luồng gặp nhau ở đó là sập game (signal 11).
- `view.open()` chỉ mặc các màn đăng nhập, bảng khác vào hàng `fitting` và `fit()` làm dần mỗi khung hình. `phase_screens.gd` làm nốt trước khi
  rời màn đăng nhập. Bảng mới thì thêm vào `windows()`.
- Màn chính (KiemTheMobile#315) đổi cùng lúc qua `hud_dress.gd`: `SWAPS` thế các hình vuông cùng vai trò ngay trong bảng `textures`, mảnh nào
  có thanh, khung hay chữ thì tự khai `ART` và viết `dress(kit)`. Thiếu một món thì cả màn giữ hình cũ. Màn này vẽ mỗi khung hình nên tạo
  StyleBox và tra hình một lần trong `dress()`, không tạo trong `_draw()`.
- Các màn trước khi vào game (KiemTheMobile#315): `entry_dress.gd` khai `ART` và đưa bộ hình cho `account` qua `theme`, vì module con không
  được biết `kit.gd`. Đặt `theme` trước khi gọi `decorate()`. Màn chờ bản đồ tự có `ART` và `dress(kit)` trong `loading.gd`.
- Phản hồi của nút kỹ năng và cần điều khiển (KiemTheMobile#409): `skill_slot.gd` và `stick.gd` chỉ có khi màn đã mặc bộ hình mới. Chúng đổi `scale`,
  vị trí và tham số shader chứ không vẽ lại, đứng yên thì lớp sáng ẩn. `actions.gd` báo ngón tay chạm và nhấc cho `skill_bar.press()`, `release()`.
  Game ghi sẵn `short` (thiếu nội lực), `blocked` (sai vũ khí, môn phái) và `quiet` (chiêu không có tiếng riêng) vào từng nút của `state.bar`; ui không tự tính.
- Lớp phủ của nút kỹ năng (KiemTheMobile#416): `o_ky_nang.gd`, `ky-nang.gdshader` chép nguyên từ `UI/` của repo Sketch, sửa ở đó trước rồi
  chép lại. Ô không có hồi chiêu nháy theo từng tin ra chiêu của server ở `skill_bar.strike()`, kể cả tự đánh và xem bot (KiemTheMobile#432). Tiếng ra chiêu chỉ phát ở `skill_bar.accept()`, tức là khi server báo mình đã ra đúng chiêu
  vừa bấm, một lần cho mỗi cú bấm và chỉ với chiêu `quiet`. Tự đánh, giữ nút và xem bot thì im.
- Lớp phủ thanh máu, nội lực góc trái là `thanh_tre.gd`: ruột và số vẽ theo `hien` của nó, nhịp ở `RHYTHM` của `overlay.gd`.
- Giảm chuyển động đi qua một chỗ là `view.calm()`. Mảnh nào tự chuyển động thì khai `calm` và thêm vào đó; mảnh tạo muộn thì lúc tạo
  gán theo `radar.calm` (KiemTheMobile#439).
- Tiếng của kết quả (KiemTheMobile#416) phát theo tin server, không theo cú bấm: ra chiêu, nhận và trả nhiệm vụ ở `screen.hear()`, đủ điều kiện
  trả và phần thưởng ở `ui.result()`. Đang xem bot thì cả hai đều im. Món nhặt kêu một tiếng cho cả đợt (`rewards.began`). Kinh nghiệm, tiền,
  câu báo và tin chat mới thì im.
- Dấu "Hoàn Thành" (KiemTheMobile#440) đóng ở `mini_team.press_seal()`, chỉ khi không cửa sổ nào nằm trên nó. Đang bị che thì chờ tối đa `PATIENCE`,
  quá thì bỏ. Trong lúc chờ và lúc đóng, bảng nhiệm vụ giữ nguyên nhiệm vụ vừa xong. Trả tiếp
  nhiệm vụ nữa thì bảng chuyển ngay sang nhiệm vụ đó, chỉ còn một dấu cho nhiệm vụ trả sau cùng.
- Bố cục màn chính (KiemTheMobile#409) đo theo khung 2230x1080: `minf(view.x/2230, view.y/1080)` là tỉ lệ, góc trái tính từ `margin`, góc phải
  trừ `margin`. Chỗ và cỡ là hằng số ở đầu file của từng cụm. Đổi chỗ nút đánh thì đổi cả `HUB` ở `skill_bar.gd` và `ATTACK` ở `game/pad.gd`.
  `margin` bằng 0 khi lỗ camera nằm giữa cạnh trái, phải (KiemTheMobile#427); mảnh HUD ở giữa mép thì hỏi `camera_hole.gd` để tự lui khỏi lỗ.
  Đỉnh màn ở giữa để trống cho bảng thông báo. `test_interface_kit.gd` kiểm các mảnh không đè nhau ở bốn cỡ màn.
- Cụm nút kỹ năng (KiemTheMobile#509): tâm nút đánh là `HUB` của `skill_bar.gd`, phải trùng `ATTACK` của `game/pad.gd`. Cung trong là bốn ô kỹ năng
  rồi Khinh công (`bottom.jump`, mặt nút ở `jump_face.gd`); cung ngoài là tự đánh, lên ngựa rồi vòng sáng, chỗ trên hai cung hỏi `inner()`, `outer()`.
  Ô 5–7 ở cột sát cạnh phải. Số ô dùng chung mọi nơi: 0–7 kỹ năng, 8 vòng sáng. Ô trống và vòng sáng chưa đặt thì ẩn, không nhận chạm; nút đánh luôn hiện.
  Nút bánh răng (`bottom.setup`) mở bảng gán kỹ năng bằng thao tác `tree` với `action` là `keys`.
  `cut_glyph.gdshader` tách nét vẽ hoặc khung ra khỏi hình nút thoi có sẵn, nên không cần thêm hình vào gói.
- Nút tự đánh là `auto_fight.gd`: chạm bật hoặc tắt theo chế độ chọn gần nhất (nhớ tới khi thoát game), giữ nửa giây mở bảng chọn. Cách nhắm khi tự bấm
  chiêu nằm trong bảng Thiết Lập Tự Đánh, tab Luyện công, gửi bằng thao tác `aim`, không thuộc bộ thiết lập lưu lên server.
- Chữ trong cụm nhân vật góc trái (tên, cấp, ba thanh và số, cả lúc thu gọn) dùng `brush` của `overlay.gd`, là font bút lông `FORMER` (KiemTheMobile#457).
  Chữ khác của màn chính dùng font nội dung.
- Cụm nhân vật thu gọn (KiemTheMobile#429): `view.fold_role()` là chỗ duy nhất đổi trạng thái, trạng thái giữ tới khi thoát game. Chỗ của từng mảnh ở
  hai trạng thái là hai hằng số cạnh nhau (`FACE`, `SMALL`, `MODE`, `SMALL_MODE`...), chỗ của ba thanh hỏi `hud.gauge_box()`. Dải dài theo số
  hiệu ứng; `hud.fold_spot()` là tâm nút. Bảng nhiệm vụ, tổ đội và bảng sự kiện dời lên cùng `LIFT`. Chưa đủ bộ hình mới thì không có nút này.
- Hình có thể chưa có trong gói (ví dụ `hud/nen_vai`, `hud/bang_chat`) không khai trong `ART`. Hỏi `kit.ready([món])` lúc `dress()`, thiếu thì dùng
  hình tạm. Gói mới có món đó thì lần mở client sau tự dùng, không phải build lại.
- Vẽ `StyleBox` của bộ hình khi canvas đang phóng thì gán phép phóng vào `base` của nó trước, vẽ xong trả về `IDENTITY`.
- Thanh máu, nội, thể lực dùng `kit.gauge()` hoặc `kit.filling()`: ruột bị cắt bớt theo mức còn lại, không bóp méo, và đổ kín lòng khung
  tới tận mũi nhọn (KiemTheMobile#425). Khung thanh mới thì đo đường viền lòng của nó rồi thêm vào `HOLLOWS`. Thanh trên đầu nhân vật và quái không cần khai:
  `nhan_lop.gd` tự cắt ruột theo hình khung lúc nạp gói (`duc_ruot()`).
- Thanh máu lúc vừa đổi (KiemTheMobile#430): góc trái là `thanh_tre.gd` phủ lên ruột thanh, ruột và số vẽ theo `hien` của nó; trên đầu mình là
  `life_trail.gd`, đổ màu theo đường viền lòng khung (`life_edge()` của `name_plates.gd`) để không lòi ra hai đầu nhọn (KiemTheMobile#456). Cả hai ẩn khi máu đứng yên, và đặt thẳng ở mức mới khi giảm chuyển động. Nhịp ở `RHYTHM` của `overlay.gd`, đo từ video mẫu của Owner; ngưỡng máu thấp là `LOW` ở `meters.gd`.
  Hoạt ảnh trên đầu vẽ vào tờ do lớp nhãn đưa (`life_sheet()`, `life_sheets.gd`), nên bị nhãn đứng trước che (KiemTheMobile#472). Nhãn mới mỗi tầng
  một tờ, nhãn cũ mỗi thanh đang chạy một tờ. Trong `_draw()` của nhãn cũ phải vẽ vào `canvas`, không gọi thẳng `draw_rect()`, `draw_string()`.
- Mọi câu báo (`view.notice()`) nằm chung một bảng của `notifications.gd` (KiemTheMobile#405): tối đa ba câu, câu trùng liền nhau gộp
  thành `xN`, bảng đầy thì câu mới chờ. `view.uncovered()` khai những chỗ bảng này phải tránh. Cửa sổ khai qua `add_window()` thì có sẵn
  trong đó cả khung, hộp khác thì thêm vào hàm này. Chỗ trống không đủ cao thì bảng hiện lần lượt từng câu.
- Chỗ đặt bảng, theo thứ tự (KiemTheMobile#409): đỉnh màn giữa cụm nhân vật và 7 nút (hẹp thì thu bề rộng, xuống dòng), ngay trên khung chat,
  rồi mới tới chỗ trống giữa các cửa sổ. `own_figure()` là chỗ của nhân vật mình, không bao giờ che. `hud_pieces()` là các mảnh của màn chính:
  thêm mảnh mới gần giữa màn thì thêm vào hàm này. Câu đếm ngược ("hãy chờ N giây") chỉ đổi số trên dòng cũ, câu khác nhau ở số lượng
  thì vẫn là hai câu.
- Tìm chỗ cho bảng phải đi hết các cửa sổ, nên `view.survey()` chỉ chạy khi có câu đang hiện và `signs()` đổi, hoặc mỗi 0,25 giây.
  Cửa sổ hay khung mới không khai qua `add_window()` thì thêm cờ ẩn hiện của nó vào `signs()`.
- Vệt sáng lướt ở Hoạt động, Phúc lợi, Quà nạp đầu (KiemTheMobile#300) là `glint.gd`, chỉ có khi màn đã mặc bộ hình mới. `top_functions.shine()` là chỗ
  duy nhất cho chạy hay dừng: dừng khi cụm ẩn hoặc thu gọn, có cửa sổ mở (`covered`, `view.layout()` khai), app ở nền, hoặc `calm` là true
  (giảm chuyển động). Vệt vẽ ở node con, đừng gắn vào `material` của nút.
- Khung chi tiết (`item_details.gd`) dựng theo `PanelView.CARD`, không dò chữ. `item_card.gd` là một thẻ, `item_sheet.gd` là phần cuộn chia mục,
  `item_skin.gd` giữ tên hình, font, cỡ chữ và kiểu thay thế khi gói thiếu món. Thẻ chỉ có `lines` thì vẽ thành một mục không tiêu đề. Phần chia mục là các node
  `Page` tự vẽ: chữ nằm ở `page.texts` chứ không phải Label, mỗi mục phải đặt đúng `position` và `size` không thì Godot bỏ vẽ khi cuộn. Mép
  dừng cuộn (`stops`) và chiều cao dòng lấy từ nét chữ thật (`skin.ink`), đừng ghi cứng. Hình, khung, nét chữ và nút được dựng trước lúc rảnh
  (`skin.warm`, `item_details.warm`), thêm cỡ chữ mới thì thêm vào `skin.glyphs()`.
- Ánh sáng ở đầu thẻ là `item_shine.gd`, nhịp 5 giây, lúc nghỉ không vẽ. `item_details.shine()` là chỗ duy nhất bật tắt.
- Khung chi tiết kỹ năng do game dựng ở `skill_tree.card()`. Cửa sổ Kỹ Năng hỏi theo `index`, bảng Thiết Lập Kỹ Năng hỏi theo `id` kèm `slot`
  (KiemTheMobile#404); `slot` từ 0 thì khung có thêm nút đặt vào ô đó.
- Bảng mở sau cùng nằm trên cùng, như `CanvasManager` của Unity. Bảng mới phải được `view.gd` báo cho `canvas.gd` bằng
  `add_window()`.
- Chữ thưởng (`gains.gd`) và món vừa nhận (`rewards.gd`) nằm trong lớp màn chính, dưới mọi cửa sổ (KiemTheMobile#371, #412). Unity vẽ cả hai
  trên cùng, đè lên bảng.
- Rìa màn đỏ khi trúng đòn và khi máu thấp là `hurt_edge.gd` (KiemTheMobile#430): phủ lên HUD, nằm dưới cửa sổ, chỉ tạo khi cần lần đầu, ẩn khi
  hết đỏ. Bị đánh dồn dập thì giữ một mức, không nháy theo từng đòn. Ngưỡng máu thấp là `LOW` ở `meters.gd`. Giảm chuyển động thì không đỏ theo đòn, máu thấp thì đỏ đứng yên.
- Chữ thưởng chạy phía trên dòng "Tự động đánh", "Tự tìm đường" (KiemTheMobile#422). `screen.gd` khai chỗ hai dòng này vào `gains.avoid` mỗi khung.
  Hai dòng thưởng cách nhau `LINE`, đổi cỡ chữ thì đổi theo.
- Món vừa nhận bay vào túi không có khung nền, chỉ có hình, tên và số lượng khi hơn một (KiemTheMobile#412). Gói tin không nói món tới từ
  đâu, nên đồ nhặt, đồ mua, thưởng nhiệm vụ và thư đều hiện như nhau.

- Bảng Kỹ Năng Sống (`crafting.gd`, KiemTheMobile#465, #492) đặt theo khung 1640x960 của bản thiết kế rồi thu còn 2/3, sửa chỗ đặt thì dùng số của bản đó.
- Chuỗi tân thủ (KiemTheMobile#517): `dojo.gd` là bảng chọn phái trên khung 2230x1080, `dojo_figure.gd` là nhân vật múa chiêu, `dojo_hud.gd` là nút và câu thoại trên màn chính, `dojo_rite.gd` là nghi lễ bái sư nằm trên cả màn chờ bản đồ.
  Món đang chọn, lý do trống, câu nhắc đều lấy từ game; ô tìm, bộ lọc và số lần chế là của ui. Hình riêng ở gói `che-tao`, thiếu món nào thì lùi về `SPARE`.
  Danh sách (`craft_list.gd`) chỉ dựng những dòng đang thấy. Hiệu ứng khu giữa ở `craft_stage.gd`, theo cờ `calm` của ô Giảm chuyển động.

## Các file bọc

| File | Việc |
|---|---|
| `screen.gd` | Cửa `Screen`: thứ tự việc của một khung |
| `panels.gd` | Cửa `Panels`: mỗi `PanelView` thành lời gọi tới bảng của nó |
| `actions.gd` | Cửa `Actions`: gom hàng đợi của các bảng, bỏ thao tác đã cũ, quy điểm chạm |
| `ui_state.gd` | Phần ba cửa dùng chung: `Frame`, `Assets`, tên bảng và Control của nó, `click_ready` |
| `profile_panel.gd` | Nơi gọi vào bảng Nhân vật; đổi bảng thì sửa file này và dòng `profile` trong `ui_state.gd` |
| `boot_screen.gd`, `phase_screens.gd`, `server_boards.gd` | Màn khởi động; đổi màn theo phase; bảng đọc thẳng `Frame` |
| `dialog_queue.gd`, `input_forms.gd` | Hộp thoại chờ lượt; bảng nộp đồ và mã quà dùng chung một chỗ |

`screen().draw()` xếp chỗ rồi mới trượt thanh nút, nên `layout()` sau nó chỉ xếp lại khi cỡ màn đổi. Chân dung của người
đang xem và tin "đã cộng điểm" chờ tới `draw()`, vì bảng của cùng khung tới sau `update()`.

## Hướng dẫn người chơi mới (KiemTheMobile#437)

- `guide_layer.gd` vẽ `Hero.cue`: lời, vùng sáng, mũi tên, tay trỏ. Lớp này không chặn chạm, chỉ hai nút của khung lời nhận bấm.
- Hình mũi tên và độ tối là hằng `ARROW`, `DIM` ở đầu file. Câu chữ, chân dung, thứ tự bước nằm trong `tutorial.json` của gói `huong-dan`.
- `guide_spots.gd` đổi tên trong `Targets` thành chỗ trên màn. Thêm tên thì thêm ở cả hai nơi; `test_guide_layer.gd` kiểm.
- Vài chỗ do game đánh dấu trong data của bảng, thiếu dấu thì coi như không có: `main` ở thẻ nhiệm vụ, `quest` ở hội thoại,
  `goal` và `wearable` ở ô túi, `goal` (số còn thiếu) ở món của tiệm.
- Bảng có chỗ bấm mà khung lời không được che (tên vẽ trên bản đồ, tab, nút đóng) thì viết `picks()` trả các vùng đó theo điểm của
  màn, cần nhất đứng đầu. `guide_layer.gd` đặt khung lời tránh chúng (KiemTheMobile#465).

## Điều cấm

- Không luật chơi, không gửi lệnh, không đọc file. Mật khẩu chỉ ở trong form, không ghi log.

Test: `scripts/test_module_contracts.gd`; tiêu chí xong ở `tests/criteria_test.gd`; `scripts/test_ui_module.gd` so từng
bảng, từng thao tác và lưới điểm chạm với `main.gd` trước đợt 3b do `native/baseline.py` tách ra (cần `out/http/v2`; `KTM_UI_SHOTS=<folder>` lưu ảnh hai bên). Đổi `contract/` phải qua PR riêng và
owner duyệt (docs/architecture.md §3).
