#!/usr/bin/env python3
"""
generate-tasks.py - Task Template Generator
===========================================
Uses AI (Claude API) to automatically generate task.json from project description.

Usage:
    python generate-tasks.py
    python generate-tasks.py --description "A blog application with user authentication"
    python generate-tasks.py --file project_requirements.txt

Environment:
    ANTHROPIC_API_KEY - Your Anthropic API key (or set in .env)
"""

import os
import sys
import json
import argparse
from pathlib import Path
from typing import Optional

try:
    from anthropic import Anthropic
except ImportError:
    print("Error: anthropic package not installed.")
    print("Install with: pip install anthropic")
    sys.exit(1)

try:
    from dotenv import load_dotenv
except ImportError:
    load_dotenv = None


# Default template for task generation
DEFAULT_TEMPLATE = """你是一个项目规划专家。根据用户提供的项目描述，生成一个结构化的任务列表 (task.json)。

## 项目类型
- 前端: Vue/Vite + TypeScript
- 后端: Python/FastAPI + SQLite
- 全栈项目

## 任务结构要求

每个任务必须包含:
- id: 任务编号 (从 1 开始)
- title: 任务标题 (简洁)
- description: 任务详细描述
- steps: 实现步骤数组 (具体、可执行)
- passes: false (初始状态)

## 任务分类建议

### 基础配置 (Task 1-3)
- 项目结构创建
- 依赖安装
- 环境配置

### 前端开发 (Task 4-15)
- 页面组件
- 路由配置
- 状态管理
- UI 组件
- 表单处理
- API 集成

### 后端开发 (Task 16-25)
- 数据库模型
- API 路由
- 认证授权
- 业务逻辑
- 中间件

### 测试与部署 (Task 26-30)
- 单元测试
- 集成测试
- 错误处理
- 部署配置

### 优化 (Task 31+)
- 性能优化
- 安全加固
- 文档完善

## 输出格式

输出必须是合法的 JSON，格式如下:

```json
{{
  "project": "项目名称",
  "description": "项目描述",
  "tasks": [
    {{
      "id": 1,
      "title": "任务标题",
      "description": "任务描述",
      "steps": ["步骤1", "步骤2", "步骤3"],
      "passes": false
    }}
  ]
}}
```

## 注意事项

1. 任务数量控制在 20-40 个之间
2. 每个任务应该能在 1-2 小时内完成
3. 任务之间有依赖关系时，在描述中说明
4. 基础功能任务优先，复杂功能靠后
5. 只输出 JSON，不要有其他文字
"""


def load_template(template_path: Optional[str] = None) -> str:
    """Load task template from file or use default."""
    if template_path and Path(template_path).exists():
        with open(template_path, 'r', encoding='utf-8') as f:
            return f.read()
    return DEFAULT_TEMPLATE


def generate_tasks(project_description: str, template: str) -> dict:
    """Generate task.json using Claude API."""

    # Get API key
    api_key = os.environ.get("ANTHROPIC_API_KEY")
    if not api_key:
        # Try to load from .env
        if load_dotenv:
            load_dotenv()
        api_key = os.environ.get("ANTHROPIC_API_KEY")

    if not api_key:
        print("Error: ANTHROPIC_API_KEY not found.")
        print("Please set your API key:")
        print("  export ANTHROPIC_API_KEY=your_api_key")
        print("  python generate-tasks.py")
        sys.exit(1)

    client = Anthropic(api_key=api_key)

    print("Generating tasks using Claude...")

    # Build the prompt
    prompt = f"""{template}

## 用户项目描述

{project_description}

## 请生成任务列表

根据上述项目描述，生成符合上述格式的任务列表。
"""

    # Call Claude API
    try:
        response = client.messages.create(
            model="claude-opus-4-7",
            max_tokens=4096,
            messages=[
                {
                    "role": "user",
                    "content": prompt
                }
            ]
        )

        # Extract JSON from response
        result_text = response.content[0].text.strip()

        # Try to parse as JSON
        # Handle cases where Claude returns JSON with markdown code blocks
        if result_text.startswith("```"):
            lines = result_text.split("\n")
            lines = lines[1:]  # Remove first line (```json or ```)
            if lines and lines[-1].strip() == "```":
                lines = lines[:-1]  # Remove last line (```)
            result_text = "\n".join(lines)

        tasks = json.loads(result_text)

        # Validate structure
        if "tasks" not in tasks:
            raise ValueError("Generated JSON missing 'tasks' key")

        return tasks

    except json.JSONDecodeError as e:
        print(f"Error: Failed to parse JSON from Claude response: {e}")
        print("Response was:")
        print(response.content[0].text[:1000] if hasattr(response, 'content') else "N/A")
        sys.exit(1)
    except Exception as e:
        print(f"Error: {e}")
        sys.exit(1)


