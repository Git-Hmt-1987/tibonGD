#!/usr/bin/env python3
"""Chuyển project cũ sang cấu trúc res://map/ (chạy 1 lần, ở thư mục gốc project, SAU khi giải nén gói map mới đè vào).

  python map_migrate.py          # xem trước (không đổi gì)
  python map_migrate.py --apply  # thực hiện

Việc làm:
  1. maps/*.json (level của bạn)        -> map/levels/        (bản của bạn thắng bản có sẵn)
  2. maps/custom_assets.json + sprites/map/cu/*.png (asset tự thêm) -> map/assets/custom/ (khoá cu/ -> custom/)
  3. Xoá file code/ảnh cũ đã chuyển chỗ: MapArt*.gd, MapEditor.*, MapCatalog.gd, MapCustom.gd, MapLoader.gd, sprites/map/, maps/, MAP_FORMAT.md
Đóng Godot trước khi chạy; mở lại sau đó (lần đầu import ảnh hơi lâu).
"""
import json, os, shutil, sys

APPLY = "--apply" in sys.argv
log = []

def do(msg, fn=None):
    log.append(msg)
    print(("  " if APPLY else "  [xem trước] ") + msg)
    if APPLY and fn:
        fn()

def rm(path):
    def f():
        if os.path.isdir(path): shutil.rmtree(path)
        elif os.path.exists(path): os.remove(path)
    return f

if not os.path.exists("project.godot"):
    sys.exit("Chạy ở thư mục gốc project (nơi có project.godot).")
if not os.path.isdir("map/core"):
    sys.exit("Chưa thấy map/core: giải nén gói map mới vào project trước.")

# 1) level
if os.path.isdir("maps"):
    for fn in sorted(os.listdir("maps")):
        if fn.endswith(".json") and fn != "custom_assets.json":
            def mv(fn=fn):
                os.makedirs("map/levels", exist_ok=True)
                shutil.copyfile("maps/" + fn, "map/levels/" + fn)
            do("level  maps/%s -> map/levels/%s" % (fn, fn), mv)

# 2) asset tự thêm
cu = "sprites/map/cu"
if os.path.isdir(cu):
    for fn in sorted(os.listdir(cu)):
        if fn.endswith(".png"):
            def mv(fn=fn):
                os.makedirs("map/assets/custom", exist_ok=True)
                shutil.copyfile(cu + "/" + fn, "map/assets/custom/" + fn)
            do("custom %s/%s -> map/assets/custom/%s" % (cu, fn, fn), mv)
if os.path.exists("maps/custom_assets.json"):
    def mv():
        s = open("maps/custom_assets.json", encoding="utf-8").read().replace('"cu/', '"custom/')
        os.makedirs("map/assets/custom", exist_ok=True)
        open("map/assets/custom/registry.json", "w", encoding="utf-8").write(s)
    do("custom maps/custom_assets.json -> map/assets/custom/registry.json (cu/ -> custom/)", mv)

# 3) xoá bản cũ
old = ["MapArt.gd", "MapArtPC.gd", "MapArtThemes.gd", "MapArtMeta.gd", "MapArtPCMeta.gd", "MapLoader.gd",
       "MapEditor.gd", "MapEditor.tscn", "MapCatalog.gd", "MapCustom.gd", "MAP_FORMAT.md"]
for f in old:
    for p in (f, f + ".uid"):
        if os.path.exists(p):
            do("xoá    " + p, rm(p))
strange = []
if os.path.isdir("sprites/map"):
    al = json.load(open("map/data/aliases.json", encoding="utf-8"))
    for root_, _, files in os.walk("sprites/map"):
        for f in files:
            if f.endswith(".png"):
                k = os.path.relpath(os.path.join(root_, f), "sprites/map").replace(os.sep, "/")[:-4]
                if k not in al and not k.startswith(("cu/", "dl_", "dp_")):
                    strange.append(k)
if strange:
    print("\n!!! Có %d ảnh trong sprites/map/ KHÔNG nằm trong gói mới (bạn mới thêm?): %s" % (len(strange), ", ".join(strange[:10])))
    print("    -> KHÔNG xoá sprites/map/. Hãy đặt chúng vào map/assets/<pack>/<loại>/ theo map/ASSET_GUIDE.md rồi xoá thư mục tay.")
elif os.path.isdir("sprites/map"):
    do("xoá    sprites/map/ (đã chuyển sang map/assets/)", rm("sprites/map"))
if os.path.isdir("maps"):
    do("xoá    maps/ (đã chuyển sang map/levels/)", rm("maps"))
if os.path.isdir("tools_srv") and os.path.exists("tools_srv/map_file.py"):
    do("xoá    tools_srv/map_file.py (đã thay bằng tibia_py/map_files.py)", rm("tools_srv/map_file.py"))
if os.path.isdir(".godot"):
    for p in (".godot/global_script_class_cache.cfg",):
        if os.path.exists(p):
            do("xoá    " + p + " (Godot tự tạo lại)", rm(p))
print("\nXong." if APPLY else "\nĐây là bản xem trước. Chạy lại với --apply để thực hiện.")
