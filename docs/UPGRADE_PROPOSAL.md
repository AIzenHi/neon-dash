# Neon Dash 升级方案（送审版）

> 日期：2026-12-27　｜　性质：**只读诊断 + 方案设计**，未改任何游戏代码 / 资源 / 配置／用户存档
> 项目位置：`neon-dash/`（本仓库根目录）；开发时另有一份构建机上的 `neon-dash` 副本
> 对标参照：同门项目 `ai-parkour`（https://github.com/AIzenHi/ai-parkour ，README 标注 v3「游戏配音表演版」）
> 本文件是本次唯一写入产物；`docs\COMPARISON.md`、`README.md`、脚本、音频、截图均未改动（核对：项目目录内 15:06 之后只有 `开始游戏.cmd` 与 `tools\godot\Godot_v4.8-stable_win64.exe` 两个由玩家放入的文件；`user://` 下 `neon_dash_save.cfg` / `neon_dash_ghost.cfg` 时间戳仍为 15:12，未被覆盖）

---

## 0. 结论摘要（先看这段）

**玩家反馈「没有音乐音效系统」——系统是有的，坏在电平与验证方法上，不在「没做」。**

1. **文件在、格式对、内容不静音**：3 首 BGM（各 27.826 s，44.1 kHz 立体声 OGG，源响度 −16.0 LUFS，峰值 −3.2…−3.4 dBFS）+ 15 个 SFX（48 kHz / 立体声 / 16-bit PCM WAV，峰值 −1.5…−2.0 dBFS，RMS −24…−10 dBFS 量级）。全部实测非空非静音。
2. **引擎真的在出声**：用本机同一个 Godot 4.8 + 本机 WASAPI 跑探针，`bgm.playing=true`、播放位置递增、**Master 总线峰值 −18.5 dBFS**；`play_sfx("jump")` 也真实推进。构建机 headless（Dummy 驱动）同值——说明不是加载问题、不是节点没挂上。
3. **根因 A（产品侧，可复现）**：增益结构太低。BGM 源 −16.0 LUFS 又叠 **中档 −13 dB**（`main.gd:90` `AUDIO_MUSIC_DB`）→ 有效 **−29 LUFS**；SFX 基准 −4…−9 dB 叠在峰值 −1.5 dBFS 的源上 → 有效峰值 −5.5…−11 dBFS；**无总线、无 limiter、无响度归一、无主音量**。对标 ai-parkour：播放器 0 dB、`master 0.85 / music 0.65 / sfx 0.90 / voice 0.90`、Music/Sfx/Voice 三条总线 → race BGM 有效 **−24.6 LUFS**（比 Neon Dash 高 4.4 dB），并另有 0 dB 的语音层。
4. **根因 B（本机侧，把 A 放大成「完全没声音」）**：本机默认播放端点 = Realtek 扬声器（`{0b80bf1e-…}`），**系统主音量 16%（−26.8 dB）**，未静音。两者相乘：BGM 有效 ≈ **−56 LUFS**、SFX 峰值 ≈ −32…−38 dBFS，在房间噪声下等于没放。
5. **为什么 364 项 PASS 抓不到**：`--selftest` 全部在 `--audio-driver Dummy` 下跑，断言只查「stream 非空 / loop=true / 档位数值」；而且 `selftest.gd:120` 的 `audio_bgm_volume_safe` 要求 **`bgm.volume_db <= -9.0` 才算通过**——**把「安静」写成了验收条件**。README 第 224/381 行自己也写明「从未做真机试听/响度实测」。
6. **另有一处潜在坑**：项目没有 `.import`，`ResourceLoader.exists("res://audio/…")` 实测返回 `false`，音频全靠 `AudioStreamOggVorbis.load_from_file()` / `AudioStreamWAV.load_from_file()` 直读裸文件。从源码目录跑没问题（已实测），但将来一旦 `--export` 出包，很可能**静默丢音频**。
7. **「没有电脑」属实**：`scripts/` 里 `opponent|rival|racer|rank|名次|ai_` 零命中（仅 `ui.gd` 2 处无关词），没有任何同场对手 / 名次 / 难度逻辑；最接近的只有「和过去的自己跑」的幽灵回放（10 Hz，单人）。
8. **「没有角色语音」属实**：无 `audio/voice/`、无语音播放器、无字幕条、无 BGM duck；对标项目是 **226 条**（6 角色 × 23 事件，37/37/41/37/37/37）+ 导演优先级 + duck + 字幕。**但产语音的手段已经就绪**：构建机上的 Breeze 目录有 `breeze-cli.exe` / `breeze-server.exe` 和 6 个已保存声线（`gw_claude / gw_ds / gw_gemini / gw_glm / gw_gpt / gw_kimi`）+ `refs`，另有 ffmpeg 与 Python。**零新增费用**。

**建议**：先做 **P0（半天内可完，改 3 个文件 + 加 1 个真机探针）**；再做**最小可玩升级包** = P0 + 2 名 AI 对手 + 48 条语音 + 总线/duck + BGM 交叉淡入。全方案 **0 元新增花费**，构建机算力（TTS ~20 分钟、ffmpeg/渲染 ~10 分钟）。

---

## 1. 诊断（证据链）

### 1.1 三个问题的一行答复

| 玩家原话 | 核实结论 | 证据 |
|---|---|---|
| 没有音乐/音效系统 | **系统存在、引擎真出声，但混音电平低 + 本机音量 16%，等效无声** | §1.2 |
| 没有电脑 | **属实，0 对手** | §1.3 |
| 没有角色语音 | **属实，0 条** | §1.4 |

### 1.2 为什么本机试玩「没有背景音乐、没有音效」

#### 1.2.1 资产层：文件都在、都能解、都不静音

| 文件 | 规格 | 源响度 / 峰值 | 判定 |
|---|---|---|---|
| `audio/music/neon_dash_bgm.ogg` | 27.826 s，44.1 kHz 立体声 Vorbis，OggS 头有效 | mean −18.9 dB / max −3.4 dB；**I = −16.0 LUFS** | 有效，不静音 |
| `audio/music/neon_dash_bgm_sector2.ogg` | 同上 | mean −20.1 dB / max −3.2 dB | 有效 |
| `audio/music/neon_dash_bgm_sector3.ogg` | 同上 | mean −19.1 dB / max −3.2 dB | 有效 |
| `audio/sfx/*.wav` ×15 | 全部 RIFF/WAVE、`fmt=1` PCM、双声道、48 000 Hz、16-bit | RMS 1 998…10 203 / 32 768（约 −24…−10 dBFS）；峰值 25 887…27 570（**−1.5…−2.0 dBFS**） | 有效，不静音 |

清单与 `project.godot` 一致；`audio/` 下只有 `music/`（3）+ `sfx/`（15），**没有 `voice/`**。

#### 1.2.2 代码层：链路完整（逐条核对 main.gd）

| 步骤 | 位置 | 结论 |
|---|---|---|
| `_ready()` 顺序：`_build_world → _setup_ui → _setup_audio → _enter_title(true) → _start_bgm()` | `main.gd:196-208` | ✅ 初始化在标题页之前 |
| `_setup_audio()`：建 `BGM` 节点 + 7 个旧 SFX + 8 个新 SFX，`add_child` 进树 | `main.gd:1025-1059` | ✅ 16 个播放器节点都在树里 |
| `_setup_audio_bgm()`：加载 3 首 OGG，`loop = true`，赋给 `bgm.stream` | `main.gd:1086-1100` | ✅ |
| `_start_bgm()`：`bgm.play()`（非 selftest 时） | `main.gd:1062-1067` | ✅ |
| 标题页 `_enter_title()`：`_request_bgm_sector("sector1", true)` + `_start_bgm()` | `main.gd:1338-1344` | ✅ |
| 赛段切换 `_request_bgm_sector(_bgm_sector_for_distance(distance))` + `_tick_bgm(dt)` | `main.gd:1991-1993` | ✅ |
| 暂停 `bgm.stream_paused = true`；恢复复位；结算 `bgm.stop()` | `main.gd:1595-1597 / 1628-1633 / 2488-2492` | ✅ |
| `play_sfx(n)`：查 `sfx` → `sfx_new`；`sfx_on`/`sfx_level` 门控；写 `volume_db`；`play()` | `main.gd:1070-1081` | ✅ 门控默认开、默认中档 |
| 存档 `[audio] music_on=true music_level=2 sfx_on=true sfx_level=2` | `%APPDATA%\Godot\app_userdata\Neon Dash\neon_dash_save.cfg` | ✅ **不是被静音/关掉**（默认值，玩家没动过） |
| selftest 专用分支是否会误伤真机 | `main.gd:1150-1153`（`if selftest_mode: return`）、`:1066`、`:1168` | ✅ 只在 `selftest_mode` 生效；**真机走完整播放路径** |
| 日志有无报错 | `user://logs/godot.log`（玩家 15:11 那次运行）仅 3 行：版本、Vulkan RX6500、空行 | ✅ 无音频/加载报错 |

