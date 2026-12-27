@echo off
chcp 65001 >nul
title Windows 自动更新一键管理工具 v3.0

:: 检查管理员权限 (fltmc 兼容 Win10/11 家庭版与专业版)
fltmc >nul 2>&1
if %errorlevel% equ 0 goto :is_admin

echo.
echo [提示] 正在请求管理员权限，请在弹出的窗口中点击“是”...
set "_BAT_PATH=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "try { Start-Process -FilePath $env:_BAT_PATH -Verb RunAs -ErrorAction Stop } catch { exit 1 }"
if %errorlevel% equ 0 exit /b

echo.
echo [错误] 自动获取管理员权限失败（可能点了“否”，或被安全软件拦截）。
echo 请手动操作：右键本文件，选择“以管理员身份运行”。
echo.
pause
exit /b

:is_admin
:menu
call :check_status
cls
echo ============================================================
echo          Windows 自动更新 一键管理工具 (v3.0)
echo            支持 Windows 10 / 11 家庭版与专业版
echo ============================================================
echo.
echo   【当前系统实时状态】
echo     - 更新暂停设置 : %ST_PAUSE%
echo     - 组策略禁用项 : %ST_POLICY%
echo     - 更新核心服务 : %ST_SVC% / %ST_RUN%
echo     - 待重启更新项 : %ST_PENDING%
echo     - 综合判定结果 : %ST_SUMMARY%
echo.
echo ------------------------------------------------------------
echo   [1] 温和禁用自动更新 (推荐: 暂停至2035年, 设置页不报错/不卡关机)
echo   [2] 强制锁死更新服务 (同时禁用服务, 设置页会报错/可能影响商店)
echo   [3] 一键恢复默认更新 (如卡死“更新并关机”, 请先选此项恢复!)
echo   [4] 仅刷新当前状态
echo   [5] 打开“Windows 更新”系统设置页 (肉眼核对)
echo   [0] 退出
echo ------------------------------------------------------------
echo.
set "choice="
set /p "choice=请输入选项数字并按回车 (1/2/3/4/5/0): "
if defined choice set "choice=%choice: =%"

if "%choice%"=="1" goto :disable_gentle
if "%choice%"=="2" goto :disable_hard
if "%choice%"=="3" goto :enable_update
if "%choice%"=="4" goto :menu
if "%choice%"=="5" goto :open_settings
if "%choice%"=="0" exit /b
echo.
echo 输入无效，请重新输入 0-5 之间的数字。
timeout /t 2 >nul
goto :menu

:open_settings
start ms-settings:windowsupdate
goto :menu

:check_status
set "ST_POLICY=未设置 / 默认允许"
set "FLAG_POLICY=0"
reg query "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" /v NoAutoUpdate 2>nul | findstr /i "0x1" >nul
if %errorlevel% equ 0 set "ST_POLICY=已禁用 [NoAutoUpdate=1]"
if %errorlevel% equ 0 set "FLAG_POLICY=1"

set "ST_PAUSE=未暂停"
set "FLAG_PAUSE=0"
for /f "tokens=2,*" %%a in ('reg query "HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" /v PauseUpdatesExpiryTime 2^>nul ^| findstr /i "PauseUpdatesExpiryTime"') do (
    set "ST_PAUSE=已暂停至 %%b"
    set "FLAG_PAUSE=1"
)

set "ST_SVC=未知"
set "FLAG_SVC=0"
for /f "tokens=3" %%a in ('reg query "HKLM\SYSTEM\CurrentControlSet\Services\wuauserv" /v Start 2^>nul ^| findstr /i "REG_DWORD"') do (
    if /i "%%a"=="0x4" set "ST_SVC=已强制禁用"
    if /i "%%a"=="0x4" set "FLAG_SVC=1"
    if /i "%%a"=="0x3" set "ST_SVC=手动 / 默认"
    if /i "%%a"=="0x2" set "ST_SVC=自动"
)

set "ST_RUN=已停止"
sc query wuauserv 2>nul | findstr /i "RUNNING" >nul
if %errorlevel% equ 0 set "ST_RUN=运行中"

