extends RefCounted

const GUIDE = """CỜ TỶ PHÚ VIỆT NAM — v1.3.3

1. BẮT ĐẦU
Chọn Offline hoặc Multiplayer Online, từ 2 đến 6 người. Mỗi người bắt đầu với $1.500. Chọn sinh tồn hoặc giới hạn thời gian.

2. LƯỢT CHƠI
Tung hai xúc xắc, di chuyển và xử lý ô đến. Mua đất chưa có chủ nếu đủ tiền; trả tiền thuê khi đến đất đối thủ. Xây thêm nhà hoặc khách sạn theo lựa chọn hợp lệ. Lượt tự kết thúc sau 5 giây khi đã xử lý xong và không còn lượt tung thêm.

3. TÀI SẢN
Sở hữu trọn nhóm đất: tiền thuê x2. Lễ hội: tiền thuê x3, x3.5, x4, x4.3, x4.5, x5.3, x5.5, x6 (tối đa), không áp dụng bến xe; tổ chức lễ hội tại ô lễ hội tốn $50. Bến xe: tiền thuê $25/$50/$100/$200 theo số bến sở hữu. Sở hữu đủ 4 bến xe thắng ngay. Công ty điện hoặc nước: $100; sở hữu cả hai: $500. Thanh lý tài sản nhận 70% giá trị tài sản. Không đủ trả nợ sau thanh lý có thể dẫn đến phá sản.

THUẾ
Thuế thu nhập: 10% tiền kiếm được từ lần tính thuế trước, không tính vốn đầu trận và tiền thanh lý. Thuế đặc biệt: 5% giá trị tài sản đang sở hữu.

4. NHÀ TÙ VÀ THẺ BÀI
Có thể trả phí ra tù $50 (có thể thay đổi do hiệu ứng), dùng thẻ ra tù hoặc tung xúc xắc. Tung đôi được ra tù; lần thử thứ ba không tung đôi vẫn được ra tù miễn phí. Thẻ Cơ Hội và Khí Vận có thể thay đổi tiền, vị trí hoặc hiệu ứng tài sản. Đọc nội dung thẻ trước khi xác nhận.

5. CHIẾN THẮNG
Sinh tồn: người còn lại cuối cùng thắng. Giới hạn thời gian: kết thúc vòng hiện tại khi hết giờ, xếp hạng theo tài sản và tiền theo luật game. Sở hữu đủ 4 bến xe là điều kiện thắng ngay.

6. MULTIPLAYER WINDOWS
Host tạo phòng port 8081. Client nhập địa chỉ do Host cung cấp, chọn Join và Ready. Host bắt đầu khi đủ điều kiện. Nếu chơi qua Internet bằng Cloudflare Quick Tunnel, Host chạy cloudflared tunnel --url http://127.0.0.1:8081 và gửi địa chỉ wss:// tương ứng cho bạn bè. Tất cả dùng cùng phiên bản. Không chia sẻ địa chỉ công khai. Nếu mất kết nối trong trận, có thể phải tạo trận mới; chưa hỗ trợ khôi phục trận.

7. CÀI ĐẶT
ESC mở menu trong trận. Có thể điều chỉnh âm lượng, độ phân giải, VSync, giới hạn FPS và hiển thị FPS. Mở menu không tạm dừng trận online.
"""

const CREDITS = """CỜ TỶ PHÚ VIỆT NAM — v1.3.3

Dự án game cá nhân Cờ Tỷ Phú Việt Nam. Tác giả: NSCT.
Công nghệ: Godot Engine, GDScript, WebSocket.
Hỗ trợ phát triển và hình ảnh: ChatGPT / OpenAI (theo ghi chú tài nguyên dự án).
Âm thanh: Pixabay (theo assets/audio/licenses.txt).
Kết nối Internet tùy chọn: Cloudflare Tunnel.

Ghi chú: thông tin tác giả từng âm thanh và giấy phép cụ thể cần được chủ dự án xác minh trước khi phân phối công khai. Godot Engine và các thành phần bên thứ ba có thông báo giấy phép riêng. Credits không thay thế các thông báo giấy phép bắt buộc.
"""

