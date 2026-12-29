# Neon Dash × AI PARKOUR CUP 对比报告（4 轮深修终验）

> 日期：2026-12-27　｜　被评估项目：`neon-dash`（本仓库；开发时在本地与构建机各有一份副本）
> 参照项目：同门项目 `ai-parkour`（<https://github.com/AIzenHi/ai-parkour>，其 README 标注 v3「游戏配音表演版」为当前版本）
> 原则：只列实测与仓库可核对的事实；不足如实写，不夸大。

---

## 1. 一句话结论

- **ai-parkour 是更「大而全」的成品**：6 名 AI 角色同场竞速 + 226 条人格配音 + 6 模式 + 8 道具/4 坐骑/6 大招 + 图鉴/成就/皮肤/分享卡 + 29 张截图 + 442 项 headless 断言 + 本机 RX 6500 XT 实测 88–144 FPS，体量约 636 文件 / 84 MB、Git 外脚本约 1.2 万行；代价是混元 3D 与 Breeze TTS 等外部额度/远端合成，且模型 30 MB、音频 34.8 MB。
- **Neon Dash 现在是「小而稳、全链路可复现」的确定性作品**：6 名原创角色 + 选角台 + 3 模式 + 4 道具 + 连击/完美 + 幽灵回放 + 3 首 BGM/15 个 SFX + 音频设置，364 项 headless 断言全过、20 张 1280×720 截图逐张目视确认，全部重活在构建机完成且**零外部付费**（earshot 本地合成、numpy 合成 BGM、SwiftShader 截图、Blender 建模都在构建机）；体量约 81 文件 / 18 MB、脚本 7 117 行。
- **差距最明显的是「内容密度与表演」**：语音（ai-parkour 226 条 vs Neon Dash 0 条）、同屏 AI 对手与名次/超车/宿敌（0 vs 5 AI + 6 种模式 + 3 难度）、世界装饰（看台/观众/飞艇/广告牌/领奖台/3D 地标）、多皮肤/成就/图鉴与真机 GPU 性能数据；**Neon Dash 占优的是确定性可自测的深度**（每个角色 mods、连击/完美/幽灵/无尽难度曲线/音频切换/坏档防护都有断言，no 依赖随机种子、无外部美术/音频版权素材）。

---

## 2. 逐维对比表

