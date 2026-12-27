@echo off
setlocal EnableExtensions EnableDelayedExpansion

rem ---- Save console code page, then switch to UTF-8 (keep ASCII-only above this line) ----
set "_OLDCP="
for /f "tokens=2 delims=:" %%A in ('chcp 2^>nul') do set "_OLDCP=%%A"
if not defined _OLDCP set "_OLDCP=936"
chcp 65001 >nul

rem ============================================================
rem  一键关闭 ACE 反作弊（AntiCheatExpert）
rem  适用系统：Windows 10 / 11
rem  功能：结束 ACE 进程 + 停止并禁用所有 ACE 服务/驱动 + 清理开机自启动
rem  用法：双击运行，会自动申请管理员权限；只停用不删文件
rem ============================================================
title 一键关闭 ACE 反作弊

rem ---- 没有管理员权限时，自动弹出 UAC 提权 ----
net session >nul 2>&1
if not errorlevel 1 goto :main

echo 正在请求管理员权限，请在弹出的窗口中点击“是”...
set "ACE_SELF=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "try { Start-Process -FilePath $env:ACE_SELF -Verb RunAs -ErrorAction Stop } catch { exit 1 }" >nul 2>&1
if errorlevel 1 goto :elevate_fail
exit /b 0

:elevate_fail
echo.
echo [失败] 没有拿到管理员权限，脚本没有执行。
echo        请右键本文件，选择“以管理员身份运行”。
echo.
pause
if defined _OLDCP chcp !_OLDCP! >nul
endlocal
exit /b 1

:main
cls
echo ============================================
echo    一键关闭 ACE 反作弊（AntiCheatExpert）
echo ============================================
echo.

set /a PROC_OK=0
set /a PROC_FAIL=0
set /a PASS_ALIVE=0
set /a SVC_TOTAL=0
set /a SVC_OK=0
set /a SVC_FAIL=0
set /a RUN_FOUND=0
set /a RUN_DEL=0
set "FAILED_LIST="

echo [1/4] 结束正在运行的 ACE 进程...
set "PASS=1"
call :kill_pass
if !PROC_OK! equ 0 echo   没有发现正在运行的 ACE 进程。
echo.

echo [2/4] 查找并处理 ACE 服务 / 驱动...
for /f "tokens=*" %%K in ('reg query "HKLM\SYSTEM\CurrentControlSet\Services" 2^>nul ^| findstr /i /r "\\ACE- \\ACE_ \\SGuard \\AntiCheatExpert"') do (
    for %%N in ("%%K") do set "SVC=%%~nxN"
    call :handle_service "!SVC!"
)
if !SVC_TOTAL! equ 0 (
    echo   没有发现 ACE 相关服务或驱动（可能没装过 ACE，或者已经被清理过了）。
) else (
    echo   共发现 !SVC_TOTAL! 个服务 / 驱动：处理成功 !SVC_OK! 个，失败 !SVC_FAIL! 个。
)
echo.

echo [3/4] 复查 ACE 进程...
set "PASS=2"
call :kill_pass
if !PASS_ALIVE! equ 0 echo   没有残留的 ACE 进程。
echo.

echo [4/4] 清理 ACE 开机自启动项...
call :clean_run "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run"
call :clean_run "HKLM\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run"
call :clean_run "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Run"
if !RUN_FOUND! equ 0 echo   没有发现 ACE 开机自启动项。
echo.

echo ============================================
echo   处理完成
echo ============================================
echo   服务 / 驱动：发现 !SVC_TOTAL! 个，成功 !SVC_OK! 个，失败 !SVC_FAIL! 个
echo   已结束进程：!PROC_OK! 个
if !PROC_FAIL! gtr 0 echo   未能结束的进程：!PROC_FAIL! 个
if !RUN_FOUND! gtr 0 echo   开机自启动项：发现 !RUN_FOUND! 个，已清理 !RUN_DEL! 个
if defined FAILED_LIST echo   处理失败的项目：!FAILED_LIST!
echo.
echo   说明：
echo    1. 出现“停止失败 / 未能结束”的项目，一般是被游戏占用或被驱动保护了，
echo       重启电脑后再运行一次本脚本即可。
echo    2. 再次启动腾讯系游戏（比如无畏契约、三角洲行动、鸣潮、和平精英等）时，
echo       游戏会自动把 ACE 重新装回来，需要重新运行本脚本。
echo    3. 本脚本只做停止和禁用，不删除任何文件；
echo       想恢复时，在“服务”里把对应项改回“手动”或“自动”，或在游戏里修复 ACE 即可。
echo ============================================
echo.
pause
if defined _OLDCP chcp !_OLDCP! >nul
endlocal
exit /b 0

