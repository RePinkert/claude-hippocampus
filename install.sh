#!/bin/bash
# 海马体记忆系统 — Claude Code / OpenCode 命令安装脚本 (v2.4)
#
# 用法:
#   bash install.sh         # 安装到所有检测到的目标位置
#   bash install.sh sync    # 检测 repo 与已安装副本的 drift（仅报告不修复）
#
# 已支持平台:
#   - Claude Code: ~/.claude/commands/
#   - OpenCode:    ~/.config/opencode/commands/
#
# Windows PowerShell 用户请改用 install.ps1（避免双重编码）。

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SRC_DIR="$SCRIPT_DIR/commands"

# 检测到的目标路径（按优先级排序）
TARGETS=()

if [ -d "$HOME/.claude" ]; then
    TARGETS+=("$HOME/.claude/commands")
fi

if [ -d "$HOME/.config/opencode" ]; then
    TARGETS+=("$HOME/.config/opencode/commands")
fi

# ---------- sync 子命令：检测 drift（仅报告） ----------
sync_mode=false
if [ "${1:-}" = "sync" ]; then
    sync_mode=true
fi

if [ "$sync_mode" = true ]; then
    echo "=== hippocampus skill drift 检测 (sync) ==="
    echo ""
    echo "检测路径："
    for t in "${TARGETS[@]}"; do
        echo "  - $t"
    done
    echo ""
    drift_count=0
    sync_count=0
    missing_count=0

    for src_file in "$SRC_DIR"/*.md; do
        fname="$(basename "$src_file")"
        repo_hash="$(sha256sum "$src_file" | awk '{print $1}')"
        repo_size=$(wc -c < "$src_file")

        for target in "${TARGETS[@]}"; do
            installed="$target/$fname"
            if [ -f "$installed" ]; then
                installed_hash="$(sha256sum "$installed" | awk '{print $1}')"
                installed_size=$(wc -c < "$installed")
                installed_time=$(stat -c '%y' "$installed" 2>/dev/null || stat -f '%Sm' "$installed" 2>/dev/null || echo "unknown")

                if [ "$installed_hash" = "$repo_hash" ]; then
                    echo "[✓ SYNC]  $installed"
                    echo "    repo:    sha256=$repo_hash size=$repo_size"
                    echo "    install: sha256=$installed_hash size=$installed_size time=$installed_time"
                    sync_count=$((sync_count + 1))
                else
                    echo "[✗ DRIFT] $installed"
                    echo "    repo:    sha256=$repo_hash size=$repo_size"
                    echo "    install: sha256=$installed_hash size=$installed_size time=$installed_time"
                    drift_count=$((drift_count + 1))
                fi
            else
                echo "[? MISSING] $installed"
                missing_count=$((missing_count + 1))
            fi
            echo ""
        done
    done

    echo "=== 汇总 ==="
    echo "  in-sync:  $sync_count"
    echo "  drift:    $drift_count"
    echo "  missing:  $missing_count"
    echo ""

    if [ $drift_count -gt 0 ] || [ $missing_count -gt 0 ]; then
        echo "检测到 drift 或 missing。如需对齐，运行 'bash install.sh' 重新部署。"
        echo ""
        echo "注意：sync 仅本地报告。多机器部署需在每台机器手动跑 install.sh / install.ps1。"
        echo "      sync 不会跨机器同步——这是有意为之，避免覆盖远端机器的不确定状态。"
        exit 1
    else
        echo "所有安装副本与 repo 一致。"
        exit 0
    fi
fi

# ---------- 正常安装模式 ----------
echo "=== hippocampus skill 安装 (v2.4) ==="
echo ""

if [ ${#TARGETS[@]} -eq 0 ]; then
    echo "[警告] 未检测到 Claude Code (~/.claude) 或 OpenCode (~/.config/opencode) 目录。"
    echo "        将尝试创建 ~/.claude/commands 作为默认目标。"
    echo ""
    TARGETS=("$HOME/.claude/commands")
fi

for target in "${TARGETS[@]}"; do
    mkdir -p "$target"
    platform=""
    case "$target" in
        */.claude/commands) platform="[Claude Code]"; ;;
        */.config/opencode/commands) platform="[OpenCode]"; ;;
        *) platform="[自定义]"; ;;
    esac

    for f in "$SRC_DIR"/*.md; do
        fname="$(basename "$f")"
        cp "$f" "$target/$fname"
        echo "  $platform 已安装: $fname → $target/"
    done
    echo ""
done

echo "安装完成。可用命令："
echo "  /init-memory   — 初始化当前工作区的记忆系统"
echo "  /consolidate   — 巩固 session 日志到项目记忆"
echo ""
echo "多机器部署注意：每台机器需单独运行此脚本。"
echo "如需检测本地副本与 repo 的 drift，运行 'bash install.sh sync'。"
