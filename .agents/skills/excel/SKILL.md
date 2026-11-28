---
name: "excel"
description: "提供 War3 地图内 Excel 表格数据读取的使用指导。当用户需要加载 Excel 导出数据、按行列查询、按主键列名查找时调用。"
---

# excel - Excel 表格数据读取

本 Skill 基于 `scripts/quick/excel/`，用于读取由 Excel 导出并内嵌到地图中的 Lua 表格数据。典型场景是把策划配置的 Excel 表导出为 Lua 模块，运行时通过本模块查询。

## 触发时机

- 用户需要加载 Excel 导出的 Lua 表格数据时。
- 用户需要按行号、列号读取表格单元格时。
- 用户需要按主键和列名查找某一行数据时。
- 用户需要获取表格总行数、总列数、标题、键名时。
- 用户需要从 JASS 读取 Excel 表格数据时。

## 核心概念

- **Load(file)**：加载 Excel 导出的 Lua 文件。模块内部会清除 `package.loaded[file]` 后重新 `require`。
- **工作表 (sheet)**：Excel 中的 Sheet 名，导出后作为 Lua 表的一级键。
- **Titles**：表头信息，包含每个列名对应的索引 `Index` 和键名 `Key`。
- **主键行**：通过 `sheet[key]` 可直接按主键获取整行数据。
- **当前加载状态**：`Excel.Load` 会把最后加载的文件数据保存在模块内部，后续查询都针对该文件。

## 常用 API

### 加载表格

```lua
local Excel = require "quick.excel.excel"

-- 加载 Excel 导出的 Lua 文件
Excel.Load("scripts.game.config.myexcel")
```

### 获取表格信息

```lua
-- 获取工作表行数
local rowCount = Excel.GetRowCount("Sheet1")

-- 获取工作表列数
local colCount = Excel.GetColumnCount("Sheet1")

-- 获取第 index 列的键名
local key = Excel.GetKey("Sheet1", 1)

-- 获取第 index 列的标题名
local title = Excel.GetTitle("Sheet1", 1)

-- 获取整个工作表数据
local sheet = Excel.GetSheet("Sheet1")
```

### 按行列读取

```lua
-- 读取第 row 行第 column 列的值
local value = Excel.Get("Sheet1", 1, 1)
```

### 按主键+列名查找（推荐）

```lua
-- 查找主键为 "item_001" 的行的 "name" 列
local name = Excel.Find("Sheet1", "item_001", "name")

-- 查找主键为 1001 的行的 "price" 列
local price = Excel.Find("Sheet1", 1001, "price")
```

## 数据结构示例

Excel 导出后的 Lua 数据大致结构如下：

```lua
return {
    Sheet1 = {
        RowCount = 100,
        ColumnCount = 5,
        Titles = {
            [1] = { Key = "id", Name = "ID" },
            [2] = { Key = "name", Name = "名称" },
            [3] = { Key = "price", Name = "价格" },
        },
        ["item_001"] = { "item_001", "铁剑", 100 },
        ["item_002"] = { "item_002", "钢盾", 200 },
    }
}
```

## JASS 扩展

`require "quick.excel.jass_ext"` 后可从 JASS 调用：

| JASS 函数 | 说明 |
|-----------|------|
| `XMExcelLoad` | 加载表格文件 |
| `XMExcelGetRowCount` | 获取行数 |
| `XMExcelGetColumnCount` | 获取列数 |
| `XMExcelGetTitle` | 获取标题名 |
| `XMExcelGetKey` | 获取列键名 |
| `XMExcelGetString` | 按行列获取字符串 |
| `XMExcelGetInteger` | 按行列获取整数 |
| `XMExcelGetReal` | 按行列获取实数 |
| `XMExcelFindString` | 按主键+列名查找字符串 |
| `XMExcelFindInteger` | 按主键+列名查找整数 |
| `XMExcelFindReal` | 按主键+列名查找实数 |

## 注意事项

1. `Excel.Load` 会清空 `package.loaded[file]` 再重新加载，保证热更新时读取最新数据。
2. 表格数据以字符串形式存储，`FindInteger` / `FindReal` 会自动 `tonumber` 转换。
3. 若查找的 sheet、key 或列名不存在，返回 `nil`；JASS 版本会返回传入的默认值。
4. 本模块只负责读取，Excel 到 Lua 的导出流程需要配合外部工具完成。
5. 大型表格建议按需加载，避免一次性加载过多数据导致内存占用过高。