#### 1.2.3 实测：真机 WASAPI 与构建机 headless 都真的出声

探针脚本（全文见附录 A）用本机 `tools\godot\Godot_v4.8-stable_win64.exe` 加载 `res://main.tscn`，1.5 s 后读引擎内部状态：

| 观测项 | 本机（WASAPI，真实声卡） | 构建机（Dummy 驱动） |
|---|---|---|
| `AudioServer.get_driver_name()` / `mix_rate` | `WASAPI` / 48 000 | `Dummy` / 44 100 |
| 总线 | 1 条 `Master`，0.0 dB，未静音 | 同 |
| `bgm.playing` / 播放位置 | `true` / 0.96 s（继续推进到 1.46 s） | `true` / 0.93 s |
| **Master 峰值 L/R（BGM 在放）** | **−18.5 / −20.2 dBFS** | −20.2 / −22.1 dBFS |
| `play_sfx("jump")` 后 | `playing=true`，位置推进 0.14 s，`last_sfx="jump"` | 同 |
| `AudioStreamOggVorbis.load_from_file(...)` | 非空，len 27.826 | 同 |
| `AudioStreamWAV.load_from_file(jump.wav)` | 非空，len 0.306，`fmt=1`、stereo、48 k、58712 B | 同 |
| `ResourceLoader.exists("res://audio/…")` | **`false`**（无 `.import`，全靠 `load_from_file`） | `false` |

→ **结论：加载、挂载、播放、总线、设备输出四段全通。** 「没有系统」的说法不成立。

#### 1.2.4 根因 A：混音增益结构（可复现、可量化）

| 项 | Neon Dash 现状 | 对标 ai-parkour | 差 |
|---|---|---|---|
| BGM 播放增益 | `AUDIO_MUSIC_DB = [-80, -20, -13, -7]`，默认 **中 = −13 dB**（`main.gd:90`） | 播放器 `volume_db = 0.0`，`music` 总线 0.65（−3.7 dB） | 少约 9–13 dB |
| BGM 有效响度 | −16.0 − 13 = **−29.0 LUFS** | −19.5 − 1.4 − 3.7 = **−24.6 LUFS** | −4.4 dB |
| SFX 播放增益 | 基准 −7/−9/−4/−6/−5/−4/−3 dB（`main.gd:1035`）+ 新 8 个 −8/−5/−5/−7/−5/−7/−7/−4（`:1047`）；档位偏移 `-80/-9/0/+4` | 单层总线，无逐条衰减 | 少 4–9 dB |
| 总线 | 只有 `Master` | `Music / Sfx / Voice` 三条（`audio_mgr.gd:_ensure_buses`） | 无分组 |
| 限幅/压限 | 无 | —（源峰值已贴 0 dB） | 无保护 |
| 主音量 / 语音音量 | 面板只有「音乐」「音效」两行 | 4 路（master/music/sfx/voice） | 缺 2 路 |
| 归一化 | 源 −16 LUFS 未归一 | 源 −19.5 LUFS | — |

#### 1.2.5 根因 B：本机系统音量 16%（把 A 放大成「听不见」）

只读查 CoreAudio（`IAudioEndpointVolume`）实测：

```
默认渲染端点(eRender,eConsole) id = {0.0.0.00000000}.{0b80bf1e-a048-4552-8bcd-706318f1ba05}
state = 1 (active)
channels = 2   master_scalar = 0.160 (=16%)   master_db = -26.80   muted = False
```

当前活跃端点仅 2 个：`扬声器(Realtek)`、`2 - HDMI`。**16% = −26.8 dB** 与上面 Neon Dash 的有效电平相乘：BGM ≈ **−56 LUFS**、SFX 峰值 ≈ **−32…−38 dBFS** → 任何正常听音距离下都不可闻。

> 诚实边界：我无法回溯 15:11 那一刻的系统音量（现在读到的 16% 可能被之后的操作改过），也无法证明那一刻默认端点是 Realtek 还是 HDMI。**但两条路都指向同一结论**：A 是可复现的、属于产品自身的电平亏空（5 次独立测量一致）；B 是本机当前的实测状态。只调系统音量不改 A，换个耳麦/换台机器就会再次「没声音」——所以 P0 的主修对象是 A，B 列入验收前置检查。

#### 1.2.6 为什么四轮 364 项自测没抓到

| 事实 | 位置 |
|---|---|
| selftest 用 Dummy 音频驱动（`run_shots.cmd` 显写 `--audio-driver Dummy`；`--headless` 默认即 Dummy） | `run_shots.cmd`；`scripts/selftest.gd:131-132`「`audio_sfx_play_headless_no_error` 恒 true」 |
| 断言只查结构：stream 非空 / loop / 节点计数 / 档位数值字符串 | `selftest.gd:117-132`、`:1013-1211` |
| **`audio_bgm_volume_safe` 要求 `bgm.volume_db <= -9.0`** ——把安静当正确 | `selftest.gd:120` |
| `audio_music_levels_low_mid_high` 锁死 −20/−13/−7 | `selftest.gd:1133` |
| README 自承「从未做人耳试听与真机响度实测」 | `README.md:224`、`README.md:381-384` |

→ 这是一个**验收标准的缺口**，不是一次手误：P0 必须把「听得见」变成可测指标（Master 峰值测量），否则同样的问题会在 P1 的语音层再犯一次。

#### 1.2.7 最小修复（P0，详见 §2）

1. `main.gd:90` 改 `AUDIO_MUSIC_DB := [-80.0, -8.0, -3.0, 1.0]`（默认中档 = 有效 −19 LUFS）。
2. `main.gd:1035/1047` 抬 SFX 基准：`jump −2 / coin −4 / hit −1 / slide −2 / start 0 / dash −1 / finish 0`，新 8 个：`magnet −3 / shield_break −1 / boost −1 / double_jump −2 / perfect −1 / ghost −3 / mode_switch −2 / record 0`；偏移表不动。
3. `_setup_audio()` 开头加 3 条总线 `Music / Sfx / Voice`（`AudioServer.add_bus()`，风格照 `ai-parkour/scripts/audio_mgr.gd:_ensure_buses`），把 BGM 挂 `Music`、16 个 SFX 挂 `Sfx`；`Master` 挂 `AudioEffectLimiter`（threshold −3 dB、ceiling −0.5 dB，4.8 若改名为 `AudioEffectHardLimiter` 则用新名）。
4. 加载失败不再静默：`load_from_file` 返回 `null` 时 `push_error()`（现在是 `if ogg != null:` 直接跳过）。
5. 加一行启动自检日志：`AUDIO_SELFCHECK driver=… bgm_len=… sfx_loaded=15/15`。
6. 更新 `selftest.gd:120`、`:1133` 的期望值；**新增**「播放 1 s 后 Master 峰值 ≥ −14 dBFS」断言（Dummy 驱动下也量得到，已实测旧版为 −20.2、新版应约 −10）。
7. 新增 `tools/audio/probe_audio.gd`（附录 A）作为**真机验收探针**：窗机跑 1 次，读 Master 峰值与 `bgm.playing`。

---

