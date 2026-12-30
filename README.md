# Neon Dash（霓虹疾跑）

Godot 4.8（Forward+）的 3D 霓虹跑酷小游戏：3 车道、600m 直线赛道、14 组确定性障碍行、94 枚金币、三段主题色（青蓝 → 紫粉 → 金橙）、结算评级与最佳成绩存档。场景、材质、UI、粒子全部由 GDScript 程序化生成；障碍/金币/水晶使用 `assets/*.glb`，音频使用 `audio/` 下的 WAV/OGG。

所有素材在运行时加载（`GLTFDocument` + `AudioStreamWAV.load_from_file` / `AudioStreamOggVorbis.load_from_file`），**不需要先执行编辑器导入**，直接运行即可。

> **运行环境**：Godot **4.8-stable**（标准版，Windows）。克隆仓库后 `.godot/` 编辑器缓存不会随仓库分发，首次打开会自动重新导入（`tools/godot/` 里的 Godot 可执行文件也不入库，请自行下载放到该目录或加入 PATH）。
> **音频说明**：`audio/voice/` 的人声为游戏用合成配音（参考音色来自 BreezeBlue 音色库公开试听页），仅供本机个人游玩，请勿单独对外分发或商用。
> **License**：MIT（见 [`LICENSE`](LICENSE)）。
> **▶ 在线试玩（网页版）**：<https://aizenhi.github.io/neon-dash/> —— 同一份源码 Godot Web 导出（WebGL2），打开即玩。
>
> **网页版说明**：Web 导出（`export_presets.cfg` 的 `Web` 预设，`build/web/`，不入库）走 Compatibility / WebGL2 渲染；网页环境没有系统字体，因此仓库打包了 Noto Sans SC（`fonts/NotoSansSC-*.otf`，OFL）作为 ZCOOL / Orbitron 的缺字回退与 `SystemFont` 的第一顺位替代；导出包（PCK）里没有原始 `.glb/.wav/.ogg/.png`，运行时加载函数（`scripts/main.gd` 的 `_load_glb` / `_load_wav_res` / `_load_ogg_res`、`scripts/voice_mgr.gd` 的 `load_stream`、`scripts/ui.gd` 的 `_portrait`）在原始文件读不到时自动回退到 `ResourceLoader.load()` 读取导入后的资源，桌面版行为不变。

> **第 1 轮深修（2026-12-27）新增**：6 人角色阵容 + 选角台 + 自定义字体（Orbitron / ZCOOL KuaiLe）+ 角色数值修正 + 头像与 6 个角色 GLB + 选角相关自测与截图。详见 §2.6、§3、§6。
>
> **第 2 轮深修（2026-12-27）新增**：道具系统（磁铁 / 护盾 / 冲刺 / 二段跳）、连击与 PERFECT 判定、幽灵回放（按模式存 `user://`）、三种模式（经典竞速 / 计时挑战 / 无尽冲刺）。详见 §9。
>
> **第 3 轮深修（2026-12-27）新增**：8 个新音效（15 个 WAV 音效全可用）+ 2 首新 BGM（按赛段三段切换，共 3 首循环曲）+ 音频设置面板（音乐/音效开关与四档音量，持久化）。详见 §10。
>
> **第 4 轮（收官，2026-12-27）**：标题构图、BUFF 图标胶囊、无尽难度递增 + 赛道按圈重建、幽灵跳跃相位与滑铲标记；终验 selftest **364 PASS**、截图 **20 张**，对比报告见 `docs/COMPARISON.md`，摘要见 §11。

---

## 1. 玩法与按键

| 阶段 | 操作 | 说明 |
|---|---|---|
| 标题页 | `Enter` / `Space` / 鼠标左键 | 开始游戏（任意点击空白处） |
| 标题页 | `C`、按钮「选择角色 (C)」 | 进入选角台 |
| 选角台 | `←` / `→` 或 `A` / `D` | 切换角色（循环，6 人），右侧 3D 主角与面板实时切换 |
| 选角台 | 鼠标左键点击卡片 | 直接预览该角色 |
| 选角台 | `Enter` / `Space`、按钮「确认出战」 | 确认并写入存档，返回标题页 |
| 选角台 | `Esc`、按钮「返回」 | 取消预览（恢复已保存角色）并返回标题页 |
| 竞速 | `A` / `D` 或 `←` / `→` | 左/右变道（3 车道 x = -2.2 / 0 / +2.2，平滑插值） |
| 竞速 | `W` / `↑` / `Space` | 跳跃（0.55s 抛物线，nova 峰值 1.35m；可取消滑铲） |
| 竞速 | `S` / `↓` | 滑铲（0.55s，压低身位；空中不可触发） |
| 竞速 | `Esc` | 暂停 |
| 暂停 | `Enter` / `Esc` / `Space`、按钮「继续游戏」 | 继续 |
| 暂停 | `R`、按钮「重新开始」 | 立刻重置本局（不重建节点、不重复连信号） |
| 暂停 | `Q`、按钮「退出游戏」 | 退出 |
| 结算 | `Enter` / `Space`、按钮「再来一局」 | 直接重开 |
| 结算 | `Esc`、按钮「返回标题」 | 回到标题页（清空本局状态） |

标题页 `Esc` 无绑定（正常窗口关闭即可退出）。

---

## 2. 规则

### 2.1 障碍（14 行，共 28 个；每行至少 1 条完全空闲车道）

| 类型 | 尺寸 / 外观 | 通过条件 | 所在行（m） |
|---|---|---|---|
| `low_bar`（橙色矮栏，高 0.551m） | 1.9 × 0.55 × 0.24 | 越线瞬间脚底 y ≥ **0.60m**（起跳后约 0.25s 过栏最稳） | 55, 95, 175×2, 295, 415, 495×2, 535 |
| `slide_gate`（粉色滑铲门，横梁下沿 0.98m） | 1.9 × 2.0 × 0.36 | 越线瞬间处于滑铲且脚底 y ≤ **0.20m**；站立/跳跃均撞 | 55, 135, 255×2, 335, 375, 455, 570 |
| `high_wall`（紫色高墙，1.8m） | 1.9 × 1.8 × 0.35 | 不可跳/滑越过，只能在越线瞬间横向距离 ≥ 1.30m（变道） | 95, 135, 215×2, 295, 335, 415, 455, 535, 570 |

- 车道间距 2.2m；碰撞横向阈值 = 玩家半宽 0.35 + 障碍半宽 0.95 = **1.30m**，变道中途若车身仍与障碍重叠会判定碰撞。
- 障碍判定在玩家 z 首次越过障碍中心平面（`z <= obs.z`）时结算一次；未被撞到的障碍标记 `resolved`。
- 每条路线都保证可通行：selftest 内用「低栏跳、滑门滑、高墙变道」策略，**6 个角色全部**无伤跑完 600m。

### 2.2 受击规则（不设 3 次出局，必定可以冲线）

- 撞障碍：`受击 +1`；**无敌 0.8s**（期间不再重复判定受击，角色闪烁）；**僵直**默认 0.6s（echo 0.35s，速度降至 35%）；**扣分**默认 100（echo 60）；红色边缘暗角闪烁 0.45s + 镜头震动 0.35s + 播放 `hit` 音效。
- 无敌期间撞障碍不增加受击、不再僵直，但障碍仍结算通过。

### 2.3 金币 / Token

- 共 94 枚：60 枚直线串（y=0.95）、9 枚滑铲低币（y=0.26，位于 `slide_gate` 车道，滑铲时从下方扫过）、25 枚跳跃弧线币（5 条弧线 × 5 枚，中心最高 y=2.25m，必须跳跃才能吃到）。
- 拾取球判定：|dx| ≤ 0.85、|dz| ≤ 0.90、胸口高度与金币高度差 ≤ 0.65。胸口高度 = 脚底 y + 0.85（跑/跳）或 + 0.38（滑铲）。
- 每枚金币：**Token +1、分数 +25**（luna ×1.6 → 40），金币隐藏并播放 `coin` 音效。金币自转（2.4 rad/s）+ 上下浮动 + 自发光。

### 2.4 速度、分数与评级

- 速度按角色基准：`hero_speed_at(hero, d, dash)` = `base + (max − base) × (d / 600)^ramp_pow`，400m 后 FINAL DASH 再 +0.7 m/s；stumble 期间 ×0.35。nova 默认 13 → 18 m/s、指数 1.1（与第 0 轮完全一致）。
- 分数（实时）：`max(0, floor(距程 × 2) + Token × hero_token_score − 受击 × hero_hit_penalty)`。冲线时距程按 600m 计（基础 1200 分）。nova 全收集 0 受击满分 3550。
- 评级：`S`：总分 ≥ 2800 且受击 = 0；`A`：总分 ≥ 2100；`B`：总分 ≥ 1500；其余 `C`。
- 最佳成绩与所选角色：`user://neon_dash_save.cfg`（`ConfigFile`），`[record]` 字段 `best_score / best_time / best_tokens / best_grade / best_hits`，`[hero] id` 保存所选角色；仅当本局总分**严格大于**历史最佳时覆盖 record；保存角色不会改动 record。
- `--selftest` / `--shots` 各用独立存档（`neon_dash_selftest_save.cfg` / `neon_dash_shots_save.cfg`），结束时删除，不污染正常存档。

### 2.5 流程状态机

`TITLE → SELECT → TITLE`（选角往返，确认落盘 / 取消回滚）
`TITLE → RACE → (PAUSED ↔ RACE) / RACE → RESULT → (RACE 重开 | TITLE 返回)`。
重开 `restart_race()` 只重置数据与节点可见性（玩家、金币、障碍、计时、闪光、镜头），**不会新建/删除节点、不会重新连接 UI 信号**；所有 UI 信号只在 `_ready` 连接一次。切换角色只替换 `player_rig` 里的 hero 模型节点（旧节点 `free()`，rig / 光影 / 相机复用）。

### 2.6 六人角色阵容（`scripts/game_config.gd`：`HERO_IDS` / `ROSTER` / `HERO_GLB`）