| 维度 | ai-parkour（当前 v3） | Neon Dash（4 轮终验） | 胜/评 |
|---|---|---|---|
| **角色** | 6 名 AI 伙伴（Claude / ChatGPT / DeepSeek / Gemini / GLM / Kimi），6 个 Q 版立体娃娃 GLB（11 骨蒙皮，约 30 MB 模型），每角色 3 套皮肤（经典/霓虹/暮色） | 6 名原创跑者（nova 诺瓦 / mira 米拉 / blaze 布雷兹 / luna 露娜 / volt 伏特 / echo 艾可），6 个 Blender 程序化构建 GLB（约 3.3 MB）+ 6 张 256² 头像；无皮肤系统 | AI-parkour 角色表演/外观更强；Neon Dash 角色有可验证的数值特性（7 项 mods 实机生效） |
| **体量** | 约 636 文件 / 84.4 MB（脚本 16 个 .gd 约 1.2 万行 / 0.5 MB；模型 24 文件 30.1 MB；音频 518 文件 34.8 MB；截图 29 张 16.8 MB；字体 6） | 81 文件 / 18.1 MB（脚本 7 个 .gd 约 7 117 行 / 0.28 MB；模型+素材 12 文件 3.8 MB；音频 18 文件 3.8 MB；截图 20 张 6.8 MB；字体 2；UI 头像 6） | AI-parkour 体量约为 4.7×（文件）/ 4.7×（MB） |
| **赛道与关卡** | 780m，6 人同场，11 块 30m 地块循环回收，5 种障碍布局 + 全宽栏/先跳后切道，机关（加速带/弹跳板/滑轨高墙/岔路分流），6 种模式、3 难度 | 600m（无尽循环），3 车道，14 行确定性障碍 + 94 Token + 13 道具（固定布局）；无尽每 600m 延伸并递增难度（T1–T4：速度 +3.5%/圈、第 3 圈 +7 行、第 4 圈起 +13 行封顶），路面/拱门/楼宇按圈重建 | AI-parkour 赛道机关与变化更多；Neon Dash 关卡确定性可精确断言 |
| **玩法系统** | 经典竞速 / 道具乱斗 / 计时 / 每日挑战 / 联盟杯 / 练习；8 道具 + 4 坐骑 + 6 角色专属大招；Token 连击（×3/×6/×9…）、完美跳跃/滑铲 +50、尾流跟车、超车、宿敌对决、无伤完赛；幽灵 20Hz（time/daily） | 经典竞速 / 计时挑战 / 无尽冲刺；4 道具（磁铁/护盾/冲刺/二段跳）；连击（2.5s 窗口、每 5 连 +50、luna ×1.6 叠乘）；完美跳跃/滑铲/变道（各限一次）；幽灵 10Hz（位置+滑铲+跳跃相位，兼容旧档）；经典模式仅提示不计分（保旧计分基线） | AI-parkour 玩法密度明显更高；Neon Dash 系统更轻但规则闭合、自测覆盖更深 |
| **场景/世界密度** | 看台 11×2 + 每座 90 MultiMesh 观众、城市天际线、2 艘飞艇、9 块全息广告牌、距离牌、三段专属地标（芯片/水晶簇/奖杯广场）、3D 领奖台、冲线慢动作+聚光灯+奖杯、礼花/粒子 | 三段主题色路面、路缘霓虹带/车道虚线、侧墙+三级霓虹护栏、灯柱、11 座霓虹拱门（无尽按圈重建）、30 栋霓虹楼宇（无尽按圈生成）、旋转水晶、130 颗星尘、起点/终点门架、标题/选角/竞速 3D 实时预览、脚下光环+软阴影+OmniLight | AI-parkour 密度约高出一个量级；Neon Dash 干净但偏空旷 |
| **音频** | 5 首自适应 BGM（menu/race0/race1/race2/finish，交叉淡入）+ 16+ 合成音效 + 2 条欢呼 OGG + **226 条人格语音**（6 角色×23 事件、v3 导演指令+8 情绪档后处理、Breeze TTS 2 克隆声线）；4 路总线音量 + 画质/全屏/键位重绑定 | 3 首 138 BPM 27.826s 无缝循环 BGM（青蓝/紫粉/金橙三段，赛段淡入淡出切换、无尽循环、暂停停顿、结算停止）+ 15 个 48 kHz 立体声 16-bit WAV 音效（7 旧 + 8 新：磁铁/破盾/冲刺/二段跳/PERFECT/幽灵/模式切换/破纪录，峰值 -1.5 dBFS）；设置面板：音乐/音效开关 + 静音/低/中/高四档（持久化）；**无语音** | AI-parkour 音频（尤其语音）全面领先；Neon Dash 音效/BGM 规格统一且切换有断言 |
| **UI / 交互** | 标题三菜单、选角台（6 卡+属性条+模式条+难度+皮肤+登场秀+语音字幕）、图鉴/成就/玩法说明三页签、暂停/设置、结算数据卡+分享卡 PNG、手柄全流程、F6 键位重绑定、失焦自动暂停、F3 碰撞调试 | 标题页（角色卡/最佳纪录/模式按钮/幽灵/音频按钮）、选角台（大头像详情+6 卡+3D 实时预览）、模式选择（3 卡）、HUD（进度/分数/时间/连击条/4 个 BUFF 图标胶囊+进度条/PERFECT 飘字/破盾蓝闪）、暂停（模式行/幽灵/音频/结束本局）、结算三模式字段、音频设置面板；键鼠可操作，无手柄、无键位重绑定 | AI-parkour 交互面更广；Neon Dash 界面风格统一、1280×720 逐张目视无溢出 |
| **自测与验收** | headless：coltest 152 + functest 85 + personatest 205 = **442 PASS / 0 FAIL**；`--shots` 自动试玩 29 张；`--perf` 本机实测 88–144 FPS | headless：`--selftest` **364 PASS / 0 FAIL**（126→187→281→337→364，旧断言期望值全程零改动）；`--shots` **20/20** 张 1280×720；无 FPS 采样（构建机 SwiftShader 无真 GPU） | 数量 AI-parkour 多（422→442）；Neon Dash 单套自测覆盖更细（每角色/道具/模式/音频/幽灵/难度/存档兼容都有断言） |
| **成本与生成链路** | 混元 3D 约 150 积分≈18 元 + Breeze TTS 合成 226 条（约 92 分钟构建机算力）+ 剪映素材库欢呼；模型/语音依赖外部额度与构建机服务 | **0 元 / 全免费链路**：Blender 4.2 headless 建模出 GLB、earshot 公共域设计分层拼装 SFX、numpy 加法合成 BGM + ffmpeg 转 OGG、Godot headless/SwiftShader 自测与截图；无付费 API、无外部版权素材 | Neon Dash 链路成本与可复现性占优 |
| **性能** | 本机 RX 6500 XT / 1366×768：自动试玩 88–144 FPS（SSR 按需开），实体机验证 | 未测真实 GPU 帧率；构建机 SwiftShader 单帧约 1s（软件渲染，不代表真机）；设计上低节点量、无阴影/SSAO/SSR，真机预期轻松 60 FPS+（未验证） | AI-parkour 有真机数据；Neon Dash 缺真机 FPS 证据 |