### 1.3 「没有电脑」核实

| 项 | Neon Dash 现状 | 对标 ai-parkour |
|---|---|---|
| 同场电脑对手 | **无**（`scripts\*.gd` 搜 `opponent|rival|racer|rank|名次|ai_`：main/config 0 命中，`ui.gd` 2 处无关词） | 5 名 AI 同场（`main.gd:57 _rivals`、`:804-814 rival_lanes=[0,2,1,0,2] / offsets`、`runner.gd:_ai_think/_ai_pick_lane_and_move/_ai_try_lane_change`、`_ai_speed_noise=0.962–1.018`） |
| 名次 / 超车 | 无（只有与自己的最佳成绩比较） | 名次、超车计数 `_overtakes`、`_update_overtakes()`（`main.gd:1764`）、宿敌冷却 `_rival_cd`、结算 `_result_rival_d` |
| 难度分档 | 无（无尽有 T1–T4 里程档，但无难度选项） | 3 档（`_set_v["difficulty"]` 0/1/2） |
| 可复用的最近件 | 幽灵回放（`_record_ghost_frame` / `load_ghost` / `_update_ghost`，10 Hz，只回放自己上一局，`ghost_data` 结构 `[t,x,y,z,slide]` + `jump` 相位） | 幽灵 20 Hz + AI 独立决策 |
| 结论 | **属实缺**：现在只能「和过去的自己跑」，不能「和电脑跑」 | — |

### 1.4 「没有角色语音」核实

| 项 | Neon Dash | ai-parkour |
|---|---|---|
| 语音文件 | **0**（`audio/` 下无 `voice/`） | **226** 条 WAV（claude 37、chatgpt 37、deepseek 41、gemini 37、glm 37、kimi 37） |
| 事件矩阵 | 无 | 6 角色 × 23 事件（`persona_voice.gd:19+`：select / idle / start / hit / shove / rail / overtaken / overtake / rival / item_get / item_use / shield / mount / ult / ult_deny / perfect / combo / slipstream / debuff / final / win_gold / win_podium …），每事件 1–3 条变体 |
| 播放架构 | 无 | `audio_mgr.gd`：`play_voice_cue(rel, prio)` 单通道抢占 + 优先级 + `duck_music(-6 dB, hold=dur)`；`play_voice` 双通道；`play_cheer` 欢呼 2 条 |
| 字幕 / 选角语音 | 无字幕条 | 字幕开关注释（`_set_v["subtitles"]`、`main.gd:598`）；`select_show.gd` 登场秀带动画+语音 |
| 声线来源 | — | 构建机 Breeze 目录（`breeze-cli.exe`、`breeze-server.exe`），声线已存：`gw_claude / gw_gpt / gw_ds / gw_gemini / gw_glm / gw_kimi`（+ `refs\*.wav`）；同门项目 ai-parkour 的 `VOICE_CAST.md` 有完整复现流程与版权注记（仅个人游玩、不得外发） |
| 结论 | **属实缺**；但**手段现成、零采购**（构建机 TTS CPU，226 条 ≈ 92 分钟 → 48 条 ≈ 20 分钟） | — |

### 1.5 与 ai-parkour 的真实差距（修正版，含本次新发现）

| 维度 | ai-parkour（v3） | Neon Dash（4 轮后） | 本次实测补充 |
|---|---|---|---|
| 代码/文件量级 | 16 个 .gd ≈ 1.2 万行 / 636 文件 / 84 MB | 7 个 .gd 7 117 行 / 81 文件 / 18 MB | — |
| 音频「有没有」 | 5 BGM + SFX + 226 语音 | 3 BGM + 15 SFX **+ 混音电平致命伤** | **新发现：有效 BGM −29 LUFS、Master 峰值 −18.5 dBFS、无总线/无 limiter** |
| 音频「听得见」 | 有效 −24.6 LUFS、4 路音量 | **默认 16% 系统音量下不可闻** | 本机 16% 实测 |
| 自测是否覆盖「听得见」 | 本机实测 88–144 FPS；语音有字幕断言 | **Dummy 驱动、0 项响度断言，且断言把安静当通过** | `selftest.gd:120` |
| 同场 AI 对手 | 5 名 + 名次/超车/宿敌/3 难度 | 无 | — |
| 世界密度 | 看台+观众 MultiMesh、飞艇、广告牌、领奖台、慢动作冲线、礼花 | 三段主题路面、30 栋楼、11 拱门、星尘 130 | — |
| 元系统 | 皮肤/成就/图鉴/分享卡/每日/联盟杯/练习/手柄/键位重绑/画质 | 无 | — |
| Neon Dash 占优 | 外部额度与素材依赖 | 全免费可复现链路、断言覆盖每角色/道具/模式/音频档位/幽灵/坏档 | — |

---

## 2. P0 必修：修「本机听不见」的根因 + 让「听得见」可验收

> 目标：默认档位下，正常系统音量（≥ 50%）能清楚听到标题 BGM、起跑 BGM、jump/coin/hit 等音效；并把这条变成**可测量的断言**，不再依赖人耳与 Dummy 驱动。

### P0-1 抬升混音增益 + 建总线 + 限幅（代码改动，核心）

| 项 | 内容 |
|---|---|
| 目标 | 默认（中档）BGM 有效 ≈ **−19 LUFS**；SFX 有效峰值 **−3…−6 dBFS**；Master 峰值随 BGM 常态落在 **−12…−6 dBFS**；切换/叠加不削波 |
| 实现方式 | ① `main.gd:90`：`AUDIO_MUSIC_DB := [-80.0, -8.0, -3.0, 1.0]`<br>② `main.gd:1035` `vols := {"jump": -2.0, "coin": -4.0, "hit": -1.0, "slide": -2.0, "start": 0.0, "dash": -1.0, "finish": 0.0}`；`main.gd:1047` `vols_new := {"magnet": -3.0, "shield_break": -1.0, "boost": -1.0, "double_jump": -2.0, "perfect": -1.0, "ghost": -3.0, "mode_switch": -2.0, "record": 0.0}`；`AUDIO_SFX_OFFSET_DB` 不动<br>③ `_setup_audio()` 开头建 3 条总线（`Music` / `Sfx` / `Voice`，`send = Master`，0 dB），BGM → `Music`，16 个 SFX → `Sfx`（为 P1 语音预留 `Voice`）<br>④ `Master` 加 `AudioEffectLimiter`：`threshold_db = -3.0`、`ceiling_db = -0.5`<br>⑤ 三处 `load_from_file` 返回 null 时 `push_error`（`:1029`、`:1039`、`:1051`、`:1089`）<br>⑥ `_ready()` 末尾打一行 `AUDIO_SELFCHECK driver=… bgm_len=… sfx=15/15 bus=4` |
| 涉及文件 | `scripts/main.gd`（:90、:1025-1059、:1035、:1047、:1089 附近）；`scripts/selftest.gd`（:120、:1133）；新增 `tools/audio/probe_audio.gd`（验收探针，不参与游戏） |
| 算力归属 | **本机零计算**；改动在构建机做，构建机 headless 跑 selftest（~40 s）+ 本机只跑 3 s 探针验收 |
| 预计耗时 | 0.5 轮（约 1–2 h）；构建机 selftest 1 次 + 真机探针 1 次 |
| 花费 | **0 元** |
| 风险与回退 | 风险：① 抬电平后 `jump + coin + perfect` 同时响可能削波 → 已用 Master limiter 封顶；② 改断言会被「旧断言期望值零改动」的既有约定挡住 → **本轮必须允许改**，因为要修的正是它；③ 原 `audio_bgm_volume_safe` 与新值冲突 → 改成「默认档 −3±0.5 dB 且 ≤ 0」；④ 项目无 git → 动手前把 `main.gd`、`selftest.gd` 各存一份 `*.bak_20261227`（或直接 `git init` 以后再说）。**回退**：把 :90/:1035/:1047 三处数字还原、去掉 `add_bus` 与 limiter 调用即可，无数据迁移、无资源改动 |
| 验收标准 | ① 构建机 `--selftest` 全绿（含新断言「播放 1 s 后 Master 峰值 ≥ −14 dBFS」，预期实测 −10±2 dBFS）；② 本机探针输出 `peak_master_L ≥ -14`、`bgm.playing=true`、`driver=WASAPI`；③ **人耳**：Windows 音量 50% 下，标题页听到 BGM，点开始听到 BGM + start 音效，跳一下听到 jump，吃币听到 coin，暂停后 BGM 停、恢复后继续；④ 音量面板四档（静音/低/中/高）相对差仍是 −8/−3/+1 → 档位语义不断 |

