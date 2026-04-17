# Auto Dev Agent - 全栈自动化开发系统

基于 Claude Code 的自动化编程 Agent，支持 Vue/Vite 前端 + Python/FastAPI 后端 + SQLite 数据库的全栈项目开发。

## 特性

- **自动化任务执行** - 根据 `task.json` 自动完成开发任务
- **项目类型自动检测** - 自动识别前端/后端技术栈
- **混合测试机制** - 前端 Playwright + 后端 lint/pytest
- **AI 任务生成** - 输入项目描述，自动生成 `task.json`
- **进度追踪** - 完整的任务状态和进度日志

## 目录结构

```
auto-dev-agent/
├── CLAUDE.md              # Agent 工作流程定义
├── init.sh                 # 环境初始化
├── run-automation.sh      # 自动化运行脚本
├── detect-project.sh      # 项目类型检测
├── test-runner.sh         # 混合测试运行器
├── generate-tasks.py       # 任务生成器 (AI)
├── task-template.json      # 任务模板
└── README.md              # 本文件
```

## 快速开始

### 1. 创建项目描述

```bash
# 方式一: 交互式输入
python generate-tasks.py

# 方式二: 从文件读取
python generate-tasks.py --file requirements.txt

# 方式三: 直接指定
python generate-tasks.py --description "A blog with user auth and markdown editor"
```

### 2. 初始化环境

```bash
./init.sh
```

### 3. 运行自动化

```bash
# 运行 1 次 (完成一个任务)
./run-automation.sh 1

# 运行 10 次 (完成 10 个任务)
./run-automation.sh 10
```

## 使用方法

### 环境初始化 (`init.sh`)

```bash
./init.sh           # 初始化环境
./init.sh --start   # 初始化并启动开发服务器
```

自动检测并安装：
- 前端依赖 (npm install)
- 后端依赖 (pip install -r requirements.txt)
- Playwright 浏览器

### 项目类型检测 (`detect-project.sh`)

```bash
./detect-project.sh              # 显示检测结果
./detect-project.sh --json       # JSON 格式输出
./detect-project.sh --frontend   # 只显示前端类型
./detect-project.sh --backend    # 只显示后端类型
./detect-project.sh --database   # 只显示数据库类型
```

支持的类型：
- 前端: `vue-vite`, `nextjs`, `react`, `nuxt`, `svelte`
- 后端: `python-fastapi`, `python-django`, `python-flask`, `go`, `node-express`
- 数据库: `sqlite`, `postgresql`, `mysql`, `mongodb`

### 混合测试 (`test-runner.sh`)

```bash
./test-runner.sh           # 运行所有测试
./test-runner.sh frontend  # 只运行前端测试
./test-runner.sh backend   # 只运行后端测试
./test-runner.sh database  # 只运行数据库检查
```

测试命令映射：

| 项目类型 | 测试命令 |
|----------|----------|
| Vue/Vite | `npm run lint`, `npm run build`, `npm run test` |
| Next.js | `npm run lint`, `npm run build` |
| Python/FastAPI | `flake8`, `pytest`, `mypy` |
| Go | `go test ./...` |

### 任务生成 (`generate-tasks.py`)

```bash
# 交互式模式
python generate-tasks.py

# 从文件生成
python generate-tasks.py --file project_requirements.txt

# 直接指定描述
python generate-tasks.py --description "A REST API for task management"

# 只打印不保存
python generate-tasks.py --print-only
```

需要设置 `ANTHROPIC_API_KEY` 环境变量：

```bash
export ANTHROPIC_API_KEY=your_api_key
python generate-tasks.py
```

### 自动化运行 (`run-automation.sh`)

```bash
# 运行 1 次
./run-automation.sh 1

# 运行 5 次
./run-automation.sh 5

# 查看日志
cat automation-logs/automation-*.log
```

## Agent 工作流程

每个 Claude Code 会话遵循以下流程：

```
1. 初始化环境 → ./init.sh
2. 选择任务   → 读取 task.json，选 passes:false 的任务
3. 实现任务   → 按步骤实现功能
4. 测试验证   → ./test-runner.sh
5. 更新进度   → 写入 progress.txt
6. 提交更改   → git commit
```

## task.json 结构

```json
{
  "project": "My Project",
  "description": "Project description",
  "tasks": [
    {
      "id": 1,
      "title": "Task Title",
      "description": "Task description",
      "steps": ["Step 1", "Step 2", "Step 3"],
      "passes": false
    }
  ]
}
```

## 阻塞处理

如果任务无法完成，Agent 会：
1. 在 `progress.txt` 记录当前进度和阻塞原因
2. 输出阻塞信息，说明需要人工帮助
3. 停止任务，等待人工介入

## 前提条件

- Node.js 18+
- Python 3.10+
- pip
- Git
- Claude Code CLI

安装 Claude Code：
```bash
npm install -g @anthropic-ai/claude-code
```

## 示例项目

参见 `example/` 目录。

## License

MIT