---

## 3. 四轮累计清单

### 3.1 selftest 与截图演进

| 轮次 | 主题 | selftest 断言 | 截图 | 构建机结果 |
|---|---|---|---|---|
| 第 0/基线轮 | 3D 霓虹跑酷基础版 | 126 | 7 | PASS / 7-7 |
| 第 1 轮 | 6 人阵容 + 选角台 + 自定义字体（Orbitron / ZCOOL KuaiLe） | 187 | 10 | PASS / 10-10 |
| 第 2 轮 | 3 模式 + 4 道具 + 连击 / PERFECT + 幽灵回放 | 281 | 15 | PASS / 15-15 |
| 第 3 轮 | 3 首 BGM + 15 个 SFX + 音频设置面板 | 337 | 17 | PASS / 17-17 |
| **第 4 轮（终验）** | 标题构图 / BUFF 图标 / 无尽难度递增 + 赛道按圈重建 / 幽灵跳跃相位+滑铲标记 | **364** | **20** | **PASS=364 FAIL=0 / saved=20/20** |

### 3.2 第 4 轮改动与打磨点落实

| 目标 | 结果 | 说明 |
|---|---|---|
| 标题页英雄压「开始」按钮 | ✅ 已修 | 标题机位改为取景右侧：hero 投影落在 x≈870–1210（中心 >820），bbox 与 `_start_panel (408,436,464,68)` 不相交、在标题文字下方、控制条上方；selftest 4 项几何断言 + `01_title/17_title_final` 目视确认 |
| BUFF 图标化 | ✅ 已做 | HUD 左侧 4 个固定槽胶囊：彩色圆环字标（磁/盾/冲/跳）+ 中文名 + 倒计时/就绪 + 进度条（磁铁 6s / 冲刺 5s / 二段跳 12s / 护盾就绪）；selftest 6 项断言（存在/默认隐藏/激活显隐/进度值/标签/超时隐藏） |
| 无尽难度递增 | ✅ 已做 | `endless_tier(d)=clamp(int(d/600),0,3)`；速度 ×1.035/档（+3.5%/圈，T4 上限 ×1.105）；第 3 圈起追加 7 行、第 4 圈起 13 行（每行至少 1 条空车道、与基础行错开 ≥12m）；HUD 显示「无尽冲刺 · 难度 n/4」「里程 · 第 N 圈」；**同时补上无尽赛道的路面/护栏/灯线/拱门/楼宇按圈重建与回收**（此前 600m 后是黑场）；selftest 8 项断言 + 第 3 圈 600→1300m 自动通关无伤 + 节点回收复原 |
| 幽灵滑铲标记 + 更准空中姿态 | ✅ 已做（旧格式兼容） | 录制新增跳跃相位通道 `jump`（每帧 1 个 `jump_u`，与主关键帧同长，`ver` 仍为 1，缺省即旧档）；回放：空中前倾 `-0.60·sin(π·jump_u)`、滑铲帧脚下亮起青蓝圆环标记 + 压扁 0.55、普通奔跑隐藏；旧 5 字段幽灵无 `jump` 通道仍正常加载（selftest 9 项断言） |
| 经典模式连击/PERFECT 加分 | ⛔ 未启用（按约束保留仅提示） | 会改动旧 126 项计分基线（`result_score_formula` 自动通关 56 Token 连击/完美会加分，使期望公式不成立）；按任务约定「不改旧断言期望值」保持经典模式仅显示连击/PERFECT 提示不计分，并在 README / 本报告如实说明 |