### P0-2 真机可听验收探针（把「听得见」变可测）

| 项 | 内容 |
|---|---|
| 目标 | 以后每次改音频，一条命令给出「引擎出了多大声」的数值；不靠 Dummy 驱动 |
| 实现方式 | `tools/audio/probe_audio.gd`（附录 A 全文）用 `--path . -s …` 加载 `res://main.tscn`，1.5 s 后打印 `driver / bgm.playing / 播放位置 / Master 峰值 L,R`，再 `play_sfx("jump")` 复测；另在 `开始游戏.cmd` 旁加 `验收音频.cmd`（可选） |
| 涉及文件 | 新增 `tools/audio/probe_audio.gd`（+ 可选 `验收音频.cmd`） |
| 算力归属 | 本机跑 3 秒（不渲染画面、不截图、不改档）——属**只读验收**，非重活 |
| 预计耗时 | 0.1 轮（10 分钟） |
| 花费 | 0 元 |
| 风险与回退 | 探针会实例化 `main.tscn` 一次，会覆盖 `user://logs/godot.log`；不写存档（已核对：`neon_dash_save.cfg` 时间戳未变）。可随时删除 |
| 验收标准 | 探针在旧版上输出 −18.5 dBFS、在新版上输出 ≥ −14 dBFS（差值即修复量） |

### P0-3 系统音量前置检查（非改动，写进验收流程）

| 项 | 内容 |
|---|---|
| 目标 | 避免「代码修好了但仍因为设备/音量听不见」再误判 |
| 做法 | 验收前用只读方式读一次默认端点与音量（本次用的 CoreAudio 查询，或直接看任务栏音量图标）；要求：默认端点 = 实际在用的音箱/耳麦，主音量 ≥ 50%，且音量合成器里 `Godot_v4.8-stable_win64.exe` 未被单独拉到 0（当前实测 16%，**本次不做任何系统设置修改**，只提示玩家自行调） |
| 涉及文件 | 无（写进验收清单 §8） |
| 花费 | 0 元 |
| 验收标准 | 验收记录里写明当时的端点名与音量百分比 |

### P0-4 隐患前置：导出形态的音频丢失风险（文档级记录，实施留到需要出包时）

`ResourceLoader.exists("res://audio/...")` 实测 `false`：项目没有任何 `.import`/`.godot` 资源缓存，全部靠 `load_from_file` 直读裸文件。**从源码目录用 `--path` 跑没问题**（已实测），但 `--export-release` 打包时 `.ogg/.wav` 没有导入条目，默认不会被装进 PCK → 包内静默无声。建议（可延后）：在构建机执行一次 `godot --headless --import --path …` 生成 `.import`，把加载改为 `load("res://audio/...")`（并把 `res://audio/sfx/*.wav` 一并纳入），或导出预设里显式加 `include_filter="*.ogg,*.wav"` 并做一次「导出包录音探针」冒烟。**本轮不改**。

---

## 3. P1 体感升级

> 定位：对得住玩家「质量不够」的核心体验差（缺语音、缺对手、缺音乐层次）。全部 0 元新增花费，重活全在构建机。

### P1-1 AI 电脑对手（同场竞速 / 名次 / 超车 / 难度分档）

| 项 | 内容 |
|---|---|
| 目标 | 经典竞速与无尽冲刺各上 2 名 AI 跑者同场（同 3 车道、同 14 行障碍、同 600 m），HUD 显示实时名次（如 `2/3`），结算显示名次表与个人差距，超车/被超触发提示与音效；玩家名次升级到 `第 1 名 金牌 / 其余名次`。**不改动现有计分与命中规则**，只做并行、只读。 |
| 实现方式 | 新增 `scripts/rivals.gd`（约 500–700 行）：<br>· `Rival` 结构：`{id, glb, lane, x, z, speed, state(jump/slide), jump_t, phase, seed}`；模型直接复用 `assets/heroes/*.glb` 里的另 5 个角色（**不新增建模**）。<br>· 决策层：按「前方 12–22 m 障碍行」查 `obstacles`（`[z, lane, type]` 已有），用固定公式选道/跳/滑（不引入随机数，全部由 `race_time`、`seed`、`distance` 决定 → 可 selftest 断言）。参考 `ai-parkour/scripts/runner.gd` 的 `_ai_think / _ai_pick_lane_and_move / _ai_try_lane_change`。<br>· 速度模型：`speed = Cfg.hero_speed_at(hero_i, d) × difficulty × (1 + wobble(seed, t))`，wobble 振幅 ±1.8%、周期 1.7–2.3 s（照 ai-parkour `_ai_speed_noise 0.962–1.018`）→ 可超车可被超；加橡皮筋 ±6%（领先玩家越多越收敛，避免拉爆）。<br>· 名次：`rank = 1 + Σ(d_i > distance)`；`best_rank`、`overtake_count` 记账；结算 `result_data["rank"]`、`["rivals"] = [{name, dist, time, gap}]`。<br>· 难度 3 档（`[0.92, 1.0, 1.08]`）：放在模式选择页或标题页设置行；`_set_v["difficulty"]` 入 `instance_store`/`neon_dash_save.cfg` 新节 `[race]`。<br>· 开关：`rivals_on` 默认 `true`，`_set_v["rivals"]` 可关；计时挑战**固定关**（保计时基线）。<br>· 接入点：`reset_race_state()` 里 spawn；`advance(dt)` 里 `rivals.update(dt)`（在玩家 `distance` 更新之后）；`finish_race()` 里写结算；`refresh_visuals()` 里摆模型位置（用 `_spawn_glb` + `_asset_cache` 已有缓存）。<br>· 音效：超车 `overtake`（复用 `boost`）、被超 `ghost`、名次变化提示走 `ui.show_toast`（与现有 toast 同风格）。 |
| 涉及文件 | 新增 `scripts/rivals.gd`；改 `scripts/main.gd`（`reset_race_state` :1481、`advance` :1918、`finish_race` :2397、`refresh_visuals` :2778、`_ready` 与 `load_best/save_settings` 附近加 `[race] rivals/difficulty`）；`scripts/ui.gd`（HUD 名次行 + 结算名次表 + 难度选择行）；`scripts/selftest.gd`（新增 ~20 项断言）；`scripts/shots.gd`（+2 张截图）；`scripts/game_config.gd`（`RIVAL_*` 常量） |
| 算力归属 | 开发+selftest+截图全部**构建机**（`构建机`）；本机只做 1 分钟真机冒烟（开始→完赛→看名次） |
| 预计耗时 | 2–2.5 轮（作者估 ~1 500 行含断言与截图） |
| 花费 | 0 元 |
| 风险与回退 | 风险：① 影响既有 364 断言（`advance` 路径、`reset_race_state` 后 `get_child_count()` 类断言、自动通关脚本期望分数）→ **硬约束：rivals 只读 `obstacles`、不写 `hits/tokens/score`；计时模式不 spawn**；② 模型节点泄漏（selftest 有 `node_leak` 断言）→ 用 `_asset_cache` 复制的场景并在 `reset_race_state` 里 `queue_free` 旧对手；③ 帧率→对手极简（每帧 2 个对手 × 3 车道判定，可忽略）；④ 若难度调不好会「追不上/被拉爆」→ `RIVAL_DIFFICULTY` 与橡皮筋系数**留在 `game_config.gd` 常量**，真机调参一轮即可。**回退**：`_set_v["rivals"]=false` 一行关掉，或删 `rivals.gd` 并去掉 3 处 hook，即可完全回到现状 |
| 验收标准 | ① 构建机 selftest 全绿（新增：两名对手在 600 m 内完赛、名次计算单调、名次与距离一致、无节点泄漏、计时模式 0 对手、开关关闭后断言复原）；② 截图含「竞速中 HUD 名次」「结算名次表」；③ **真机**：经典跑一局能看到 2 个对手在你前后、超车时有提示与音效、结算有名次与差距；④ 关闭 rivals 后现状行为与截图完全一致（回归） |