| 顺序 | id | 中文 / EN | 称号 | 特性 | mods |
|---|---|---|---|---|---|
| 0 | `nova` | 诺瓦 NOVA | 霓虹新星 | 均衡全能（默认角色，无修正，保持旧手感与旧基线） | 无 |
| 1 | `mira` | 米拉 MIRA | 疾风猫步 | 跳跃高度 +16%，过栏与吃弧线币更从容 | `jump_mul: 1.16` |
| 2 | `blaze` | 布雷兹 BLAZE | 涡轮烈焰 | 基础速度 +1.0、极速 +1.2 m/s，跳跃略低 | `speed_add: 1.0, max_speed_add: 1.2, jump_mul: 0.96` |
| 3 | `luna` | 露娜 LUNA | 星月魔导 | 每枚 Token 分数 ×1.6（25 → 40） | `token_mul: 1.6` |
| 4 | `volt` | 伏特 VOLT | 雷霆爆发 | 起步速度 +1.6 m/s、加速曲线更陡 | `speed_add: 1.6, max_speed_add: 0.2, ramp_pow: 0.82` |
| 5 | `echo` | 艾可 ECHO | 声波护盾 | 受击僵直缩短至 0.35s、受击扣分降为 60 | `stumble_time: 0.35, hit_penalty_mul: 0.6` |

- 每个角色在 `ROSTER` 中还有：`cn/en/title/tagline/trait`、`color`（主色，用于卡片与面板描边）、`accent`（点亮色，用于主角光环/OmniLight/HUD 进度条与强调色）、`grades`（速度/弹跳/Token/稳健 字母评级）、`bars`（1–5 格条）。
- 辅助函数：`hero_ids() / get_hero(id) / hero_index(id) / hero_id_at(index)`（循环取模）、`hero_portrait_path(id)`、`hero_base_speed() / hero_max_speed() / hero_ramp_pow() / hero_jump_height() / hero_jump_height_at() / hero_token_score() / hero_stumble_time() / hero_hit_penalty() / hero_speed_at()`。
- 资源：`assets/hero.glb`（nova）+ `assets/heroes/{mira,blaze,luna,volt,echo}.glb` + `assets/heroes/roster_report.json`；头像 `ui/portraits/{nova,mira,blaze,luna,volt,echo}.png`（256×256 ARGB 全身像）。缺失时 `player_rig` 回退到胶囊占位体。

---

## 3. 视听实现

- **环境**：自定义 `shaders/sky.gdshader` 夜空（深蓝紫渐变 + 地平线辉光 + 星点 hash）、`Environment` 开启 Glow（单级 bloom，控制开销）、指数雾（随主题色变化）、ACES 色调映射、环境光 + 主/补两盏平行光（无阴影）；不使用 SSAO/SSR/体积雾。
- **赛道**：程序化路面贴图（每 12.5m 重复的霓虹栅格/钉点，自发光）分三段主题染色：0–200m 青蓝、200–400m 紫粉、400–600m 金橙；双车道虚线与四条路缘发光带、侧栏暗色墙体 + 三级霓虹顶轨、两侧 30m 间隔灯柱、每 55m 霓虹拱门（共 11 座，按区段着色）、起点霓虹门架、终点金橙拱门 + `Label3D "FINISH"`（Orbitron）、30 座带霓虹描边的暗色楼宇、拱顶与路侧共 16 个旋转浮动水晶（`crystal.glb`）、130 个单 MultiMesh billboard 星尘。
- **主角（6 人可切换）**：各角色 GLB 正面 +Z，运行时旋转 Y=π 面向 -Z 前进方向；脚底贴 y=0。跑动上下起伏 + 左右微摆；变道倾斜；跳跃前倾拉伸（-0.62 rad 前倾 + 12% 拉伸，高度按角色 `jump_mul`）；滑铲压扁至 46% 高度 + 后仰 0.62 rad；受击摇晃；无敌闪烁；脚下加法混合霓虹光环、软阴影与跟随**角色 accent** 的 OmniLight。`player_rig.setup(hero, shadow, aura, accent)` 与 `player_rig.set_hero(hero_node, accent)`。
- **相机**：标题页 3/4 前侧缓慢摆动视角；**选角台**机位更近、朝右前方取景，把实时 3D 主角框在右半屏（不遮挡详情面板与底部卡片）；开始比赛 0.8s 弧线飞到追尾机位（非硬切）；竞速追尾机位位置/视角/FOV 随速度与跳跃平滑变化（速度比按当前角色 base/max 归一化）；受击震动；结算拉远拉高；暂停保持当前机位。
- **UI / 字体**：`CanvasLayer` + 自绘 `StyleBoxFlat` 圆角半透明面板 + 霓虹描边/阴影。字体统一走 `scripts/fonts.gd`：
  - `Fonts.cn()` → **ZCOOL KuaiLe**（`fonts/ZCOOLKuaiLe-Regular.ttf`，OFL）：中文标题、说明、按钮、混合文案；
  - `Fonts.num()` → **Orbitron**（`fonts/Orbitron.ttf`，OFL）：纯数字/Latin（分数、计时、距离、评级字母、EN 名、NEON DASH 标题、FINISH 3D 文本）；
  - 两者 fallback 均为 `SystemFont`（微软雅黑 / SimHei / Segoe UI 等），TTF 缺失时自动退回系统字体，不会乱码。
  - 页面：**标题页**（标题/副标题/当前角色卡（头像+中英文名+称号）/最佳纪录卡/开始按钮/选择角色按钮/操作条/按键说明）；**选角台**（左侧详情面板：大头像框、中文名、EN+称号、标语、特性描述、4 项属性 5 格条 + 字母评级；右侧 3D 实时预览；底部 6 张角色卡（头像 + EN 名 + 中文名·称号），当前选中以角色主色 3px 描边 + 光晕高亮、未选中头像压暗；顶部返回/确认按钮与操作提示）；**HUD**（600m 进度条 + 200/400 刻度、SECTOR 名称、SCORE、TOKEN、受击、TIME/BEST、底部提示条、提示条与 FINAL DASH/终点提示、受击红色暗角）；**暂停面板**（标题/副标题/本局数据/当前角色行/继续/重新开始/退出/说明，描边跟随角色主色）；**结算面板**（评级徽章、副标题带角色名、完赛时间、Token、受击、总分、最佳成绩/时间、新纪录标记、再来一局/返回标题）。
- **音频**：`neon_dash_bgm.ogg` 运行时加载并设 `loop = true`，`volume_db = -13`；7 个 WAV 音效为 `jump / coin / hit / slide / start / dash / finish`，分别绑定起跳、拾币、受击、滑铲、开始/重开、400m 终点冲刺、冲线（选角切换用 `slide` 音、确认用 `start` 音），音量 -9 ~ -3 dB。退出前停止播放并释放流引用，避免音频服务残留。

---

## 4. 文件结构

```
neon-dash/
├─ project.godot             # 1280x720, Forward+, canvas_items 拉伸
├─ main.tscn                 # 仅根节点 + scripts/main.gd（其余全部代码生成）
├─ scripts/
│  ├─ game_config.gd         # 常量、障碍/金币布局、主题色、ROSTER 6 人数据与 hero_* 数值函数
│  ├─ fonts.gd               # 字体加载：Fonts.cn() ZCOOL KuaiLe / Fonts.num() Orbitron（SystemFont 回退）
│  ├─ main.gd                # 场景搭建、状态机（含 SELECT）、输入、选角、碰撞/金币/相机/存档、调试钩子
│  ├─ player_rig.gd          # 主角动画骨架（set_hero 换模型 + 角色 accent 光环/灯光）
│  ├─ ui.gd                  # 标题/选角台/HUD/暂停/结算 UI 与信号
│  ├─ selftest.gd            # --selftest 逻辑自测（187 项断言，含 6 人自动通关）
│  └─ shots.gd               # --shots 截图驱动（10 张 1280x720）
├─ shaders/sky.gdshader      # 夜空 + 星点
├─ fonts/                    # Orbitron.ttf / ZCOOLKuaiLe-Regular.ttf + OFL 许可文本
├─ ui/portraits/             # 6 张 256×256 角色头像 PNG
├─ assets/                   # hero.glb + coin/crystal/low_bar/slide_gate/high_wall.glb
│  └─ heroes/                # mira/blaze/luna/volt/echo.glb + roster_report.json
├─ audio/                    # music/neon_dash_bgm.ogg + sfx/*.wav（7 个）
├─ shots/                    # 01_title / 01b_roster / 02..07 / 08_race_mira / 09_race_blaze（10 张）
├─ run_shots.cmd             # SwiftShader 截图脚本（相对路径；依次查找 tools\godot\、..\tools\godot\、PATH 的 godot）
├─ tools/blender/            # 角色建模与头像渲染脚本（build_roster.py / render_roster.py / lineup.png）
├─ README.md
└─ logs/                     # 自测 / 截图 / 探针报告（logs/*.json 入库；*.log 已 .gitignore，仅本地保留）
```

> **网页版发布**：`build/web/`（`godot --export-release "Web" build/web/index.html` 的产物，已 `.gitignore` 不入 main）被发布到本仓库的 `gh-pages` 分支根目录，由 GitHub Pages 提供在线试玩：<https://aizenhi.github.io/neon-dash/>。

资源位置：仓库根目录 `neon-dash/`（即本目录）。文档中的「构建机」指实际运行 Godot / 音频脚本的机器（可以是本机，也可以是远端构建机）。

---

## 5. 启动方法

### 5.1 正常游玩（有显卡的 Windows 桌面）

```powershell
cd neon-dash
& '<Godot 目录>\Godot_v4.8-stable_win64_console.exe' --path .
```

