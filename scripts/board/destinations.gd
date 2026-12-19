extends RefCounted
# Persistent IDs. Board 0 keeps the original board database intact for existing games.
const NAMES:=["Phố Hội","Sài Gòn","Hà Nội","Đà Nẵng","Miền Tây"]
const CHOICES:=["Phố Hội","Sài Gòn","Hà Nội","Đà Nẵng","Miền Tây","Ngẫu nhiên"]
const TAGS:=["Chùa Cầu","Chợ Bến Thành","Tháp Rùa","Cầu Rồng","Chợ nổi"]
const HOURS:=["Theo vòng","Ban ngày","Ban đêm"]
const WATER:=["#10505A","#243F64","#16544C","#0A5274","#1B5049"]
const SHINE:=["#207678","#5E678D","#38887C","#1591A2","#648158"]
const IDS:=[1,3,5,6,8,9,11,13,14,15,16,18,19,21,23,24,25,26,27,29,31,32,34,35,37,39]
const STREETS:=[
	[],
	["Tân Phú","Bà Điểm","An Sương","Gò Vấp","Bình Thạnh","Thủ Đức","Thảo Điền","Phú Nhuận","Tân Bình","Miền Đông","Hòa Hưng","Chí Hòa","Bàn Cờ","Chợ Quán","Bình Tây","Hải Thượng","Chợ Lớn","Bạch Đằng","Bến Nghé","Bến Thành","Tân Định","Đa Kao","Thủ Thiêm","Miền Tây","Đồng Khởi","Nguyễn Huệ"],
	["Nhật Tân","Quảng Bá","Mỹ Đình","Tây Hồ","Trúc Bạch","Yên Phụ","Cầu Giấy","Kim Mã","Ngọc Hà","Gia Lâm","Long Biên","Đồng Xuân","Hàng Mã","Hàng Đào","Hàng Bạc","Mã Mây","Giáp Bát","Cửa Nam","Tràng Thi","Văn Miếu","Ba Đình","Hàng Trống","Nhà Thờ","Nước Ngầm","Tràng Tiền","Hồ Gươm"],
	["Nam Ô","Xuân Thiều","Liên Chiểu","Hòa Khánh","Hải Vân","Thanh Khê","Sơn Trà","Thọ Quang","Mân Thái","Trung tâm","Mỹ An","An Thượng","Bắc Mỹ An","Cẩm Lệ","Hòa Xuân","Hòa Hải","Phía Nam","Non Nước","Mỹ Khê","Bà Nà","Hải Châu","Chợ Hàn","Bạch Đằng","Hòa Vang","Sông Hàn","Cầu Rồng"],
	["Cái Bè","Cai Lậy","Mỹ Tho","Gò Công","Châu Thành","Ba Tri","Bến Tre","Mỏ Cày","Chợ Lách","Vĩnh Long","Sa Đéc","Cao Lãnh","Lai Vung","Trà Vinh","Sóc Trăng","Bạc Liêu","Cà Mau","Hà Tiên","Rạch Giá","Phú Quốc","Long Xuyên","Châu Đốc","Thốt Nốt","Cần Thơ","Cái Răng","Ninh Kiều"]]

static func location(city:int,id:int,original:String)->String:
	var slot:=IDS.find(id)
	if city<=0 or city>=NAMES.size() or slot<0: return original
	return ("Bến xe " if id%10==5 else "")+STREETS[city][slot]

static func night(city:int,hour:int,round_no:int)->bool:
	if hour!=0: return hour==2
	return (floori(maxi(0,round_no-1)/3.0)%2==0)==(city==0)
