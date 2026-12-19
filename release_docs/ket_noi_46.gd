extends "res://scripts/ui/network_panel.gd"
# Example data only. No sockets, room changes or writes to player saves.
func _ready()->void:
	preview(1)
	super._ready()

func preview(n:int)->void:
	var actors:=[["Tân","Ghế 1",0,"Chủ phòng",[]],["Mai","Ghế 2",1,"",[53,41,59,44,40,46]],["Minh Anh","Ghế 3",2,"",[132,189,180,174,141,172]],["Mèo Thần Tài","Ghế 4",3,"",[241,320,299,313,285,351]],["Hải","Ghế 5",5,"",[46,72,48,51,63,58]],["Khách Phố Hội","Ghế 6",7,"",[80,106,116,108,99,91]]]
	actors[1][1]+="   •   Đang lượt" if n!=5 else ""
	if n in [2,3,4,5]:
		actors[1][3]={2:"Đang nối lại",3:"AI tạm",4:"Đang nối lại",5:"Chờ vào lại"}[n]
		actors[1][4]=[]
	if n==4:
		for row in actors:
			row[3]="Đang nối lại" if row==actors[0] else "Chờ máy chủ"
			row[4]=[]
	if n==6:
		actors[1][4]=[39,42,45,53]
	sample={"actors":actors,"host":n!=4,"link":"Mất kết nối" if n==4 else "Đã đăng ký","mode":["","lobby","wait","live","retry","restore","live"][n],"attempt":3,"left":128 if n==4 else 14,"busy":false,"stopped":false}
	if is_instance_valid(headline): refresh()

func _input(e:InputEvent)->void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode>=KEY_1 and e.keycode<=KEY_6:
		preview(e.keycode-KEY_1+1)
