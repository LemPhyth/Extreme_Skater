# Extreme Skater 自动化验收探针 (`res://tests/`)

本目录包含第二阶段所有 Worker 与 `@verifier` 复用的两套官方自动化探针。

## 1. 无头静态与孤儿资源综合校验探针 (`verify_project.gd`)

使用 Godot 4.6.3 控制台版无头运行：
- 校验全工程（或按 `--module=` 过滤的）`.gd` 脚本能否干净编译加载；
- 校验全工程 `.tscn` 场景的 `ext_resource` 是否存在断链、能否成功实例化、所有 `Joint2D` 节点路径是否有效；
- 静态 + 动态核对 `res://assets/` 全部 951 个原版资源的引用核销率，精准区分 `actionable_orphans`（需消化至 0）与 `excluded_non_gameplay`（Pack 3 未发布火山图集/旧在线 SDK/原图集冗余帧）。

### 命令行用法
```powershell
# 全工程基线校验 + 导出 JSON 报告
& "C:\Users\24782\Desktop\ProjectExtrem\Godot_v4.6.3-stable_mono_win64\Godot_v4.6.3-stable_mono_win64_console.exe" `
  --headless --path "C:\Users\24782\Desktop\ProjectExtrem\extreme_skater" `
  --script res://tests/verify_project.gd -- --module=all --json-out="C:\Users\24782\Desktop\ProjectExtrem\extreme_skater\tests\last_verify.json"

# 按模块过滤（可选：all / player / world / entities / ui / levels / tutorials / autoload）
& "C:\Users\24782\Desktop\ProjectExtrem\Godot_v4.6.3-stable_mono_win64\Godot_v4.6.3-stable_mono_win64_console.exe" `
  --headless --path "C:\Users\24782\Desktop\ProjectExtrem\extreme_skater" `
  --script res://tests/verify_project.gd -- --module=player

# 最终验收严格门禁（存在任何可行动孤儿资源时返回非零退出码 2）
& "C:\Users\24782\Desktop\ProjectExtrem\Godot_v4.6.3-stable_mono_win64\Godot_v4.6.3-stable_mono_win64_console.exe" `
  --headless --path "C:\Users\24782\Desktop\ProjectExtrem\extreme_skater" `
  --script res://tests/verify_project.gd -- --module=all --strict-orphans
```

---

## 2. 模拟输入 + 真渲染关键帧截图探针 (`CaptureProbe.tscn` / `capture_probe.gd`)

> **重要提示**：Godot 4 在 `--headless` 下强制使用 Dummy 渲染器无法抓取画面，因此必须使用 OpenGL3 窗口模式（`--rendering-driver opengl3 --windowed --resolution 1280x720`），探针会在指定剧本播放与截图完成后自动 `get_tree().quit()`，并内置黑屏/纯色检测与超时看门狗。

### 命令行用法
```powershell
# 实机玩法探针（自动加载 Pack 1 第 1 关，模拟下蹲/起跳/空中后空翻+抓板，截取 3 张关键帧 PNG 与物理遥测）
& "C:\Users\24782\Desktop\ProjectExtrem\Godot_v4.6.3-stable_mono_win64\Godot_v4.6.3-stable_mono_win64_console.exe" `
  --path "C:\Users\24782\Desktop\ProjectExtrem\extreme_skater" `
  --rendering-driver opengl3 --windowed --resolution 1280x720 `
  res://tests/CaptureProbe.tscn -- `
  --scene=res://scenes/main/GameRoot.tscn --pack=1 --level=0 --scenario=gameplay_basic `
  --out-dir="C:\Users\24782\Desktop\ProjectExtrem\extreme_skater\tests\shots_gameplay"

# 商店 5 页签巡检截图
& "C:\Users\24782\Desktop\ProjectExtrem\Godot_v4.6.3-stable_mono_win64\Godot_v4.6.3-stable_mono_win64_console.exe" `
  --path "C:\Users\24782\Desktop\ProjectExtrem\extreme_skater" `
  --rendering-driver opengl3 --windowed --resolution 1280x720 `
  res://tests/CaptureProbe.tscn -- `
  --scene=res://scenes/ui/StoreMenu.tscn --scenario=store_tabs `
  --out-dir="C:\Users\24782\Desktop\ProjectExtrem\extreme_skater\tests\shots_store"

# 自定义输入剧本（--steps-file=my_steps.json）
# JSON 数组支持：{"wait": 0.4}, {"press": "lean_left"}, {"release": "lean_left"}, {"tap": "crouch_jump", "hold": 0.1}, {"click": [640, 360]}, {"snap": "frame_name"}
```