def save_tasks(tasks: dict, output_path: str = "task.json"):
    """Save tasks to task.json file."""
    output_file = Path(output_path)

    # Backup existing file
    if output_file.exists():
        backup_file = output_file.with_suffix('.json.bak')
        output_file.rename(backup_file)
        print(f"Backed up existing task.json to {backup_file}")

    with open(output_file, 'w', encoding='utf-8') as f:
        json.dump(tasks, f, ensure_ascii=False, indent=2)

    print(f"Task list saved to {output_file}")
    print(f"  Project: {tasks.get('project', 'N/A')}")
    print(f"  Tasks: {len(tasks.get('tasks', []))}")


def print_tasks(tasks: dict):
    """Print tasks summary."""
    print("\n" + "=" * 50)
    print(" Generated Task Summary")
    print("=" * 50)
    print(f"\nProject: {tasks.get('project', 'N/A')}")
    print(f"Description: {tasks.get('description', 'N/A')}")
    print(f"\nTotal Tasks: {len(tasks.get('tasks', []))}")
    print("\nTask List:")
    print("-" * 50)

    for task in tasks.get('tasks', []):
        task_id = task.get('id', '?')
        title = task.get('title', 'Untitled')
        steps_count = len(task.get('steps', []))
        print(f"  {task_id:2d}. {title} ({steps_count} steps)")

    print("-" * 50)


def interactive_input() -> str:
    """Get project description interactively."""
    print("\n" + "=" * 50)
    print(" Task Generator - Interactive Mode")
    print("=" * 50)

    project_name = input("\nProject name: ").strip()
    if not project_name:
        print("Error: Project name is required")
        sys.exit(1)

    print("\nProject description (one line or more, press Ctrl+D to finish):")
    print("(Describe the main features, functionality, and goals)")
    print("-" * 40)

    lines = []
    try:
        while True:
            line = input()
            lines.append(line)
    except EOFError:
        pass

    description = "\n".join(lines).strip()

    if not description:
        print("Error: Project description is required")
        sys.exit(1)

    return f"Project Name: {project_name}\n\nProject Description:\n{description}"


def main():
    parser = argparse.ArgumentParser(
        description="Generate task.json from project description using AI"
    )
    parser.add_argument(
        "--description", "-d",
        type=str,
        help="Project description (string)"
    )
    parser.add_argument(
        "--file", "-f",
        type=str,
        help="File containing project description"
    )
    parser.add_argument(
        "--template", "-t",
        type=str,
        help="Path to task template file"
    )
    parser.add_argument(
        "--output", "-o",
        type=str,
        default="task.json",
        help="Output file path (default: task.json)"
    )
    parser.add_argument(
        "--print-only",
        action="store_true",
        help="Print tasks without saving"
    )

    args = parser.parse_args()

    # Get project description
    if args.file:
        # Read from file
        with open(args.file, 'r', encoding='utf-8') as f:
            project_description = f.read()
    elif args.description:
        project_description = args.description
    else:
        # Interactive mode
        project_description = interactive_input()

    # Load template
    template = load_template(args.template)

    # Generate tasks
    tasks = generate_tasks(project_description, template)

    # Add project name to tasks if not present
    if "project" not in tasks:
        # Extract from description first line or use default
        first_line = project_description.split("\n")[0]
        if "Project Name:" in first_line:
            tasks["project"] = first_line.split("Project Name:")[1].strip()
        else:
            tasks["project"] = "Generated Project"

    # Print summary
    print_tasks(tasks)

    # Save or print
    if args.print_only:
        print("\n(JSON output above)")
    else:
        save_tasks(tasks, args.output)
        print("\nNext steps:")
        print("  1. Review task.json")
        print("  2. Run ./init.sh to initialize environment")
        print("  3. Run ./run-automation.sh to start automation")


if __name__ == "__main__":
    main()
