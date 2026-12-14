# 海马体记忆系统 — Windows PowerShell 安装脚本 (v2.4)
#
# 用法:
#   .\install.ps1         # 安装到所有检测到的目标位置
#   .\install.ps1 -Sync   # 检测 repo 与已安装副本的 drift（仅报告不修复）
#
# 已支持平台:
#   - Claude Code: $HOME\.claude\commands\
#   - OpenCode:    $HOME\.config\opencode\commands\
#
# 注意：本脚本使用 .NET File API / Get-FileHash cmdlet，**避免** PS 5.1 + zh-CN locale 下
#       的双重编码陷阱（Get-Content 默认 GBK 读 UTF-8 + Set-Content -Encoding UTF8 写 BOM）。

param([switch]$Sync)

$ErrorActionPreference = 'Stop'

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$SrcDir = Join-Path $ScriptDir 'commands'

# ---- 检测目标路径（按优先级排序） ----
$Targets = New-Object System.Collections.Generic.List[string]

if (Test-Path -LiteralPath (Join-Path $HOME '.claude')) {
    [void]$Targets.Add((Join-Path $HOME '.claude\commands'))
}

if (Test-Path -LiteralPath (Join-Path $HOME '.config\opencode')) {
    [void]$Targets.Add((Join-Path $HOME '.config\opencode\commands'))
}

# ---- helpers ----
function Get-FileSha256 {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
}

# ---- sync 子命令 ----
if ($Sync) {
    Write-Host '=== hippocampus skill drift 检测 (sync) ===' -ForegroundColor Cyan
    Write-Host ''
    Write-Host '检测路径：'
    foreach ($t in $Targets) { Write-Host "  - $t" }
    Write-Host ''

    $drift = 0
    $inSync = 0
    $missing = 0

    Get-ChildItem -LiteralPath $SrcDir -Filter '*.md' | ForEach-Object {
        $srcFile = $_.FullName
        $fname = $_.Name
        $repoHash = Get-FileSha256 -Path $srcFile
        $repoSize = $_.Length

        foreach ($target in $Targets) {
            $installed = Join-Path $target $fname
            if (Test-Path -LiteralPath $installed) {
                $installedHash = Get-FileSha256 -Path $installed
                $installedSize = (Get-Item -LiteralPath $installed).Length
                $installedTime = (Get-Item -LiteralPath $installed).LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss')

                if ($installedHash -eq $repoHash) {
                    Write-Host "[OK SYNC]   $installed" -ForegroundColor Green
                    Write-Host "    repo:    sha256=$repoHash size=$repoSize"
                    Write-Host "    install: sha256=$installedHash size=$installedSize time=$installedTime"
                    $inSync++
                } else {
                    Write-Host "[!! DRIFT]  $installed" -ForegroundColor Red
                    Write-Host "    repo:    sha256=$repoHash size=$repoSize"
                    Write-Host "    install: sha256=$installedHash size=$installedSize time=$installedTime"
                    $drift++
                }
            } else {
                Write-Host "[?? MISSING] $installed" -ForegroundColor Yellow
                $missing++
            }
            Write-Host ''
        }
    }

    Write-Host '=== 汇总 ===' -ForegroundColor Cyan
    Write-Host "  in-sync:  $inSync"
    Write-Host "  drift:    $drift"
    Write-Host "  missing:  $missing"
    Write-Host ''

    if ($drift -gt 0 -or $missing -gt 0) {
        Write-Host '检测到 drift 或 missing。如需对齐，运行 .\install.ps1 重新部署。' -ForegroundColor Yellow
        Write-Host ''
        Write-Host '注意：sync 仅本地报告。多机器部署需在每台机器手动跑 install.sh / install.ps1。'
        Write-Host '      sync 不会跨机器同步——这是有意为之，避免覆盖远端机器的不确定状态。'
        exit 1
    } else {
        Write-Host '所有安装副本与 repo 一致。' -ForegroundColor Green
        exit 0
    }
}

# ---- 正常安装模式 ----
Write-Host '=== hippocampus skill 安装 (v2.4, Windows PS) ===' -ForegroundColor Cyan
Write-Host ''

if ($Targets.Count -eq 0) {
    Write-Host '[警告] 未检测到 Claude Code 或 OpenCode 目录。' -ForegroundColor Yellow
    Write-Host '        将尝试创建 ~/.claude/commands 作为默认目标。'
    Write-Host ''
    [void]$Targets.Add((Join-Path $HOME '.claude\commands'))
}

foreach ($target in $Targets) {
    if (-not (Test-Path -LiteralPath $target)) {
        New-Item -ItemType Directory -Path $target -Force | Out-Null
    }

    $platform = switch -Wildcard ($target) {
        '*\.claude\commands' { '[Claude Code]' }
        '*\.config\opencode\commands' { '[OpenCode]    ' }
        '*/.claude/commands' { '[Claude Code]' }
        '*/.config/opencode/commands' { '[OpenCode]    ' }
        default { '[自定义]    ' }
    }

    Get-ChildItem -LiteralPath $SrcDir -Filter '*.md' | ForEach-Object {
        $dst = Join-Path $target $_.Name
        [System.IO.File]::Copy($_.FullName, $dst, $true)
        Write-Host "  $platform 已安装: $($_.Name) -> $target/"
    }
    Write-Host ''
}

Write-Host '安装完成。可用命令：' -ForegroundColor Green
Write-Host '  /init-memory   -- 初始化当前工作区的记忆系统'
Write-Host '  /consolidate   -- 巩固 session 日志到项目记忆'
Write-Host ''
Write-Host '多机器部署注意：每台机器需单独运行此脚本。'
Write-Host '如需检测本地副本与 repo 的 drift，运行 .\install.ps1 -Sync。'