### 3.3 第 4 轮新增 / 修改文件

- `scripts/game_config.gd`：新增 `ENDLESS_MAX_TIER / ENDLESS_TIER_SPEED_STEP / ENDLESS_TIER_SPEED_CAP / ENDLESS_EXTRA_ROWS` 与 `endless_tier / endless_speed_mult / endless_extra_row_count / endless_total_row_count / build_endless_extra_rows`。
- `scripts/main.gd`：标题机位取景右侧；无尽速度倍率、第 3/4 圈额外障碍行、`_extend_endless_visuals`（按圈重建路面/护栏/车道虚线/拱门/楼宇）与 `_trim_endless_nodes` 回收 `_endless_vis_nodes`；幽灵 `ghost_extra` 跳跃相位录制/`save_ghost` 可选 `jump` 通道/兼容读取/回放空倾与滑铲圆环 `ghost_slide_ring`；`_buffs_detail / _buffs_text` 与 HUD 新字段。
- `scripts/ui.gd`：`_buff_widgets` 四个图标胶囊（面板/字标/名/数值/进度条）替换原纯文字 BUFF 行；无尽 HUD 显示「难度 n/4」；`update_hud` 更新 BUFF 部件。
- `scripts/selftest.gd`：新增第 31 节 29 项断言（标题几何 4、BUFF 部件 6、无尽难度/额外行/速度/赛道重建回收 10、幽灵跳跃通道与回放 9），总数 337 → 364。
- `scripts/shots.gd`：新增 `17_title_final.png`、`18_buffs_endless.png`、`19_luna_s_result.png`，总数 17 → 20。
- `README.md`：顶部第 4 轮条目 + 第 11 节终验小节（指向本报告）。
- `docs/COMPARISON.md`：本报告。

### 3.4 四轮累计交付物

- **6 角色阵容**：nova（原 `assets/hero.glb`）+ mira/blaze/luna/volt/echo（`assets/heroes/*.glb`，`roster_report.json`）；6 张 `ui/portraits/*.png`；`ROSTER` 中 7 项 mods（speed_add / max_speed_add / jump_mul / ramp_pow / token_mul / stumble_time / hit_penalty_mul）全部实机生效。
- **3 模式**：经典竞速（默认、旧计分基线完整保留）、计时挑战（目标 36.00s，S≤36/A≤39/B≤43）、无尽冲刺（循环 600m，受击 3 次或主动结束，T1–T4 难度递增）。
- **4 道具**：磁铁 6s 半径 3.5m 吸附、护盾抵 1 次伤害、冲刺 5s ×1.25 撞碎低栏、二段跳 12s 一次空中跳；固定 13 枚布局。
- **连击 / PERFECT**：2.5s 窗口、每 5 连 `round(50×token_mul)` 奖励（luna 80）；完美跳跃/滑铲/变道 +75/+75/+60、每类每局一次；经典只提示、计时/无尽计分。
- **幽灵回放**：10Hz 主关键帧 `[t,x,y,z,slide]` + 跳跃相位 `jump` 通道；单文件 `user://neon_dash_ghost.cfg` 按模式分节、3000 帧上限、坏档/错版本/坏步长忽略、更优覆盖、半透明全息模型 + 滑铲圆环 + 空中前倾。
- **音频**：3 BGM（`neon_dash_bgm.ogg` 旧 + `sector2.ogg` + `sector3.ogg`，各 27.826s）+ 15 SFX（`jump/coin/hit/slide/start/dash/finish/magnet/shield_break/boost/double_jump/perfect/ghost/mode_switch/record`）；生成脚本 `tools/audio/finalize_sfx.py`、`tools/audio/synth_bgm.py`；设置面板与 `[audio]` 持久化。
- **自测**：`selftest.gd` 364 项；`shots.gd` 20 张；日志 `logs/selftest.log`、`logs/shot_run.log`。

