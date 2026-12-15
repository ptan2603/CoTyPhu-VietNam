extends RefCounted

const GUIDE = """CỜ TỶ PHÚ VIỆT NAM — v1.0.0-rc.1

1. BẮT ĐẦU
Chọn Offline hoặc Multiplayer Online, từ 2 đến 6 người. Mỗi người bắt đầu với $1.500. Chọn sinh tồn hoặc giới hạn thời gian.

2. LƯỢT CHƠI
Tung hai xúc xắc, di chuyển và xử lý ô đến. Mua đất chưa có chủ nếu đủ tiền; trả tiền thuê khi đến đất đối thủ. Xây thêm nhà hoặc khách sạn theo lựa chọn hợp lệ. Lượt tự kết thúc sau 5 giây khi đã xử lý xong và không còn lượt tung thêm.

3. TÀI SẢN
Sở hữu trọn nhóm đất: tiền thuê x2. Lễ hội: tiền thuê x3; tổ chức lễ hội tại ô lễ hội tốn $50. Bến xe: tiền thuê $25/$50/$100/$200 theo số bến sở hữu. Sở hữu đủ 4 bến xe thắng ngay. Công ty điện hoặc nước: $100; sở hữu cả hai: $500. Thanh lý tài sản nhận 70% giá trị tài sản. Không đủ trả nợ sau thanh lý có thể dẫn đến phá sản.

4. NHÀ TÙ VÀ THẺ BÀI
Có thể trả phí ra tù $50 (có thể thay đổi do hiệu ứng), dùng thẻ ra tù hoặc tung xúc xắc. Tung đôi được ra tù; lần thử thứ ba không tung đôi vẫn được ra tù miễn phí. Thẻ Cơ Hội và Khí Vận có thể thay đổi tiền, vị trí hoặc hiệu ứng tài sản. Đọc nội dung thẻ trước khi xác nhận.

5. CHIẾN THẮNG
Sinh tồn: người còn lại cuối cùng thắng. Giới hạn thời gian: kết thúc vòng hiện tại khi hết giờ, xếp hạng theo tài sản và tiền theo luật game. Sở hữu đủ 4 bến xe là điều kiện thắng ngay.

6. MULTIPLAYER WINDOWS
Host tạo phòng port 8081. Client nhập địa chỉ do Host cung cấp, chọn Join và Ready. Host bắt đầu khi đủ điều kiện. Nếu chơi qua Internet bằng Cloudflare Quick Tunnel, Host chạy cloudflared tunnel --url http://127.0.0.1:8081 và gửi địa chỉ wss:// tương ứng cho bạn bè. Tất cả dùng cùng phiên bản. Không chia sẻ địa chỉ công khai. Nếu mất kết nối trong trận, có thể phải tạo trận mới; chưa hỗ trợ khôi phục trận.

7. CÀI ĐẶT
ESC mở menu trong trận. Có thể điều chỉnh âm lượng, độ phân giải, VSync, giới hạn FPS và hiển thị FPS. Mở menu không tạm dừng trận online.
"""

const CREDITS = """CỜ TỶ PHÚ VIỆT NAM — v1.0.0-rc.1

Dự án game cá nhân Cờ Tỷ Phú Việt Nam.
Công nghệ: Godot Engine, GDScript, WebSocket.
Hỗ trợ phát triển và hình ảnh: ChatGPT / OpenAI (theo ghi chú tài nguyên dự án).
Âm thanh: Pixabay (theo assets/audio/licenses.txt).
Kết nối Internet tùy chọn: Cloudflare Tunnel.

Ghi chú: thông tin tác giả từng âm thanh và giấy phép cụ thể cần được chủ dự án xác minh trước khi phân phối công khai. Godot Engine và các thành phần bên thứ ba có thông báo giấy phép riêng. Credits không thay thế các thông báo giấy phép bắt buộc.
"""
