# Ghi chú tham khảo UX cho Lịch Xứ

Tham khảo: **Universalis** (lịch phụng vụ gọn) và **Meetup** (sự kiện rõ giờ và chỗ).

## Hai điều học được

1. **Tóm gọn phụng vụ đúng việc hôm nay (từ Universalis):** Mở ra là thấy ngay bậc lễ, màu áo lễ và các lễ bị trùng hoặc dời của đúng ngày hiện tại, không bắt người xem phải chọn lịch địa phương hay lục qua nhiều lớp thực đơn. Ở Lịch Xứ, toàn bộ phần đó nằm gọn trên mặt tờ lịch bloc: số ngày mang màu áo lễ, dòng phụ ghi rõ bậc lễ và mùa, dòng in nghiêng giải thích lễ nào bị dời hoặc không mừng năm nay.
2. **Giờ giấc, địa điểm và quân số đi thẳng vào mắt (từ Meetup):** Mỗi sinh hoạt đặt giờ bắt đầu thẳng cột với tên việc, đi kèm nơi diễn ra và tình trạng đủ/thiếu người tham gia. Ở Lịch Xứ, danh sách giờ lễ và sinh hoạt ở cuối tờ lịch xếp theo cột giờ đều đặn (`tabular-nums`), còn cột phải đẩy khối "Còn thiếu người" lên trên cùng để ai cần nhận ca thấy ngay từ trước ba ngày.

## Một điều họ làm dở (và cách Lịch Xứ tránh)

- **Giao diện mang dáng ứng dụng web nặng, khó in ra giấy và hay chôn thông tin quan trọng sau nhiều nút bấm:** Universalis thiên về văn bản dày đặc dạng trang đọc sách dài, còn Meetup nhồi nhiều thẻ sự kiện, nút tương tác xã hội và lời mời đăng nhập — cả hai đều không in thẳng ra một tờ A4 sạch sẽ để dán lên bảng tin giáo xứ. Lịch Xứ bỏ hoàn toàn tính năng mạng xã hội, giữ ẩn dụ tờ lịch bloc treo tường với CSS in ấn (`@page` A4 dọc cho tờ ngày, A4 ngang cho tờ tháng) để bấm in là dán được ngay lên bảng tin.
