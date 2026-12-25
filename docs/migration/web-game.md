# Xuất game Web và kiểm tra màn đăng nhập

Dùng Godot 4.7.2 và bộ template cùng phiên bản. Đặt `GODOT` trỏ tới trình biên tập và `GODOT_TPZ` trỏ tới tệp template. Chạy tại thư mục gốc của repo.

```sh
python3 scripts/export_web.py --output out/web-debug
python3 scripts/export_web.py --output out/web-release --release
```

Chọn thư mục đích mới hoặc trống. Script lấy nội dung hiện có của các tệp Git đang theo dõi trong `client/`, tạo preset Web đơn luồng trong thư mục tạm và xuất cảnh chính `main.tscn`. Gói Web giữ địa chỉ tải tài nguyên của ứng dụng. Khi phục vụ riêng, cần cung cấp dịch vụ tài nguyên tương ứng. Bản release tắt quan sát trình duyệt dành cho QA.

## Kiểm tra cục bộ

Dùng môi trường Python có Playwright và Chromium. Có thể đặt `CHROMIUM` trỏ tới trình duyệt đã cài. Chuẩn bị bộ dữ liệu của cùng một lượt build gồm `out/http/v2/` và `out/regions/`. Phần regions cần `music.json` cùng gói nhạc đăng nhập mà mục `login` khai báo.

```sh
python3 scripts/test_web_game.py --assets out/http/v2
```

Bài test tự xuất bản debug tạm, mở Chromium với hồ sơ mới và chuyển các yêu cầu tài nguyên về máy chủ HTTP cục bộ dùng cổng riêng. Test kiểm tra catalog, ảnh tải, ba gói bắt buộc, nhạc và màn đăng nhập. Mỗi tệp chỉ được tải một lần. Test dừng trước khi gửi dữ liệu tài khoản. Thư mục build và hồ sơ trình duyệt tạm được dọn khi kết thúc.

## Đăng nhập bằng dữ liệu giả

Để kiểm tra đến màn chọn nhân vật, cần thêm .NET 8 và nguồn tham chiếu đã ghim dưới `INPUT_ROOT`.

```sh
python3 scripts/test_web_game.py --assets out/http/v2 --sign-in
```

Sau bước tải tài nguyên, Playwright mở SDK và máy chủ game giả lập trên máy cục bộ, sử dụng Gateway C# từ phiên bản đã ghim. Bài test nhập dữ liệu giả trên giao diện game, kiểm tra biểu mẫu, hai lượt gọi SDK và các lệnh 20, 100, 101. Cấu hình chỉ có một máy chủ nên không đi qua danh sách máy chủ. Bài test dừng khi màn chọn nhân vật xuất hiện.

## Từ màn chọn nhân vật vào bản đồ

Cần thêm tài nguyên bản đồ 6 trong bộ dữ liệu `out/regions/` cùng phiên bản. Tùy chọn `--evidence` lưu hai ảnh PNG ở màn chọn nhân vật và trong bản đồ. Đặt thư mục ảnh ngoài phần mã nguồn công khai vì giao diện hiển thị tài nguyên riêng.

```sh
python3 scripts/test_web_game.py --assets out/http/v2 --sign-in --enter-map --evidence out/web-evidence
```

Bài test bấm nút vào game trong Chromium, kiểm tra ba lệnh tiếp theo 104, 105, 106 rồi chờ màn tải đóng. Nhân vật giả ở cấp 10, tọa độ máy chủ (7800, 3400) trên bản đồ 6, có 42 tiền, 45 sinh lực và 60 nội lực. Các chỉ số này lấy từ dữ liệu thử. Bài test chưa mô phỏng người chơi khác, NPC hay chiến đấu.

## Chế độ khán giả: xem bot live (#228)

Trang host đặt các biến sau trên `window` trước khi tải `index.js`:

| Biến | Giá trị |
| --- | --- |
| `window.watchRoute` | URL `ws://` hoặc `wss://` của kênh xem, ví dụ `ws://192.168.1.24:8727/watch/<bot>`. Có biến này thì client vào chế độ khán giả. |
| `window.watchTicket` | Vé xem, chỉ gồm `A-Z a-z 0-9 - . _ ~`, dài tối đa 512 ký tự. Client gửi vé trong subprotocol `["ktm-watch", vé]` và không ghi vé ra log. Có thể để `null`. |
| `window.ktmOrigin` | Không bắt buộc. Origin tải nội dung, dạng `http://` hoặc `https://` mà `endpoint.gd` `parse()` chấp nhận, có thể kèm đường dẫn như `http://host:8798/content/`. |