rem ============================================================
rem  子程序：结束当前所有名字以 ACE- / SGuard / AntiCheatExpert 开头的进程
rem ============================================================
:kill_pass
set "PREV="
set /a PASS_ALIVE=0
for /f "tokens=1 delims=," %%A in ('tasklist /fo csv /nh 2^>nul ^| sort') do call :maybe_kill "%%~A"
exit /b

:maybe_kill
set "PN=%~1"
if not defined PN exit /b
if /i "!PN!"=="!PREV!" exit /b
set "PREV=!PN!"
if /i "!PN:~0,4!"=="ACE-" goto :mk_kill
if /i "!PN:~0,6!"=="SGuard" goto :mk_kill
if /i "!PN:~0,15!"=="AntiCheatExpert" goto :mk_kill
exit /b

:mk_kill
taskkill /f /im "!PN!" >nul 2>&1
call :still_alive
if errorlevel 1 goto :mk_dead
ping -n 2 127.0.0.1 >nul
call :still_alive
if errorlevel 1 goto :mk_dead
if "!PASS!"=="2" (
    echo   [未能结束] !PN! （可能被驱动保护，重启电脑后再运行一次）
    set /a PROC_FAIL+=1
    set /a PASS_ALIVE+=1
) else (
    echo   [暂未结束] !PN! （停止服务后会再试一次）
)
exit /b

:mk_dead
echo   [已结束] !PN!
set /a PROC_OK+=1
exit /b

:still_alive
tasklist /fi "imagename eq !PN!" /nh 2>nul | find /i "!PN!" >nul
exit /b

rem ============================================================
rem  子程序：停止并禁用单个服务 / 驱动
rem ============================================================
:handle_service
set "SVC=%~1"
set /a SVC_TOTAL+=1

rem 先尝试停止（1062=本来就没运行）
sc stop "!SVC!" >nul 2>&1
set "STOP_EC=!errorlevel!"

rem 再设为“禁用”，开机和手动都起不来
sc config "!SVC!" start= disabled >nul 2>&1
set "CFG_EC=!errorlevel!"

if "!CFG_EC!"=="0" goto :hs_cfg_ok
if "!CFG_EC!"=="1072" (
    echo   [已标记删除] !SVC! （重启电脑后生效）
    set /a SVC_OK+=1
    exit /b
)
echo   [禁用失败] !SVC! （错误码 !CFG_EC!）
set /a SVC_FAIL+=1
if defined FAILED_LIST (set "FAILED_LIST=!FAILED_LIST!、!SVC!") else (set "FAILED_LIST=!SVC!")
exit /b

:hs_cfg_ok
set /a SVC_OK+=1
if "!STOP_EC!"=="0" (
    echo   [已处理] !SVC! - 已停止并禁用
    exit /b
)
if "!STOP_EC!"=="1062" (
    echo   [已处理] !SVC! - 本来就没运行，已设为禁用
    exit /b
)
echo   [已禁用] !SVC! - 停止失败（错误码 !STOP_EC!，可能正被游戏占用，重启电脑后生效）
exit /b

rem ============================================================
rem  子程序：清理 Run 注册表里名字带 ACE / SGuard / AntiCheatExpert 的自启动项
rem ============================================================
:clean_run
set "RKEY=%~1"
reg query "!RKEY!" >nul 2>&1
if errorlevel 1 exit /b
for /f "tokens=1" %%V in ('reg query "!RKEY!" 2^>nul ^| findstr /i "ACE- SGuard AntiCheatExpert"') do (
    call :del_run_value "!RKEY!" "%%V"
)
exit /b

:del_run_value
set "VKEY=%~1"
set "VNAME=%~2"
if /i "!VNAME:~0,5!"=="HKEY_" exit /b
set /a RUN_FOUND+=1
reg delete "!VKEY!" /v "!VNAME!" /f >nul 2>&1
if errorlevel 1 (
    echo   [删除失败] !VNAME!
) else (
    echo   [已清理] !VNAME!
    set /a RUN_DEL+=1
)
exit /b