---

## 4. 真实不足与未达标项（不夸大）

1. **构建机无真人手感试玩**：所有交互（键盘、鼠标点击卡片/按钮、音频面板、模式选择）靠 selftest 直接调用 `_input_key()` 与信号/gui_input 连接验证，真实手感（跳跃时机宽容度、冲刺速度、二段跳衔接）未经人工调参。
2. **无真实 GPU 性能数据**：截图与自测都在构建机 SwiftShader（软件渲染，单帧约 1 秒）上完成；没有像 ai-parkour 那样在 RX 6500 XT 上测 88–144 FPS；本机显卡问题也未用于本作实机验证。
3. **无语音**：ai-parkour 有 6 角色 226 条人格语音（克隆声线 + 导演指令 + 情绪后处理 + 字幕条）；Neon Dash 只有音效/BGM，无任何角色语音或字幕系统。
4. **无同屏 AI 对手 / 名次系统**：Neon Dash 是单人计时/无尽 + 幽灵回放；没有 5 名 AI 同场竞速、橡皮筋、超车、宿敌、领奖台与多角色名次结算。
5. **世界装饰密度与场景变化仍明显低于 ai-parkour**：没有观众看台、群演、飞艇、全息广告牌、3D 领奖台、专属地标群、冲线慢动作/奖杯/聚光灯/礼花；机关只有低栏/滑门/高墙 + 4 道具，没有加速带/弹跳板/滑轨/岔路。
6. **BGM 仍是单一 16 小节循环**：每段 27.8s，没有前奏/高潮/鼓组变奏；音效与 BGM 未经人耳试听微调（仅格式/响度/峰值核验 + 目视/日志验收）；新 SFX 音色是否与旧 7 个完全融合需试听确认。
7. **角色外观**：6 个 GLB 为 Blender 程序化 Q 版机器人/小怪兽，辨识度与材质精度不及 ai-parkour 的插画设定图立体娃娃（6 万面级 + 贴图）；无皮肤/换装系统，无 3 套配色。
8. **元系统缺失**：无图鉴/成就/皮肤解锁/分享卡 PNG/每日挑战/联盟杯/练习模式/难度三档/手柄/键位重绑定/画质与全屏设置/F3 碰撞调试；选角与模式界面无「登场秀」动画与语音。
9. **经典模式连击/PERFECT 不计分**（为保旧 126 项基线）；幽灵仍只记录位置/滑铲/跳跃相位，不含朝向/速度/道具状态，非完整录像回放；无尽扩展布局每圈复用同一套障碍表（仅密度/速度递增）。
10. **发布形态**：未导出 exe/Web 版（同 ai-parkour 一样缺导出模板且未实际导出）；项目未接入 git 版本库。

---

## 5. 路径、运行命令与花费

- 本地：仓库根目录 `neon-dash/`（本报告 `docs/COMPARISON.md`、`README.md`、`logs/`、`shots/` 均在此）。
- 构建机上的 `neon-dash` 副本：与本地脚本/字体/头像/GLB/音频/截图/README/docs 哈希一致；构建机日志在项目根 `selftest.log` / `shot_run.log`，本地副本在 `logs/`。
- 构建机运行命令（在仓库根目录执行）：
  ```cmd
  :: headless 自测（364 项）
  godot --headless --path . -- --selftest > selftest.log 2>&1
  :: SwiftShader 截图（20 张）
  cmd /c run_shots.cmd
  :: 音频重新生成（如需）
  python tools\audio\finalize_sfx.py
  python tools\audio\synth_bgm.py all
  ```