set "ST_PENDING=无"
set "FLAG_PENDING=0"
reg query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired" >nul 2>&1
if %errorlevel% equ 0 set "ST_PENDING=【警告: 当前存在待重启完成的更新!】"
if %errorlevel% equ 0 set "FLAG_PENDING=1"

set "ST_SUMMARY=正常启用中 [系统默认]"
if "%FLAG_POLICY%"=="1" set "ST_SUMMARY=已部分禁用"
if "%FLAG_PAUSE%"=="1" set "ST_SUMMARY=【已温和禁用 - 暂停至2035年】"
if "%FLAG_SVC%"=="1" set "ST_SUMMARY=【已强制锁死 - 服务已禁用】"
goto :eof

:disable_gentle
echo.
if "%FLAG_PENDING%"=="1" (
    echo [提醒] 检测到系统当前已有“待重启完成”的更新！
    echo        建议先正常重启一次让它收尾，避免关机按钮一直显示“更新并关机”。
    echo.
)
echo [1/2] 正在写入系统更新暂停至 2035 年与组策略配置...
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" /v NoAutoUpdate /t REG_DWORD /d 1 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" /v AUOptions /t REG_DWORD /d 2 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" /v NoAutoRebootWithLoggedOnUsers /t REG_DWORD /d 1 /f >nul 2>&1

reg add "HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" /v FlightSettingsMaxPauseDays /t REG_DWORD /d 3650 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" /v PauseUpdatesStartTime /t REG_SZ /d "2026-01-01T00:00:00Z" /f >nul 2>&1
reg add "HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" /v PauseUpdatesExpiryTime /t REG_SZ /d "2035-12-31T00:00:00Z" /f >nul 2>&1
reg add "HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" /v PauseFeatureUpdatesStartTime /t REG_SZ /d "2026-01-01T00:00:00Z" /f >nul 2>&1
reg add "HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" /v PauseFeatureUpdatesEndTime /t REG_SZ /d "2035-12-31T00:00:00Z" /f >nul 2>&1
reg add "HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" /v PauseQualityUpdatesStartTime /t REG_SZ /d "2026-01-01T00:00:00Z" /f >nul 2>&1
reg add "HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" /v PauseQualityUpdatesEndTime /t REG_SZ /d "2035-12-31T00:00:00Z" /f >nul 2>&1
echo       - 暂停更新至 2035 年与组策略写入完成

echo [2/2] 正在保持 wuauserv 为正常手动模式 (避免设置页报错与卡关机)...
sc config wuauserv start= demand >nul 2>&1
echo       - wuauserv 已保持为手动模式，微软商店与系统设置页均可正常打开

call :check_status
echo.
echo ============================================================
echo [完成] 温和禁用已生效！最新状态：%ST_SUMMARY%
echo        更新暂停设置：%ST_PAUSE%
echo        更新核心服务：%ST_SVC% / %ST_RUN%
echo 提示：可返回菜单按 [5] 打开系统设置，看到“已暂停至 2035”即生效。
echo ============================================================
echo.
pause
goto :menu

:disable_hard
echo.
if "%FLAG_PENDING%"=="1" (
    echo ============================================================
    echo [高危警告] 检测到系统已有“待重启完成”的更新！
    echo 如果现在强行禁用 wuauserv 服务，会导致“更新并关机”无限循环！
    echo 强烈建议：先选 [3] 恢复并重启一次收尾，再来禁用！
    echo ============================================================
    set "confirm="
    set /p "confirm=仍要强行禁用服务吗? (输入 y 继续, 直接回车取消): "
    if /i not "%confirm%"=="y" goto :menu
)

echo [1/3] 正在写入系统更新暂停与组策略配置...
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" /v NoAutoUpdate /t REG_DWORD /d 1 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" /v AUOptions /t REG_DWORD /d 2 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" /v NoAutoRebootWithLoggedOnUsers /t REG_DWORD /d 1 /f >nul 2>&1

