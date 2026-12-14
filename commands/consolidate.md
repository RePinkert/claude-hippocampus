---
description: 巩固 session 日志到项目记忆
---

1. 运行 python scripts/hippocampus.py scan <auto-memory-dir>
2. 更新 projects/*.md 与 MEMORY.md
3. 运行 python scripts/hippocampus.py archive <auto-memory-dir> <sessions...> --touch-project <proj.md>
4. 运行 python scripts/hippocampus.py verify <auto-memory-dir> 并汇报结果