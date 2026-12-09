param(
    [switch]$DryRun
)

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$ErrorActionPreference = "Continue"

$RepoRoot = Split-Path -Parent $PSScriptRoot
$TimeoutMs = 8000

function Find-AntigravityExe {
    $defaultExe = Join-Path $env:LOCALAPPDATA "Programs\antigravity\Antigravity.exe"
    if (Test-Path -LiteralPath $defaultExe) {
        return $defaultExe
    }

    $candidates = @(
        (Join-Path ([Environment]::GetFolderPath("Desktop")) "Antigravity.lnk"),
        (Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\Antigravity.lnk")
    )
    $wsh = New-Object -ComObject WScript.Shell
    foreach ($lnkPath in $candidates) {
        if (Test-Path -LiteralPath $lnkPath) {
            $target = $wsh.CreateShortcut($lnkPath).TargetPath
            if ($target -and (Test-Path -LiteralPath $target)) {
                return $target
            }
        }
    }
    return $null
}

function Invoke-GitWithTimeout {
    param(
        [string]$Arguments,
        [int]$WaitMs
    )

    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = "git"
    $psi.Arguments = $Arguments
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8

    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $psi

    [void]$proc.Start()
    $outTask = $proc.StandardOutput.ReadToEndAsync()
    $errTask = $proc.StandardError.ReadToEndAsync()

    $exited = $proc.WaitForExit($WaitMs)
    if (-not $exited) {
        try { $proc.Kill() } catch {}
        return @{
            TimedOut = $true
            ExitCode = -1
            Output   = ""
            Error    = ""
        }
    }

    $proc.WaitForExit()
    return @{
        TimedOut = $false
        ExitCode = $proc.ExitCode
        Output   = $outTask.GetAwaiter().GetResult().Trim()
        Error    = $errTask.GetAwaiter().GetResult().Trim()
    }
}

function Invoke-ContextMeterRecoveryCheck {
    param(
        [switch]$DryRun
    )

    $stateDir = Join-Path $env:LOCALAPPDATA "AntigravityContextMeter"
    $cliPath = Join-Path $stateDir "live-runtime\cli.js"
    $nodeCmd = Get-Command node -ErrorAction SilentlyContinue
    if (-not $nodeCmd -or -not (Test-Path -LiteralPath $cliPath)) {
        return
    }

    $runningProcs = Get-Process -Name "Antigravity" -ErrorAction SilentlyContinue
    if ($runningProcs -and (-not $DryRun)) {
        return
    }

    try {
        $checkRaw = (& $nodeCmd.Source $cliPath recover --check-only --json --state-dir $stateDir 2>$null) -join "`n"
        if ([string]::IsNullOrWhiteSpace($checkRaw)) {
            return
        }
        $checkRes = $checkRaw | ConvertFrom-Json
    }
    catch {
        return
    }

    $inspected = $checkRes.inspected
    if (-not $inspected) {
        return
    }

    $needsRecovery = [bool]$inspected.needsRecovery
    $blocked = [bool]($inspected.preflight -and $inspected.preflight.blocked)
    if ($needsRecovery -and (-not $blocked)) {
        if ($DryRun) {
            if ($runningProcs) {
                Write-Host "[DryRun] 检测到 Antigravity 已更新（版本 $($inspected.hostVersion)），当前客户端正在运行；实际启动且客户端未运行时将自动恢复中文界面与看板补丁。" -ForegroundColor Cyan
            }
            else {
                Write-Host "[DryRun] 检测到 Antigravity 已更新（版本 $($inspected.hostVersion)），实际启动且客户端未运行时将自动恢复中文界面与看板补丁。" -ForegroundColor Cyan
            }
            return
        }

        Write-Host "[恢复] 检测到 Antigravity 更新覆盖了中文界面/看板补丁，正在自动恢复..." -ForegroundColor Cyan
        try {
            & $nodeCmd.Source $cliPath recover --state-dir $stateDir
            if ($LASTEXITCODE -eq 0) {
                Write-Host "[恢复完成] 中文界面与看板补丁已恢复。" -ForegroundColor Green
            }
            else {
                Write-Host "[恢复提示] 自动恢复返回状态码 $LASTEXITCODE，将继续启动 Antigravity。" -ForegroundColor Yellow
            }
        }
        catch {
            Write-Host "[恢复提示] 自动恢复执行异常，将继续启动 Antigravity。" -ForegroundColor Yellow
        }
    }
    elseif ($DryRun) {
        Write-Host "[DryRun] 中文界面与看板补丁状态正常，无需恢复。" -ForegroundColor Green
    }
}

Write-Host "=== Antigravity 同步启动器 ===" -ForegroundColor Cyan

if (Get-Command git -ErrorAction SilentlyContinue) {
    $originUrl = (& git -C $RepoRoot remote get-url origin 2>$null)
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($originUrl)) {
        Write-Host "[提示] 尚未绑定 GitHub 远程仓库 (origin)，跳过拉取，直接启动。" -ForegroundColor Yellow
    }
    else {
        Write-Host "[同步] 正在检查 GitHub 最新习惯与技能 (最长等待 8 秒)..." -ForegroundColor Gray
        $gitArgs = "-C `"$RepoRoot`" -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=6 pull --rebase --autostash origin main"
        $res = Invoke-GitWithTimeout -Arguments $gitArgs -WaitMs $TimeoutMs

        if ($res.TimedOut) {
            Write-Host "[跳过同步] 连接 GitHub 超时（可能未连接 VPN），直接启动 Antigravity。" -ForegroundColor Yellow
        }
        elseif ($res.ExitCode -ne 0) {
            $gitDir = Join-Path $RepoRoot ".git"
            if ((Test-Path (Join-Path $gitDir "rebase-merge")) -or (Test-Path (Join-Path $gitDir "rebase-apply"))) {
                & git -C $RepoRoot rebase --abort 2>$null | Out-Null
            }
            Write-Host "[跳过同步] 拉取未成功（未连 VPN、远端为空或存在冲突），直接启动 Antigravity。" -ForegroundColor Yellow
            if (-not [string]::IsNullOrWhiteSpace($res.Error)) {
                Write-Host "  详情: $($res.Error)" -ForegroundColor DarkGray
            }
        }
        else {
            Write-Host "[同步完成] 配置已是最新。" -ForegroundColor Green
        }
    }
}
else {
    Write-Host "[提示] 未检测到 git 命令，跳过同步，直接启动。" -ForegroundColor Yellow
}

$exe = Find-AntigravityExe
if (-not $exe) {
    Write-Host "[错误] 未找到 Antigravity.exe，请确认是否已安装到默认路径或手动启动。" -ForegroundColor Red
    if (-not $DryRun) {
        Start-Sleep -Seconds 3
    }
    exit 1
}

Invoke-ContextMeterRecoveryCheck -DryRun:$DryRun

if ($DryRun) {
    Write-Host "[DryRun] 找到程序: $exe" -ForegroundColor Cyan
    Write-Host "[DryRun] 自检结束，未实际启动程序。" -ForegroundColor Green
    exit 0
}

Write-Host "[启动] 正在打开 Antigravity..." -ForegroundColor Cyan
Start-Process -FilePath $exe
exit 0
