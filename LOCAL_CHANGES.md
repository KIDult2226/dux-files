# 本地改动说明（KIDult2226/dux-files）

上游：`duxlabs-dev/dux-files`  
工作分支：`pr/touch-scroll`（`deb063a`）  
PR：<https://github.com/duxlabs-dev/dux-files/pull/150>  
完整汇总：<https://github.com/KIDult2226/desktop-env-forks>

## 目标

让文件浏览器在触摸屏上正确选中/打开/多选/滚动，并让 QML 测试在 CI 里真正跑起来。

## 已实现

PR #150（9 个提交）：

- 升级 `dux-qml-common` 到 `2d14b9c`（触控单所有者、grid 多选、长按释放修复）。
- `ListingView` 的悬浮/选择覆盖层只响应鼠标，触摸不误触。
- `DListView`/`DGridView` 移除 `pressDelay`，触摸点击命中手指所在行。
- 背景 band-select MouseArea 保持在 delegate 之上，但行内容按压透传，触摸合成事件拒绝。
- QML CI：workflow 安装预构建 dux-qt-base 运行时并构建 dfiles，`run-qml.py` 可在容器中跑。
- submodule 升到 `2d14b9c`，修复 review 指出的 grid 多选和双重 toggle。

已合并的相关 PR：

- #144 紧凑窗口保留前进/后退按钮
- #108 tab 标签单行
- #107 接受从 Ark 拖入

## 验证

- 本机运行 `python3 quickshell/tests/run-qml.py`：logic + 18 个 shell fixture 全 PASS，包括 `interactions`。
- PR 描述记录同一套 `run-qml.py` 全量通过；鼠标/触摸选中、拖拽滚动均有 fixture。
- 本机安装的是 `dux-files-git 2.1.0.r109.gf8998ba-1`（PR 早期提交）；最终 head `deb063a` 尚未重装，以 CI 为准。

## TODO

- 先合并 `dux-qml-common#81`，再让 #150 的 submodule 指向上游提交（当前指向 fork 内提交）。
- 为 grid 触控多选、长按释放补自动化 fixture。
- 合并后清理 fork 内的 `port/*` 临时分支。

## 复现

```bash
git clone -b pr/touch-scroll https://github.com/KIDult2226/dux-files.git
```
