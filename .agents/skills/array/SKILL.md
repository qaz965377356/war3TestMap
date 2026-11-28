---
name: "array"
description: "提供基于名称的 Lua 数组/表在 JASS 与 Lua 之间传递的使用指导。当用户需要在 JASS 中读写 Lua 数组、JSON 序列化数组、或在触发器间共享动态列表时调用。"
---

# array - 数组扩展系统

本 Skill 基于 `scripts/quick/array/`，主要面向 JASS 侧提供命名数组的读写能力。Lua 侧直接通过 `table` 操作即可，JASS 侧通过扩展函数访问同一份数据。

## 触发时机

- 需要在 JASS 触发器中维护一个动态列表时。
- 需要在 JASS 与 Lua 之间传递 JSON 化的数组数据时。
- 需要按名称对数组进行增删改查、计数、查找等操作时。
- 需要将一份数组数据按位置或按键引用到另一份数组时。

## 核心概念

- **命名数组**：以字符串 `name` 为键的 Lua table，所有 JASS 扩展函数都通过名称操作该 table。
- **最后创建**：扩展函数会记录最后一次插入的位置和数组名，方便 JASS 链式调用。
- **JSON 序列化**：数组可通过 `cjson` 编码为字符串，用于存档、网络或 JASS 传参。
- **引用值**：支持将源数组的某个值（或整个数组）引用到目标数组，而不是深拷贝。

## JASS 扩展 API

`scripts/quick/array/jass_ext.lua` 提供的扩展函数：

| 函数 | 说明 |
|------|------|
| `XMArrayLast()` | 获取最后创建的数组名 |
| `XMArrayLastInsertPos()` | 获取最后插入的位置 |
| `XMArrayFromJson(jsonstr, name)` | 从 JSON 字符串反序列化数组 |
| `XMArrayToJson(name)` | 将数组序列化为 JSON 字符串 |
| `XMArraySet(name, key, value)` | 按键设置数组值 |
| `XMArrayInsert(name, value, pos)` | 在指定位置插入值，pos<=0 时插到末尾 |
| `XMArrayGetStr(name, pos)` | 获取字符串值 |
| `XMArrayGetInt(name, pos)` | 获取整数值 |
| `XMArrayGetReal(name, pos)` | 获取实数值 |
| `XMArrayRemove(name, pos)` | 移除指定位置元素 |
| `XMArrayRemoveByValue(name, value, all)` | 按值移除，all 为 true 时移除所有 |
| `XMArrayClear(name)` | 清空数组 |
| `XMArrayCount(name)` | 获取数组长度 |
| `XMArrayFind(name, value, pos)` | 查找值的位置 |
| `XMArrayReferenceValue(name1, pos1, name2, pos2)` | 按位置引用值 |
| `XMArrayReferenceValueByKey(name1, pos1, name2, pos2)` | 按键引用值 |

## 使用示例

```jass
// 在 JASS 中创建一个数组并写入数据
call XMArrayInsert("myList", "value1", 0)
call XMArrayInsert("myList", "value2", 0)

// 读取整数（内部会自动转换）
local integer count = XMArrayCount("myList")
local string s = XMArrayGetStr("myList", 1)

// 序列化后传给 Lua 或存档
call XMArrayToJson("myList")
```

## 注意事项

- Lua 侧直接用 `table` 操作更自然；JASS 扩展只是为了兼容旧触发器或纯 JASS 逻辑。
- `XMArrayGetInt` / `XMArrayGetReal` 对不存在或 nil 的值会返回默认值 0 或空字符串。
- `XMArrayReferenceValueByKey` 中使用空字符串 `''` 表示整个数组或根级引用。
- 数组数据是进程内的 Lua table，不会在玩家之间自动同步，如需同步请配合存档或网络模块。
- 清空数组只是释放引用，不会通知 JASS 侧已存在的引用，注意避免悬空使用。
