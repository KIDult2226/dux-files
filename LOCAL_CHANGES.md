# 本地改动说明（KIDult2226/dux-files）

上游：`duxlabs-dev/dux-files`
工作分支：`main`，rebase 在 `upstream/master` `cc5f8ec`（2026-12-25）；fork 版本 `2.2.2`
原 PR：#150 `duxlabs-dev/dux-files`、#81 `duxlabs-dev/dux-qml-common`（保持原历史，不 force-push）

## 目标

让 Dux Files 在触摸屏/鼠标/键盘混用时行为一致：不引入平板模式，不重复触发选择，文件操作同时覆盖触屏与键鼠；并降低冷启动耗时。

## 当前 `main` 提交分组（相对上游 `cc5f8ec`）

- `8af6067` `shared: track fork submodules and port workflow` — fork submodule 指针（`dux-qml-common`、`dux-qt-runtime`）、版本和 QML 容器测试 workflow。
- `08479d2` `files: carry Y900 touch, drag and mixed-input fork changes` — 单所有者触控选择/打开/长按、Flickable 滚动归属、预览双指缩放与翻页、拖拽 ghost/中转、双指菜单、中文翻译及既有 QML/JS 回归 fixture。
- `b5c9062` `perf(startup): load dialogs, menus and the theme probe on demand` — 对话框、顶栏菜单、覆盖侧栏、右键菜单行与排序下拉改为首次使用时加载；portal 配色监听异步启动，避免阻塞 daemon 冷启动。
- `dfc1ea1` `feat(selection): open the item context menu from the action bar` — 选择操作栏新增“更多”按钮，在按钮上方打开选中项右键菜单，保持选择/触控选择状态与焦点。
- `90aaa8a` `test(touch): cover action-bar menu and lazy first-use controls` — 覆盖操作栏菜单按钮、首次使用下拉/菜单/侧栏/对话框路径。
- `e9f03a0` `docs: refresh fork summary and Y900 build rules [skip ci]` — 更新 fork 现状、冷启动与菜单入口说明，移除写死的 release/包版本。
- `7339ce2` `fix(qml): keep the lazy menus qmllint-clean [skip ci]` — 修复 `FileContextMenu` 的 `live` 声明、`FilesTopbar` 类型化菜单加载、`FilesTopbarMenu` 限定访问，并同步 `dux-qml-common` `a04d0ec` 的排序下拉类型化修复。
- 文档/版本提交（本文件与 README、`flake.nix`）：记录基准与验证结果，版本提升到 `2.2.2`（高于已发布 `2.2.1.r318`，避免 pacman 拒绝升级）。

`dux-qml-common` 同步提交：`7c994943`（首次打开才实例化排序下拉）+ `13850f0` + `a04d0ec`（Qt 6 qmllint 修复与文档）。

## 冷启动基准（x86_64 主机，2026-12-25）

方法：真实 `wayland-1` 会话 + 隔离 HOME/XDG + 私有运行时；启动 `dfiles run`，以日志 `window 1 opened`/`Configuration Loaded` 和 `niri msg --json windows` 首次出现新窗口计时；每轮结束 SIGTERM 整个进程组并等待窗口消失。基线为 `08479d2`（未含按需加载/异步入力），优化版为当前树。

- 7 次重启（同一 profile，运行时/config 提取稳定）：窗口映射中位数 **670.8 ms → 572.8 ms（-98.0 ms，-14.6%）**；`window opened` 中位数 476.1 → 444.3 ms；`Configuration Loaded` 中位数 486.2 → 453.3 ms。
- 首次空 profile 冷启动：窗口映射 **1205.6 ms → 1001.1 ms（-204.5 ms，-17.0%）**。
- 若每次重建运行时目录（配置提取缓存失效）：窗口映射中位数 1072.6 → 964.0 ms（-10.1%）；说明稳定运行时下缓存/渐进加载优势更明显。

## 验证结果

- x86_64 主机：`node --test quickshell/tests/*.test.mjs` 67/67 PASS；`python3 quickshell/tests/run-qml.py` 全部 PASS（含 `appearance`、`interactions`、`touch-menu`、`touch-mixed` 等）；`CGO_ENABLED=0 go test ./...` PASS；`dux-qml-common` JS 测试 56/56 PASS。
- `qmllint`：项目入口 `make lint-qml` 使用 `/usr/lib/qt6/bin/qmllint` 6.12.1，PASS；本分支新增/修改的菜单与选择栏文件用 `qmllint -W 2` 检查无新增告警（`FilesTopbar` 中既有的 `confusing-expression-statement`/`id-shadows-member` 与 `SelectionToolbar` 既有 unused-import 属上游既有项）。注意 `/usr/bin/qmllint` 是 Qt 5.15，不是 Qt 6。
- Y900 aarch64（Arch Linux 7.4.0-rc7-tb522fu / SM8750）：本机交叉编译候选包 `dux-files-touch-2.2.2.r308.ge9f03a01-1-aarch64.pkg.tar.zst`，通过 `pacman -U` 安装后，在板端运行 QML shell fixture 26/26 PASS（`QML checks 24.84s`），并用安装后的 `/usr/bin/dfiles run` 在 offscreen 隔离环境冒烟到 `window 1 opened` + `Configuration Loaded`。

## 开发与验证规则

- 不在 Y900 平板上编译；平板只接收 `desktop-env-forks` 发布或分发渠道的预编译包。
- 不混装不同 release/架构的包；测试改动优先在主机用 QML/JS/Go 测试验证，再按发布流程到平板做运行时回归。
- 未经用户明确授权不自动 push、不触发 GitHub Actions、不 force-push 已发布分支；`pr/touch-scroll` 保持 `deb063a` 不动。
- 发布需同步 `desktop-env-forks` 的 stack pin 和包版本；`dux-files-touch` 版本从 `2.2.1.r*` 提升到 `2.2.2.r*` 保证高于板端/主机已装的 `r318`。