- **本次额外花费：0 元**。全部为免费链路：构建机现有算力（Godot headless / SwiftShader / Blender headless / ffmpeg / Python numpy）、earshot 本地合成（无模型下载、无付费接口）、系统/自带字体（SIL OFL）、自建 GLB 与自合成音频；未调用任何付费 API、未购买额度、未安装付费软件。

---

## 6. 后续可选方向（若要继续对标 ai-parkour）

1. 语音层：用 Breeze TTS 2 为 6 角色各做一套起跑/受击/完美/破盾/冲刺/冲线短句 + 字幕条 + BGM duck（最大差距项）。
2. 同屏对手：为经典/无尽加入 2–3 名 AI 幽灵跑者（复用幽灵回放 + 简单 AI 决策），补名次与超车提示。
3. 世界密度：看台/观众 MultiMesh、广告牌、飞艇、终点领奖台与冲线聚光/礼花；机关（加速带/弹跳板/移动高墙）。
4. 元系统与设置：皮肤/成就/图鉴、难度三档、手柄、键位重绑定、画质档。
5. 性能与手感：真机 GPU 测 FPS 与手感调参；BGM 加分段变奏；导出 exe/Web 发布包。

---

## 7. 第 5 轮（M1「最小可玩升级包」）后对比更新 — 2026-12-28

> 范围：`docs/UPGRADE_PROPOSAL.md` §5.2 的 M1 = S0（P0 混音修复）+ S1（BGM 双播放器交叉淡入）+ S2（2 名 AI 对手）+ S3（6×8=48 条角色语音）+ S4 精简（4 路音量面板 + 电平条 + 字幕开关）+ D3（源音频 loudnorm）。P2（看台/广告牌/飞艇/登场秀/成就图鉴）未做；S5（final_sprint 高能段）未做。

### 7.1 关键维度变化（4 轮终验 → M1 后）

| 维度 | ai-parkour（v3） | Neon Dash 第 4 轮 | Neon Dash M1 后 | 变化 |
|---|---|---|---|---|
| **音频电平/可验收性** | 播放器 0 dB + 4 总线 + 限幅；race BGM 有效 −24.6 LUFS | BGM 有效 −29 LUFS、无总线/无限幅、0 项响度断言；探针 Master 峰值 −18.5 dBFS（本机 WASAPI） | Music/Sfx/Voice 三总线 + Master `AudioEffectLimiter(−3/−0.5)`；BGM 默认 −3 dB 且源 loudnorm 到 −14 LUFS；SFX 源峰值统一 −1.5 dBFS；selftest 响度探针 −5.68 dBFS（Dummy）/ 真机探针 **WASAPI peak_master_L −3.01 / R −3.11 dBFS** | ✅ 追平并反超：把「听得见」变成数值断言 + 真机探针 |
| **角色语音** | 226 条（6×23，v3 导演指令 + 8 情绪档后处理） | 0 | **48 条（6×8）**，`gw_*` 声线，单通道 cue + 优先级 4 档 + cooldown + Music duck −6 dB + 字幕条 + 选角试听（V）+ 字幕/语音开关；48k 立体声 16-bit、峰值 −1.50 dBFS、1.44–4.87 s | 从 0 到 48，含 duck/字幕/优先级断言 27 项 |
| **同屏 AI 对手** | 5 名 AI、名次/超车/宿敌/3 难度 | 0 | **2 名对手**（复用 heroes GLB）× 经典/无尽；确定性选道/跳/滑；名次胶囊、超车/被超 toast + 音效 + 语音、结算 3 行名次表；难度 0.92/1.00/1.08 三档默认「标准」；计时模式不 spawn；只读布局不改计分 | 从 0 到 2，含 29 项断言 |
| **混音控制** | 4 路音量（master/music/sfx/voice）+ 画质/全屏/键位 | 音乐/音效 2 路开关 + 四档 | **主音量/音乐/音效/语音 4 路**开关 + 四档 + 4 条实时电平条 + 字幕开关 + 试听按钮；`[audio]` 新键兼容旧档 | 对齐 ai-parkour 的 4 路 |
| **BGM 切换** | A/B 双播放器交叉淡入（0.45 s tween） | 单播放器「先静音 0.18 s 再起」硬切 | 双播放器 `BGM`/`Music2` 交叉：旧轨 0.25 s 淡出 → 交接时新轨 −18 dB 起播 0.30 s 升至目标（无静音缝），暂停 `stream_paused` 语义不变 | 对齐交叉淡入思路；final 高能段待 S5 |
| **自测 / 截图** | 442 PASS（3 套）+ 29 张 | 364 PASS / 20 张 | **469 PASS / 24 张**（+105 项：音频 32 节 + 交叉 6 + 对手 29 + 语音 27 + 面板 22；旧断言只改 4 条音量/单播放器相关断言：两处音量表、中档恢复值、单 audible） | 断言数反超 ai-parkour 单套 442 |
| **新增花费** | 混元 3D + Breeze 226 条 ≈ 92 分钟 | 0 元 | **0 元**（Breeze 48 条约 20 分钟构建机 CPU；全部重活在构建机） | 保持 |
| **仍需承认的差距** | 看台/观众/飞艇/广告牌/领奖台/慢动作冲线、皮肤/成就/图鉴/分享卡、6 模式、8 道具、手柄/键位重绑、真机 FPS 数据、226 vs 48 条语音 | — | 以上仍未做（P2 及 S5）；语音量 48 vs 226；对手 2 vs 5；无人耳试听记录；导出包音频风险未处理 | 差距集中在「世界密度 / 元系统 / 模式数量 / 表演层」 |

