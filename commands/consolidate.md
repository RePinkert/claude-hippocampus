---
description: 巩固 session 日志到项目记忆（海马体 replay）
compatibility: Designed for Claude Code (1.0+) and OpenCode on Windows / macOS / Linux. v2.5 enforces single-output report + timestamp anti-hallucination. v2.4+ enforces UTF-8 safe file I/O via Edit tool or .NET File API — do not use PowerShell Get-Content/Set-Content for text manipulation.
allowed-tools: Edit Read Write Bash(git:*) Bash(date:*) Bash(grep:*) Bash(diff:*) Bash(Get-FileHash:*)
---

# 巩固记忆

读取 auto memory 目录下 `sessions/` 中未处理的 session 日志，提炼关键信息到 `projects/` 和 `MEMORY.md`。

> **路径说明**：所有操作均在 Claude Code 的 auto memory 目录（`~/.claude/projects/<workspace>/memory/`）下进行。从系统提示中的 `persistent auto memory directory` 获知具体路径。

## 流程

> **重要（一次性输出）**：步骤 1-6 为内部处理阶段，**禁止**在中间输出任何总结表格、汇报或统计。所有结果在内部累积后，在步骤 7 **一次性**输出完整报告。违反此约束会导致同一报告重复出现多次。

1. 扫描 `<auto-memory-dir>/sessions/` 找到未标记 `[consolidated]` 的文件
2. 对每个 session 日志（仅内部操作，不输出汇报）：
   - 提取项目状态变更 → 更新对应 `projects/<name>.md`
   - 提取关键发现/决策 → 追加到 `projects/<name>.md`
   - 提取操作陷阱/Gotchas → 追加到 `projects/<name>.md` 的"操作陷阱"节
   - 提取未完成事项 → 更新 `projects/<name>.md` 的"下一步"
3. 更新 `MEMORY.md` 的项目状态表和 Current Focus（仅内部操作，不输出汇报）
4. 在已处理的 session 日志顶部添加 `[consolidated]` 标记（仅内部操作，不输出汇报）
   - **必须使用 Edit 工具**。oldString 为文件第一行（如 `# Session YYYY-MM-DD-HHMM`），newString 为 `[consolidated YYYY-MM-DD-HHMM]\n<原第一行>`。
   - **时间戳必须从 session 文件名原样复制**（如文件名为 `2026-07-04-1546.md`，则标记为 `[consolidated 2026-07-04-1546]`）。**禁止**自行生成或猜测时间戳。
   - 如需获取当前时间（如归档目录名），**必须**先执行代码：`Get-Date -Format "yyyy-MM-dd-HHmm"`（Windows）或 `date +%Y-%m-%d-%H%M`（Linux/macOS）。**禁止**凭模型内部时钟估算时间。
   - **禁止**用 bash 调 PowerShell 的 `Get-Content` / `Set-Content` / `Add-Content` / `Out-File` 或 `>` 重定向。这些命令在 PowerShell 5.1 + zh-CN locale 下会触发 UTF-8 → GBK 双重编码（Get-Content 无 `-Encoding` 默认 GBK 读 UTF-8 → Set-Content `-Encoding UTF8` 写 BOM → 中文字符变 mojibake）。
   - 如必须用 bash 处理文件读写，强制使用 .NET API：
     - 写入：`[System.IO.File]::WriteAllText($path, $content, (New-Object System.Text.UTF8Encoding $false))`（`UTF8Encoding($false)` = 无 BOM；`[Text.Encoding]::UTF8` 在 .NET 中**带 BOM**，会破坏现有无 BOM 文件的字节结构）
     - 读取：`[System.IO.File]::ReadAllText($path)`（默认 UTF-8）
5. **修剪过时信息（遗忘机制）**：
   a. 扫描本次涉及的每个项目记忆，识别可修剪内容：
      - 被新信息取代的旧条目（同一发现/决策被多次追加）
      - "当前状态"或"下一步"中已完成但仍保留的条目
      - 不同 session 记录的重复操作陷阱（合并为一条）
      - 已归档项目的详细迭代历史（压缩为 1-2 行摘要）
      - 过于具体的 commit hash / 操作过程细节（保留结论即可）
   b. 生成修剪报告：列出每条拟删除/压缩的内容及原因
   c. 使用 AskUserQuestion 展示报告，等待用户确认后执行
   d. 如项目记忆超过 150 行，在报告中标注并建议优先修剪最旧内容
   e. 更新项目记忆中 `<!-- 最后更新: YYYY-MM-DD -->` 标记为当天日期
6. **归档已巩固的 session 日志**（仅内部操作，不输出汇报）：
   a. 创建 `<auto-memory-dir>/sessions/archive/` 目录（如不存在）
   b. 将已标记 `[consolidated]` 的 session 文件移至 `archive/` 子目录
      - **使用 PowerShell `Move-Item -LiteralPath <src> -Destination <dst>`**。
      - `Move-Item` 是文件系统级操作，**不会**重新编码——可安全使用。
      - 移动归档文件时如需用 bash 调 Linux `mv`，也安全（mv 是 fs 级 inode 重命名，不读文件内容）。
   c. 记录归档数量（内部计数，不输出）