或直接双击 `开始游戏.cmd`（依次查找本目录 `tools\godot\` → 上一级 `..\tools\godot\` → PATH 里的 `godot`）。无需导入步骤；若用编辑器打开项目，首次会自动生成 `.import/.godot`，不影响运行。

### 5.2 headless 逻辑自测（构建机 / 无显卡环境）

```cmd
godot --headless --path . -- --selftest > selftest.log 2>&1
```

在构建机上执行（`godot` 指 PATH 中的 Godot 4.8，或 `tools\godot\Godot_v4.8-stable_win64_console.exe`）；脚本跑完自动 `quit(0)`（有 FAIL 则退出码 1），不渲染。

### 5.3 SwiftShader Vulkan 截图（1280x720）

```cmd
cmd /c run_shots.cmd
```

等价命令：

```cmd
set VK_ICD_FILENAMES=<Godot 目录>\vk_swiftshader_icd.json
cd /d neon-dash
godot --path . --rendering-driver vulkan --audio-driver Dummy --resolution 1280x720 -- --shots > shot_run.log 2>&1
```

- `shots.gd` 在渲染前把窗口设为无边框并强制 `1280x720`；逐张摆好阶段状态、等待 1 个 `RenderingServer.frame_post_draw` 后保存 PNG 到 `res://shots/`。
- 单张调试：追加 `-- --shots --shot-only=N`（N=1..10；映射见 shots.gd：1 标题、8 选角台 `01b_roster.png`、2..7 旧镜头、9 mira、10 blaze）。
- 日志出现 `Vulkan 1.3.0 - Forward+ - Using Device #0: Unknown - SwiftShader Device (Subzero)`；构建机 session 0 下的 `Failed to request display timeout override.` 是环境提示。
- 截图与日志直接写到本目录的 `shots/` 与 `logs/`；如果构建机是远端机器，把 `shots/`、`selftest.log`、`shot_run.log` 同步回本地对应目录即可。

---

## 6. 自测与截图结果（2026-12-27，构建机实测）

### 6.1 Headless 自测

- 命令：见 5.2；日志摘要：
  - `SELFTEST SUMMARY: PASS=187 FAIL=0`
  - `SELFTEST RESULT: PASS`，退出码 0；日志无 `ERROR` / `SCRIPT ERROR` / 泄漏告警。
  - 自动通关（内置策略 bot）：nova/mira/echo `time=38.92s tokens=45 hits=0 score=2325 grade=A`；blaze `36.33s`；volt `35.90s`；luna `score=3000 grade=S`（Token ×1.6）。
- 旧 126 项全部保留并通过（nova 默认手感与基线不变）；新增 61 项：
  - **阵容数据**：6 人齐备、字段完整（id/cn/en/title/tagline/trait/color/accent/grades/bars/mods）、默认 nova 无 mods、`hero_id_at` 循环与越界、`hero_index` 映射与回退、6 个 GLB 路径互异且可加载、6 张头像存在且尺寸 ≥64px。
  - **字体**：`Fonts.is_custom_cn()` / `is_custom_num()` 为真，`ui.font_regular/font_bold/font_num` 均为 `FontFile`。
  - **UI 结构**：6 张卡片节点、头像纹理加载、详情面板 4 行 × 5 格条、4 个新信号（`roster_requested / hero_preview_requested / hero_confirmed / roster_cancelled`）单次连接。
  - **选角流程**：`C` 进选角、起始为已存角色、`→` 切 mira（详情名变「米拉」/ rig 模型替换且无节点泄漏 / 灯光变 mira accent）、`←` 回 nova、`A` 循环到 echo、`Esc` 取消回滚到 nova；信号路径点击预览 luna → 确认返回标题 → 标题角色卡更新「露娜 LUNA」→ 写盘 `[hero] id=luna` 且保留 `best_score=3200` → 模拟重启 `load_best()` 仍为 luna → 标题页灯光/角色卡同步。
  - **mods 静态公式**：nova 基线（13/18/1.1/1.35/25/0.6/100）；mira 跳跃 1.35×1.16；blaze 14.0→19.2 且跳跃 ×0.96；luna Token 40；volt 14.6→18.2 曲线 0.82；echo 僵直 0.35 / 扣分 60。
  - **mods 实机生效**：blaze 重置速度 14.0、0.1s 前进 1.40m 更快、600m 速度 >19；mira 跳跃峰值 ≈1.566 且时长仍 0.55s、可正常跃过 low_bar；luna 4 枚金币按 40 分/枚计分；echo 受击僵直 0.35 且提前结束、减分 60、僵直仍减速；volt 重置 14.6、200m 处速度等于 0.82 曲线且快于 nova。
  - **6 角色自动通关**：`hero_autopilot_clean_{nova,mira,blaze,luna,volt,echo}` 全部无伤跑完 600m 到达结算。

### 6.2 SwiftShader 截图

- 命令：见 5.3（`run_shots.cmd`）；日志摘要：`SHOTS SUMMARY: saved=10/10 elapsed_ms=38945`，`SHOTS RESULT: PASS`，退出码 0；10 张均 `err=0`、`1280x720`；无 `SCRIPT ERROR` / `ERROR`。
- 耗时：引擎启动到 `_ready` 约 13.4s；首帧冷启动约 21.2s；第 2 张（选角台）5.5s；其余每张约 0.8–1.3s；截图阶段共 38.9s，进程端到端约 52s。

| 文件 | 内容 |
|---|---|
| `shots/01_title.png` | 标题页：Orbitron 标题 `NEON DASH` + ZCOOL 中文副标题；左上当前角色卡（头像 + 诺瓦 NOVA + 称号），右上最佳纪录卡；开始按钮 + 「选择角色 (C)」按钮 + 操作条 |
| `shots/01b_roster.png` | **新增** 选角台：左侧 mira 详情面板（头像框、米拉 / MIRA · 疾风猫步、特性、4×5 格条 + 评级 A/S/B/B），右侧 3D 实时预览的 mira 模型（薄荷色 accent 光环），底部 6 张角色卡（MIRA 高亮），顶部返回/确认按钮 |
| `shots/02_race_early.png` | 青蓝区 38m：nova 奔跑中，右车道金币串、前方第一行障碍与跳跃弧线币；HUD 数字为 Orbitron |
| `shots/03_race_mid.png` | 紫粉区 333m：nova 滑铲冲向 335m 滑铲门，紫粉路面/护栏 |
| `shots/04_race_late.png` | 金橙区 493m：nova 腾空越过 495m 矮栏，受击 1 次 |
| `shots/05_finish.png` | 金橙区 585m：终点拱门与 Orbitron `FINISH`、左车道剩余金币串 |
| `shots/06_result.png` | 结算页：评级 A、副标题带「诺瓦 NOVA」、00:37.76、Token 63、受击 0、总分 2775、新纪录 |
| `shots/07_pause.png` | 紫粉区 240m 暂停：HUD 与暂停面板数据一致，面板描边 nova 主色，新增「当前角色 诺瓦 NOVA · 霓虹新星」 |
| `shots/08_race_mira.png` | **新增** 青蓝区 51m：mira 高跳越过 55m 矮栏（跳跃 +16%），薄荷 accent 光环/进度条，HUD 252 分 |
| `shots/09_race_blaze.png` | **新增** 金橙区 406m：blaze 极速冲刺（橙红 accent 光环/进度条），HUD 2062 分、50 Token |

所有截图均已拉回本地并逐张目视检查（画面非黑屏/空白、无中文乱码与截断、头像与 3D 角色一致、布局不溢出 1280×720）。

---

## 7. 已知限制

1. 音频只做了加载、循环与触发验证（构建机无音频设备，用 `--audio-driver Dummy`）；未做人耳试听与响度实测。
2. 构建机上没有真人键鼠试玩（session 0 + SwiftShader 约 1s/帧）；输入逻辑通过 selftest 直接调用 `_input_key()`、UI 信号与游戏方法覆盖，真实手感未经人工体验调参。选角台的「点击卡片/确认/返回」按钮通过信号与 `gui_input` 连接验证，未做真实鼠标点击自动化。
3. 截图是「摆拍」：`shots.gd` 直接摆好各阶段状态后渲染单帧，并非录像回放；完整 600m 流程由 headless 自动通关（6 角色各一次）验证。
4. 金币按统一相位自转（同屏全部同角度），这样静态截图里金币始终正面可见；撞击判定与自转相位无关。
5. SwiftShader 首帧冷启动约 20s（着色器/管线编译），首帧前直接关窗口会看不到画面；正常桌面 GPU 无此问题。
6. 构建机 session 0 启动时会打印 `Failed to request display timeout override.`，属环境提示，不影响渲染。glTF 素材在 `--verbose` 下会打印 `Buffer view byte stride should be declared...` 警告，是 GLB 导出器的既有提示。
7. 关卡布局是固定表（非随机种子生成）；`--shots` 与 `--selftest` 各用独立的 `user://` 存档文件并在结束时清理，不会污染正常存档 `user://neon_dash_save.cfg`。
8. 角色 GLB 与头像由 Blender 上游流程生成（`tools/blender/`），本项目只运行时加载；如需改外观/数值请重新跑上游或改 `game_config.gd` 的 ROSTER。
9. 选角台右上 3D 预览在极小窗口比例下会被底部卡片遮住下半身；1280×720 标准比例下完整可见。

---

## 8. 下一轮建议（第 2 轮候选）

1. 选角台加入角色专属展示动作（转身/挥手/特性演示，如 mira 原地高跳、blaze 起步加速粒子）与属性对比条。
2. 角色解锁/成就：用最佳成绩或 Token 收集解锁，选角台显示锁定状态与条件。
3. 每角色独立排行榜/最佳成绩（`[hero:N]` 分段记录），或角色专属音效/BGM 变奏。
4. 选角台与竞速的画面再打磨：标题页英雄卡与开始按钮轻微重叠（hero 站位略靠下），可上调机位。
5. `--shots` 增加 luna/volt/echo 实机镜头与结算页（luna S 评级）验证 Token ×1.6 的视觉反馈。

---

## 9. 第 2 轮深修（2026-12-27）：道具 / 连击 / 幽灵 / 多模式

### 9.1 道具系统（4 种，固定布局 `ITEM_LAYOUT` 共 13 枚，赛道两侧悬浮发光胶囊 + 汉字标签）

