---
name: "w3r"
description: "提供 War3 矩形区域编辑工具的使用指导。当用户需要添加、查询、修改、删除地图矩形区域时调用。"
---

# w3r - 修改矩形区域文件

## 触发时机

当用户需要添加,查询,修改,删除 War3 地图的矩形区域时调用本技能。

典型场景包括：

- 批量添加、删除、查找或修改地图中的矩形区域。
- 在不打开魔兽地图编辑器的情况下调整区域位置、大小或名称。
- 检查当前地图中包含哪些矩形区域。

## 文件说明

- 矩形区域存储在地图二进制文件：`map\map\war3map.w3r`
- 该文件由魔兽地图编辑器生成，**禁止直接手动修改二进制内容**。
- 请使用项目提供的命令行工具 `tools\区域编辑.exe` 进行增删查改。

## 使用区域编辑命令行工具

`tools\区域编辑.exe` 位于 `tools\` 目录，启动后自动定位到 `..\map\map\war3map.w3r`，无需指定文件路径。

### 子命令

```powershell
# 列出所有区域
.\tools\区域编辑.exe list

# 列出前 N 个区域（区域较多时限制输出数量）
.\tools\区域编辑.exe list -limit 10

# 添加区域
.\tools\区域编辑.exe add -name "born" -left -1024 -bottom -1024 -right 1024 -top 1024

# 按名称查找区域
.\tools\区域编辑.exe find -name "born"

# 按 ID 查找区域
.\tools\区域编辑.exe find -id 1

# 按名称修改区域（可同时修改坐标、ID、天气、颜色、标志）
.\tools\区域编辑.exe modify -name "born" -top 2048 -newId 1

# 按名称删除区域
.\tools\区域编辑.exe del -name "born"

# 按 ID 删除区域
.\tools\区域编辑.exe del -id 1
```

### 参数说明

| 参数 | 子命令 | 说明 |
| --- | --- | --- |
| `-name` | add / del / find / modify | 区域名称 |
| `-left` | add / modify | 左边界坐标（X 最小值） |
| `-bottom` | add / modify | 下边界坐标（Y 最小值） |
| `-right` | add / modify | 右边界坐标（X 最大值） |
| `-top` | add / modify | 上边界坐标（Y 最大值） |
| `-id` | add / del / find / modify | 区域 ID |
| `-newId` | modify | 修改后的新 ID |
| `-newName` | modify | 修改后的新名称 |
| `-weather` | add / modify | 天气效果 |
| `-color` | add / modify | 区域颜色 |
| `-flag` | add / modify | 标志字节 |
| `-limit` | list | 最多显示的区域数量，默认不限制 |

### 注意事项

- `add` 到不存在的文件时会自动创建版本号为 5 的新 `w3r` 文件。
- 所有写操作前会自动生成 `.bak` 备份。
- `del` / `find` / `modify` 均可使用 `-id` 代替 `-name` 进行定位。
- 坐标、颜色等数值均为小端序，与 War3 编辑器一致。

## 禁止事项

- 禁止直接手动修改 `map\map\war3map.w3r` 二进制内容。
- 禁止在运行时使用本工具修改地图文件，应在编辑器关闭、地图未加载时操作。
