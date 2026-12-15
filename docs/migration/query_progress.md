# Màn hình chờ phản hồi trong game

Nguồn đối chiếu là Client `67914e664ec805c9083f71f6ee1431f7478e4325` và ClientResources `2aeeb167d2742255219eaadd28527ebe4c8d09b1`.

`UILoadingProgress.prefab` dùng nền đen với alpha 130/255, ảnh 150 × 150 ở chính giữa và dòng mô tả phía trên ảnh. `scripts/query_art.py` đọc thứ tự 10 khung từ prefab, lấy ảnh trong LoadingProgress rồi ghép thành `query_progress.png` của gói world. `frame_strip.gd` chia đều một giây cho 10 khung theo `UIAnimatedSprite.cs`. Khi mở lại, hoạt ảnh bắt đầu từ khung đầu. Khi ẩn, client dừng cập nhật hoạt ảnh.

| Tình huống | Lúc mở | Lúc đóng |
|---|---|---|
| Phúc lợi | Mở một trong sáu trang theo `PlayZone_UI_Welfare.cs` | Đã nhận phản hồi 541, 543, 553, 634, 637 hoặc 850 tương ứng. Phản hồi nhận quà không đóng nhầm màn chờ |
| Xếp hạng | Gửi truy vấn loại và trang theo `PlayZone_UI_Ranking.cs:32` | Bảng đang mở nhận đúng dữ liệu 50076 theo `KT_TCPHandler_OtherRoles.cs:182` |
| Lãnh thổ | Gửi truy vấn của bản đồ thế giới theo `PlayZone_UI_Map.cs:214` | Nhận danh sách chủ sở hữu qua 50123 |

Màn chờ chặn thao tác với giao diện phía dưới và đóng khi rời phiên chơi. Bộ tài nguyên cũ thiếu ảnh vẫn hiển thị dòng mô tả. Chưa nối các luồng mua hàng, cửa hàng và giao diện tranh đoạt bang hội. Chưa kiểm tra trực quan trên điện thoại.

## Kiểm tra trên Linux

Sau khi cấu hình `INPUT_ROOT`, dùng môi trường Python có UnityPy.

```bash
python3 scripts/query_art.py out/query-art
godot --headless --path client --script "$PWD/scripts/test_query_progress.gd" -- "$PWD/out/query-art/query_progress.png"
```

Đã kiểm tra thứ tự khung, vòng lặp, dừng khi ẩn, bật lại, khung hình chậm, trường hợp không có ảnh, đóng khi trả về dữ liệu thẻ tháng trống, thứ tự phản hồi và phân trang bảng xếp hạng.