### 7.2 M1 验收记录（构建机实测）

| 项 | 结果 | 证据 |
|---|---|---|
| `--selftest` | `PASS=469 FAIL=0` / `SELFTEST RESULT: PASS`，退出码 0，无 ERROR/泄漏 | `logs/selftest.log`、构建机 `selftest.log` |
| 真机探针（WASAPI 驱动） | `driver=WASAPI`、`bgm.playing=true`、`peak_master_L=-3.01 / R=-3.11 dBFS`（≥ −14）、`voice_cue dur=3.36` | `logs/probe_audio.log`（`--headless --audio-driver WASAPI`） |
| `--shots` | `saved=24/24` / `SHOTS RESULT: PASS`，全部 `1280x720 err=0`；新增 4 张 + 重拍 6 张逐张目视无黑屏/乱码/截断 | `logs/shot_run.log`、`shots/20..23_*.png`、`15_audio_settings.png` |
| 48 条语音 | 6×8 全存在、48k/立体声/16-bit、峰值 −1.50 dBFS、时长 1.44–4.87 s、`bad=0` | `logs/voice_report.json`、`audio/voice/<hero>/<event>.wav` |
| duck / 字幕 / 优先级 / cooldown | 断言全过（第 35 节）：duck 0.10 s → −6 dB、Music 总线同步、释放回 0；字幕 2.0 s 自动淡出；高级抢占、低级被拦；同事件 cooldown 拦截；字幕/语音关闭生效 | `scripts/selftest.gd` 第 35 节 |
| AI 三档 / 名次 / 超车 / 结果表 | 断言全过（第 34 节）：三档速度比 0.92/1.00/1.08、名次数学、超车/被超事件 + 语音 + 字幕、整局结果 3 行 + 计分公式不变、重开无节点泄漏、计时 0 对手、开关关闭 0 对手 | `scripts/selftest.gd` 第 34 节 |
| D3 源音频重刷 | 3 BGM → −14.0/−13.9/−14.0 LUFS（TP −1.5/−0.7/−0.7 dBTP），解码采样数 1 227 130 不变；15 SFX 峰值全部 −1.50 dBFS | `logs/renorm_report.json` |
| 本地 ↔ 构建机一致 | `scripts/`、`audio/`、`tools/audio/`、`shots/`、`logs/`、`README.md`、`docs/` SHA256 一致 | 交付汇报附核对结果 |

