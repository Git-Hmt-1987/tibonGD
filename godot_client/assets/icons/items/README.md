# icons/items — icon vật phẩm
128x128 RGBA, tên `item_<id>.png` (id theo items.xml), chia thư mục con theo loại:

swords axes clubs spears bows ammo wands shields helmets armors legs boots gloves rings amulets

- `spears` gồm spear, lance, halberd, dao ném. `bows` = cung + nỏ. `ammo` = tên/bolt/đá.
- `UiAssets.icon("item_<id>")` tự dò các thư mục con (ITEM_DIRS), không cần biết loại.
- Thêm icon mới: bỏ vào đúng thư mục loại. Thêm loại mới: tạo thư mục + thêm tên vào `ITEM_DIRS` trong `skin/UiAssets.gd`.
- `_spare/` = 209 icon thừa chưa gán id (có `.gdignore`, Godot không import). Khi cần: đổi tên thành item_<id>.png và chuyển ra thư mục loại.
- Các file phẳng cũ (item_3354, 3359, 3372, 3425, 3552, 7773 .png/.import) đã có bản mới trong thư mục con -> XOÁ bản cũ ở gốc `items/`.
