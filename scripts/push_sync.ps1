[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$ErrorActionPreference = "Stop"

$RepoRoot = Split-Path -Parent $PSScriptRoot

Write-Host "=== 同步 Antigravity 个人配置到 GitHub ===" -ForegroundColor Cyan
Write-Host "本地仓库: $RepoRoot" -ForegroundColor Gray

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Write-Host "[错误] 未检测到 git 命令，请先安装 Git。" -ForegroundColor Red
    exit 1
}

$originUrl = (& git -C $RepoRoot remote get-url origin 2>$null)
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($originUrl)) {
    Write-Host ""
    Write-Host "当前仓库尚未绑定 GitHub 远程仓库。" -ForegroundColor Yellow
    Write-Host "请先在 GitHub 新建一个 Private（私有）空仓库，然后复制 HTTPS 地址。"
    Write-Host "示例: https://github.com/你的用户名/antigravity-config.git" -ForegroundColor Gray
    Write-Host ""
    $inputUrl = (Read-Host "请粘贴 GitHub 仓库 HTTPS 地址并按回车").Trim()
    if ([string]::IsNullOrWhiteSpace($inputUrl)) {
        Write-Host "[取消] 未输入仓库地址，已退出。" -ForegroundColor Yellow
        exit 1
    }
    if ($inputUrl -notmatch '^https?://|^git@') {
        Write-Host "[错误] 地址格式看起来不正确: $inputUrl" -ForegroundColor Red
        exit 1
    }
    & git -C $RepoRoot remote add origin $inputUrl
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[错误] 绑定远程仓库失败。" -ForegroundColor Red
        exit 1
    }
    $originUrl = $inputUrl
    Write-Host "[完成] 已绑定远程仓库: $originUrl" -ForegroundColor Green
}
else {
    Write-Host "远程仓库: $originUrl" -ForegroundColor Gray
}

# 检查工作区改动并自动提交
$status = & git -C $RepoRoot status --porcelain
if (-not [string]::IsNullOrWhiteSpace(($status -join ""))) {
    Write-Host "[提交] 检测到本地配置变更，正在提交..." -ForegroundColor Cyan
    & git -C $RepoRoot add -A
    $msg = "sync: $(Get-Date -Format 'yyyy-MM-dd HH:mm') from $env:COMPUTERNAME"
    & git -C $RepoRoot commit -m $msg
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[错误] 本地 git commit 失败。" -ForegroundColor Red
        exit 1
    }
}
else {
    Write-Host "[提交] 本地无新增修改。" -ForegroundColor Gray
}

# 检查远端是否已有 main 分支
Write-Host "[检查] 正在连接 GitHub（若未连 VPN 请先开启 VPN；首次推送会弹出浏览器授权）..." -ForegroundColor Cyan
$remoteHead = (& git -C $RepoRoot ls-remote --heads origin main 2>&1)
if ($LASTEXITCODE -ne 0) {
    Write-Host "[错误] 无法连接到 GitHub，请确认已开启 VPN 且仓库地址/权限正确。" -ForegroundColor Red
    Write-Host ($remoteHead -join "`n") -ForegroundColor DarkGray
    exit 1
}

if (-not [string]::IsNullOrWhiteSpace(($remoteHead -join ""))) {
    Write-Host "[拉取] 远端已有提交，先执行 rebase 合并..." -ForegroundColor Cyan
    & git -C $RepoRoot pull --rebase origin main
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[错误] 拉取合并时发生冲突或失败，请检查后重试。" -ForegroundColor Red
        exit 1
    }
}

Write-Host "[推送] 正在推送到 GitHub (origin main)..." -ForegroundColor Cyan
& git -C $RepoRoot push -u origin main
if ($LASTEXITCODE -ne 0) {
    Write-Host "[错误] 推送失败，请检查网络或 GitHub 登录授权。" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "[成功] 你的个人规则、Skills 与插件已成功同步到 GitHub！" -ForegroundColor Green