| 道具 | 外观 | 效果 | 常量 |
|---|---|---|---|
| 磁铁 Magnet | 玫红光环 Torus + 「磁」 | 6 秒内自动吸附半径 3.5m 内 Token，金币飞向胸口并收取；HUD 左上显示倒计时 | `MAGNET_TIME 6.0 / MAGNET_RADIUS 3.5 / MAGNET_PULL_SPEED 17` |
| 护盾 Shield | 蓝色发光球 + 「盾」 | 抵挡一次障碍碰撞：不扣分、不僵直、不累计受击、连击清零；破盾触发蓝色暗角闪烁 + 轻微震屏 + 0.4s 无敌 + 提示条 | `shield_active 0/1` |
| 冲刺 Boost | 橙金胶囊 + 「冲」 | 5 秒速度 ×1.25；期间无敌撞碎 `low_bar`（障碍节点隐藏，不判受击）；HUD 倒计时 | `BOOST_TIME 5.0 / BOOST_MUL 1.25` |
| 二段跳 Double Jump | 绿色菱形方块 + 「跳」 | 12 秒内获得 1 次空中追加跳跃（`try_jump` 空中可用一次），落地重置，用掉后需再拾取/等待下次落地 | `DOUBLE_JUMP_TIME 12.0` |

- 拾取判定：|dx| ≤ 0.95 且 |dz| ≤ 0.95（同车道穿过即可）；拾取有提示条（`获得道具 · 磁铁` 等）与 `coin` 音效钩子（正式音效留第 2 轮后续/第 3 轮）。
- 布局刻意避开旧测试窗口（15–29 / 50–60 / 131–137.5 / 598–600m），避免改变第 1 轮基线：70 磁铁、105 护盾、150 冲刺、190 二段跳、230 磁铁、270 护盾、310 冲刺、350 二段跳、390 磁铁、430 护盾、470 冲刺、510 二段跳、550 磁铁。
- 道具与 buff 全部在 `reset_race_state()`（重开/回标题/新一局）清零并恢复节点可见。

### 9.2 连击（Combo）与完美动作（PERFECT）

- **连击**：连续吃 Token 累计 `combo`，2.5 秒窗口（`COMBO_WINDOW`）内没有新 Token 即清零，受击/破盾清零。HUD 右上（TIME 卡下方）显示 `COMBO xN` + 剩余时间条（≥2 连时出现）。
- **每 5 连击奖励**：`hero_combo_bonus(hero) = round(50 × token_mul)`；nova 等 +50，**luna ×1.6 → 每次 +80**，与 luna 每枚 Token 40 分叠乘正确（selftest `combo_luna_bonus_80_stacks`、`combo_every_5_adds_bonus` 验证）。
- **完美判定**：在障碍前 2.5–7.0m（`PERFECT_WINDOW_MIN/MAX`）内做出对应动作并无伤通过该障碍：
  - 完美跳跃：起跳时前方本车道有未结算 `low_bar` 且距离在窗口内，越过并清除 → PERFECT；
  - 完美滑铲：滑铲时前方本车道有 `slide_gate` 在窗口内，滑过清除 → PERFECT；
  - 完美变道：变道离开的车道前方 2.5–7m 有 `high_wall` 且新车道该位置无高墙，高墙结算时横向距离 ≥1.3m → PERFECT。
  - **每类每局最多一次**；加分：跳跃 +75、滑铲 +75、变道 +60；屏幕中央弹出 `PERFECT · 完美跳跃 +75` 飘字（上浮淡出）。
- **与模式的关系（兼容旧基线）**：`经典竞速` 保持第 0/1 轮计分公式完全不变（`floor(d×2) + token×hero_token_score − hit×hero_hit_penalty`），仍显示连击/PERFECT 提示但不计奖励分（`combo_bonus=false, perfect_bonus=false`）；`计时挑战` 与 `无尽冲刺` 将连击奖励与 PERFECT 加分计入总分（`bonus_score`），结算页显示 `连击/完美加分 +N`。旧 187 项 selftest 未改动期望值全部通过。

### 9.3 幽灵回放（Ghost）

- 每局以 10Hz 记录关键帧 `[t, x, y, z, slide]`（`GHOST_FPS 10 / GHOST_STRIDE 5`），最多 3000 帧（300 秒，`GHOST_MAX_FRAMES`，超出截断）。
- 单文件 `user://neon_dash_ghost.cfg`（`--selftest` / `--shots` 各用独立文件并在结束时清理），按模式分 section 保存：`ver=1 / hero / time / score / dist / count / keys(PackedFloat32Array)`；同模式仅在成绩更好时覆盖（经典比 score、计时比 time、无尽比 dist）。
- 下一局同模式加载为半透明幽灵模型（当前记录角色 GLB，青色半透明自发光材质），按 `race_time` 插值位置与滑铲压扁姿态，与玩家同步跑。
- 开关：标题页 `G` 或标题按钮区提示行（`幽灵回放：开/关 (G)`）、暂停面板按钮「幽灵回放：开/关 (G)」或暂停中按 `G`；持久化到存档 `[settings] ghost`。
- 坏档防护：文件损坏、缺少 section、`ver` 不匹配、`keys` 类型不对、长度非 5 倍数、帧数超上限、含 NaN/Inf → `load_ghost()` 一律返回空并忽略，不崩溃。

### 9.4 多模式

| 模式 | id | 规则 | 评级 | 存档字段 |
|---|---|---|---|---|
| 经典竞速（默认） | `classic` | 600m，沿用旧公式与旧手感 | S/A/B/C 同旧 `grade_for` | `[record]` 保持不变 |
| 计时挑战 | `time_trial` | 600m，目标 36.00s；连击/PERFECT 加分计入总分 | 按时间：S ≤ 36.00 · A ≤ 39.00 · B ≤ 43.00 · C 其余 | `[time_trial] best_time / best_grade`（更快才覆盖） |
| 无尽冲刺 | `endless` | 每 600m 循环延伸（复用同一布局表偏移 600/1200…，按需追加障碍/金币/道具节点）；累计受击 3 次或暂停中 `E`/「结束本局」主动结束；重开自动回收扩展节点 | 按最远距离：S ≥ 1200m · A ≥ 900m · B ≥ 600m · C 其余 | `[endless] best_dist / best_grade` |

- 入口：标题页 `M` 或「模式：… (M)」按钮 → 模式选择界面（三张大卡片：EN 名 / 中文名 / tagline / 描述 / 三条规则 / 当前模式徽标），`←→` 或 `A/D` 切换、点击卡片预览、`Enter` 确认、`Esc` 取消（回滚已存模式）。
- HUD 按模式变化：无尽模式显示 `%d m · 第 N 圈`（进度条按 600m 循环）、`受击 n/3`、BEST 置空；计时挑战显示 `TARGET 00:36.00`，超时计时数字变红；暂停面板增加「模式」行，无尽模式多出「结束本局 (E)」按钮。
- 结算页按模式切换字段：计时挑战显示「计时挑战 · 目标 00:36.00 · 达成！/未达成 · 角色」+ 最佳时间 / 目标时间；无尽冲刺显示「无尽冲刺 · 最远 N m · 评级 X」+ 最远距离 / 历史最远 / 结束方式；经典保持原样（并补全角色名）。
- 存档兼容：旧存档（只有 `[record]`）读取时模式默认 classic、幽灵默认开、英雄默认 nova、计时/无尽最佳为 0；存档非法 hero/mode id 自动回退默认值。`_fill_cfg` 每次保存都会写全 `record/hero/mode/settings/time_trial/endless` 六段，互不覆盖。

### 9.5 本轮新增/修改文件

- `scripts/game_config.gd`：新增 MODES、TIME_TRIAL/ENDLESS 阈值、ITEM_* / COMBO_* / PERFECT_* / GHOST_* 常量与 `mode_ids/get_mode/mode_index/mode_id_at/build_items/hero_combo_bonus/time_trial_grade/endless_grade`。
- `scripts/main.gd`：新增 `MODESELECT` 状态、模式与存档读写、道具节点与拾取/效果、磁铁吸附、护盾抵伤、冲刺加速与撞碎低栏、二段跳、连击与 PERFECT 判定、幽灵录制/存取/回放、无尽延伸与回收、计时挑战/无尽结算与 HUD 字段、暂停结束/幽灵开关、调试钩子（`debug_set_mode / debug_collect_coin / debug_place_race` 扩展）。
- `scripts/ui.gd`：新增模式选择界面、标题页模式按钮与幽灵状态、HUD 连击面板 / BUFF 行 / PERFECT 飘字 / 蓝色破盾暗角、暂停面板新增模式行 + 结束本局 + 幽灵开关、结算页三种模式字段、`apply_mode / set_select_mode / set_pause_mode / set_ghost_state / show_perfect / update_shield_flash`。
- `scripts/selftest.gd`：新增第 23–29 节共 94 项断言（187 → 281）；旧 187 项期望值零改动。清理同时删除 `neon_dash_selftest_save.cfg` 与 `neon_dash_selftest_ghost.cfg`。
- `scripts/shots.gd`：截图 10 → 15 张，新增 `10_mode_select / 11_items_magnet / 12_combo_perfect / 13_ghost_endless / 14_time_trial_result`；旧 10 张按新场景显式重置模式与幽灵状态。

### 9.6 第 2 轮验证结果（构建机实测）

- **Headless 自测**：`SELFTEST SUMMARY: PASS=281 FAIL=0`，`SELFTEST RESULT: PASS`，退出码 0；日志无 `SCRIPT ERROR` / `ERROR`。
  - 新增覆盖：道具布局/四类型/节点/拾取/磁铁跨车道吸附/护盾抵伤不扣分+破盾反馈/冲刺 ×1.25 与撞碎低栏/二段跳单次空中+三次拒绝+峰值>2.1+落地重置+下一跳恢复/重开清零；连击 5 连与 10 连奖励、luna ×1.6 叠加（Token 40 + 奖励 80）、窗口过期、受击清零、经典不计奖励与旧公式；完美跳跃/滑铲/变道各自判定与加分、同类仅一次、窗口外不授、经典仅弹字；幽灵关键帧 10Hz、存取往返、模式隔离、3000 帧上限、坏文件/错版本/坏步长忽略、回放位置与滑铲姿态、开关持久化、结算自动保存更优幽灵；三模式数据/字段/规则标志、模式选择界面进出/键盘/点击/确认/取消/落盘/非法回退、UI 卡片与 6 个新信号单连接；计时挑战 S/B 评级、目标达成标志、最佳时间落盘且不被慢局覆盖、结算 UI 文案；无尽 760m 无伤续航、第二圈偏移、受击 3 次结束、距离/评级/最佳、重开回收节点、暂停手动结束；旧存档默认值、全字段写入、完整往返、非法 id 回退。
