@echo off
rem Chay file nay TRONG thu muc assets\icons\status (double-click). Doi ten icon cho dung chuan cond_<loai>.png / status_<ten>_icon.png.
rem Code van nhan ten cu, nen khong chay file nay cung khong sao; chay de gon va dung chuan.
cd /d "%~dp0"
call :mv cond_burning.png cond_fire.png
call :mv blood.png cond_bleeding.png
call :mv electric.png cond_energy.png
call :mv slownstt.png cond_freezing.png
call :mv status_confused_icon.png cond_drunk.png
call :mv map_pvp_icon.png status_pvp_map_icon.png
call :mv battle_pvp_icon.png status_pvp_fight_icon.png
rem File thua: ".png" (ban sao khong ten cua status_cap_icon) va ban sao status_food_icon1 -> chuyen vao thu muc _to_delete de ban tu xoa
if not exist _to_delete mkdir _to_delete
if exist ".png" move ".png" _to_delete\ >nul
if exist ".png.import" move ".png.import" _to_delete\ >nul
if exist status_food_icon1.png move status_food_icon1.png _to_delete\ >nul
if exist status_food_icon1.png.import move status_food_icon1.png.import _to_delete\ >nul
echo Xong. Mo lai Godot de no import lai icon.
pause
goto :eof
:mv
if exist "%~1" (
  ren "%~1" "%~2"
  if exist "%~1.import" del "%~1.import"
  echo %~1 -^> %~2
)
goto :eof