const CREDIT_CARDS = [
	["Godot Engine", "GAME ENGINE", "Đồ họa 2.5D và hệ thống game"],
	["GDScript", "PROGRAMMING", "Gameplay và Multiplayer"],
	["ChatGPT / OpenAI", "DEVELOPMENT & ART", "Hỗ trợ phát triển và hình ảnh"],
	["Pixabay", "AUDIO", "Nguồn âm thanh theo ghi chú dự án"],
	["Cloudflare", "CONNECTIVITY", "Quick Tunnel tùy chọn"],
	["Bạn bè", "PLAYTEST", "Kiểm thử và phản hồi"]
]
const SECTIONS = [
	["Bắt đầu", "2–6 NGƯỜI  |  40 Ô  |  $1.500", "Chọn Offline hoặc Online, sinh tồn hoặc giới hạn thời gian.", [["Mục tiêu", "Mua tài sản, thu tiền thuê và quản lý tiền mặt."], ["Điều khiển", "ESC mở menu; trận online vẫn tiếp tục."]]],
	["Lượt chơi", "10 GIÂY  /  5 GIÂY", "Tung hai xúc xắc và tiến theo tổng điểm.", [["Tự động", "Hết 10 giây tự tung; hết 10 giây ở bảng mua hoặc nâng cấp sẽ bỏ qua."], ["Đổ đôi", "Được tung thêm nếu đủ điều kiện; ba lần đôi liên tiếp vào tù."], ["Kết thúc", "Sau khi xử lý xong, tự chuyển lượt sau 5 giây nếu không được tung thêm."]]],
	["Đất & xây dựng", "TRỌN NHÓM ×2", "Mua đất chưa có chủ khi đủ tiền; nâng cấp khi đến đất của mình.", [["Công trình", "Mua đất trước. Lần đầu xây 1 hoặc 2 nhà. Tối đa 3 nhà, sau đó nâng lên khách sạn."], ["Tiền thuê", "Phụ thuộc cấp công trình, nhóm màu và hiệu ứng. Trọn nhóm nhân đôi tiền thuê."], ["Bỏ qua", "Không tự chi tiền khi hết 10 giây."]]],
	["Bến xe & điện nước", "4 BẾN = THẮNG NGAY", "Bến xe và công ty không xây nhà.", [["1 / 2 / 3 / 4 bến", "$25 / $50 / $100 / $200 tiền thuê."], ["Điện và nước", "Một công ty $100; cả hai $500."]]],
	["Cơ Hội & Khí Vận", "10 GIÂY XÁC NHẬN", "Đọc thẻ; hết giờ tự xác nhận.", [["Các loại thẻ", "Tiền thưởng, phí, di chuyển, miễn tù, sửa chữa và hiệu ứng tài sản."], ["Chọn mục tiêu", "Nếu thẻ cần chọn tài sản hoặc người chơi, bạn phải tự chọn; không có giới hạn thời gian."]]],
	["Hiệu ứng", "LỄ HỘI ×3 → ×6", "Hiệu ứng có thể thay đổi tiền thuê hoặc tài sản.", [["Lễ hội", "Một lễ hội toàn bàn; phí tổ chức tại ô lễ hội $50. Tổ chức lại cùng ô tăng theo các mức x3.5, x4, x4.3, x4.5, x5.3, x5.5, x6; đạt x6 vẫn được chọn. Không chọn bến xe. Kết hợp trọn nhóm có thể nhân 12."], ["Mưa bão / mất điện", "Mưa bão giảm 50% tiền thuê trong 2 vòng; mất điện đưa tiền thuê về 0 trong 3 vòng."], ["Bảo vệ / động đất", "Bảo vệ chặn một hiệu ứng gây hại; động đất giảm cấp công trình theo điều kiện thẻ."], ["Phiếu thuê / lạm phát", "Phiếu giảm một lần tiền thuê; lạm phát tăng gấp đôi khoản phí bắt buộc phù hợp."]]],
	["Nhà tù", "3 LƯỢT THỬ", "Trả phí cơ bản $50, dùng thẻ hoặc tung xúc xắc.", [["Hết 10 giây", "Ưu tiên dùng thẻ miễn tù; nếu không có thẻ, tự tung một lần."], ["Tung đôi", "Ra tù và di chuyển; không được tung thêm vì đôi ra tù."], ["Lần thứ ba", "Không tung đôi vẫn ra tù miễn phí. Hai lần thất bại đầu kết thúc lượt."]]],
	["Thuế", "10% THU NHẬP / 5% TÀI SẢN", "Không còn khoản thu nhập hay tài sản tương ứng thì không đóng loại thuế đó.", [["Thuế thu nhập", "Tính tiền qua ô Bắt đầu, tiền thuê nhận và thưởng kể từ lần tính trước. Không tính vốn đầu trận hay tiền thanh lý."], ["Thuế đặc biệt", "Tính giá trị đất, công trình, bến xe và công ty đang sở hữu."]]],
	["Thanh lý & phá sản", "70% GIÁ TRỊ", "Khi thiếu tiền trả nợ, chọn tài sản thanh lý.", [["Giá trị", "Giá đất cộng giá trị công trình; thanh lý nhận 70%."], ["Phá sản", "Nếu vẫn không đủ trả nợ, người chơi phá sản và không còn lượt chơi."]]],
	["Chiến thắng", "SINH TỒN / THỜI GIAN", "Người sống sót cuối cùng thắng hoặc xếp hạng khi hết thời gian.", [["Giới hạn thời gian", "Hoàn thành vòng hiện tại; tổng tài sản gồm tiền và giá trị tài sản. Hòa xét tiền mặt rồi số tài sản."], ["Độc quyền bến xe", "Đủ 4 bến thắng ngay; các người chơi khác đồng hạng."]]],
	["Multiplayer", "HOST 8081 / WSS", "Tất cả dùng cùng bản game. Host tạo phòng, Client Join và Ready.", [["Internet", "Host chạy cloudflared tunnel --url http://127.0.0.1:8081; gửi địa chỉ wss:// riêng cho bạn bè."], ["Thời gian", "Host quyết định hành động tự động; Client chỉ hiển thị và gửi thao tác."], ["Mất mạng", "Chưa hỗ trợ khôi phục trận. Quick Tunnel không có cam kết uptime."]]]
]