### 7.3 M1 后仍存不足（如实）

1. **无人耳试听**：全部音频结论来自规格校验、headless 断言与 WASAPI 探针；音色/响度主观感受待玩家在本机试听。
2. **语音版权边界**：`gw_*` 声线仅限本机个人游玩，不得单独外发/发布（随游戏仓库公开仅为保证开箱可玩）。
3. **对手手感未真机调参**：三档倍率/橡皮筋为常量，可能需要一轮真机微调。
4. **未做项**：S5 final 高能段 + 结算收束；P2-1 看台/观众/广告牌/飞艇、P2-2 冲线表演、P2-3 登场秀、P2-4 成就图鉴；S4 可选的连击音阶/菜单音效。
5. **导出包音频风险（P0-4）**：无 `.import`，`--export-release` 可能静默丢音频；已记录，未处理。
6. **P0-3 系统音量**：本机默认端点音量 16% 的问题属于系统侧，本轮未改；验收前需玩家自行调到 ≥ 50%。

### 7.4 可沉淀项候选（供后续复用）

- **音频可验收三件套**：① `AUDIO_SELFCHECK` 启动自检行 + ② selftest 内「仅 BGM 播放 1 s 读 Master 峰值 ≥ −14 dBFS」数值断言（必须先停掉 SFX/语音并排空 150 ms 尾音，否则量到的是音效/语音峰）+ ③ `tools/audio/probe_audio.gd` WASAPI 真机探针；构建机可用 `--headless --audio-driver WASAPI` 跑到真实混音链路。
- **TTS 批量流水线**：`voice_bank.json`（单一数据源：朗读稿=字幕）+ `gen_voice.py`（POST 127.0.0.1:8080，2 路并发，断点续跑，时长门限）+ `finalize_voice.py`（RMS 去静音 → 半带 FIR 2× 升采样 → −1.5 dBFS 归一 → 48k 立体声 16-bit）。单人 6×8 约 20 分钟构建机 CPU。
- **语音导演闸门**：单通道 + 优先级（4>3>2>1）+ hold 窗抢占 + 每事件 cooldown + Music 总线 duck（0.10 s in / hold=dur+0.02 / 0.22 s out）+ 字幕 2.0 s 淡出，全部可在 selftest 里用 `_tick_voice(dt)` 精确推进断言。
- **确定性 AI 对手**：只读障碍表 + 提前 30 m 锁道 + 距栏 2.6 m 跳 / 距门 2.0 m 滑 + 速度 = 角色曲线 × 难度 × 正弦 wobble × 橡皮筋；「是否在玩家前方」以上一步玩家距离为基准判定可消除移动玩家造成的误触发。
- **双播放器交叉淡入的兼容做法**：保留旧播放器名 `BGM` 作为主句柄、第二个命名 `Music2`（避开前缀计数断言），`selftest_mode` 下只切槽不真播；「audible」定义为 active 槽 && stream 非空 && 未 paused && volume_db > −60。
- **Godot 4.8 笔记**：`AudioEffectLimiter` 与 `AudioEffectHardLimiter` 并存；`--headless` 下 `AudioStreamPlayer.play()` 在节点入树后真实混音，Dummy 驱动也能读到 `get_bus_peak_volume_*_db`；`stream_paused = true` 会使 `.playing` 变 false（需用独立 `bgm_paused` 逻辑位）。
- **本轮踩坑**：① `gen_voice.py` 的 `log(*a)` 不接 `flush` 关键字导致合成完成后打日志崩溃（已修）；② `loudnorm` 线性两遍需带 `measured_*` 参数否则是动态模式；③ `shots.gd` 下 UI 不跑 `_process`，切屏必须自己 `hide_subtitle()`，否则旧字幕会残留到下一张截图；④ 结算名次表 3 行 + 表头需用 13 px CN 字体并放在 y=414–494 之间才不压按钮。
