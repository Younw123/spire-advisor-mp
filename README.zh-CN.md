# SpireAdvisor MP

> 面向 **《杀戮尖塔 2》v0.115.0** 的 **多人（合作）可用版** [SpireAdvisor](https://github.com/YuuLuo/spire-advisor) 非官方分支。
> English README: [README.md](README.md)

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Game](https://img.shields.io/badge/Slay%20the%20Spire%202-v0.115.0-informational)](https://store.steampowered.com/app/2868840/)
[![Status](https://img.shields.io/badge/co--op-experimental-orange)](#-稳定性状态)

**上游项目 / 原作者：[YuuLuo/spire-advisor](https://github.com/YuuLuo/spire-advisor) — 作者 [@YuuLuo](https://github.com/YuuLuo)。**
mod 本体、观测编码器、Python 推理服务与全部模型的功劳都归上游作者。本仓库是**非官方分支**，与上游无隶属关系，也未获其背书。
多人能力移植自上游未合并的 [PR #9](https://github.com/YuuLuo/spire-advisor/pull/9)，作者 [@kongtou20070406](https://github.com/kongtou20070406)。

本分支把上游只存在于**未合并 PR** 里的多人能力移植进 v1.9.0，并允许**本地玩家在合作局里自动爬塔**——队友什么都不用装。

全部本地运行：同一套内置 Python 推理服务、同一批上游 `.pt` 权重，不需要账号，除首次 Python/PyTorch 引导外不联网。

---

## 目录

- [为什么有这个分支](#为什么有这个分支)
- [特性](#特性)
- [稳定性状态](#-稳定性状态)
- [环境要求](#环境要求)
- [安装](#安装)
- [使用](#使用)
- [配置](#配置)
- [多人模式怎么实现的](#多人模式怎么实现的)
- [从源码构建](#从源码构建)
- [目录结构](#目录结构)
- [致谢](#致谢)
- [许可证](#许可证)

---

## 为什么有这个分支

上游 SpireAdvisor v1.9.0 在 `run.Players.Count > 1` 时会**在扫描器里直接停住**，观测根本到不了模型，并且在多人下
**硬禁用** `F10` 自动爬塔。相关能力只存在于未合并的 PR：

| 上游产物 | 状态 |
| --- | --- |
| [PR #9](https://github.com/YuuLuo/spire-advisor/pull/9) —— solo-seat projection | 未合并，且是针对 STS2 v0.114.0 写的 |
| [PR #10](https://github.com/YuuLuo/spire-advisor/pull/10) —— CoopVision 桥接 / 双人同屏 | 草稿，基于 #9 |

本分支把 PR #9 移植到 v1.9.0 / v0.115.0 代码树上，并把多人自动爬塔从"硬编码禁用"改成**可配置**。模型、服务端、
观测编码器其余部分一律不动。

## 特性

上游 v1.9.0 的全部能力，外加：

- **合作建议** —— 2~4 人局中，为**本地玩家**编码单人座位投影，照常给出选牌 / 路线 / 商店 / 营火 / 事件 / 战斗建议。
- **合作本地自动** —— `F10` 在多人局可用，但只驱动**本地**玩家的输入。
- **队友零依赖** —— 不用装 mod、不用账号、不用共享配置。
- **合作安全重开** —— 一旦观测到多人局，`Auto-Restart` 停止接管主菜单，**绝不会**在你的队友还在房间里时擅自开一局单机。
- **逐玩家隔离** —— 决策归属、动作所有权、`InputLog`、选择提示、服务端 `game` key 全部按本地玩家隔离。

## 稳定性状态

| 方面 | 状态 |
| --- | --- |
| 编译 | `dotnet build` —— 0 警告 0 错误（net9.0，SDK 9.0.321） |
| 服务端单测 | `server/tests/test_server.py` —— 41/41 通过 |
| 单人模式 | 与上游同一代码路径，预期不受影响 |
| 合作**建议** | 移植自 PR #9，作者报告 30 分钟双人局 531 次决策、0 报错 |
| 合作**自动爬塔** | ⚠️ **实验性**。上游明确禁用，本分支自行放开，**尚未**在真实双账号联机中验证 |

合作自动爬塔会像真人一样点击 UI。虽然有逐玩家保护，但一旦出错，后果是**在共享对局里乱点**。
请**和知情的朋友一起测**，在你确认可信之前把 `autoplay_allow_multiplayer` 保持为 `false`。

出问题时：把 `autoplay_allow_multiplayer` 设为 `false`（恢复上游行为），或卸载本分支回到官方版本。

## 环境要求

- Windows（macOS/Linux 理论上可编译，但本分支只测过 Windows）
- 《杀戮尖塔 2》**v0.115.0**（Steam）
- 每个想玩的角色一个 SpireNet `.pt` 权重，从 [YuuLuo/spirenet releases](https://github.com/YuuLuo/spirenet/releases) 下载。
  **本仓库不包含任何权重。**
- 不需要预装 Python：内置启动器会在首次运行时自动部署便携版 Python 3.11 + PyTorch。

## 安装

1. 关闭游戏。
2. 从 [Releases](../../releases) 下载最新的 `SpireAdvisor-v*-STS2-v0.115.0.zip`。
3. 把包内 `SpireAdvisor` 文件夹放到：

   ```text
   <Steam>\steamapps\common\Slay the Spire 2\mods\SpireAdvisor
   ```

4. 把 `.pt` 权重放进 `%LOCALAPPDATA%\SpireAdvisor\models\`（或 `<游戏目录>\mods\SpireAdvisor\models\`）。
5. 启动游戏 → **设置 → Mods** → 启用 **SpireAdvisor MP** → 按提示重启一次。

> **不要**和官方 SpireAdvisor 同时安装：两者 mod id 都是 `SpireAdvisor`，且都用 47800 端口。
> 先把官方文件夹移出 `mods\`。

## 使用

| 按键 | 功能 |
| --- | --- |
| `F6` | 开关画面 Top-K 高亮 |
| `F7` | 开关详情（Δlogit、熵、延迟、步数） |
| `F8` | 显示 / 隐藏 HUD |
| `F9` | 单步辅助点击（需开启 `assist_click_enabled`） |
| `F10` | 开关自动爬塔（本分支在合作局也可用） |
| `F11` | 打开游戏内设置菜单 |

合作局中 HUD 标题会带上 `[联机 NP]` 前缀，顶栏实时胜率保持可用。

## 配置

`mods\SpireAdvisor\SpireAdvisor.config.json`（创意工坊安装则为 `%LOCALAPPDATA%\SpireAdvisor\SpireAdvisor.config.json`）。
上游全部键照常适用，本分支新增一个：

| 键 | 默认 | 说明 |
| --- | --- | --- |
| `autoplay_allow_multiplayer` | `true` | 是否允许合作局中 `F10` 自动爬塔；`false` 恢复上游的硬禁用 |

值得关注的既有键：

| 键 | 默认 | 说明 |
| --- | --- | --- |
| `autoplay_enabled` | `false` | 启动即开自动爬塔 |
| `autoplay_auto_restart` | `false` | 结算后自动开下一局（仅单人；见下） |
| `autoplay_game_mode` | `"AUTO"` | 重开目标 `AUTO` / `STANDARD` / `DREAD` |
| `selected_model` | `"auto"` | `auto` 自动匹配角色，或固定某个 `.pt` |

`Auto-Restart` 在观测到多人局后会在本次会话内自动失效，因此不可能在队友还在房间里时开单机局。

## 多人模式怎么实现的

一句话：喂给权重的**只有本地玩家自己的座位**，绝不是原始多座位帧。

```text
RunState（2 名玩家）
   ├── 本地玩家   → seat 0（完整手牌 / 牌库 / 遗物 / 能量 / 血量）
   ├── 队友       → Kind=Player, Seat=-1（只为索引对齐保留，不作为座位）
   ├── 队友的宠物 → Kind=Pet,    Seat=-1
   └── 敌人       → 不变
```

为什么不直接把两人状态并起来？因为发布的 v2.2 权重是这样训练的：

- `cond_seats.weight` 只匹配座位数 `1`（norm 0.27–0.44），座位 2–4 仍是随机初始化附近（0.13–0.18）
- `coop_screen.weight` 与 `mend_target_gate` 恰好是 `0.00000`

直接喂 2 座位帧会让选牌概率偏移 **−13.2pp ~ −37.1pp**（静默 `Deadly Poison` 0.735 → 0.603，故障 `Cold Snap`
0.927 → 0.556）。投影保证输入仍在训练分布内，所以现有权重在合作局里依然说得通。

为什么不是"只用血量"：这些 `.pt` 是完整 SpireNet（34 张表、上千维观测），只喂血量属于分布外输入，输出是噪声。
座位投影是唯一能保住"单人打法"的做法。

详细设计与保护措施见 [docs/COOP.md](docs/COOP.md)。

## 从源码构建

前置：.NET 9 SDK、本地《杀戮尖塔 2》v0.115.0、Git。

```powershell
git clone https://github.com/<owner>/spire-advisor-mp.git
cd spire-advisor-mp
# 1) 把 GodotSharp.dll、0Harmony.dll 放进 mod\refs\，并生成 sts2.publicized.dll（见 docs/BUILD.md）
# 2) 构建并打包到 dist\SpireAdvisor
powershell -ExecutionPolicy Bypass -File scripts\build_mod.ps1
```

完整步骤（含 publicizer）见 [docs/BUILD.md](docs/BUILD.md)。

## 目录结构

```text
spire-advisor-mp/
├── mod/                 # C# mod 源码（HostSrc 编码器、Shim、src）
│   └── refs/            # 编译期游戏引用（DLL 已 gitignore）
├── server/              # 内置 Python 推理服务与测试
├── vocab/               # STS2 词表 / catalog / removal 表
├── scripts/             # build_mod.ps1 打包脚本
├── models/              # 本地开发放 *.pt（已 gitignore）
├── docs/                # BUILD.md、COOP.md
└── .github/ISSUE_TEMPLATE/
```

`mod/`、`server/`、`vocab/`、`scripts/` 源自上游；多人相关改动集中在
`mod/src/Advisor/Advisor.cs`、`mod/src/Advisor/FrameSource.cs`、`mod/src/Decisions/Scanner.cs`、
`mod/src/Game/AutoPlay.cs`、`mod/src/Config.cs`、`mod/src/Game/InputLog.cs`、`mod/src/Game/Capture.cs`、
`mod/src/Decisions/Rooms.cs`、`mod/Shim/RunContext.cs` 与 `mod/HostSrc/SpireHost.Obs/Encoding/ObsEncoder*.cs`。

## 致谢

- [YuuLuo/spire-advisor](https://github.com/YuuLuo/spire-advisor) —— mod 本体（MIT）
- [kongtou20070406](https://github.com/kongtou20070406) —— PR #9，本分支移植的 solo-seat 多人投影
- [hudengfenglai](https://github.com/hudengfenglai) —— PR #4，最早的多人实验
- [YuuLuo/spirenet](https://github.com/YuuLuo/spirenet) —— 模型权重与架构
- [hotwords123/StS2.RandomForeseer](https://github.com/hotwords123/StS2.RandomForeseer) —— 战斗模拟血统

详见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。

## 许可证

[MIT](LICENSE)，与上游一致。本仓库不包含任何游戏二进制文件，也不包含 `.pt` 权重。