### P1-2 角色语音（6 角色 × 事件，构建机 Breeze TTS）

| 项 | 内容 |
|---|---|
| 目标 | 6 角色各有专属声线上的短句语音：**最小 6 角色 × 8 事件 = 48 条**（可选扩到 ×23 事件 ≈ 138 条，对标 226 条量级但不必齐平）；带字幕条、优先级抢占、BGM duck、选角台试听与登场语音。 |
| 实现方式 | ① **声线**（二选一，见 §9 决策 1）：(a) 复用构建机已存 6 声线 `gw_claude / gw_gpt / gw_ds / gw_gemini / gw_glm / gw_kimi`（零克隆时间，音色与 ai-parkour 同源，需玩家接受「原创角色 + 既有声线」）；(b) 为 nova/mira/blaze/luna/volt/echo 另建 6 条声线（每个角色要挑参考音 + 构建机 clone，约 6 × 8 分钟）。<br>② **台词**：每角色 8 事件 × 1–2 变体（候选事件：`start` 起跑 / `overtake` 超车 / `overtaken` 被超 / `hit` 受击 / `shield_break` 破盾 / `dash` 冲刺 / `perfect` 完美 / `finish_win` 冲线夺冠 / `finish_lose` 冲线落后 / `select` 选角登场）。台词要与角色的 `ROSTER` 设定（速度型/跳跃型/连击型…）一致，避免「声画两张皮」。<br>③ **合成**：构建机 Breeze 目录的 `breeze-cli.exe`（CPU，已有 `breeze-server.exe`、`ffmpeg`、`python`）；48 条 ≈ 20 分钟构建机时间（对标 226 条 ≈ 92 分钟）；输出 48 kHz / 单声道→转双声道 16-bit WAV 或直接 OGG，落到 `audio/voice/<hero_id>/<event>_<n>.wav`；响度对齐到峰值 **−1.5 dBFS**（ffmpeg `loudnorm` 或 `volumedetect` 校验，同 `finalize_sfx.py` 套路）。<br>④ **运行层**：新增 `scripts/voice_mgr.gd`（或直接并入 main.gd 音频段，约 120 行）：单通道 `cue`（`AudioStreamPlayer` 挂 `Voice` 总线）、`priority`（hit/shield > start/finish > overtake > select）、`cooldown`（同事件 2.5 s 内不重复）、`hold` 窗；播时 `duck` Music 总线 −6 dB、`hold = 语音时长 + 0.02`、恢复 0.22 s（照 `audio_mgr.gd:duck_music`）。<br>⑤ **字幕**：`ui.gd` 底部字幕条（角色名 + 台词，最多 2 行，2.0 s 自动淡出，可被下一条顶替），有 `subtitles` 开关（默认开）。<br>⑥ **选角台**：进选角时播 `select` 语音 + 字幕；按 `V` 重播。<br>⑦ **接线点**：`start_from_title`（start）、`advance` 名次变化（overtake/overtaken，需 P1-1）、`register_hit`（hit）、`_apply_item` 破盾（shield_break）、`final_dash`（dash，可在 :2007 处）、`_award_perfect`（perfect）、`finish_race`（win/lose）；`selftest` 加断言（文件数/时长/优先级/duck/字幕/节能开关）。 |
| 涉及文件 | 新增 `scripts/voice_mgr.gd`、`audio/voice/<6 角色>/*.wav`、`tools/audio/gen_voice.py`（或 bat 清单，提交构建机跑）；改 `scripts/main.gd`（音频段 + 上述 7 处接线）、`scripts/ui.gd`（字幕条 + 设定页 `subtitles` 开关）、`scripts/game_config.gd`（`VOICE_EVENTS` 表与角色→目录映射）、`scripts/selftest.gd`、`scripts/shots.gd`（+1 张字幕截图） |
| 算力归属 | **全部构建机**：TTS 合成、响度对齐、转码、selftest、截图都在 `构建机`；本机不合成、不试听时只读文件 |
| 预计耗时 | 合成 20 分钟（48 条）/ 40 分钟（96 条）；代码 + 台词 + 断言 2–2.5 轮 |
| 花费 | **0 元**（Breeze 在构建机本地；不给任何付费 API） |
| 风险与回退 | 风险：① **版权/外发**：`VOICE_CAST.md` 注明 `gw_*` 声线克隆自 BreezeBlue 公开试听页、**仅限本机个人游玩，不得对外分发** → 产物只留在本机与构建机，不发布、不公开；② `breeze-server` 需先起（构建机已有 `srv-*.log`，按 `VOICE_CAST.md` 流程）；③ TTS 质量参差 → 合成后抽听 6 条（每角色 1 条）人工确认，不合格的换标点/语速重跑（单条秒级）；④ 语音抢 BGM/音效 → 有 `priority` + `duck` + `cooldown` 三道闸；⑤ 冷启动卡顿 → 语音懒加载（首次播才 `load`）并 `_voice_cache` 缓存；⑥ 若声线改选 (b)，多花 1 轮克隆与试听。**回退**：`subtitles/voice` 开关置 `false`（面板可关），或移除 `voice_mgr.gd` 与 7 处接线，回到现状 |
| 验收标准 | ① `audio/voice/` 有 6 目录 × ≥8 事件、文件数 = 48（或约定条数），全部 `fmt=1 / 48 kHz / 16-bit`、时长 0.5–2.5 s、峰值 −1.5±1 dBFS；② 构建机 selftest 新增 ~15 项全绿（事件映射、优先级、cooldown、duck 曲线、字幕显隐、开关）；③ 截图含「选角登场 + 字幕条」；④ **真机**：起跑听到角色语音且 BGM 自动压低、结束后 BGM 回原音量；字幕与语音一致；受击/完美/冲线各自可触发；⑤ 面板可一键关语音 |

### P1-3 BGM 分层与动态切换

| 项 | 内容 |
|---|---|
| 目标 | 从「3 首各自 27.8 s 单循环 + 硬切」升级为「状态驱动 + 双播放器交叉淡入 + 终盘高能变奏」：标题/选角 `menu` 态、竞速三段按里程、最后 60 m `final` 高能段、结算收束；切换不再有「先静音 0.18 s 再起」的缝。 |
| 实现方式 | ① **双播放器交叉淡入**：照 `audio_mgr.gd` 的 A/B 双 `AudioStreamPlayer`（`_music_players[2]` + `_cur_track` + tween 到 −50 dB 再 `stop`）；把现在 `_switch_bgm_stream` 的 `bgm.stop(); bgm.stream=...; bgm.play()` 换成 A/B 切换；② **分段素材**：用已有 `tools/audio/synth_bgm.py`（numpy 加法合成）在构建机重渲 —— 每段出 `intro`（无鼓，4 小节）/`body`（当前 16 小节）/`final`（加鼓+加 lead 变奏，8 小节）三条 OGG，或更简：「3 首现有 BGM + 1 首 `final_sprint.ogg`（高能版，用于最后 60 m）」；③ 状态机：`TITLE/SELECT/MODESELECT → menu`，`RACE` 按 `_bgm_sector_for_distance` → `sector1/2/3`，`distance ≥ TRACK_LENGTH−60`（仅经典/计时）→ `final_sprint`，`RESULT → finish`（可选收束段），`PAUSED → stream_paused`（保持现状）；`tick` 里做 0.45 s 交叉；④ 暂停/恢复保持 `stream_paused` 语义不变（避免改坏 4 项既有断言）。 |
| 涉及文件 | `scripts/main.gd`（`_switch_bgm_stream` :1145、`_tick_bgm` :1176、`_request_bgm_sector` :1162、`_setup_audio_bgm` :1086、`_enter_title/start_from_title/restart_race/finish_race` 的调用）、`scripts/selftest.gd`（含 `bgm_single_player_no_overlap` 等需改为「最多 2 个播放器、同一时刻只有 1 个 audible」）、`tools/audio/synth_bgm.py`、新增 `audio/music/neon_dash_final.ogg`（+ 可选 intro 段） |
| 算力归属 | 构建机（synth_bgm 渲染 + ffmpeg 转 OGG + selftest） |
| 预计耗时 | 1 轮（合成 ~3–5 分钟 + 代码/断言 2–3 h） |
| 花费 | 0 元 |
| 风险与回退 | 风险：① 换「双播放器」会踩 `audio_bgm_single_player_no_overlap`（`_count_prefixed(g,"BGM")==1`）与 `bgm_single` 断言 → 本轮需**同步改这两条断言**（语义从「只有 1 个节点」改成「同一时刻只有 1 个在响」）；② 交叉淡入期间两条 BGM 叠加可能瞬时过载 → 已有 Master limiter；③ 新增 1 首 27.8 s OGG 约 +0.6 MB。**回退**：只回退 `_switch_bgm_stream` 为旧的 stop→play 即可（素材文件留着不引用） |
| 验收标准 | ① 构建机 selftest 全绿（含「跨段切换时旧轨淡出、新轨淡入、无静默空档」「final 段在 540 m 触发」「暂停期间仍 `stream_paused`」）；② 真机听：200 m/400 m 处换段无「咔哒」、无 0.18 s 静音缝；③ 截图或日志能确认 final 段被触发 |

