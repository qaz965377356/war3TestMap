---
name: "sound"
description: "提供 War3 音效与背景音乐的使用指导。当用户需要播放音效、3D音效、界面音效、管理背景音乐池或从 JASS 控制声音时调用。"
---

# sound - 音效/音乐系统

本 Skill 基于 `scripts/quick/sound/`，提供 War3 音效与背景音乐的统一管理。底层封装 `SoundFX` 和 `SoundEx`，上层提供 `SoundManage` 与 `MusicPool`。

## 触发时机

- 用户需要播放普通音效、3D 音效或界面音效时。
- 用户需要绑定单位播放跟随音效时。
- 用户需要预加载音效资源时。
- 用户需要播放、切换、循环背景音乐时。
- 用户需要调整音量、距离衰减等声音参数时。

## 核心概念

- **SoundFX**：音效对象，管理同一路径的多个播放实例，限制最多同时播放 4 个。
- **SoundManage**：统一管理音效的入口，内置 9 种播放模式，自动缓存 `SoundFX`。
- **MusicPool**：背景音乐池，支持顺序播放、随机播放、淡入淡出切换。
- **SoundEx**：轻量级音效封装，直接使用 `jass.CreateSound`，不限制实例数。
- **声音模式**：每种模式对应不同的 EAX 环境、声道、音量、3D 距离参数。

## 声音模式

```lua
SoundManage.Mode = {
    Default   = 1,  -- 默认 3D
    Combat    = 2,  -- 战斗
    Buff      = 3,  -- Buff
    Spells    = 4,  -- 技能
    Missile   = 5,  -- 弹道
    Hero      = 6,  -- 英雄
    Doodads   = 7,  -- 装饰物
    Effect    = 8,  -- 特效
    Interface = 9,  -- 界面（非 3D）
    Music     = 99  -- 音乐模式（仅用于音乐池）
}
```

## 常用 API

### 预加载音效

```lua
local SoundManage = require "quick.sound.sound_manage"

SoundManage.PreLoad("Sound\\Interface\\HeroDropItem1.wav")
```

### 播放界面音效

```lua
local sound = SoundManage.Play("Sound\\Interface\\HeroDropItem1.wav")
```

### 在指定位置播放 3D 音效

```lua
local sound = SoundManage.PlayToPosition(
    "Sound\\Spells\\ThunderClap.wav",
    SoundManage.Mode.Spells,
    x, y, z
)
```

### 绑定单位播放 3D 音效

```lua
local sound = SoundManage.PlayToUnit(
    "Sound\\Spells\\ThunderClap.wav",
    SoundManage.Mode.Spells,
    unit
)
```

### 调整模式音量与距离

```lua
-- 设置某模式音量 0-127
SoundManage.SetSoundVolume(SoundManage.Mode.Spells, 100)

-- 设置 3D 音效距离范围
SoundManage.SetSoundDistances(SoundManage.Mode.Spells, 600, 10000)
SoundManage.SetSoundDistanceCutoff(SoundManage.Mode.Spells, 3000)
```

## 背景音乐池

```lua
-- 添加音乐
SoundManage.MusicPoolAdd("Sound\\Music\\mp3Music\\Human1.mp3")
SoundManage.MusicPoolAdd("Sound\\Music\\mp3Music\\Human2.mp3")

-- 顺序播放
SoundManage.MusicPoolPlay(false)

-- 随机打乱并播放
SoundManage.MusicPoolRandomPlay(false)

-- 停止播放（false=立即停止，true=淡出停止）
SoundManage.MusicPoolStop(true)

-- 清空音乐池
SoundManage.MusicPoolClear()
```

## 使用 SoundFX 手动控制

```lua
local SoundFX = require "quick.sound.sound"

local sfx = SoundFX.new("Sound\\Interface\\HeroDropItem1.wav")

-- 播放（使用自定义模式）
local sound = sfx:Play({
    is3D = false,
    EAX = "DefaultEAXON",
    channel = 8,
    volume = 100,
    minDist = 600,
    maxDist = 10000,
    cutoff = 3000
})

-- 3D 位置播放
sfx:PlayToPosition(mode, x, y, z)

-- 绑定单位播放
sfx:PlayToUnit(mode, unit)

-- 停止指定音效实例
sfx:Stop(sound)

-- 销毁所有资源
sfx:Destroy()
```

## 使用 SoundEx 简单播放

```lua
local SoundEx = require "quick.sound.soundex"

local se = SoundEx.new("Sound\\Interface\\HeroDropItem1.wav", false)
se:play()

-- 3D 音效
local se3d = SoundEx.new("Sound\\Spells\\ThunderClap.wav", true)
se3d:playByPosition(x, y, z)
se3d:playByUnit(unit)

-- 设置音量 / 停止 / 删除
se:setVolume(100)
se:stop(true)
se:Remove()
```

## JASS 扩展

`require "quick.sound.jass_ext"` 后可从 JASS 调用：

| JASS 函数 | 说明 |
|-----------|------|
| `XMSoundPreLoad` | 预加载音效 |
| `XMSoundSetVolume` | 设置某模式音量 |
| `XMSoundGetVolume` | 获取某模式音量 |
| `XMSoundSetDistances` | 设置 3D 音效距离范围 |
| `XMSoundSetDistanceCutoff` | 设置 3D 音效截止距离 |
| `XMSoundPlayToPosition` | 在位置播放 3D 音效 |
| `XMSoundPlayToUnit` | 为单位播放 3D 音效 |
| `XMSoundPlayToPlayer` | 为本地玩家播放界面音效 |
| `XMSoundAddMusic` | 添加音乐到音乐池 |
| `XMSoundRemoveMusic` | 从音乐池移除音乐 |
| `XMSoundClearMusic` | 清空音乐池 |
| `XMSoundPlayMusic` | 播放音乐池 |
| `XMSoundRandomPlayMusic` | 随机播放音乐池 |
| `XMSoundStopMusic` | 停止音乐 |

## 注意事项

1. `SoundManage` 会自动缓存 `SoundFX` 对象，同一路径重复播放时不会重复创建底层音效资源。
2. `SoundFX` 限制同一路径最多同时播放 4 个实例，超出会自动停止最早的实例，避免声音过载。
3. 背景音乐池使用异步定时器切换曲目，不要在音乐回调中执行同步游戏逻辑。
4. `SoundEx` 不限制实例数，适合一次性简单播放，但需要手动 `Remove()` 或等待播放结束。
5. 音效路径必须正确且文件存在于地图资源中，路径填错会播放失败。
6. 3D 音效的距离参数影响听感衰减，默认 `minDist=600, maxDist=10000, cutoff=3000`，可按场景调整。
