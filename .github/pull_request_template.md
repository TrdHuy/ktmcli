Dựa trên <!-- nhánh gốc hoặc PR #… -->. Gồm <!-- số --> commit.

## Mục đích thay đổi

<!-- Vấn đề nào cần giải quyết? Ai bị ảnh hưởng? Nêu ngắn gọn kết quả mong muốn. -->

## Trước và sau

<!-- Mỗi dòng là một thao tác hoặc bước xử lý. Nêu cả trường hợp lỗi nếu có. -->
| Thao tác hoặc bước xử lý | Trước | Sau |
|---|---|---|
| … | … | … |

## Ảnh trước và sau

<!-- Bắt buộc khi thay đổi giao diện. Chụp cùng màn hình, trạng thái và thiết bị nếu có thể. Ghi rõ khác biệt về điều kiện chụp. Nếu màn hình mới hoàn toàn, ghi rõ ở cột Trước. Xóa mục này nếu giao diện không đổi. -->
| Màn hình và trạng thái | Trước | Sau |
|---|---|---|
| … | ![Trước](URL_ANH_TRUOC) | ![Sau](URL_ANH_SAU) |

## Tự kiểm tra

- [ ] Đã đối chiếu các luồng trong bảng với kết quả thực tế. <!-- Ghi cách kiểm tra, kết quả và liên kết ảnh hoặc log. -->
- [ ] Đã ghi rõ phần chưa kiểm thử và rủi ro còn lại. <!-- Phân biệt dữ liệu mẫu công khai với bản QA riêng. Với từng bản build, dẫn nguồn, phiên bản tài nguyên và SHA-256. -->

### Kiến trúc

<!-- Đối chiếu docs/architecture.md. Mục nào không áp dụng thì ghi lý do. -->
- [ ] Đã xác định các module thay đổi và nơi điều phối chung gần nhất.
- [ ] Đã kiểm tra chiều gọi, quyền sở hữu dữ liệu, vòng đời và nội dung bản đóng gói.
- [ ] Đã ghi kết quả rà soát thủ công và liên kết quyết định của chủ dự án nếu đổi ranh giới module hoặc chiều gọi.