### P1-4 音效丰富度与混音总线（含主音量/语音音量）

| 项 | 内容 |
|---|---|
| 目标 | 补齐「听得出来」的细节层：地板/风声底噪（可选）、连击音阶、超车/被超、名次上升提示、菜单悬停/确认音、结算星级音；面板扩成 4 列（主音量 / 音乐 / 音效 / 语音）+ 字幕开关。 |
| 实现方式 | ① 新 SFX 4–6 个（`earshot` 或 numpy 合成，构建机；或复用现有 15 个做变调 —— 用 `AudioStreamWAV` 的 `pitch_scale` 在代码里变调更省，零新文件）：`hud_rank_up`、`menu_hover`、`menu_confirm`、`combo_tick_1..5`（连击数越高音高越高，`pitch_scale = 1.0 + 0.06×(combo−1)`）；② 总线：`Music / Sfx / Voice` 三总线（P0-1 已建）+ `Master`；面板每行给 `静音/低/中/高`（沿用现有四档语义），`master_*` 与 `voice_*` 写入 `[audio]`；③ `AudioServer` 电平可以在面板里显示小电平条（可视化「真在响」，也给玩家一眼确认）；④ 保持 `[audio]` 旧键兼容（缺键走默认值，selftest 已有 `audio_legacy_save_defaults`）。 |
| 涉及文件 | `scripts/main.gd`（`_setup_audio`、`_apply_audio_volumes`、`set_music_on/level` 同族新增 `set_master_*`、`set_voice_*`）、`scripts/ui.gd`（`_build_audio` :1010 起加两行 + 电平条）、`scripts/selftest.gd`（+档位/持久化断言）、`scripts/shots.gd`（重拍 `15_audio_settings.png`）、可选 `tools/audio/finalize_sfx.py`（新增音效） |
| 算力归属 | 构建机（合成/断言/截图）；本机只读复核 |
| 预计耗时 | 0.5–1 轮 |
| 花费 | 0 元 |
| 风险与回退 | 风险：面板加行会动 `15_audio_settings.png` 与 4 条断言（`audio_panel_key1/2`、`audio_music_levels_*`）→ 同步更新；`_input_key` 已有 `A/Esc/1/2/←→↑↓` 映射，新增键避免与 `C/M/G` 冲突（建议 `3` = 语音开关、`4` = 字幕开关）。**回退**：整段新增行可从 `_build_audio` 删除，旧键不受影响 |
| 验收标准 | 真机：面板四行都能改且重启后保留；连击音阶听得出递进；菜单悬停有轻响且不刺耳；静音档彻底无声、高档不削波（限幅器不起作用为佳） |

---

## 4. P2 向 ai-parkour 靠拢（做 / 不做，说清）

### 4.1 值得做（性价比高、能明显提升「质量感」）

| 项 | 说明 | 算力 | 预估 | 成本 | 验收 |
|---|---|---|---|---|---|
| **P2-1 世界装饰密度（第一档）** | 看台 + 观众（`MultiMeshInstance3D` 一次画 90×N 个方块小人，参考 ai-parkour `world_props.gd` 的看台思路）、2–3 块全息广告牌（发光色块 + 文字用已有字体）、1 艘飞艇（长方体 + 灯带，缓慢移动）、起点/终点门架加拱形灯带。**全部程序化/复用现有 GLB 爆炸件，不再开新 Blender 建模**（若要做新 GLB，走构建机 Blender headless） | 构建机 Blender/Godot | 1.5–2 轮 | 0 元 | 截图对比「空旷 vs 有看台」；selftest 加节点数与回收断言；真机不掉帧（本机 RX6500 目标 ≥ 60 FPS，可用 `--perf` 采样式） |
| **P2-2 冲线表演** | 最后 40 m 慢动作（`Engine.time_scale` 或速度曲线）+ 终点两侧聚光 + 礼花粒子 + 领奖台（3 个圆台）。**复用现有 `_spawn_glb` 与粒子** | 构建机 | 1 轮 | 0 元 | 截图 2 张；selftest「冲线演出状态机」；真机可跳过 |
| **P2-3 选角台登场秀** | 进选角时角色从台后滑入 + 亮灯 + 语音（依赖 P1-2）+ 名字浮出（参考 `select_show.gd` 的 2.0–2.25 s 时序） | 构建机 | 0.5 轮 | 0 元 | 截图 + 真机可见 |
| **P2-4 成就 + 图鉴（轻量版）** | 只做 8–12 个成就（首胜、无伤通关、连击 10、S 级、无尽 3 圈…）与「6 角色卡」图鉴页，本地 `neon_dash_achievements.cfg`，复用现有头像。**不做**分享卡 PNG（收益低、要引入图像编码依赖） | 构建机 | 1 轮 | 0 元 | selftest 断言解锁/持久化；真机可翻页 |

### 4.2 不值得做 / 明确建议放弃（写清理由，免得下一轮又提）

| 项 | 为什么不建议 |
|---|---|
| 6 模式（道具乱斗/每日挑战/联盟杯/练习）、8 道具 + 4 坐骑 + 6 大招 | 玩法设计成本远高于体感收益；Neon Dash 定位是「轻量确定性跑酷」，加模式会让 364 项断言体系翻倍且稀释主线 |
| 皮肤换装（每角色 3 套） | 现有 GLB 是程序化 Q 版，换色靠材质覆盖即可做（0.5 轮），但视觉提升边际很小；等 P2-1/P2-2 之后看是否还缺再说 |
| 手柄支持 / 键位重绑定 / 画质三档 / F3 碰撞调试 | ai-parkour 里这些是长期打磨产物；对本作当前缺的是语音与对手，不是输入外设 |
| 导出 exe / Web 版 | 需要导出模板 + 无头导出验证 + 音频打包修复（P0-4）；属于「发布形态」而非「质量」，等前几项做完再排 |
| 2D 分享卡 PNG | 要引 `Image` 合成/字体渲染与像素断言，收益低 |

---

## 5. 推荐实施顺序与「最小可玩升级包」

### 5.1 顺序（每步结束都要有一次真机听/看）

