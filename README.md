# claude-hippocampus — 海马体记忆系统

跨项目、跨模型的 Session 间知识持久化方案。借鉴海马体的记忆机制（编码 → 巩固 → 检索），用文件系统模拟长期记忆。

## 安装

`install.sh`（macOS / Linux / WSL）/ `install.ps1`（Windows PowerShell 原生）会自动部署到所有检测到的目标位置：

- **Claude Code**：`~/.claude/commands/`
- **OpenCode**：`~/.config/opencode/commands/`（v2.4 起自动同步，避免历史漂移问题）

### macOS / Linux / WSL

```bash
git clone https://github.com/RePinkert/claude-hippocampus.git
cd claude-hippocampus
bash install.sh
```

### Windows PowerShell

```powershell
git clone https://github.com/RePinkert/claude-hippocampus.git
cd claude-hippocampus
.\install.ps1
```

### 手动安装

如需手动部署到单一路径：

```bash
# Claude Code
cp commands/*.md ~/.claude/commands/

# OpenCode
mkdir -p ~/.config/opencode/commands/
cp commands/*.md ~/.config/opencode/commands/
```

### 多机器部署

每个机器需手动跑一次 `install.sh` 或 `install.ps1`。`sync` 子命令可检测本地副本与 repo 的 drift——但不自动修复，避免误覆盖远端机器的不确定状态。

## 使用

> `<auto-memory-dir>` 即 Claude Code 系统提示中 `persistent auto memory directory` 指定的路径，通常为 `~/.claude/projects/<workspace-id>/memory/`。

### 1. 初始化工作区记忆

在任意工作区的 Claude Code 中执行：

```
/init-memory
```

自动创建：
- `<auto-memory-dir>/MEMORY.md` — 全局索引（自动加载）
- `<auto-memory-dir>/projects/` — 项目记忆目录
- `<auto-memory-dir>/sessions/` — Session 日志目录

### 2. 每次 Session

**开始时**：读取相关项目记忆
```
读取 <auto-memory-dir>/MEMORY.md 和 <auto-memory-dir>/projects/<项目>.md
```

**结束时**：执行 `date +%Y-%m-%d-%H%M`，写入 Session 日志到 `<auto-memory-dir>/sessions/<timestamp>.md`

### 3. 巩固记忆

```
/consolidate
```

从 session 日志提炼关键信息到项目记忆。包含**遗忘机制**：修剪过时/重复/已完成内容（需用户确认），并将已巩固的 session 日志归档到 `sessions/archive/`。

> **Windows PowerShell 5.1 用户注意**：v2.4 起 `/consolidate` 已加固——使用 Edit 工具而非 PowerShell 文本命令处理文件，避免双重编码（PS 5.1 + zh-CN locale 下 `Get-Content` 默认 GBK 读 UTF-8、`Set-Content -Encoding UTF8` 写 BOM，会触发 UTF-8 → GBK → UTF-8 双重编码 mojibake）。如果你的 session 日志里出现了不可读的 mojibake 字符（如"鍋氫簡浠€涔"），说明旧版本 bug 已触发，需手动重建该文件（参考同项目其他 session 还原内容，或重建自 `projects/<name>.md` 的 `当前状态` + `操作陷阱` 节）。

### 检测/同步本地副本

```bash
bash install.sh sync     # *nix / WSL
.\install.ps1 sync        # Windows
```

检测 `~/.claude/commands/` 与 `~/.config/opencode/commands/` 已部署副本与 repo 的字节差异，输出哪些文件漂移。**不**自动修复——只报告。如有 drift，请手动跑 `bash install.sh` 或 `.\install.ps1` 重新部署。

## 架构

> `<auto-memory-dir>` 即 Claude Code 系统提示中 `persistent auto memory directory` 指定的路径。

```
<auto-memory-dir>/
├── MEMORY.md              ← 全局索引（自动加载，< 80 行）
├── projects/              ← 语义记忆（按需读取）
│   └── <project>.md
└── sessions/              ← 情景记忆（仅巩固时读取）
    ├── YYYY-MM-DD-HHMM.md
    └── archive/           ← 已巩固的 session 日志（归档保留）
```

### 海马体映射

| 海马体功能 | 文件 | 加载时机 |
|---|---|---|
| 工作记忆 | `MEMORY.md` | 自动（每次 session） |
| 语义记忆 | `projects/*.md` | 按需（提到项目时） |
| 情景记忆 | `sessions/*.md` | 仅巩固时 |
| 记忆巩固 | `/consolidate` | 手动触发（含遗忘修剪） |
| 记忆遗忘 | `/consolidate` 步骤 5 | 修剪过时/重复内容（需用户确认） |

### 上下文成本

| 组件 | 大小 | 占 256K 预算 |
|------|------|-------------|
| MEMORY.md | ~1.5K tokens | 0.6% |
| 1 个项目记忆 | ~2-3K tokens | 0.8-1.2% |
| 首次加载总计 | ~3-5K tokens | 1.4-2.3% |

## 参考来源

- [Cline/Roo Code Memory Bank](https://github.com/cline/cline) — 纯 Markdown 文件模式
- [Stanford Generative Agents](https://github.com/joonspk-research/generative_agents) — Memory Stream + Retrieval + Reflection
- [HippoRAG](https://github.com/OSU-NLP-Group/HippoRAG) — 海马体索引理论
- [MemGPT/Letta](https://github.com/letta-ai/letta) — OS 式分层内存