- **SwiftShader 截图**：`SHOTS SUMMARY: saved=15/15`，`SHOTS RESULT: PASS`，全部 `1280x720 err=0`；新增 5 张逐张目视检查：
  - `10_mode_select.png`：三模式卡片（TIME TRIAL 高亮 + 当前模式徽标），描述/规则全部在卡片内换行；
  - `11_items_magnet.png`：磁铁 BUFF 倒计时、COMBO x7 与时间条、两枚金币被拉离车道飞向主角；
  - `12_combo_perfect.png`：PERFECT · 完美跳跃 +75 飘字、COMBO x12、护盾+冲刺 BUFF、TARGET 00:36.00，腾空过矮栏；
  - `13_ghost_endless.png`：无尽 303m · 第 1 圈、受击 1/3、青蓝色半透明幽灵（luna）领先玩家，护盾+二段跳 BUFF、COMBO x9；
  - `14_time_trial_result.png`：计时挑战 S 评级、目标 00:36.00 达成、露娜 LUNA、00:35.42、总分 4050、最佳时间/目标时间两行。
- 本地与构建机脚本/资源哈希一致；`logs/selftest.log`、`logs/shot_run.log` 与 `shots/` 已同步回本地。

### 9.7 第 2 轮已知限制与下一轮（音频 / 打磨）建议

1. 新道具/连击/完美/幽灵/模式目前只用原有 7 个音效做钩子（拾取/破盾复用 `coin`/`slide`），缺少专属音效；建议第 3 轮用 `earshot` 合成：磁铁吸附 loop、护盾破裂、冲刺呼啸、二段跳弹射、PERFECT 叮、幽灵入场、模式切换。
2. 道具 buff 与连击/PERFECT 数值只在 headless 自动通关 + 定向构造场景验证，未经真人手感调参（例如冲刺加速度下障碍时机、磁铁吸附观感）。
3. 幽灵只记录位置与滑铲标记（无转向/跳跃姿态细帧），足够同步对照但非完整回放；无尽模式扩展每 600m 复用同一布局，未做难度递增或随机种子变体。
4. 经典模式连击/PERFECT 仅做提示不计分（为兼容第 1 轮旧计分公式与旧测试）；如后续允许更新旧测试，可统一三模式计分。
5. 模式/选角界面的卡片文字由 ZCOOL KuaiLe 渲染，极小字号下装饰感较强；可考虑第 3 轮为说明文字换用另一款可读性更高的中文字体。
6. 经典竞速仍无道具专属 HUD 图标（目前 BUFF 行为纯文字），可升级为带图标与剩余环的 pill。
7. 选角台 3D 预览、模式卡片点击等交互与第 1 轮一致，仅通过信号与 `gui_input` 连接验证，未做真实鼠标点击自动化。

---

## 10. 第 3 轮深修（2026-12-27）：音频扩展（多 BGM + 新音效 + 混音控制）

### 10.1 音效清单（`audio/sfx/`，15 个 WAV：48 kHz / 立体声 / 16-bit PCM，峰值 -1.5 dBFS，无削波）

| 文件 | 时长 | 来源 / 设计 | 触发时机 |
|---|---|---|---|
| `jump.wav`（旧） | 0.31s | 第 0 轮既有 | 起跳 |
| `coin.wav`（旧） | 0.53s | 既有 | 拾取 Token / 连击里程碑 |
| `hit.wav`（旧） | 0.58s | 既有 | 撞障碍受击 |
| `slide.wav`（旧） | 0.38s | 既有 | 滑铲 / 选角切换 |
| `start.wav`（旧） | 0.51s | 既有 | 开始 / 重开 / 选角确认 / 护盾拾取 / 模式确认 |
| `dash.wav`（旧） | 0.51s | 既有 | 400m FINAL DASH |
| `finish.wav`（旧） | 1.04s | 既有 | 冲线结算 |
| `magnet.wav` | 0.96s | earshot 配方：`power_up/synth` + `laser/beam`（-13 dB） | 拾取磁铁（磁铁吸附启动） |
| `shield_break.wav` | 0.72s | earshot 配方：`shield/block` + `glass/break`（-6 dB） | 护盾抵挡 / 破盾 |
| `boost.wav` | 1.12s | earshot 配方：`whoosh_fast/heavy` + `whoosh_big/jet`（-5 dB） | 拾取冲刺 / 冲刺撞碎低栏 |
| `double_jump.wav` | 0.71s | earshot：`jump/spring` | 拾取二段跳 / 空中追加跳 |
| `perfect.wav` | 1.05s | earshot 配方：`success/triad` + `gem/sparkle`（-5 dB） | PERFECT 判定（跳跃/滑铲/变道） |
| `ghost.wav` | 1.40s | earshot 配方：`reverse_swell/ring` + `teleport/out` + `gem/sparkle` | 开局幽灵出现 / 打开幽灵回放 |
| `mode_switch.wav` | 0.32s | earshot 配方：`glitch/short` + `click/thock` | 进入模式选择 / 切换模式卡片 |
| `record.wav` | 1.27s | earshot 配方：`level_up/fanfare` + `gem/sparkle` | 冲线且刷新纪录（新纪录） |

- **生成方式**：用 earshot 的 `make`（带 `recipe` 分层）输出原始 WAV 到 `audio/_raw/`，再由 `tools/audio/finalize_sfx.py` 用 ffmpeg 统一重采样 48 kHz 立体声 16-bit PCM、硬截断 ≤2s、首尾 2ms/18ms 淡入淡出、按采样峰值归一到 **-1.5 dBFS**（低于 -1 dBFS 上限）并逐文件回读校验（时长/声道/峰值/削波数）。
- 命令：`python tools\audio\finalize_sfx.py`（需 `ffmpeg` 在 PATH 中；依赖 earshot 生成的 `_raw/<name>.wav`；本轮生成后已清理 `_raw`，成品 WAV 保留在 `audio/sfx/`）。

### 10.2 BGM 清单（`audio/music/`，3 首 OGG Vorbis：44.1 kHz 立体声，约 178 kbps）

| 文件 | 时长 | 赛段 / 情绪 | 和弦进行（138 BPM，16 小节 = 27.826s 无缝循环） |
|---|---|---|---|
| `neon_dash_bgm.ogg`（旧） | 27.826s | 青蓝段 0–200m（既有） | 既有曲，保留不变 |
| `neon_dash_bgm_sector2.ogg` | 27.826s | 紫粉段 200–400m，梦幻空灵 | Dm – B♭ – F – C（D 小调），柔 pad + 延迟琶音 + 空灵 lead |
| `neon_dash_bgm_sector3.ogg` | 27.826s | 金橙段 400–600m，高能冲刺 | Em – C – G – D（E 小调），16 分驱动贝斯 + 亮琶音 + 领奏旋律 |

- **生成方式**：`tools/audio/synth_bgm.py`（numpy 加法合成，在构建机运行；四拍底鼓 + 侧链压缩感、军鼓/拍手 + 混响、16 分踩镲、锯齿/方波贝斯、detune pad、16 分琶音 + 点八分 ping-pong 延迟、lead 旋律、底鼓侧链 duck、循环卷积混响、母带 EQ + RMS -19 dBFS / 峰值 ≤0.72 限幅；全部延迟/混响尾音取模回卷到循环开头实现无缝循环），再由 ffmpeg `-c:a libvorbis -q:a 5` 转 OGG。
- 与既有曲的平衡：三首同 138 BPM、同 16 小节长度、同 RMS 目标 -19 dBFS（sector2 峰值受限后约 -20.0 dB，sector3 -19.0 dB，既有 -19.1 dB）；频段分布接近（centroid≈1.87–2.48 kHz vs 既有 2.04 kHz）。
- 命令：`python tools\audio\synth_bgm.py all`。

### 10.3 运行时接入（`scripts/main.gd` / `scripts/ui.gd`）

- **音效播放**：原有 `sfx` 字典继续只放 7 个旧播放器（`SFX_*`，保证旧节点/单实例检查零改动）；8 个新音效放在 `sfx_new`（节点名 `SFX2_*`），`play_sfx(name)` 先查 `sfx` 再查 `sfx_new`，播放前检查 `sfx_on` 与 `sfx_level`，按「基础音量 + 档位偏移」设置 `volume_db`；`_shutdown_audio()` 先停全部 16 个播放器、等待 60ms 再释放流。
- **BGM 三段切换**：单 `BGM` 播放器 + `_bgm_streams {sector1,sector2,sector3}`；竞速中按里程 `_bgm_sector_for_distance(d)` 映射 0–199→sector1、200–399→sector2、400–599→sector3（无尽模式按 `d mod 600` 循环三段；计时挑战同样用三段对应曲）。跨段时先 0.18s 淡出，再换流并从 0 淡入 0.25s；`_tick_bgm(dt)` 只在淡入淡出值变化时写 `volume_db`（避免无意义音频属性风暴）。标题/选角/模式页固定 sector1；开始或重开回到 sector1 并重新播放。
- **暂停 / 结算**：进入暂停设 `bgm.stream_paused = true`（恢复清零并必要时重启）；暂停中仍可开关音乐/音效；结算 `bgm.stop()`；返回标题或重开自动恢复。`bgm_active` / `bgm_paused` 记录逻辑状态便于无音频设备环境自测。
- **音频设置面板**：标题页按钮「音频设置 (A)」或 `A` 键、暂停面板「音频设置 (A)」或 `A` 键打开；`音乐 MUSIC`、`音效 SFX` 两行各有「开/关」按钮与「静音 / 低 / 中 / 高」四档按钮（可点击）；键盘：`←/→` 切音乐档、`↑/↓` 切音效档、`1` 音乐开关、`2` 音效开关、`Esc/A/Enter` 关闭。档位映射：音乐 `-80 / -20 / -13 / -7 dB`（静音 / 低 / 中（默认）/ 高）；音效在各自基础音量上加 `-80 / -9 / 0 / +4 dB`。
- **持久化**：存档新增 `[audio] music_on=true, music_level=2, sfx_on=true, sfx_level=2`；旧存档缺段自动取默认值；非法档位夹紧 0–3；`_fill_cfg` 统一写全所有 section，存档往返与旧测试不受影响。
- **UI 状态**：`ui.audio_root / _audio_panel / _audio_music_toggle_btn / _audio_sfx_toggle_btn / _audio_music_btns[4] / _audio_sfx_btns[4]`；`set_audio_state / show_audio_panel / hide_audio_panel / is_audio_panel_open`；切屏自动收起面板，面板遮罩与内容拦截点击避免误触标题开始。

