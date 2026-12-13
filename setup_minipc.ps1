param(
    [string]$GitHubToken = $env:GITHUB_TOKEN,
    [string]$InstallDir = "$env:USERPROFILE\xteink-comic-sync",
    [string]$CronTime = "06:00"
)

$ErrorActionPreference = "Stop"

Write-Host "=== [1/6] Kiểm tra Git & Python trên Windows MiniPC ===" -ForegroundColor Cyan
if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Write-Host "Đang cài đặt Git..." -ForegroundColor Yellow
    winget install --id Git.Git --accept-package-agreements --accept-source-agreements --silent
    $env:Path = [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path", "User")
}
if (-not (Get-Command python -ErrorAction SilentlyContinue)) {
    Write-Host "Đang cài đặt Python 3.12..." -ForegroundColor Yellow
    winget install --id Python.Python.3.12 --accept-package-agreements --accept-source-agreements --silent
    $env:Path = [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path", "User")
}

Write-Host "=== [2/6] Cài đặt thư viện Python (curl-cffi, requests) ===" -ForegroundColor Cyan
python -m pip install --upgrade pip --quiet
python -m pip install curl-cffi requests --quiet

Write-Host "=== [3/6] Clone / Cập nhật repo xteink-comic-sync ===" -ForegroundColor Cyan
if (Test-Path "$InstallDir\.git") {
    Push-Location $InstallDir
    git pull --rebase --autostash origin main
    Pop-Location
} else {
    git clone https://github.com/KonKuKon/xteink-comic-sync.git $InstallDir
}

Push-Location $InstallDir

Write-Host "=== [4/6] Cấu hình GitHub Token (.gh_token) ===" -ForegroundColor Cyan
if ([string]::IsNullOrWhiteSpace($GitHubToken) -and (Test-Path ".gh_token")) {
    $GitHubToken = (Get-Content ".gh_token" -Raw).Trim()
}
if ([string]::IsNullOrWhiteSpace($GitHubToken)) {
    $GitHubToken = Read-Host "Nhập GitHub Personal Access Token (ghp_...)"
}
if (-not [string]::IsNullOrWhiteSpace($GitHubToken)) {
    Set-Content -Path ".gh_token" -Value $GitHubToken.Trim() -NoNewline -Encoding UTF8
    [System.Environment]::SetEnvironmentVariable("GITHUB_TOKEN", $GitHubToken.Trim(), "User")
} else {
    Write-Warning "Chưa có GITHUB_TOKEN! sync_comics.py sẽ không thể upload lên GitHub Release."
}

Write-Host "=== [5/6] Tạo run_sync.bat & Task Scheduler (chạy mỗi ngày lúc $CronTime) ===" -ForegroundColor Cyan
$batContent = @"
@echo off
cd /d "%~dp0"
git pull --rebase --autostash origin main >> "%~dp0sync_comics.log" 2>&1
python sync_comics.py >> "%~dp0sync_comics.log" 2>&1
"@
Set-Content -Path "$InstallDir\run_sync.bat" -Value $batContent -Encoding ASCII

$taskName = "XteinkComicSyncDaily"
$action = New-ScheduledTaskAction -Execute "cmd.exe" -Argument "/c `"$InstallDir\run_sync.bat`"" -WorkingDirectory $InstallDir
$trigger = New-ScheduledTaskTrigger -Daily -At $CronTime
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Hours 2)
Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Settings $settings -Description "Tu dong tai truyen va day len GitHub Release moi ngay luc $CronTime" -Force | Out-Null

Write-Host "=== [6/6] Chạy thử đồng bộ ngay bây giờ ===" -ForegroundColor Green
python sync_comics.py

Pop-Location
Write-Host ""
Write-Host "==============================================================================" -ForegroundColor Green
Write-Host "  HOÀN TẤT SETUP MINIPC WINDOWS!" -ForegroundColor Green
Write-Host "  - Thư mục: $InstallDir" -ForegroundColor Green
Write-Host "  - Lịch chạy tự động (Task Scheduler): '$taskName' mỗi ngày lúc $CronTime" -ForegroundColor Green
Write-Host "  - Log: $InstallDir\sync_comics.log" -ForegroundColor Green
Write-Host "==============================================================================" -ForegroundColor Green
