# Khác biệt hành vi giữa Godot và Unity

Unity tại `67914e664ec805c9083f71f6ee1431f7478e4325` là mốc đối chiếu. Bảng này ghi các thay đổi có chủ đích mà người chơi có thể nhận thấy. Các lỗi Godot đã sửa để trở về hành vi Unity, thay đổi giao diện thuần túy và phần chưa port được theo dõi riêng trong [bảng tiến độ](coverage.tsv).

**Cách đọc bằng chứng**. Các kết luận về Unity dưới đây dựa trên mã C# tại mốc đã ghim. Chưa tái hiện các tình huống này trên bản Unity đang chạy. Test hồi quy kiểm tra hành vi Godot bằng dữ liệu mô phỏng. Chỉ trường hợp 01 đã được chủ dự án xác nhận riêng.

| Mã và tình huống | Hành vi trong mã Unity | Godot và lợi ích cho người chơi | Kiểm chứng |
|---|---|---|---|
| 01 · Chạm chân dung đối thủ A | `UINearbyEnemyPlayer.cs:114–115` gán dữ liệu trước hàm xử lý chạm. `UINearbyEnemyPlayer_PlayerInfo.cs:52` sao chép hàm cũ sang chân dung. Lần đầu có thể không phản hồi, khi sắp xếp lại có thể chọn người cũ. | [Ghi ID lúc nhấn](../../client/ui/nearby.gd). Nếu A đổi ô với B, thả tay vẫn chọn A. Nếu A không còn trong danh sách đối thủ, hủy thao tác. Lần nhấn tiếp theo chọn đúng người mới. | [Chạm lần đầu, đổi thứ tự, mất mục tiêu và chạm lại](../../client/tests/nearby.gd) |
| 02 · Hết lời mời kết bạn | `UIFriendBox_AskToBeFriendFrame.cs:175–184,248–251,281–285` xóa dòng và chọn lại khi còn người. Nút trả lời kiểm tra lựa chọn khác null. | [Xóa lựa chọn khi danh sách trống](../../client/ui/friend_requests.gd), tránh trả lời lời mời đã biến mất. | [Mất lời mời cuối](../../client/tests/contact_details.gd) |
| 03 · Đổi phiên giao dịch | `UIExchange.cs:192,207` và `PlayZone_UI_Exchange.cs:42–69` kiểm tra đồ, số lượng và khóa. Chưa thấy đối chiếu phiên đã mở thẻ vật phẩm. | [Đối chiếu phiên](../../client/ui/trade.gd) trước khi đặt hoặc gỡ đồ, tránh áp dụng thao tác cũ vào giao dịch mới. | [Lệnh từ phiên cũ](../../client/tests/exchange.gd) |
| 04 · Đổi bộ trang bị hoặc nhân vật | `UIRoleInfo.cs:400–404` đọc dữ liệu của ô khi bấm. `PlayZone_UI_Role.cs:287–294` dùng phiên hiện tại. | [Kiểm tra lại trang bị](../../client/ui/profile_gear.gd), vị trí và nhân vật trước khi tháo hoặc quảng bá. Thao tác cũ bị bỏ qua. | [Bộ dự phòng, đổi ô và vai](../../client/tests/profile_gear.gd) |
| 05 · Sạp đổi giá khi đang xác nhận | `UIPlayerShop_Buy.cs:105–111,149–155,221–248` cập nhật danh sách, chưa thấy đóng xác nhận đang mở. | [Đóng xác nhận cũ](../../client/ui/stalls.gd) khi sạp cập nhật. Người mua xem lại giá rồi chọn lại trước khi gửi 175. | [Đổi giá và thử xác nhận cũ](../../scripts/test_player_shop.gd) |
| 06 · NPC chuyển hội thoại khi đang xem thưởng | `PlayZone_UI_NPC.cs:59–70` dùng lại hộp thoại. `UINPCDialog.cs:514–536` giữ hàm chọn, chưa thấy kiểm tra phiên hội thoại. | [Đối chiếu phiên hội thoại](../../client/ui/conversation.gd) và đóng thẻ cũ, tránh chọn thưởng cho câu hỏi mới. | [Thay hội thoại trước khi chọn](../../client/tests/npc_options.gd) |
| 07 · Túi đổi khi đang giao vật phẩm | `UIInputItems.cs:185–197,243` và `UIInputEquipAndMaterials.cs:203–220,269` gửi dữ liệu từ ô đã đặt. | [Đối chiếu lại túi](../../client/game/submission.gd), cập nhật số lượng và gỡ món đã mất hoặc đổi vị trí trước khi gửi. | [Giảm số lượng và di chuyển đồ](../../client/tests/bag_grid.gd) |
| 08 · Nút bảng xếp hạng môn phái | `UISpecialEventButtons.prefab:481` yêu cầu `BXH-CLASS`. Bundle ghim không có tên này. `KTUIResourceManager.cs:178–191` trả về null khi không tìm thấy. | [Bộ chuyển đổi](../../scripts/convert.py) ưu tiên tên gốc, dùng `Icon_BxhMonphai` trong cùng bundle khi thiếu. Người chơi vẫn có biểu tượng để mở bảng. | [Nạp biểu tượng và bấm nút sự kiện 21](../../client/tests/standings_rows.gd). Chưa nghiệm thu hình ảnh môn phái trên thiết bị. |

## Chạy lại

Đặt biến môi trường `G` trỏ tới Godot như trong README rồi chạy `python3 scripts/test_world.py`. Ba nhóm `nearby`, `interaction_guards` và `player_shop` bao phủ các dòng 01–07. Dòng 08 cần chạy kiểm tra tài nguyên và `check_charts` trong bộ tích hợp với đầu vào Unity đã ghim. Các nhóm này chạy được trên Linux headless với dữ liệu mẫu.

Khi phát hiện khác biệt mới, ghi tình huống, mốc Unity, tác động tới người chơi, quyết định xử lý và test đi kèm. Ghi rõ khi có bằng chứng chạy trực tiếp trên Unity hoặc Android. Nếu còn thiếu bằng chứng, giữ trạng thái đang đối chiếu.