### 10.4 第 3 轮自测与截图结果（构建机实测）

- **Headless 自测**：`SELFTEST SUMMARY: PASS=337 FAIL=0`，`SELFTEST RESULT: PASS`（旧 281 项期望值零改动 + 新增第 30 节 56 项）。覆盖：15 个 WAV 文件存在/48k 立体声 16-bit 头/时长 0.2–2.0s/文件大小合理；原 7 播放器保留 + 8 个新播放器加载 + 节点计数 `SFX_=7 / SFX2_=8 / BGM=1`；3 个 OGG 流加载/全 loop/时长 26–30s/大小合理；赛段映射（经典与无尽回卷）；BGM 标题=1 段、200m 淡入淡出切 2 段、400m 先淡出再切 3 段、单播放器不叠加；暂停/恢复/结算停播/重开回 1 段逻辑状态；静音档 ≤-70dB、低/中/高三档 -20/-13/-7 dB、音乐关闭静音/恢复 -13 dB；音效高档 +4dB、低档 -9dB、静音档与关闭开关拦截播放；`[audio]` 写入/重置/回读、旧档默认值；面板开关、`1/2/←/→/↑/↓/Esc` 键位与暂停中打开；8 个事件钩子（磁铁/冲刺/二段跳道具拾取、空中二段跳、护盾破盾、PERFECT、幽灵出现、模式切换、新纪录触发 record 而普通结算不触发）。
- **SwiftShader 截图**：`SHOTS SUMMARY: saved=17/17`，`SHOTS RESULT: PASS`，全部 `1280x720 err=0`；新增 2 张已目视检查：
  - `shots/15_audio_settings.png`：标题页上方的音频设置面板（音乐/音效开，居中的「中」档高亮，说明与键位提示完整）；
  - `shots/16_audio_fx.png`：计时挑战露娜 133m 滑铲：`PERFECT · 完美滑铲 +75` 飘字 + `护盾抵挡 · 破盾抵消本次受击` 提示 + 蓝色破盾暗角 + `冲刺 2.8s` BUFF + `COMBO x14` + `TARGET 00:36.00`。
- 本地与构建机脚本/音频/截图哈希一致；`logs/selftest.log`、`logs/shot_run.log` 已同步回本地。

### 10.5 第 3 轮已知限制与下一轮打磨建议

1. 音频验收以文件格式校验（48kHz/立体声/16-bit/≤2s/峰值 -1.5 dBFS/无削波）与构建机 headless 触发为主；构建机无音频输出设备，未做人耳试听与混音主观评估，音量档实际响度感受需在有音响的机器上试玩确认。
2. 新 BGM 为代码合成的 16 小节循环（27.8s），结构上没有分段变奏（前奏/高潮/尾声），长时间循环会显得重复；下一轮可加 2–3 段 variation 或按 2 圈后切鼓组变化。
3. 新音效由 earshot 公共域设计拼装 + 统一母带处理，风格偏复古芯片/合成，与既有 7 个音效的音色是否完全一致需要试听确认。
4. 第 2 轮遗留项仍成立：幽灵仅位置+滑铲标记、无尽循环固定布局、经典模式连击/完美只提示不计分、道具 BUFF 未做图标化；可安排第 4 轮做统一打磨（HUD 图标化、结算动画、新音效试听微调、BGM 分段变奏）。

---

## 11. 多轮深修终验（第 4 轮 · 2026-12-27）

> 完整对比报告（与 ai-parkour 的逐维对比、四轮累计清单、真实不足）见 **`docs/COMPARISON.md`**。

### 11.1 本轮打磨落地

- **标题页英雄构图**：标题机位改为右侧取景（hero 投影 x≈870–1210），主角站在标题文字下方、开始按钮与操作条之外；selftest 增加 4 项几何断言（不压开始按钮、不压标题、不超出提示区），`shots/01_title.png` 与 `shots/17_title_final.png` 目视确认。
- **BUFF 图标胶囊**：HUD 左侧 4 个固定槽「彩色字标 + 名称 + 倒计时/就绪 + 进度条」胶囊（磁铁/护盾/冲刺/二段跳），替代原纯文字行；selftest 6 项断言覆盖显隐、进度值、中文标签与超时隐藏。
- **无尽难度递增 + 赛道按圈重建**：`endless_tier(d)=clamp(int(d/600),0,3)`，每圈速度 +3.5%（上限 ×1.105）；第 3 圈起追加 7 行、第 4 圈起追加 13 行障碍（每行至少 1 条空车道、与基础行错开 ≥12m）；HUD 显示「无尽冲刺 · 难度 n/4」与「里程 · 第 N 圈」；同时补全无尽 600m 之后的路面/护栏/车道虚线/霓虹拱门/楼宇按圈生成与回收（此前黑场）。selftest 10 项断言 + 600→1300m 自动通关无伤 + 节点回收复原。
- **幽灵回放增强（旧档兼容）**：录制新增 `jump` 跳跃相位通道（与主关键帧同长、`ver` 仍为 1，缺省即旧档）；回放时空中前倾 `-0.60·sin(π·jump_u)`，滑铲帧脚下亮起青蓝圆环标记并压扁；旧 5 字段幽灵照常加载。selftest 9 项断言。
- **经典模式连击/PERFECT 加分**：按约定保持仅提示不计分（启用会改动旧 `result_score_formula` 自动通关基线期望值，违反「旧断言零改动」约束；计时挑战/无尽冲刺已计分）。

### 11.2 终验结果（构建机实测）

- `--selftest`：**`SELFTEST SUMMARY: PASS=364 FAIL=0`**，`SELFTEST RESULT: PASS`，退出码 0，无 ERROR/WARNING（337 → 364，新增第 31 节 29 项）。
- `--shots`：**`SHOTS SUMMARY: saved=20/20`**，`SHOTS RESULT: PASS`，全部 1280×720 `err=0`，无 ERROR；新增 `17_title_final.png`（修复后的标题页）、`18_buffs_endless.png`（无尽第 3 圈 难度 3/4 + 4 个 BUFF 胶囊 + 空中幽灵 + 按圈重建的赛道）、`19_luna_s_result.png`（经典模式露娜 Token×1.6 总分 3280 评级 S）；修改的 `01_title / 11_items_magnet / 12_combo_perfect / 13_ghost_endless / 16_audio_fx` 已复看无缺陷。
- 本地与构建机全部脚本/字体/头像/GLB/音频/截图/README/docs 哈希一致；`logs/selftest.log` 与 `logs/shot_run.log` 已同步回本地。
- 花费：本轮及四轮累计均为 **0 元**（全免费链路，无付费 API）。

---

## 12. 第 5 轮（M1「最小可玩升级包」· 2026-12-27/28）

> 依据 `docs/UPGRADE_PROPOSAL.md` §2 / §3 / §5.2 落地 M1 = **S0（P0 混音修复）+ S1（BGM 双播放器交叉淡入）+ S2（2 名 AI 对手）+ S3（6×8=48 条角色语音）+ S4 精简（4 路音量面板 + 电平条 + 字幕开关）+ D3（源音频 loudnorm 重刷）**。P2（看台/广告牌/飞艇/登场秀/成就图鉴）未做。全部重活在构建机完成，本地零 Godot/音频计算。

### 12.1 S0 / P0：修「本机听不见」的根因 + 让「听得见」可测

- **增益结构**：`AUDIO_MUSIC_DB := [-80.0, -8.0, -3.0, 1.0]`（静音/低/中/高，默认中 = −3 dB；相对差仍 −8/−3/+1）；SFX 基准抬高为 `jump −2 / coin −4 / hit −1 / slide −2 / start 0 / dash −1 / finish 0`，新 8 个 `magnet −3 / shield_break −1 / boost −1 / double_jump −2 / perfect −1 / ghost −3 / mode_switch −2 / record 0`；`AUDIO_SFX_OFFSET_DB` 不动。
- **总线 + 限幅**：`_ensure_audio_buses()` 建 `Music / Sfx / Voice` 三条总线（send → Master，0 dB）；BGM 双播放器挂 `Music`、15 个 SFX 挂 `Sfx`、语音播放器挂 `Voice`；`Master` 加 `AudioEffectLimiter`（`threshold_db = −3.0`、`ceiling_db = −0.5`；Godot 4.8 同时存在 `AudioEffectLimiter` 与 `AudioEffectHardLimiter`，按方案用前者）。
- **可观测**：4 处 `load_from_file` 返回 null 时 `push_error`；`_ready()` 打印一行 `AUDIO_SELFCHECK driver=… bgm_len=27.826 bgm_streams=3 sfx=15/15 bus=4 limiter=true master_db=0.0`。
- **selftest**：仅改动方案点名/语义绑定的 4 条旧断言——`audio_bgm_volume_safe`（默认中档 −3±0.5 dB 且 ≤0）、`audio_music_levels_low_mid_high`（低/中/高 → −8/−3/+1，相对差不变）、`audio_music_on_restores`（恢复后回中档 −3 dB 而非旧 −13 dB）、`audio_bgm_single_player_no_overlap`（同一时刻仅 1 个 audible）——其余 360 条旧断言期望值零改动；新增断言 **`audio_master_peak_after_1s_gte_minus14`**（仅 BGM 播放 1 s 后读 Master 峰值，构建机 Dummy 实测 **−5.68 dBFS**，WASAPI 实测 **−3.01 dBFS**）。
- **真机探针** `tools/audio/probe_audio.gd`：只读实例化 `main.tscn` 约 3 s，输出 `driver / buses / limiter / bgm.playing / peak_master_L,R / Sfx 触发 / 语音 cue`。构建机以 `--headless --audio-driver WASAPI` 实跑（真实 WASAPI 音频端点）：
  `PROBE_RESULT: PASS driver=WASAPI peak_master_L=-3.01 peak_master_R=-3.11 bgm.playing=true peak_ok=true voice_dur=3.36`（日志 `logs/probe_audio.log`）。本机同样命令：`tools\godot\Godot_v4.8-stable_win64.exe --path . --resolution 640x360 -s tools\audio\probe_audio.gd`。
