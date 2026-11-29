class_name StatusHelp
extends RefCounted
## Nội dung bảng "Hướng dẫn" của panel Trạng thái (nút "?" cạnh tiêu đề). Dùng khung HelpPopup chung.
## Dòng chỉ gồm "[b]...[/b]" = tiêu đề mục. Nếu đổi luật stamina / quỹ tập ở server (config.py) thì sửa số ở đây.

const TITLE := "Trạng thái — hướng dẫn"

const BB := """Panel này cho biết tình trạng nhân vật: thanh kinh nghiệm, Stamina, quỹ tập bù nhìn và các icon trạng thái. Rê chuột vào icon / thanh để xem chi tiết.

[b]Thanh EXP (tím)[/b]
Hiện % kinh nghiệm đã có tới cấp tiếp theo. Chữ bên trái là cấp độ hiện tại.

[b]Stamina (Thể lực)[/b]
Tối đa 42:00 (giờ:phút). Stamina chỉ giảm khi bạn nhận EXP từ việc đi săn (khoảng 1 phút mỗi phút săn), tập bù nhìn không tốn stamina. Màu thanh cho biết hệ số EXP:
• Xanh (trên 39:00): EXP x1.5 nếu có Premium (không Premium thì x1.0).
• Cam (14:00 tới 39:00): EXP x1.0.
• Đỏ (14:00 trở xuống): EXP chỉ còn x0.5.
• Về 0: không nhận EXP từ quái nữa.
Stamina hồi khi đăng xuất: sau 10 phút đầu, cứ 3 phút nghỉ hồi 1 phút (phần xanh trên 39:00 hồi chậm hơn, 6 phút nghỉ = 1 phút).

[b]Training (Thời gian tập, thanh trắng)[/b]
Quỹ thời gian tập bù nhìn ở khu luyện tập, tối đa 12:00 (giờ:phút). Chỉ tài khoản Premium mới tập được.
• Đang tập: quỹ giảm 1 giây mỗi giây. Hết quỹ thì tự dừng.
• Không tập: quỹ tự hồi 1 giây mỗi giây (cả khi online lẫn offline) cho tới khi đầy 12:00.
• Tập không tốn stamina và không cho EXP, chỉ cộng try cho skill vũ khí (và Shielding nếu cầm khiên) hoặc Magic Level ở bù nhìn magic.
• Nút "Tiết kiệm pin" chỉ làm tối màn hình và giảm FPS cho đỡ hao pin, không đổi tốc độ tập hay quỹ.

[b]Icon No (ăn no)[/b]
Sáng = còn no, nhân vật hồi HP/mana tự nhiên. Xám = đói (hết no): hãy ăn food để hồi phục lại. Rê chuột để xem thời gian no còn lại.

[b]Icon Cap (sức chứa)[/b]
Sáng = còn sức chứa, rê chuột xem còn bao nhiêu oz / tối đa bao nhiêu oz. Xám = quá tải, không nhặt thêm được: hãy vứt bớt đồ hoặc gửi vào Hòm đồ.

[b]Icon PvP (khu vực PvP)[/b]
Chỉ hiện khi bạn đang ở map PvP: ở đây người chơi có thể đánh nhau (từ level 20 trở lên cả hai bên, và cùng party thì không đánh được nhau). Map thường và thành phố không có icon này.

[b]Icon ⚔ (đang giao tranh PvP)[/b]
Hiện sau khi bạn đánh hoặc bị đánh trong PvP, kéo dài khoảng 60 giây. Trong lúc này không vào được vùng an toàn, và thoát game giữa trận thì nhân vật vẫn đứng lại trong map cho tới hết thời gian.

[b]Các icon trạng thái (Status)[/b]
Mỗi hiệu ứng đang có trên người là một icon, rê chuột để xem tên và số giây còn lại. Gồm:
• Có hại: Trúng độc, Đang cháy, Bị điện giật, Chảy máu, Bị đóng băng, Bị nguyền, Chói mắt, Đang chết đuối (đa số mất máu dần theo thời gian), Tê liệt (chậm), Sợ hãi, Bị trói chân, Choáng / say.
• Có lợi: Tăng tốc, Hồi phục, Khiên mana, Tàng hình, Phát sáng, Tăng chỉ số.
• Khác: Hòa bình (không đánh được), Đang chiến đấu, Đổi ngoại hình.
Nhiều hiệu ứng cùng loại gộp thành một icon, hiện thời gian còn lại lâu nhất.
"""