7. **一次性汇报**巩固结果（此步骤是整个流程中**唯一**允许输出报告的地方）：
   - 新提炼信息（文件 → 内容摘要）
   - 修剪摘要（如有）
   - 归档统计

## 注意

- 巩固以提炼新信息为主，同时可修剪过时/重复/已完成信息——修剪前需用户确认
- 项目记忆超过 150 行时，consolidate 会主动建议修剪最旧内容
- **一次性输出**：步骤 1-6 为内部处理，所有汇报仅在步骤 7 输出一次
- **时间戳防幻觉**：`[consolidated]` 标记的时间戳必须从文件名复制，session 日志命名必须用代码获取时间——两者都禁止凭模型内部时钟估算
- 如果项目记忆文件不存在，自动创建，使用以下模板：
  ```
  # <项目名>

  ## 一句话
  [项目目标的一句话描述]

  ## 当前状态
  <!-- 最后更新: YYYY-MM-DD -->
  [进度/阶段/关键指标]

  ## 关键文件
  - `path/to/file` — 说明

  ## 技术栈
  [使用的技术/工具]

  ## 关键决策
  - [决策及其原因]

  ## 已知问题
  - [当前未解决的问题]

  ## 操作陷阱
  - [在迭代中发现的规律性陷阱，帮助未来 session 避坑]

  ## 下一步
  - [ ] 待办1
  ```
- session 日志在巩固后移至 `sessions/archive/` 子目录，不删除原始记录
- 如果 session 日志中有"操作陷阱"节，优先提取到项目记忆的对应节
- session 文件命名格式：`YYYY-MM-DD-HHMM.md`（每次 session 一个文件）

## 注意（编码安全，v2.4+）

> 本节是 v2.4 引入的强制约束。如发现违反会导致**双重编码 mojibake**（不可逆），请严格按照以下规则。

### 禁用命令（Windows PowerShell 5.1 + zh-CN locale）

对 `.md` 文件的**文本形式**读写，**禁止**使用：

- `Get-Content <file>`（无 `-Encoding` 参数时，默认按 ANSI / 系统 codepage 读非 ASCII 字符——zh-CN 系统 = GBK）
- `Set-Content <file> <string>` / `Add-Content <file> <string>`（`-Encoding UTF8` 强制 UTF-8 但**写 BOM**）
- `Out-File -Encoding UTF8 <file>`（同样写 BOM）
- `>` / `>>` 重定向（PowerShell 会按 OutputEncoding 推断——PS 5.1 默认不等于 UTF-8）
- 上述任何组合（先读再写）会触发双重编码：UTF-8 字节 → GBK 解码为乱码 → UTF-8 写回 → mojibake 锁定。

### 推荐做法

1. **优先用 Claude Code 的 Edit / Read / Write 工具**（绕过 PowerShell 编码层，永远是 UTF-8 no-BOM）。
2. **如必须用 bash 写文件**——PowerShell 调用 .NET API：
   ```powershell
   # 写入（无 BOM）
   [System.IO.File]::WriteAllText(
       "X:\path\to\file.md",
       $content,
       (New-Object System.Text.UTF8Encoding $false)
   )

   # 读取（默认 UTF-8）
   $content = [System.IO.File]::ReadAllText("X:\path\to\file.md")
   ```
3. **如必须用 bash 写文件**——Bash 调 Python（跨平台推荐）：
   ```bash
   python -c "
   import sys
   with open('/path/to/file.md', 'w', encoding='utf-8') as f:
       f.write(content)
   "
   ```
   或：
   ```bash
   printf '%s' "$content" > /path/to/file.md  # POSIX 系统默认 UTF-8
   ```

### 快速判断：是哪种环境？

| 工具 | 默认编码路径 | 推荐 |
|------|-------------|------|
| Claude Code (Linux/macOS) | UTF-8 | Edit / Read / Write 工具 |
| Claude Code (Windows) | UTF-8 | Edit / Read / Write 工具 |
| OpenCode (Linux/macOS) | UTF-8 | Edit / Read / Write 工具 |
| OpenCode (Windows PS 5.1) | **GBK 陷阱区** | Edit / Read / Write 工具（避免 shell 文本命令） |
| 任意 bash on Linux/macOS | UTF-8 | `printf` / `cat > file` 安全 |

### 误触发后的恢复

双重编码 mojibake 在文本层**不可逆**（每个 CJK 字符对应多组可能 GBK 解释）。如已触发：

1. **不要**尝试 `iconv -f GBK -t UTF-8` 批量反转（成功率 < 50%，易引入错误）
2. **归档**已损坏文件到 `sessions/archive/` 子目录并加 README 说明
3. **从 session 内容等价来源**（项目记忆 `当前状态` + `操作陷阱` 段）手工重建关键内容
4. **修复 skill 本身**（确保未来不再触发）

详见 `projects/hippocampus.md` v2.4 commit message 与 `sessions/archive/README.md`。
