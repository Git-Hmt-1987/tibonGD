class_name GuideText
extends RefCounted
## Nội dung bảng hướng dẫn của NPC hướng dẫn ở làng đảo khởi đầu (server: npc type "guide" -> gói guide_pub; Main mở HelpPopup).
## Chỉ 7 mục thao tác cơ bản; các tính năng khác (Hunting, Bestiary, Party, Nhà, Chợ...) người chơi tự xem nút "?" trong từng panel.
## Dòng chỉ gồm "[b]...[/b]" = tiêu đề mục (HelpPopup tô xanh). Nếu đổi phím/cơ chế trong game, sửa lại đúng ở đây.

const TITLE := "Hướng dẫn tân thủ"

const BB := """Chào mừng đến với game! Bảng này nói về những thao tác cơ bản nhất. Các tính năng khác bạn cứ mở từng panel, nhấn nút [b]?[/b] trên panel đó để đọc luật.

[b]1. Attack / Balance / Defense[/b]
Ba biểu tượng cạnh thanh máu của bạn (góc trên bên trái) là [b]chế độ chiến đấu[/b]. Nó đổi sức đánh và khả năng đỡ đòn (block):
• [b]Attack[/b]: đánh mạnh nhất (100% sát thương), đỡ đòn yếu nhất (50%).
• [b]Balance[/b]: cân bằng, đánh 75%, đỡ 75%.
• [b]Defense[/b]: đánh yếu nhất (50%), đỡ đòn tốt nhất (100%).
Mẹo: săn quái yếu thì để Attack cho nhanh; đang bị đau, cần câu giờ thì chuyển sang Defense. Chế độ này chỉ tác động lên đòn đánh thường.

[b]2. Skill và Magic Level[/b]
Kỹ năng không tăng theo level mà tăng theo cách bạn [b]dùng[/b] chúng:
• [b]Đánh thường[/b] (Sword, Club, Axe, Distance, Fist): mỗi đòn đánh trúng cộng điểm luyện cho đúng kỹ năng của vũ khí đang cầm.
• [b]Shielding[/b] (đỡ đòn): tăng khi bạn cầm khiên và quái đánh cận chiến trúng bạn.
• [b]Magic Level[/b]: tăng khi bạn [b]dùng phép[/b], tiêu càng nhiều mana càng nhanh lên.
Xem tiến độ ở panel Skills (phím [b]K[/b]). Lưu ý: trên đảo khởi đầu skill và magic level lên [b]chậm hơn nhiều[/b] so với ngoài đảo, nên đừng ở lại cày mãi trên đảo.

[b]3. Hệ thống Auto[/b]
Bật/tắt Auto bằng nút AUTO hoặc phím [b]T[/b]; chỉnh cấu hình ở panel Auto (phím [b]Y[/b]). Auto tự chọn quái gần nhất trong vùng quanh nơi bạn bật, đánh, dùng phép, uống potion, ăn khi sắp hết no. Gợi ý:
• [b]Cận chiến[/b] (Knight, Monk): bật Auto + Đuổi theo, bán kính vừa phải (khoảng 4-6 ô). Để tắt "Giữ khoảng cách" cho nhân vật áp sát quái.
• [b]Đánh xa[/b] (Paladin, Sorcerer, Druid): bật "Giữ khoảng cách" (1-4 ô) để nhân vật đứng xa bắn, quái áp sát sẽ lùi lại. Nên bật thêm Auto Heal / Auto Pot để khỏi chết khi bạn không để ý.
• Auto tắt khi bạn chết, qua cổng sang map khác hoặc vào khu an toàn (PZ). Mới tập chơi thì cứ tự đánh bằng tay trước để hiểu nhịp độ.

[b]4. Đuổi theo[/b]
Click chuột trái lên một quái để chọn nó làm mục tiêu. Nút [b]Đuổi theo[/b] (phím [b]F[/b]) quyết định nhân vật có tự chạy theo mục tiêu không:
• [b]Bật[/b]: nhân vật tự đuổi theo quái và đánh. Phù hợp khi săn nhanh hoặc dùng Auto.
• [b]Tắt[/b]: nhân vật đứng im, chỉ đánh khi quái nằm trong tầm. Hợp khi bạn muốn tự điều khiển vị trí (kéo quái, né, đứng xa bắn).
Khi bạn bấm phím di chuyển hoặc click xuống đất để đi, Đuổi theo sẽ [b]tự tắt[/b]. Muốn đuổi tiếp thì bật lại.

[b]5. Thanh phím tắt Hotbar[/b]
Hàng 12 ô ngay trên màn hình là hotbar, ứng với phím [b]F1 - F12[/b].
• Mỗi ô gán được 1 [b]phép[/b] hoặc 1 [b]vật phẩm[/b] (potion, rune, thức ăn...). Click ô trống (hoặc chuột phải) để chọn từ danh sách.
• Bấm phím F tương ứng hoặc click vào ô để dùng. Ô hiện thời gian hồi (cooldown) nên bạn biết khi nào dùng lại được.
• Cách bố trí được nhớ theo từng nhân vật.
Mẹo: để potion hồi máu ở F1, phép đánh mạnh nhất ở F2, rồi bấm bằng tay khi cần.

[b]6. Phím tắt mở panel[/b]
Các nút ở thanh bên phải màn hình đều có phím tắt:
• [b]C[/b] hoặc [b]I[/b]: Nhân vật, trang bị và túi đồ     • [b]K[/b]: Skills
• [b]B[/b]: Battle list     • [b]U[/b]: Trạng thái     • [b]O[/b]: Spells     • [b]Y[/b]: Cấu hình Auto
• [b]M[/b]: Bản đồ thế giới     • [b]P[/b]: Party     • [b]V[/b]: Người đang online
• [b]H[/b]: Hunting Task     • [b]L[/b]: Bestiary và Charm     • [b]N[/b]: Mini Boss ngoài map     • [b]J[/b]: Bạn bè và tin nhắn
Phím điều khiển: [b]W A S D[/b] hoặc phím mũi tên để đi, [b]T[/b] bật/tắt Auto, [b]F[/b] bật/tắt Đuổi theo, [b]ESC[/b] hủy chế độ ngắm. Con trỏ chuột đang nằm trong ô gõ chat thì các phím tắt không hoạt động. Cuộn chuột trên bản đồ để phóng to / thu nhỏ.

[b]7. Thức ăn (Food) và Capacity (Cap)[/b]
• [b]Thức ăn[/b]: click vào món ăn trong túi để ăn. Khi còn "no", máu và mana của bạn [b]tự hồi dần[/b] theo nghề; hết no thì ngừng hồi. Mỗi món cho thời gian no khác nhau, ăn tối đa khoảng 20 phút (quá thì báo "You are full."). Auto có tùy chọn [b]Auto Food[/b] tự ăn khi còn ít hơn 2 phút.
• [b]Capacity (Cap)[/b]: sức mang tối đa tính bằng oz, hiện ở panel Nhân vật (phím [b]C[/b]). Mỗi vật phẩm có cân nặng. Quá nặng thì không mua thêm, không nhặt thêm được ("You do not have enough capacity."). Cap tăng khi lên level (tùy nghề). Đồ nặng hãy cất vào Hòm đồ hoặc bán bớt.

Mấy thứ còn lại (Hunting Task, Bestiary, nhà, chợ, party...) bạn tự khám phá nhé. Chúc bạn săn vui!"""
