@echo off
setlocal
pushd "%~dp0.." || exit /b 1
if not exist project.godot goto fail
findstr /L /C:"3.8.0" project.godot >nul || goto fail
for %%i in (be_dua ban_khi gojo meo_chop nu_hoang_nile sao_bang stitch thuyen_truong_so) do (
  if not exist "assets\pho_hoi\cast38\%%i.glb" goto fail
  if not exist "assets\pho_hoi\faces38\%%i.png" goto fail
)
set "dest=..\CoTyPhu_backup_v37_%RANDOM%_%RANDOM%"
if exist "%dest%" goto fail
mkdir "%dest%\characters" || goto fail
mkdir "%dest%\portraits" || goto fail
for %%i in (co_ba.glb dai_gia.glb dau_bep.glb doanh_nhan.glb hoa_si.glb meo_than_tai.glb ninja.glb nong_dan.glb rai_ca.glb robot.glb sinh_vien.glb thuy_thu.glb) do (
  if exist "assets\pho_hoi\characters\%%i" move /-Y "assets\pho_hoi\characters\%%i" "%dest%\characters\" >nul || goto fail
  if exist "assets\pho_hoi\characters\%%i.import" move /-Y "assets\pho_hoi\characters\%%i.import" "%dest%\characters\" >nul || goto fail
)
for %%i in (co_ba.png dai_gia.png dau_bep.png doanh_nhan.png hoa_si.png meo_than_tai.png ninja.png nong_dan.png rai_ca.png robot.png sinh_vien.png thuy_thu.png) do (
  if exist "assets\pho_hoi\portraits\%%i" move /-Y "assets\pho_hoi\portraits\%%i" "%dest%\portraits\" >nul || goto fail
  if exist "assets\pho_hoi\portraits\%%i.import" move /-Y "assets\pho_hoi\portraits\%%i.import" "%dest%\portraits\" >nul || goto fail
)
echo Done. Backup in %dest%
popd
pause
exit /b 0
:fail
echo Check patch v3.8.0, permissions and backup. No files are deleted.
popd
pause
exit /b 1
