[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$ErrorActionPreference = "Stop"

$RepoRoot = Split-Path -Parent $PSScriptRoot
$ConfigRoot = Join-Path $env:USERPROFILE ".gemini\config"
$PluginsRoot = Join-Path $ConfigRoot "plugins"

New-Item -ItemType Directory -Force -Path $ConfigRoot, $PluginsRoot | Out-Null

$Timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$BackupRoot = Join-Path $env:USERPROFILE ".gemini_config_backup_$Timestamp"
$script:BackupCreated = $false

function Ensure-BackupRoot {
    if (-not $script:BackupCreated) {
        New-Item -ItemType Directory -Force -Path $BackupRoot | Out-Null
        $script:BackupCreated = $true
    }
}

function Normalize-PathString([string]$PathValue) {
    if ([string]::IsNullOrWhiteSpace($PathValue)) { return "" }
    return $PathValue.TrimEnd('\', '/').ToLowerInvariant()
}

function Bind-Junction {
    param(
        [Parameter(Mandatory = $true)][string]$LinkPath,
        [Parameter(Mandatory = $true)][string]$TargetPath,
        [Parameter(Mandatory = $true)][string]$BackupName
    )

    if (-not (Test-Path -LiteralPath $TargetPath)) {
        throw "目标目录不存在: $TargetPath"
    }

    $resolvedTarget = Normalize-PathString (Resolve-Path -LiteralPath $TargetPath).Path
    $existing = Get-Item -LiteralPath $LinkPath -Force -ErrorAction SilentlyContinue

    if ($null -ne $existing) {
        if ($existing.LinkType -eq "Junction") {
            $currentTarget = ""
            if ($existing.Target) {
                $firstTarget = if ($existing.Target -is [array]) { $existing.Target[0] } else { [string]$existing.Target }
                $currentTarget = Normalize-PathString $firstTarget
            }
            if ($currentTarget -eq $resolvedTarget) {
                Write-Host "[已绑定] $LinkPath -> $TargetPath" -ForegroundColor Green
                return
            }
            Write-Host "[更新联接] 移除旧联接: $LinkPath" -ForegroundColor Yellow
            cmd /c "rmdir `"$LinkPath`""
            if ($LASTEXITCODE -ne 0) {
                throw "无法移除旧联接: $LinkPath"
            }
        }
        else {
            Ensure-BackupRoot
            $backupDest = Join-Path $BackupRoot $BackupName
            Write-Host "[备份原目录] $LinkPath -> $backupDest" -ForegroundColor Cyan
            Move-Item -LiteralPath $LinkPath -Destination $backupDest -Force
        }
    }

    $parentDir = Split-Path -Parent $LinkPath
    if (-not (Test-Path -LiteralPath $parentDir)) {
        New-Item -ItemType Directory -Force -Path $parentDir | Out-Null
    }

    cmd /c "mklink /J `"$LinkPath`" `"$TargetPath`"" | Out-Null
    if ($LASTEXITCODE -ne 0) {
        throw "创建目录联接失败: $LinkPath -> $TargetPath"
    }

    $verify = Get-Item -LiteralPath $LinkPath -Force -ErrorAction SilentlyContinue
    if ($null -eq $verify -or $verify.LinkType -ne "Junction") {
        throw "目录联接校验失败: $LinkPath"
    }
    Write-Host "[绑定成功] $LinkPath -> $TargetPath" -ForegroundColor Green
}

Write-Host "=== 开始绑定 Antigravity 个人配置 ===" -ForegroundColor Cyan
Write-Host "仓库路径: $RepoRoot"

Bind-Junction -LinkPath (Join-Path $ConfigRoot "rules") -TargetPath (Join-Path $RepoRoot "rules") -BackupName "rules"
Bind-Junction -LinkPath (Join-Path $ConfigRoot "skills") -TargetPath (Join-Path $RepoRoot "skills") -BackupName "skills"
Bind-Junction -LinkPath (Join-Path $PluginsRoot "antigravity-zh-prompt") -TargetPath (Join-Path $RepoRoot "plugins\antigravity-zh-prompt") -BackupName "antigravity-zh-prompt"

# 检查本地 Git 提交身份（仅在全局和本地均未设置时补充默认值）
if (Get-Command git -ErrorAction SilentlyContinue) {
    $gitName = (& git -C $RepoRoot config user.name 2>$null)
    $gitEmail = (& git -C $RepoRoot config user.email 2>$null)
    if ([string]::IsNullOrWhiteSpace($gitName)) {
        & git -C $RepoRoot config user.name "AntigravityUser"
        Write-Host "[Git] 已为本仓库设置默认 user.name = AntigravityUser" -ForegroundColor Gray
    }
    if ([string]::IsNullOrWhiteSpace($gitEmail)) {
        & git -C $RepoRoot config user.email "antigravity@local.sync"
        Write-Host "[Git] 已为本仓库设置默认 user.email = antigravity@local.sync" -ForegroundColor Gray
    }
}

# 创建桌面快捷方式
$DesktopDir = [Environment]::GetFolderPath("Desktop")
$WshShell = New-Object -ComObject WScript.Shell
$AntigravityExe = Join-Path $env:LOCALAPPDATA "Programs\antigravity\Antigravity.exe"

$LaunchShortcutPath = Join-Path $DesktopDir "Antigravity (同步启动).lnk"
$LaunchShortcut = $WshShell.CreateShortcut($LaunchShortcutPath)
$LaunchShortcut.TargetPath = Join-Path $RepoRoot "scripts\launch_with_sync.bat"
$LaunchShortcut.WorkingDirectory = Join-Path $RepoRoot "scripts"
$LaunchShortcut.Description = "先尝试从 GitHub 拉取最新习惯与技能，再启动 Antigravity"
if (Test-Path -LiteralPath $AntigravityExe) {
    $LaunchShortcut.IconLocation = "$AntigravityExe,0"
}
$LaunchShortcut.Save()
Write-Host "[快捷方式] 已创建: $LaunchShortcutPath" -ForegroundColor Green

$PushShortcutPath = Join-Path $DesktopDir "同步反重力习惯到GitHub.lnk"
$PushShortcut = $WshShell.CreateShortcut($PushShortcutPath)
$PushShortcut.TargetPath = Join-Path $RepoRoot "scripts\push_sync.bat"
$PushShortcut.WorkingDirectory = Join-Path $RepoRoot "scripts"
$PushShortcut.Description = "将本机修改的规则、技能与插件推送到 GitHub 私有仓库"
$PushShortcut.IconLocation = "$env:SystemRoot\System32\SHELL32.dll,238"
$PushShortcut.Save()
Write-Host "[快捷方式] 已创建: $PushShortcutPath" -ForegroundColor Green

if ($script:BackupCreated) {
    Write-Host "[备份位置] 本机原有配置已安全备份至: $BackupRoot" -ForegroundColor Cyan
}

Write-Host "=== 本机绑定完成 ===" -ForegroundColor Green