Trên web, `window.ktmOrigin` hợp lệ được ưu tiên hơn origin đã nhúng lúc xuất bản. Giá trị sai dạng bị bỏ qua và client dùng origin đã nhúng. Khi dịch vụ nội dung không trả CORS, trang host chuyển tiếp nội dung dưới cùng origin với trang rồi đặt `window.ktmOrigin` trỏ tới đường dẫn đó. Catalog và các gói chỉ dùng URL tương đối với origin: `catalog.json`, `<id>.zip`, `loading.png` và `regions/...`.

Mỗi thông điệp WebSocket chứa một hoặc nhiều bản ghi `[u8 loại][u32 LE độ dài][nội dung]` theo `src/viewer/contract/viewer.hpp` của ktmbot. Loại 0 là khung server gửi bot, loại 1 là khung bot gửi lên đã bỏ XOR theo dạng `[u32 độ dài][u16 lệnh][thân]`, loại 2 đánh dấu hết ảnh chụp, loại 3 là kết thúc kèm lý do UTF-8. Client bỏ qua SDK, đăng nhập và chọn nhân vật, dựng nhân vật từ 104 đầu tiên và không gửi byte nào lên kênh xem. Khi bot vào lại game, hub giữ kết nối và gửi một 104 mới sau một khoảng lặng. Client xóa cảnh của phiên cũ, nạp lại nhân vật và tải bản đồ của 104 mới. Khi không có thông điệp quá 3 giây, màn hình hiện nhãn nhỏ "Bot đang vào lại game…" và ẩn nhãn khi có dữ liệu trở lại.

Ảnh chụp trước bản ghi loại 2 có thể dài hàng trăm nghìn khung khi bot đứng yên lâu. Client áp ảnh chụp theo lát tối đa 30 ms mỗi khung hình. Với 166, client chỉ giữ giá trị cuối của mỗi role cho tới khung server kế tiếp. Với khung bot gửi lên, client chỉ giữ vị trí cuối và lệnh đi 107 còn dở. Client không phát hiệu ứng, chữ bay hay chuyển động của quá khứ và chỉ dựng cảnh khi nhận loại 2. Hộp thoại chờ hiện "Đang nạp trạng thái bot… <số khung> khung (<dung lượng>)".

