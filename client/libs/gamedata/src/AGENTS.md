# Thư viện `libs/gamedata`

## Làm gì

Kiểu dữ liệu của một khung hình, đi từ `infra` tới `flow`, `game` và `ui`. Chỉ có biến, không có hàm và không có cài
đặt: thư viện này xong ngay khi contract được duyệt.

Ở `libs/` vì ba module ở ba nhánh cùng đọc hơn 120 trường, mỗi khung hình (docs/architecture.md §1, quy tắc 5 và 9).
Nếu mỗi module khai kiểu riêng thì `src/client_app.gd` phải chép từng trường ba lần mỗi khung.

## Contract cung cấp

| Kiểu | Nội dung | Bên đọc |
|---|---|---|
| `Frame` | Ảnh chụp một khung, gồm các phần dưới | flow, game, ui |
| `Update` | Tải nội dung lúc khởi động | flow, ui |
| `Link` | Đăng nhập, chọn server và nhân vật, lỗi, ping | flow, ui |
| `Hero` | Nhân vật: máu, tiền, túi đồ, kỹ năng, thiết lập | game, ui |
| `World` | Người, quái, NPC, đồ rơi (bảng sống, không chép) | game |
| `Events` | Tin một lần, đã lấy khỏi hàng đợi | game, ui |
| `Replies` | Nội dung bảng server vừa trả | game, ui |
| `Watch` | Chế độ khán giả | flow, game, ui |
| `Assets` | Dữ liệu và ảnh trong gói nội dung, một lần | game, ui |

Quy ước về null, tham chiếu và thời gian sống ghi ở đầu `contract/frame.gd`.

## Điều cấm

- Không thêm hàm, không tham chiếu `src/` hay thư viện khác.
- Kiểu chỉ hai module dùng thì không đặt ở đây: mỗi bên khai kiểu riêng, `src/client_app.gd` chuyển đổi.

Test: `scripts/test_module_contracts.gd`. Đổi `contract/` phải qua PR riêng và owner duyệt (§3).