- **验收前置（P0-3，只读）**：试听前请把 Windows 默认输出设备切到实际在用的音箱/耳麦、主音量 ≥ 50%，并确认音量合成器里 `Godot_v4.8-stable_win64.exe` 未被单独拉到 0。（方案实测本机当时系统音量 16% ≈ −26.8 dB，会把已修好的增益再压成不可闻；本轮未改任何系统设置。）
- **P0-4 导出隐患（文档级记录，未改）**：项目无 `.import`/`.godot` 缓存，音频全靠 `load_from_file` 直读裸文件；从源码目录 `--path` 运行没问题，但将来 `--export-release` 打包时 `.ogg/.wav` 默认不会进 PCK → 包内静默无声。届时需先 `--import` 生成 `.import` 改用 `load()`，或在导出预设 `include_filter="*.ogg,*.wav"` 并用探针在导出包上冒烟。

### 12.2 S1 / P1-3（轻量）：BGM 双播放器交叉淡入

- 两个 `AudioStreamPlayer`：`BGM`（主句柄，旧断言沿用）与 `Music2`（名字不以 `BGM` 开头，旧节点计数断言 `_count_prefixed("BGM")==1` 不变），都在 `Music` 总线；`_bgm_players[_bgm_active]` 为当前轨。
- 切换：旧轨在 `BGM_XFADE_OUT=0.25s` 内按 `_bgm_fade` 从目标电平淡到 −80 dB → 交接时新轨在另一播放器上以目标 −18 dB 起播并 `BGM_XFADE_IN=0.30s` 内升到目标电平（`_apply_bgm_volume` 用 `_bgm_fade` 做 lerp），旧播放器 `stop()` —— 全程新轨起步即有声，消除旧版「先静音 0.18s 再起」的缝；每次交接 `_bgm_active` 取反。
- 暂停/恢复保持 `stream_paused` 语义不变（`audio_bgm_pause_sets_stream_paused` / `audio_bgm_resume_clears_paused` 原样通过）；结算 `stop()` 当前轨。暂未新增 `final` 高能段（S5 留给下一轮）。
- 新增断言 6 项（第 33 节）：双播放器存在、跨段换槽、旧播放器已停或静音、单 audible、pending 时向下淡出、交接后升到目标电平且无静音缝。

### 12.3 S2 / P1-1：2 名 AI 对手（`scripts/rivals.gd`，约 480 行）

- **同场**：经典竞速与无尽冲刺各生成 2 名对手（`RIVAL_COUNT=2`），计时挑战固定不 spawn（保计时基线）；`rivals_on` 默认 `true`，`rival_difficulty` 默认 `1` = 标准。模型复用 `assets/heroes/*.glb` 中除玩家所选角色之外的另 2 个（如玩家 nova → 对手 mira/blaze），`_load_glb` 缓存克隆，外加软阴影 + 脚下霓虹环。
- **只读、确定性**：只读 `Cfg.OBSTACLE_ROWS`（无尽按圈追加 `add_lap_rows`），不写 `hits/tokens/distance/score`；决策 = `选道（提前 30 m 锁定：当前道可过则保持，否则选最近可过道；low_bar 可跳、high_wall/slide_gate 需换道）+ 距栏 ≤2.6 m 起跳 / 距门 ≤2.0 m 滑铲`，全部由 `(dist, race_time, wobble 相位)` 决定，无随机数。
- **速度**：`hero_speed_at(d) × 难度(0.92 / 1.00 / 1.08) × wobble(±1.8%, 周期 1.7–2.3 s) × 橡皮筋(玩家领先/落后 18 m 内最多 ±6%)`；无尽再乘 `endless_speed_mult`。三档实测同位置速度单调且比值一致。
- **名次 / 超车**：`rank = 1 + #{对手在玩家前方}`；`overtake`（玩家超过对手，用上一步的玩家距离做基准避免移动误判）触发 `boost` 音效 + 角色 `overtake` 语音 + toast「超车！名次上升至 第 N 名」；被超越触发 `ghost` 音效 + `overtaken` 语音 + toast；同样带 0.9 s 冷却防抖。HUD 赛段卡下新增名次胶囊「名次 2/3 · 标准」；结算页新增名次表（`名次 第 k/N 名 · 超车 x 被超 y` + 3 行按用时排序的 `名次. 角色 用时 ±差值 ◀ 你`），`result_data` 增 `rank / total_racers / rivals / overtakes / overtaken`（无对手的旧模式行不变）。
- **难度三档 UI**：标题页左栏新增「AI 对手难度 (R)：休闲 0.92 / 标准 1.00 / 专家 1.08」三个按钮（默认「标准 1.00」高亮），`R` 键循环；写入 `neon_dash_save.cfg` 新节 `[race] rivals=true, difficulty=1`，缺省兼容旧档。
- **新增断言 29 项**（第 34 节）：常量/默认开关/难度倍率、另 2 个 GLB 映射、经典 spawn 2 名、模型来自 heroes、起点名次一致、restart 不泄漏节点、计时 0 对手、开关关闭 0 对手、三档速度有序、难度持久化与回读、名次数学（2/1/3）、玩家超车检测 + 语音 + 字幕、被超检测、整局自动通关结果表 3 行 + 分数公式不变（对手不改计分）、结果表排序与 gap、结算名次与行一致、冲线语音/字幕后、名次表 UI、无尽 spawn、HUD 名次胶囊、标题三按钮、R 键循环/回绕、同输入可复现、橡皮筋钳制。

### 12.4 S3 / P1-2：48 条角色语音（6 角色 × 8 事件）

| 角色 | 声线（`gw_*` 克隆） | 参考音色（BreezeBlue） | 对应 |
|---|---|---|---|
| nova 诺瓦 | `gw_gpt` | 清雅引路（中音干净、逻辑重音精准） | 沉稳大姐头 |
| mira 米拉 | `gw_gemini` | 哈基米娘（猫系机灵、短句带弹性） | 俏皮高跳 |
| blaze 布雷兹 | `gw_ds` | 大肥鱼（清亮甜软、尾音上扬） | 涡轮冲劲 |
| luna 露娜 | `gw_kimi` | 墨香少女（清澈柔软、书卷气） | 星月轻柔 |
| volt 伏特 | `gw_glm` | 灵犀助手（清亮利落、句尾干净） | 雷霆干脆 |
| echo 艾可 | `gw_claude` | 香农小姐（清冷克制、字字清晰） | 稳健沉静 |

- **事件 8 个**：`select`（选角/试听）、`start`、`overtake`、`overtaken`、`hit`、`perfect`、`finish_win`、`finish_lose`。台词库单一数据源 `tools/audio/voice_bank.json`（`text` 同时是 TTS 朗读稿与字幕文本，已同步写入 `scripts/game_config.gd` 的 `VOICE_LINES`；48 条互不重复，符合 `ROSTER` 人设）。
- **合成链路**：`tools/audio/gen_voice.py` 逐条 POST 本机 Breeze 服务 `http://127.0.0.1:8080/v1/audio/speech`（`voice_id=gw_*`、带 `instruction` 导演指令、`seed=42`、2 路并发）→ 24 kHz 单声道 raw → `tools/audio/finalize_voice.py`（20 ms RMS 去首尾静音、4 ms/12 ms 淡入淡出、31 抽头半带 FIR 升采样到 48 kHz、峰值归一到 **−1.5 dBFS**、截断 ≤5.5 s、双声道 16-bit PCM）→ `audio/voice/<hero>/<event>.wav`。实测 48/48 成功、`FINALIZE_VOICE count=48 bad=0`，时长 1.44–4.87 s，峰值全部 −1.50 dBFS（明细 `logs/voice_report.json`）。2 条初版超 5 s（mira/echo 的 select）已缩短台词重录。
- **运行层** `scripts/voice_mgr.gd`：单通道 `VoiceCue`（`Voice` 总线）+ 懒加载缓存；**优先级** `hit/finish_* = 4 > perfect = 3 > start/overtake/overtaken = 2 > select = 1`（高抢占低，同级/低级在 hold 窗内被拦）；**cooldown** 同事件 1.2–1.6 s 不重复（select/start/finish 0.4–0.5 s）；**duck**：开口时 `Music` 总线 0.10 s 降到 −6 dB、hold = 语音时长 + 0.02、0.22 s 回升；**暂停**：`stream_paused` 随游戏暂停/恢复；**开关**：`voice_on / voice_level / subtitles` 持久化到 `[audio]`。
- **字幕条**：屏幕底部（y=616–668）角色名 + 台词，2.0 s 自动淡出，可被下一条顶替；`subtitles` 开关关闭时不显示；切屏自动收起残留字幕。
- **接线点**：选角台进入与每次切换角色 → `select`（试听，`V` 重播；音频面板另有「试听当前角色语音 (V)」按钮）；`start_from_title / restart_race` → `start`；玩家超车/被超 → `overtake / overtaken`；`register_hit` → `hit`；`_award_perfect` → `perfect`；`finish_race`（仅当有对手时）→ 第 1 名 `finish_win` 否则 `finish_lose`；`break shield` 本版本用 `hit` 声 + 破盾音效，未单独配语音事件。
- **新增断言 27 项**（第 35 节）：词库 6×8、48 文件存在/可加载/48k 立体声 16-bit/时长/大小、48 行互异、声线映射、事件表、优先级序、开播时长/hold/字幕/duck 起始、duck 0.15 s 降至 −6 dB 且 Music 总线同步、低级被拦、高级抢占、cooldown 拦截、force 旁路、duck 释放回 0、字幕自动淡出、字幕关不显示、语音关阻断 + Voice 总线静音、开回恢复、选角进入/切换/V 重播试听、start/perfect/hit/经典起跑钩子、暂停/恢复 `stream_paused`、旧档缺新键默认值。

