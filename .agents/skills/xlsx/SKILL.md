---
name: "xlsx"
description: "提供项目中 Excel 文件操作的指导。当用户需要读取、写入或修改普通 .xlsx 表格时调用；物编记录的新增、修改与同步请使用 addSlk、modifySlk、updateSlk。"
---

# xlsx - Excel 文件操作

## 触发时机

当用户需要读取、写入或修改项目中的 `.xlsx` 文件（如 `物编.xlsx`）时调用本技能。

## 环境要求

- Python 3.x
- 必须安装 `openpyxl` 库

## 安装依赖

在项目根目录执行：

```bash
pip install -r docs/py/requirements.txt
```

或单独安装：

```bash
pip install openpyxl
```

## Python 代码位置

所有用于操作 xlsx 的 Python 脚本必须放在 `docs\py\` 目录下：

- `docs\py\requirements.txt`：依赖声明
- `docs\py\xlsx_helper.py`：通用读写辅助函数
- `docs\py\example_*.py`：具体业务脚本

## 操作步骤

1. 确认目标 xlsx 文件路径。
2. 在 `docs\py\` 下编写或复用 Python 脚本。
3. 运行脚本前确保已安装 `openpyxl`。
4. 执行脚本完成读取或修改。
5. 检查文件是否按预期更新。

## 常用 API

使用 `openpyxl`：

```python
from openpyxl import load_workbook

# 加载工作簿
wb = load_workbook('物编.xlsx')

# 获取工作表
ws = wb['单位']

# 读取单元格
value = ws['A1'].value

# 写入单元格
ws['A2'] = 'o001'

# 保存
wb.save('物编.xlsx')
```

## 字段读写规范

- 读取数据时，注意空单元格返回 `None`。
- 写入数据后必须调用 `wb.save()` 才会生效。
- 修改前先备份原文件，避免误操作导致数据丢失。

## 示例

### 读取指定工作表的所有行

```python
from openpyxl import load_workbook

wb = load_workbook('物编.xlsx')
ws = wb['单位']

for row in ws.iter_rows(min_row=2, values_only=True):
    print(row)

wb.close()
```

### 在工作表末尾新增一行

```python
from openpyxl import load_workbook

wb = load_workbook('物编.xlsx')
ws = wb['单位']

ws.append(['o002', 'ogru', '强化兽族步兵', 1.2])

wb.save('物编.xlsx')
wb.close()
```

## 禁止事项

- 禁止直接操作二进制地图文件或 SLK 文件。
- 禁止在未备份的情况下覆盖关键数据。
- 禁止将 Python 脚本放在 `docs\py\` 以外的目录执行写入操作。
