extends RefCounted

const CREDIT_CARDS = [
	["Godot Engine", "GAME ENGINE", "Đồ họa 2.5D và hệ thống game"],
	["GDScript", "PROGRAMMING", "Gameplay và Multiplayer"],
	["ChatGPT / OpenAI", "DEVELOPMENT & ART", "Hỗ trợ phát triển và hình ảnh"],
	["Pixabay", "AUDIO", "Âm thanh gốc theo ghi chú dự án"],
	["Cloudflare", "CONNECTIVITY", "Quick Tunnel tùy chọn"],
	["Bạn bè", "PLAYTEST", "Kiểm thử và phản hồi"]
]
const SECTIONS = [
	["Bắt đầu", "2–6 NGƯỜI  |  40 Ô", "Chọn Offline hoặc Online, sinh tồn hoặc giới hạn thời gian. Vốn mặc định $1.500 mỗi người, có thể chỉnh trước khi chơi.", [["Nhân vật", "Chọn mẫu riêng cho từng ghế người chơi. Máy nhận mẫu còn trống. Màu trên phụ kiện và đế giúp bạn nhận ra nhân vật của mình."], ["Mục tiêu", "Mua tài sản, thu tiền thuê và quản lý tiền mặt."], ["Điều khiển", "ESC mở menu. Trận online vẫn tiếp tục."]]],
	["Lượt chơi", "10 GIÂY  /  5 GIÂY", "Tung hai xúc xắc và tiến theo tổng điểm.", [["Tự động", "Hết 10 giây tự tung. Hết 10 giây ở bảng mua hoặc nâng cấp sẽ bỏ qua."], ["Đổ đôi", "Được tung thêm nếu đủ điều kiện. Ba lần đôi liên tiếp vào tù."], ["Kết thúc", "Sau khi xử lý xong, tự chuyển lượt sau 5 giây nếu không được tung thêm."]]],
	["Đất & xây dựng", "TRỌN NHÓM ×2", "Mua đất chưa có chủ khi đủ tiền. Nâng cấp khi đến đất của mình.", [["Công trình", "Đất trống → Nhà nhỏ → Nhà phố → Biệt thự → Khách sạn. Lần đầu xây có thể lên thẳng Nhà phố. Mỗi ô hiện một mô hình theo cấp."], ["Tiền thuê", "Phụ thuộc cấp công trình, nhóm màu và hiệu ứng. Trọn nhóm nhân đôi tiền thuê."], ["Bỏ qua", "Không tự chi tiền khi hết 10 giây."]]],
	["Bến xe & điện nước", "4 BẾN = THẮNG NGAY", "Bến xe và công ty không xây nhà.", [["1 / 2 / 3 / 4 bến", "$25 / $50 / $100 / $200 tiền thuê."], ["Điện và nước", "Một công ty $100. Cả hai $500."]]],
	["Cơ Hội & Khí Vận", "10 GIÂY XÁC NHẬN", "Đọc thẻ. Hết giờ tự xác nhận.", [["Các loại thẻ", "Tiền thưởng, phí, di chuyển, miễn tù, sửa chữa và hiệu ứng tài sản."], ["Chọn mục tiêu", "Nếu thẻ cần chọn tài sản hoặc người chơi, bạn phải tự chọn. Không có giới hạn thời gian."]]],
	["Hiệu ứng", "LỄ HỘI ×3 → ×6", "Hiệu ứng có thể thay đổi tiền thuê hoặc tài sản.", [["Lễ hội", "Một lễ hội toàn bàn. Phí tổ chức tại ô lễ hội $50. Tổ chức lại cùng ô tăng theo các mức x3.5, x4, x4.3, x4.5, x5.3, x5.5, x6. Đạt x6 vẫn được chọn. Không chọn bến xe. Kết hợp trọn nhóm có thể nhân 12."], ["Mưa bão / mất điện", "Mưa bão giảm 50% tiền thuê trong 2 vòng. Mất điện đưa tiền thuê về 0 trong 3 vòng."], ["Bảo vệ / động đất", "Bảo vệ chặn một hiệu ứng gây hại. Động đất giảm cấp công trình theo điều kiện thẻ."], ["Phiếu thuê / lạm phát", "Phiếu giảm một lần tiền thuê. Lạm phát tăng gấp đôi khoản phí bắt buộc phù hợp."]]],
	["Nhà tù", "3 LƯỢT THỬ", "Trả phí cơ bản $50, dùng thẻ hoặc tung xúc xắc.", [["Hết 10 giây", "Ưu tiên dùng thẻ miễn tù. Nếu không có thẻ, tự tung một lần."], ["Tung đôi", "Ra tù và di chuyển. Không được tung thêm vì đôi ra tù."], ["Lần thứ ba", "Không tung đôi vẫn ra tù miễn phí. Hai lần thất bại đầu kết thúc lượt."]]],
	["Thuế", "10% THU NHẬP / 5% TÀI SẢN", "Không còn khoản thu nhập hay tài sản tương ứng thì không đóng loại thuế đó.", [["Thuế thu nhập", "Tính tiền qua ô Bắt đầu, tiền thuê nhận và thưởng kể từ lần tính trước. Không tính vốn đầu trận hay tiền thanh lý."], ["Thuế đặc biệt", "Tính giá trị đất, công trình, bến xe và công ty đang sở hữu."]]],
	["Thanh lý & phá sản", "70% GIÁ TRỊ", "Khi thiếu tiền trả nợ, chọn tài sản thanh lý.", [["Giá trị", "Giá đất cộng giá trị công trình. Thanh lý nhận 70%."], ["Phá sản", "Nếu vẫn không đủ trả nợ, người chơi phá sản và không còn lượt chơi."]]],
	["Chiến thắng", "SINH TỒN / THỜI GIAN", "Người sống sót cuối cùng thắng hoặc xếp hạng khi hết thời gian.", [["Giới hạn thời gian", "Hoàn thành vòng hiện tại. Tổng tài sản gồm tiền và giá trị tài sản. Hòa xét tiền mặt rồi số tài sản."], ["Độc quyền bến xe", "Đủ 4 bến thắng ngay. Các người chơi khác đồng hạng."]]],
	["Multiplayer", "HOST 8081 / WSS", "Cả phòng dùng v2.5.0. Chủ phòng gửi liên kết mời, khách vào chọn nhân vật rồi bấm Sẵn sàng.", [["Sảnh 3D", "Chọn trước nhân vật nếu muốn. Kéo để xoay. Bấm tên bạn bè để xem mẫu của họ. Dùng Đổi để chọn nhân vật của mình."], ["Internet", "Chọn Tạo phòng Online rồi sao chép địa chỉ mời. Khi đổi nhân vật, khách cần bấm Sẵn sàng lại."], ["Thời gian", "Host quyết định hành động tự động. Client chỉ hiển thị và gửi thao tác."], ["Mất mạng", "Khi mất kết nối, giữ game mở để thử kết nối lại. Muốn mở trận đã lưu, hãy dùng đúng máy đã tham gia."]]]
]