| 步 | 内容 | 依赖 | 轮次 | 谁在跑 |
|---|---|---|---|---|
| **S0 = P0** | 混音增益 + 总线 + limiter + selftest 响度断言 + 真机探针 | 无 | 0.5 | 构建机改+构建机 selftest；本机 3 s 探针 |
| **S1 = P1-3（轻量版）** | 双播放器交叉淡入（先不新增 final 段） | S0 | 0.5 | 构建机 |
| **S2 = P1-1** | 2 名 AI 对手 + 名次 + 超车 + 难度三档 | S0 | 2–2.5 | 构建机 |
| **S3 = P1-2** | 48 条语音 + 导演 + 字幕 + duck + 选角试听/登场语音 | S2（超车事件）、S0（Voice 总线） | 2–2.5 | 构建机 TTS 20 min + 开发 |
| **S4 = P1-4** | 4 路音量面板 + 电平条 + 连击音阶/菜单音 | S0、S3 | 0.5–1 | 构建机 |
| **S5 = P1-3 完整** | 追加 `final_sprint` 高能段 + 结算收束 | S1 | 0.5 | 构建机 |
| **S6 = P2-1 + P2-2** | 看台/观众/广告牌/飞艇 + 冲线表演 | S0 | 2–2.5 | 构建机 Blender/Godot |
| **S7（可选）** | P2-3 登场秀、P2-4 成就图鉴 | S3 | 1–1.5 | 构建机 |

### 5.2 「最小可玩升级包」定义（建议玩家按这个拍）

> **M1 包 = S0 + S2 + S3(48 条) + S4 精简（4 路音量 + 电平条） + S1**
> 交付判据（全部满足才算完）：
> 1. 本机 50% 系统音量下，**标题页有 BGM、起跑有 BGM+音效、超车/被超有音效+语音、受击/完美/冲线有语音，全程听得见**；
> 2. 经典竞速有 2 名 AI 对手、实时名次、结算名次表；
> 3. 面板能分别调 主音量/音乐/音效/语音，且「静音」档确实全静音；
> 4. 构建机 `--selftest` 断言数从 364 涨到 ≥ 400（新增：响度、对手、语音、面板），全绿；截图 20 → ≥ 24 张；
> 5. **新增花费 0 元**，所有重活在构建机完成，本机只做只读复核 + 3 s 探针。
>
> 预计总轮次：**6–8 轮**（含真机调参 1 次）。做完后与 ai-parkour 的剩余差距集中在「世界密度」「元系统」「模式数量」——都列为 P2 可选。

---

## 6. 成本与算力归属汇总

| 项 | 构建机 `构建机` | 本机 | 额外云算力 | 现金花费 |
|---|---|---|---|---|
| P0-1/P0-2 | selftest 40 s | 探针 3 s（只读） | 无 | 0 元 |
| P1-1 AI 对手 | 开发 + selftest + 截图 | 1 min 冒烟 | 无 | 0 元 |
| P1-2 语音 | Breeze CPU 20 min（48 条）+ 响度对齐 + selftest | 只读复核 | **不需要**（Breeze 在构建机 CPU 上已跑通 226 条） | 0 元 |
| P1-3 BGM | synth_bgm 3–5 min + ffmpeg + selftest | 只读试听可本机播放文件 | 无 | 0 元 |
| P1-4 面板/音效 | selftest + 截图 | 只读 | 无 | 0 元 |
| P2-1/P2-2 | Blender/Godot（构建机 headless） | 无 | 无 | 0 元 |

**红线遵守**：不安装全局依赖、不改系统音量/设备、不改 `.env`、不改密钥、不发布、不联网搜（ai-parkour 信息全部读本地目录）。唯一的本机「运行」是 3 秒只读探针（非截图、非自测批处理），其产物只有 `user://logs/godot.log` 一行覆盖。

---

## 7. 风险登记（Top 6）

| # | 风险 | 触发条件 | 缓解 | 回退 |
|---|---|---|---|---|
| R1 | 改电平后旧断言（`audio_bgm_volume_safe`、`audio_music_levels_*`）失败 | 直接改数字不改断言 | **本轮明确允许改这 2 条断言**，语义升级为「响度达标 + 档位有序」 | 还原 3 处数字即可（无状态迁移） |
| R2 | AI 对手改动踩坏 364 项既有断言（自动通关、节点计数、分数） | 对手写 `hits/tokens/distance` | 硬约束：对手只读 `obstacles`、写自己的 `rivals` 数据；计时模式不 spawn；`rivals` 默认可通过开关关 | 开关置 false 或删 `rivals.gd` + 3 处 hook |
| R3 | 语音版权/外发 | 把 `audio/voice/` 或游戏包对外 | 仅本机/构建机持有，不发文、不发布；`VOICE_CAST.md` 已注明 `gw_*` 声线仅限本机个人游玩 | 删 `audio/voice/` 即可，代码侧有开关 |
| R4 | Breeze 服务未起 / 合成失败 | 构建机 `breeze-server.exe` 没跑 | 按 `VOICE_CAST.md` 流程起服务，先合 1 条验证再批量 | 语音可后补，不影响其他项 |
| R5 | 双播放器交叉淡入与旧「单 BGM 节点」断言冲突 | 照抄 ai-parkour 双播放器 | 同步更新 2 条断言并加「同时只有 1 条在响」断言；limiter 防瞬时叠加 | `_switch_bgm_stream` 回退为 stop→play |
| R6 | 本机系统音量/端点问题再次被误判为「没做音频」 | 验收时没看系统音量 | P0-3 把「默认端点 + 音量 ≥ 50%」写进验收记录；探针数值随验收单留存 | — |

---

## 8. 真机验收清单（验收人照抄执行）

前置（只读，不改系统设置）：
1. 默认播放设备 = 实际在用的音箱/耳麦；Windows 主音量 ≥ 50%；音量合成器里 `Godot_v4.8-stable_win64.exe` 未单独拉到 0。（当前实测：默认端点 = Realtek 扬声器，音量 16%）
2. 构建机 selftest 全绿（含新增响度/对手/语音断言），并把 `logs/selftest.log` 尾部 `SELFTEST SUMMARY` 抄进验收记录。

逐条打勾：
- [ ] 探针：`tools\godot\Godot_v4.8-stable_win64.exe --path . -s tools\audio\probe_audio.gd` → `driver=WASAPI`、`bgm.playing=true`、`peak_master_L ≥ -14`（P0 后应约 −10…−8）
- [ ] 双击 `开始游戏.cmd`：标题页能听到 BGM；按 `A` 开音频面板能看到 4 行音量 + 电平条在动
- [ ] 按 `M` 换档：静音/低/中/高 音量差异明显；重启后档位保留
- [ ] 经典竞速：起跑有 BGM + `start` 音效；跳/滑/吃币/受击/破盾/冲刺/冲线各自有音效
- [ ] 竞速中有 2 名 AI 对手同场；HUD 名次随超车变化；超车/被超有音效 + 语音 + 字幕；BGM 在语音时自动压低、说完回原音量
- [ ] 200 m / 400 m 换段无「咔哒」；540 m 后进入高能段（若做了 S5）
- [ ] 结算：名次表 + 语音 + 字幕；「新纪录」有 `record` 音效
- [ ] 暂停：BGM 停；恢复后续播（不从头）
- [ ] 关闭 `rivals` / `voice` 开关后，行为与 4 轮版一致（回归）

---

## 9. 需玩家拍板的 3 个决策

| # | 决策 | 选项 | 我的建议 |
|---|---|---|---|
| D1 | 6 角色语音用哪套声线 | (a) 复用构建机已存 `gw_*` 6 声线（零克隆时间，与 ai-parkour 同音色）；(b) 为 nova/mira/blaze/luna/volt/echo 另建 6 条新声线（+1 轮克隆与试听） | **(a)**：快、免费、音色已验证；若玩家要「原创角色独立声线」再选 (b) |
| D2 | AI 对手默认是否开、默认难度 | (a) 默认开 + 休闲档 0.92；(b) 默认开 + 标准 1.0；(c) 默认关，只在新手引导后开 | **(b)**：默认有对手才叫「有电脑」；难度三档留在模式页，卡关可调 |
| D3 | P0 是否顺带把源音频响度归一（重渲 OGG/WAV） | (a) 只改代码增益（0 文件重制，10 分钟可回退）；(b) 代码增益 + 构建机 `loudnorm` 重刷 3 OGG（约 −14 LUFS/TP −1 dB）与 15 WAV（peak −1.5 dBFS） | **(b)**：只多花 ~5 分钟构建机时间，换来「素材自带正确响度」，后续接语音/新 SFX 时不会又踩一遍 |

