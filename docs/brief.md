# Lịch Xứ: Community and Society

Lịch phụng vụ và sinh hoạt giáo xứ, in ra dán bảng tin được.

> Sinh từ `web-ci/catalog`. Muốn đổi bản sắc thì sửa catalog rồi sinh lại, đừng sửa tay ở đây.

## Lát cắt đầu tiên (làm xong mới được mở rộng)
Tính ngày Phục Sinh 50 năm và in tờ lịch hôm nay

## Tính năng chữ ký
Nút in ra tờ A4 đẹp như lịch treo tường

Hành động đầu tiên người dùng làm khi mở trang: **Mở tờ lịch hôm nay**.

## Business
Cộng đồng không bán hàng; thước đo là người đến đúng giờ và ca trực có người nhận.

Luật nghiệp vụ, mỗi luật phải có ít nhất một test mang đúng tên luật:
1. Lễ Phục Sinh kéo theo ngày của mọi lễ di động
2. Hai lễ trùng ngày thì bậc cao hơn thắng
3. Ca trực thiếu người phải hiện rõ trước ba ngày

Thuật ngữ cần học: Computus, Âm lịch, iCalendar, Quy tắc lặp RRULE

## Tính năng
- Tờ lịch theo màu mùa phụng vụ
- Đối chiếu âm lịch
- Đăng ký lịch bằng file ICS
- Bảng phân ca đọc sách, ca đoàn

## Kỹ thuật
| Phần | Chọn |
|---|---|
| Ngôn ngữ chính | Ruby |
| Frontend | HTML thuần + CSS in ấn |
| Backend | Ruby tính lịch và sinh trang tĩnh trong CI |
| Nơi chạy | GitHub Actions lúc build |
| Database | SQLite |
| Mô hình dữ liệu | Feast, LiturgicalSeason, Gathering, Volunteer |
| Kiến trúc | Static site: tính hết lúc build, trang mở không cần JavaScript |
| Dữ liệu | Lịch tự tính bằng thuật toán, sinh hoạt là dữ liệu mẫu |

## Thiết kế
| Phần | Chọn |
|---|---|
| Ẩn dụ | Lịch bloc treo tường |
| Bố cục | Một tờ lịch lớn mỗi ngày, xé sang ngày kế |
| Điều hướng | Xé tờ |
| Font | EB Garamond |
| Màu nền, chữ, chính, nhấn | #fbf7ec · #2b2118 · #6b2a7a · #c8a03c |
| Chuyển động | Tờ lịch bong ra khi xé |

Học UX từ: Universalis (lịch phụng vụ gọn); Meetup (sự kiện rõ giờ và chỗ)

## Cấm ở trang này
Không làm mạng xã hội, không bảng tin like

## Học được gì
Block, metaprogramming nhẹ, ERB, Minitest
