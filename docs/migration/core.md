# M0 · Kế hoạch chuyển logic sang ktmcore

[Theo dõi M0–M10](https://github.com/TrdHuy/ktmcore/issues/1) · Mốc ban đầu của ktmcli là `4e13f331eb91c0638c9866e38a86e8eeaa3fbc7c`. Thư viện C++20 ban đầu là `ca84345e09d07fb317a51e2b110207e814e72979`.

[core.tsv](core.tsv) gồm 742 script tại mốc đầu. 307 đường dẫn là đích trực tiếp của 817 dòng [coverage.tsv](coverage.tsv). Cột cuối chứa các đường dẫn Unity phân tách bằng `|`. Dấu `-` nghĩa là chưa có đối chiếu trực tiếp. Tra theo `source` trong coverage để xem blob và bằng chứng Unity. Trạng thái Unity → Godot độc lập với trạng thái tách lõi.

Cột đích là đề xuất cho trách nhiệm chính của từng file. Với file hỗn hợp, tách hàm thuần khỏi phần phụ thuộc engine trước khi chuyển. Ví dụ `wire.gd` thuộc serialization, còn `session.gd` cần tách việc quản lý vòng đời khỏi thao tác IO. Hai file `main.gd`, `field.gd` cũng chứa cả điều phối và logic. Giữ thao tác điều phối, render và input tại client. Rà soát quy tắc session ở M4, state ở M5, di chuyển và chiến đấu ở M6–M7 trước khi kết thúc rà soát ở M10. Hàng `ktmcli/*` ghi nơi giữ UI, input, tài nguyên, adapter hoặc test. Đối chiếu các hàng này ở M10 để tránh bỏ sót quy tắc dùng chung. Không suy ra rằng có thể xóa hay loại trừ file từ bảng này.

| Trạng thái | Điều kiện ghi nhận |
|---|---|
| TODO | Mới phân công |
| PORTING | Có commit triển khai và test cho phần cần chuyển hoặc rà soát |
| PARITY_PASS | Đã đối chiếu đầu vào và kết quả. Giữ một bên duy nhất gửi mạng hoặc ghi dữ liệu khi chạy song song |
| INTEGRATED | Đã tích hợp qua binding hoặc xác nhận phần cần giữ ở client trong bản tích hợp |
| VERIFIED | Đạt regression liên quan, có bằng chứng nền tảng, đã rà soát logic trùng |

Ghi commit, liên kết kết quả và sai khác đã duyệt vào `evidence` ở mỗi bước. So sánh UI/input với Unity và gameplay/protocol với GameServer. Không chuyển gameplay trước khi M1 đạt. Khi thêm script, thêm hàng tương ứng rồi chạy `python3 scripts/core_inventory.py --refresh` để cập nhật riêng cột Unity. Kiểm tra bằng `python3 scripts/core_inventory.py`. Trước khi gỡ script ở M10, lưu đường dẫn, commit và bằng chứng vào epic.