---

## 附录 A：真机 / 构建机探针脚本（`tools/audio/probe_audio.gd`，本轮临时放在临时目录，未入仓）

> 本轮实际使用的是同一份脚本，已分别存于本机临时目录与构建机工作目录（`probe_audio.gd`，正式副本见 `tools/audio/probe_audio.gd`）。**它是只读探针**：实例化 `res://main.tscn`，读内部状态，不写存档、不改档、不截图。
> 复现命令（本机）：`tools\godot\Godot_v4.8-stable_win64.exe --path . --resolution 640x360 -s <probe_audio.gd>`（约 3 s 自退）
> 复现命令（构建机）：`godot --headless --path . -s tools/audio/probe_audio.gd`
> 注：本机 Godot 输出写入 `user://logs/godot.log`（GUI 版无控制台，跑完读该日志即可）。

```gdscript
extends SceneTree

var t0 := 0
var stage := 0
var ps: Node = null

func _initialize() -> void:
	t0 = Time.get_ticks_msec()
	print("PROBE driver=", AudioServer.get_driver_name(), " mix_rate=", AudioServer.get_mix_rate(), " out=", AudioServer.output_device, " buses=", AudioServer.bus_count)
	for i in AudioServer.bus_count:
		print("PROBE bus ", i, " name=", AudioServer.get_bus_name(i), " db=", AudioServer.get_bus_volume_db(i), " mute=", AudioServer.is_bus_mute(i), " send=", AudioServer.get_bus_send(i))
	var ogg: AudioStreamOggVorbis = AudioStreamOggVorbis.load_from_file("res://audio/music/neon_dash_bgm.ogg")
	print("PROBE ogg_load_from_file=", str(ogg != null), " len=", (ogg.get_length() if ogg != null else -1.0))
	var wav: AudioStreamWAV = AudioStreamWAV.load_from_file("res://audio/sfx/jump.wav")
	print("PROBE wav_load_from_file=", str(wav != null), " len=", (wav.get_length() if wav != null else -1.0), " fmt=", (wav.format if wav != null else -1), " stereo=", (wav.stereo if wav != null else false), " rate=", (wav.mix_rate if wav != null else 0), " bytes=", (wav.data.size() if wav != null else 0))
	print("PROBE res_exists_ogg=", ResourceLoader.exists("res://audio/music/neon_dash_bgm.ogg"), " res_exists_wav=", ResourceLoader.exists("res://audio/sfx/jump.wav"))
	var scene: PackedScene = load("res://main.tscn")
	print("PROBE main_scene_loaded=", str(scene != null))
	if scene != null:
		ps = scene.instantiate()
		root.add_child(ps)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	var el: float = float(Time.get_ticks_msec() - t0) / 1000.0
	if stage == 0 and el > 1.5:
		stage = 1
		print("PROBE t=", el, " state=", ps.get("state"), " bgm_null=", str(ps.get("bgm") == null))
		var bgm = ps.get("bgm")
		if bgm != null:
			print("PROBE bgm.playing=", bgm.playing, " pos=", bgm.get_playback_position(), " db=", bgm.volume_db, " stream=", bgm.stream, " stream_paused=", bgm.stream_paused, " has_pb=", str(bgm.get_stream_playback() != null))
		print("PROBE bgm_active=", ps.get("bgm_active"), " music_on=", ps.get("music_on"), " music_level=", ps.get("music_level"), " sfx_on=", ps.get("sfx_on"), " sfx_level=", ps.get("sfx_level"), " selftest_mode=", ps.get("selftest_mode"))
		print("PROBE peak_master_L=", AudioServer.get_bus_peak_volume_left_db(0, 0), " peak_master_R=", AudioServer.get_bus_peak_volume_right_db(0, 0))
		print("PROBE sfx_count=", ps.get("sfx").size(), " sfx_new_count=", ps.get("sfx_new").size())
	if stage == 1 and el > 2.0:
		stage = 2
		print("PROBE peak2_L=", AudioServer.get_bus_peak_volume_left_db(0, 0), " peak2_R=", AudioServer.get_bus_peak_volume_right_db(0, 0))
		if ps.get("bgm") != null:
			print("PROBE bgm2.playing=", ps.get("bgm").playing, " pos=", ps.get("bgm").get_playback_position())
		ps.call("play_sfx", "jump")
		var sfx2 = ps.get("sfx")
		if sfx2 != null and sfx2.has("jump"):
			print("PROBE after play_sfx jump: playing=", sfx2["jump"].playing, " last_sfx=", ps.get("last_sfx"))
	if stage == 2 and el > 2.15:
		stage = 3
		print("PROBE peak3_L=", AudioServer.get_bus_peak_volume_left_db(0, 0), " peak3_R=", AudioServer.get_bus_peak_volume_right_db(0, 0))
		var sfx3 = ps.get("sfx")
		if sfx3 != null and sfx3.has("jump"):
			print("PROBE after 0.15s jump playing=", sfx3["jump"].playing, " pos=", sfx3["jump"].get_playback_position())
		quit(0)
```

## 附录 B：本轮实测原始输出（节选，可复核）

本机（WASAPI，`Godot_v4.8-stable_win64.exe --path <neon-dash> --resolution 640x360 -s probe_audio.gd`）：

```
PROBE driver=WASAPI mix_rate=48000.0 out=Default buses=1
PROBE bus 0 name=Master db=0.0 mute=false send=
PROBE ogg_load_from_file=true len=27.8260765075684
PROBE wav_load_from_file=true len=0.30579166666667 fmt=1 stereo=true rate=48000 bytes=58712
PROBE res_exists_ogg=false res_exists_wav=false
PROBE main_scene_loaded=true
PROBE t=1.507 state=0 bgm_null=false
PROBE bgm.playing=true pos=0.96072560548782 db=-13.0 stream=():<AudioStreamOggVorbis#-9223371961541849982> stream_paused=false has_pb=true
PROBE bgm_active=true music_on=true music_level=2 sfx_on=true sfx_level=2 selftest_mode=false
PROBE peak_master_L=-18.5454177856445 peak_master_R=-20.1615962982178
PROBE sfx_count=7 sfx_new_count=8
PROBE jump.stream=():<AudioStreamWAV#-9223371962749809575> jump.db=-7.0
PROBE after play_sfx jump: playing=true last_sfx=jump
```

构建机（headless，Dummy）：

```
PROBE driver=Dummy mix_rate=44100.0 out=Default buses=1
PROBE bgm.playing=true pos=0.9317... db=-13.0
PROBE peak_master_L=-20.2357... peak_master_R=-22.0578...
```

系统侧（CoreAudio `IAudioEndpointVolume`，本机）：

```
GetDefaultAudioEndpoint(eRender,eConsole) hr=0x00000000
id={0.0.0.00000000}.{0b80bf1e-a048-4552-8bcd-706318f1ba05}
state=1
channels=2 master_scalar=0.160 (=16%) master_db=-26.80 muted=False
```

`user://neon_dash_save.cfg`（玩家 15:12 那局留下）：

```
[audio]
music_on=true
music_level=2
sfx_on=true
sfx_level=2
```

`user://logs/godot.log`（玩家 15:11 那次运行，全 3 行，无报错）：

```
Godot Engine v4.8.stable.official.6b1d9928d - https://godotengine.org
Vulkan 1.3.217 - Forward+ - Using Device #0: AMD - AMD Radeon RX6500 XT
```

`logs/selftest.log` 尾部：`SELFTEST SUMMARY: PASS=364 FAIL=0` / `SELFTEST RESULT: PASS`（全部由 Dummy 音频驱动跑出）。

---

*本方案为送审稿：玩家点头后按 §5.1 顺序实施，第一步只做 S0（P0），改完即用 §8 前三条验收。*