### 12.5 S4 精简 / P1-4：4 路音量面板 + 电平条 + 字幕开关

- 面板从 2 行扩为 **主音量 MASTER / 音乐 MUSIC / 音效 SFX / 语音 VOICE** 4 行，每行「开/关」+ 四档「静音 / 低 / 中 / 高」+ 右侧实时电平条（读 `AudioServer.get_bus_peak_volume_left_db`：Master/Music/Sfx/Voice，映射 −60…0 dB → 0…1）；下方新增「字幕 SUBTITLES 开/关」与「试听当前角色语音 (V)」按钮。
- 线路电平：Master 总线 `AUDIO_MASTER_DB = [−80, −8, 0, +3]`（默认中 = 0 dB 原样直通，高 = +3 dB 由 limiter 封顶）；Music 播放器增益 `[−80, −8, −3, +1]`；Voice 总线 `[−80, −8, −3, +1]`；Sfx 维持「基准 + `[−80, −9, 0, +4]`」。`set_master_on / set_master_level / set_voice_on / set_voice_level / set_subtitles_on` 与 `cycle_*` 齐全。
- 键盘：面板内 `←/→` 音乐档、`↑/↓` 音效档、`PgUp/PgDn` 主音量档、`[ / ]` 语音档、`1` 音乐开关、`2` 音效开关、`3` 语音开关、`4` 字幕开关、`V` 试听、`Esc/A/Enter` 关闭；`_input_key` 旧键位零冲突。
- 持久化：`[audio]` 新增 `master_on, master_level, voice_on, voice_level, subtitles`（旧 4 键 `music_on/music_level/sfx_on/sfx_level` 语义与读写完全兼容，`audio_legacy_save_defaults` 原样通过）。
- 新增断言 22 项（第 36 节）：4 行节点、4 条电平条、Master 低/静音/中/高/关/开总线值、Voice 高/低/静音总线值、`3/4/PgUp/PgDn/[ ]/V` 键位、4 路键写盘与回读、电平条随 `play_sfx("hit")` 输出抬升。
- 精简范围说明：本轮**未做**方案中可选的连击音阶/菜单悬停/确认音等新 SFX（复用现有 15 个音效 + `pitch_scale` 留待后续）。

### 12.6 D3：源音频 `loudnorm` 重刷（`tools/audio/renorm_audio.py`）

| 文件 | 前 (I / TP) | 后 (I / TP) | 采样数 (校验) |
|---|---|---|---|
| `neon_dash_bgm.ogg` | −16.0 LUFS / −3.4 dBTP | **−14.0 LUFS / −1.5 dBTP** | 1 227 130（27.826 s，未变） |
| `neon_dash_bgm_sector2.ogg` | −17.2 LUFS / −3.1 dBTP | **−13.9 LUFS / −0.7 dBTP** | 1 227 130（27.826 s，未变） |
| `neon_dash_bgm_sector3.ogg` | −16.1 LUFS / −2.8 dBTP | **−14.0 LUFS / −0.7 dBTP** | 1 227 130（27.826 s，未变） |

- BGM 用两遍 `loudnorm=I=-14:TP=-1:LRA=11:linear=true`（线性增益，不做动态压缩；`libvorbis -q:a 5`，44.1 kHz 立体声）；容器时长元数据由 27.826→27.900 s，但解码样本数与原件逐样本一致，循环无缝性不变。
- 15 个 SFX：`volumedetect` 后线性增益，峰值由 −2.0 dBFS 的 7 个（coin/dash/finish/hit/jump/slide/start）抬到 **−1.50 dBFS**，其余 8 个原本即 −1.50 dBFS（增益 0 dB）；格式仍 48 kHz / 立体声 / 16-bit PCM，时长与采样数不变。明细 `logs/renorm_report.json`。

### 12.7 第 5 轮自测 / 截图 / 探针结果（构建机实测）

- **Headless 自测**（`--headless -- --selftest`）：**`SELFTEST SUMMARY: PASS=469 FAIL=0`**，`SELFTEST RESULT: PASS`，退出码 0，无 ERROR / SCRIPT ERROR / 泄漏告警（364 → 469，新增第 32–36 节 105 项；旧断言仅 4 条音量/单播放器相关断言按预期调整，其余 360 条零改动）。`AUDIO_SELFCHECK driver=Dummy mix_rate=44100 bgm_len=27.826 bgm_streams=3 sfx=15/15 bus=4 limiter=true master_db=0.0`；响度探针 `peak_master_L=-5.68 dBFS peak_master_R=-6.40 dBFS (BGM only, mid level, driver=Dummy)`。
- **真机探针**（构建机 WASAPI，`logs/probe_audio.log`）：`PROBE_RESULT: PASS driver=WASAPI peak_master_L=-3.01 peak_master_R=-3.11 bgm.playing=true peak_ok=true voice_dur=3.36`；`play_sfx("jump")` 后 Sfx 总线 0.15 s 推进 0.163 s、Master 峰值 +限幅封顶 −0.50 dBFS；`rivals_active=true rivals_n=2`。
- **SwiftShader 截图**（`run_shots.cmd`）：**`SHOTS SUMMARY: saved=24/24`**，`SHOTS RESULT: PASS`，全部 `1280x720 err=0`，无 ERROR（20 → 24）。新增 4 张 + 重拍 6 张，均已拉回本地逐张目视无黑屏/乱码/截断：
  - `20_rivals_race.png`：经典 184 m：玩家 nova 居中，对手 mira（左前）与 blaze（右前，带霓虹环）同场，HUD 名次胶囊「名次 2/3 · 标准」、toast「超车！名次上升至 第 2 名」、底部字幕条「诺瓦 NOVA · 超车成功，节奏正好。」
  - `21_rivals_result.png`：经典结算 + 3 行名次表（`名次 第 2/3 名 · 超车 2 被超 3` / `1. 米拉 MIRA 00:36.93 −1.07s` / `2. 诺瓦 NOVA 00:38.00 ◀ 你` / `3. 布雷兹 BLAZE 00:39.52 +1.52s`）+ 冲线字幕「冲线。差距我记下了，下一局再追。」
  - `22_select_voice.png`：选角台 mira + 字幕条「米拉 MIRA · 米拉登场！再高的栏也拦不住我喵。」
  - `23_title_rivals.png`：标题页左栏三档难度按钮（标准 1.00 高亮）；`15_audio_settings.png` 重拍为 4 路音量 + 4 条电平条 + 字幕开关 + 试听按钮；`01_title.png` / `06_result.png` / `14_time_trial_result.png` / `19_luna_s_result.png` 复看无回归（旧结算页不显示名次表；选角残留字幕已消除）。
- **本地 vs 构建机一致**：`scripts/`、`audio/`（music 3 + sfx 15 + voice 48）、`tools/audio/`、`shots/`（24）、`logs/`（5）、`README.md`、`docs/` 两侧 SHA256 一致（见 `logs/` 核对）。
- 花费：本轮 **0 元**（Breeze 为本地 CPU 服务；Godot / ffmpeg / Python 均为既有工具）。

### 12.8 第 5 轮已知限制与下一步

1. **未做人耳试听**：本机与构建机都没有由本轮执行的试听；语音只验证了文件规格、时长、峰值、事件映射、优先级/duck/字幕与探针可播。音色是否贴合人设、四档实际响度差异需玩家双击 `开始游戏.cmd` 试听确认（验收前先看 §12.1 的系统音量前置检查）。
2. **语音版权**：`gw_*` 声线克隆自 BreezeBlue 公开试听页，按同门项目 [ai-parkour](https://github.com/AIzenHi/ai-parkour) 的 `VOICE_CAST.md` 约定仅限本机个人游玩，**不得对外分发**；`audio/voice/` 随仓库公开仅为保证游戏开箱可玩，请勿单独提取、再分发或商用。
3. **AI 对手手感未真机调参**：三档倍率与橡皮筋系数为常量（`game_config.gd` 的 `RIVAL_*`），构建机无法真人试玩；若实际追不上/被拉爆，改常量即可。
4. **未做项**：S5（`final_sprint` 高能段 + 结算收束）、P2 世界密度/冲线表演/登场秀/成就图鉴，以及 S4 可选的连击音阶/菜单音效。
5. **导出包音频风险**（§12.1 P0-4）仍在，出包前需处理。
6. 真机探针在构建机 session 0 以 `--headless --audio-driver WASAPI` 跑在虚拟音频端点上（真实 WASAPI 混音链路，非 Dummy）；本机声卡上的读数请玩家按 §12.1 命令复测一次留存。

### 12.9 第 5 轮新增 / 修改文件

- 新增 `scripts/rivals.gd`、`scripts/voice_mgr.gd`、`audio/voice/<6 角色>/<8 事件>.wav`（48 个，32 MB）、`tools/audio/voice_bank.json`、`tools/audio/gen_voice.py`、`tools/audio/finalize_voice.py`、`tools/audio/renorm_audio.py`、`tools/audio/probe_audio.gd`、`shots/20_rivals_race.png`、`21_rivals_result.png`、`22_select_voice.png`、`23_title_rivals.png`、`logs/probe_audio.log`、`logs/voice_report.json`、`logs/renorm_report.json`。
- 修改 `scripts/game_config.gd`（`RIVAL_*` / `VOICE_*` 常量与辅助函数）、`scripts/main.gd`（总线/限幅/增益/交叉淡入/语音与对手接线/4 路设置/存档 `[race]` 与新 `[audio]` 键/按键）、`scripts/ui.gd`（4 路音频面板 + 电平条 + 字幕条 + 名次胶囊 + 结算名次表 + 标题难度行）、`scripts/selftest.gd`（3 条点名断言更新 + 第 32–36 节 105 项）、`scripts/shots.gd`（重拍 6 张 + 新增 4 张，24 张）、`audio/music/*.ogg`（3 首 loudnorm）、`audio/sfx/*.wav`（15 个峰值统一 −1.5 dBFS）、`README.md`、`docs/COMPARISON.md`。
- `docs/UPGRADE_PROPOSAL.md` 未改动（方案原文）。