Khi trang mở lúc bot đang chạy (#245), nhân vật chạy tiếp đoạn đường còn lại. Unity nhận vị trí hiện tại và đường còn lại của người khác từ server (`LoadAlreadyData`). Server không gửi gói đó cho chính bot, nên client lấy đường đi từ 107 và chỗ đứng từ 112, gói bot gửi mỗi 800 ms kể cả khi đang đi. Khung đến trong lúc tải bản đồ cũng được áp theo cách này. Client cộng thêm quãng đường ứng với thời gian từ lúc nhận 112 mới nhất tới lúc dựng xong cảnh, theo tốc độ hiện tại của bot. Đường đã hết thì nhân vật đứng ở điểm cuối. Lệnh dừng, server dời chỗ, chết, đổi bản đồ và 104 mới đều bỏ đoạn đường cũ. Kiểm bằng `scripts/test_spectator_running.gd`.

Người xem mở được Túi đồ, Nhân vật (trang bị, chỉ số, tiềm năng, danh hiệu, danh vọng) và Kỹ năng của bot (#237). Các bảng mở tại chỗ từ dữ liệu bot đã nhận, chỉ để xem: không có nút bày bán, sắp xếp, đổi bộ, cộng tiềm năng, đặt danh hiệu, sửa đồ, cộng điểm kỹ năng hay đặt phím tắt; chi tiết món không có nút thao tác. Bảng chỉ số dùng báo cáo 50001 mới nhất server gửi cho bot và không tự mở. Kênh xem của hub giữ các khung trạng thái nhân vật của cả phiên, nên người xem vào sau vẫn thấy đủ.

Bài test headless `scripts/test_spectator.gd` phát lại đoạn trích `scripts/reference/spectator-wire.jsonl` qua WebSocket trên loopback. Bài test trên Chromium cần bản debug và bộ dữ liệu có bản đồ 6 và 35:

```sh
python3 scripts/test_web_spectator.py --assets out/http/v2 --evidence out/web-evidence
```

Cần thêm gói Python `websockets` cho máy chủ xem giả lập. Tùy chọn `--site` dùng lại một bản debug đã xuất.

## Đối chiếu protobuf trong WebAssembly

Trong môi trường kiểm thử Gateway, chạy `python3 scripts/test_web_gateway.py`. Đặt `G` trỏ tới cùng Godot đã dùng để xuất game. Bài test dùng chung preset Web đơn luồng với game và trình kiểm thử bộ nhớ trình duyệt. Trình kiểm thử Gateway chỉ xuất một cảnh nhỏ để giảm thời gian khởi động.

Phần tham chiếu .NET đọc các kiểu dữ liệu và bộ mã hóa từ nguồn đã ghim, tạo chín mẫu giả cho đăng nhập, đăng ký và xác nhận phiên. Bốn mẫu đầu phải trùng với các byte của bài test gốc. Godot trong Chromium giải mã từng mẫu, đối chiếu từng trường rồi mã hóa lại để so từng byte protobuf. Mẫu văn bản dài được so sau khi giải nén. Thời gian 64 bit được truyền qua JavaScript dưới dạng chuỗi để tránh làm tròn. Bài test không đọc thông tin đăng nhập đã lưu của người chơi.

## Dữ liệu tham chiếu từ Windows

Chạy `python3 scripts/test_windows_vectors.py` để kiểm tra riêng bằng Godot Linux. Lệnh `python3 scripts/test_web_gateway.py` chạy cùng bộ kiểm thử trên WebAssembly trong Chromium. Lệnh `python3 scripts/test_client_baseline.py` bao gồm mười ca C# gốc chạy trên .NET 8.

Các bài test đọc mười mẫu tổng hợp cố định từ nguồn đã ghim. Bốn mẫu chuỗi được đối chiếu qua mã băm sau giải mã, kèm kiểm tra từ chối khi ghép nhầm mã băm. Sáu mẫu tài nguyên được kiểm tra cả hai chiều. Các tham số tham chiếu dùng trong bộ nhớ của phiên QA, không đóng gói cùng game. Không dùng hồ sơ người chơi. Chương trình tạo mẫu trên Windows chỉ dành cho thao tác thủ công và không được chạy hay cập nhật mẫu tự động.

### Đối chiếu các bộ kiểm thử C# của Windows

`python3 scripts/test_client_baseline.py` kiểm tra riêng danh sách đủ 4 mẫu chuỗi và 6 mẫu tài nguyên của từng bộ `WindowsCryptoTests.cs`, sau đó chạy đối chiếu bằng Godot Linux. Các tệp kiểm thử Editor và lớp C# được lấy từ commit gốc, chạy bằng .NET 8 với tên assembly phục vụ reflection. Bộ thử cấp đường dẫn dữ liệu tạm qua `Application.dataPath` và dùng lớp định dạng thay thế của bộ tham chiếu. Bước này chưa chạy trực tiếp trong Unity Editor.

Mã định danh tin nhắn thoại dùng MD5 chữ hoa trên byte ASCII. Kiểm thử có cả mốc thời gian thông thường và mốc tổng hợp có ký tự ngoài ASCII. Mã hóa chuỗi cho lệnh quản trị nằm ngoài phạm vi. Không thay đổi lưu trữ hay bảo mật tài khoản.

### Phát lại dữ liệu của ClientOracle

Trên Linux, `python3 scripts/test_windows_vectors.py` còn kiểm tra chiều tạo dữ liệu. `scripts/client_oracle.gd` lấy phần ngẫu nhiên đã ghi từ từng mẫu Windows, mã hóa lại bốn chuỗi tổng hợp và dựng sáu khối tài nguyên từ quy luật sinh byte trong `tests/ClientOracle/Program.cs`. So sánh đủ mười kết quả từng byte và kiểm tra một đầu vào bị thay. Bài thử giữ nguyên tệp tham chiếu và không chạy trình sinh trên Windows. Chỉ Linux nhận chuỗi tổng hợp ở bước này. Bài Web giữ phép so sánh qua mã băm.

### Kiểm tra bảng thao tác giới hạn quyền

`scripts/test_admin_sheet.gd` dùng bộ ghi trong bộ nhớ và tham số tổng hợp. Bài thử kiểm tra cờ quyền, thay đổi vai trò trước khi gửi, chặn trong lúc chuyển bản đồ, mở gói 50000 và đối chiếu nguyên văn UTF-8. Chưa có lượt thử gửi lệnh thật.

Bản cài thông thường không có cấu hình riêng hoặc danh sách nội bộ. Ở môi trường QA có quyền, trình điều khiển đọc `user://legacy-profile.json` khi cấu hình phiên. Tệp cục bộ chỉ chứa tham số tương thích `table`, `salt`, `vector`. Không đưa tệp vào Git, artifact hoặc log. Khi thiếu tệp, giao diện giữ thông báo chưa hỗ trợ. Quyền do máy chủ xác nhận độc lập với tệp cấu hình.