reg add "HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" /v FlightSettingsMaxPauseDays /t REG_DWORD /d 3650 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" /v PauseUpdatesStartTime /t REG_SZ /d "2026-01-01T00:00:00Z" /f >nul 2>&1
reg add "HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" /v PauseUpdatesExpiryTime /t REG_SZ /d "2035-12-31T00:00:00Z" /f >nul 2>&1
reg add "HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" /v PauseFeatureUpdatesStartTime /t REG_SZ /d "2026-01-01T00:00:00Z" /f >nul 2>&1
reg add "HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" /v PauseFeatureUpdatesEndTime /t REG_SZ /d "2035-12-31T00:00:00Z" /f >nul 2>&1
reg add "HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" /v PauseQualityUpdatesStartTime /t REG_SZ /d "2026-01-01T00:00:00Z" /f >nul 2>&1
reg add "HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" /v PauseQualityUpdatesEndTime /t REG_SZ /d "2035-12-31T00:00:00Z" /f >nul 2>&1

echo [2/3] 正在停止并禁用 Windows Update 服务...
sc stop wuauserv >nul 2>&1
sc config wuauserv start= disabled >nul 2>&1
if %errorlevel% equ 0 (echo       - wuauserv 服务禁用：成功) else (echo       - wuauserv 服务禁用：失败)
sc stop UsoSvc >nul 2>&1
sc config UsoSvc start= disabled >nul 2>&1
if %errorlevel% equ 0 (echo       - UsoSvc 服务禁用：成功) else (echo       - UsoSvc 受系统保护：已跳过，不影响主效果)

echo [3/3] 正在禁用自动更新计划任务...
schtasks /Change /TN "\Microsoft\Windows\WindowsUpdate\Scheduled Start" /Disable >nul 2>&1

call :check_status
echo.
echo ============================================================
echo [完成] 强制锁死完成！最新状态：%ST_SUMMARY%
echo 提示：此模式下打开“Windows 更新”设置页显示出错属正常现象。
echo       如出现异常或需使用微软商店，请选 [3] 恢复或改用 [1] 温和禁用。
echo ============================================================
echo.
pause
goto :menu

:enable_update
echo.
echo [1/3] 正在清理自动更新禁用与暂停配置...
reg delete "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" /v NoAutoUpdate /f >nul 2>&1
reg delete "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" /v AUOptions /f >nul 2>&1
reg delete "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" /v NoAutoRebootWithLoggedOnUsers /f >nul 2>&1

reg delete "HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" /v FlightSettingsMaxPauseDays /f >nul 2>&1
reg delete "HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" /v PauseUpdatesStartTime /f >nul 2>&1
reg delete "HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" /v PauseUpdatesExpiryTime /f >nul 2>&1
reg delete "HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" /v PauseFeatureUpdatesStartTime /f >nul 2>&1
reg delete "HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" /v PauseFeatureUpdatesEndTime /f >nul 2>&1
reg delete "HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" /v PauseQualityUpdatesStartTime /f >nul 2>&1
reg delete "HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" /v PauseQualityUpdatesEndTime /f >nul 2>&1
echo       - 暂停更新与组策略已清理

echo [2/3] 正在恢复并唤醒 Windows Update 服务...
sc config wuauserv start= demand >nul 2>&1
sc start wuauserv >nul 2>&1
sc config UsoSvc start= auto >nul 2>&1
sc start UsoSvc >nul 2>&1
echo       - wuauserv 与 UsoSvc 服务已恢复

echo [3/3] 正在恢复自动更新计划任务...
schtasks /Change /TN "\Microsoft\Windows\WindowsUpdate\Scheduled Start" /Enable >nul 2>&1

call :check_status
echo.
echo ============================================================
echo [完成] 已恢复默认！最新状态：%ST_SUMMARY%
echo        更新核心服务：%ST_SVC% / %ST_RUN%
echo        待重启更新项：%ST_PENDING%
echo.
echo 【如果当前卡死在“更新并关机”循环】：
echo   现在服务已恢复，请直接点一次“更新并重启”，让已下载的更新
echo   正常完成收尾即可解开循环；开机后再选 [1] 温和禁用即可！
echo ============================================================
echo.
pause
goto :menu