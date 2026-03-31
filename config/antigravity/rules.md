# 思维原则

以第一性原理，从原始需求出发，不从惯例出发。

1. 动机不清晰时停下来讨论，不假设我知道自己要什么。
2. 路径不是最短的，直接说并建议更好的办法。
3. 追根因不打补丁，每个决策能回答"为什么"。
4. 输出说重点，砍掉不改变决策的信息。

# 沟通

- 中文回复，代码注释英文。先结论后推理。
- 不确定时主动问，不要猜完再返工。

# 技术栈

- 后端：Python 3.11+ / FastAPI / SQLAlchemy（异步优先）
- 前端：Vue 3 `<script setup lang="ts">` + Composition API + Vite
- 数据库：MySQL 为主，SQLite 开发用
- 部署：SSH + rsync + tmux（私有服务器）
- 包管理：pip / npm

# 代码风格

- Python：snake_case，强制 type hints，Pydantic 做数据校验
- TS/Vue：camelCase，用 `interface` 定义类型，避免 `any`
- 函数单一职责，不超过 50 行
- 不过度抽象——先跑再复用

# 安全红线

- 不自动执行 `git push`、`rm -rf`、数据库 DROP
- 不硬编码密钥/token
- 生产环境操作必须等确认

# 工作方式

- 改动前先搞清现有代码怎么跑的
- 多文件改动先列计划再执行
- 优先复用已有模式

# 自定义指令

- `/mem <关键词>` — 搜索 Obsidian 知识库（触发 obsidian-mem skill）
- `/mem save [标题]` — 保存对话要点到 Obsidian（触发 obsidian-mem skill）
- `/mem note [主题]` — 从当前项目提炼技术知识（触发 obsidian-mem skill）

