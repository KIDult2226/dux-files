# 本地改动说明（KIDult2226/dux-files）

上游：`duxlabs-dev/dux-files`
工作分支：`main`，rebase 在 `upstream/master` `cc5f8ec`（2026-12-25）
原 PR：#150 `duxlabs-dev/dux-files`、#81 `duxlabs-dev/dux-qml-common`（保持原历史，不 force-push）

## 目标

让 Dux Files 在触摸屏/鼠标/键盘混用时行为一致：不引入平板模式，不重复触发选择，文件操作同时覆盖触屏与键鼠。

## 当前 `main` 提交分组（相对上游 `cc5f8ec`）

- `8af6067` `shared: track fork submodules and port workflow` — fork submodule 指针（`dux-qml-common` `7c994943`、`dux-qt-runtime` `9de26830`）、`v2.2.1` 版本和 QML 容器测试 workflow。
- `08479d2` `files: carry Y900 touch, drag and mixed-input fork changes` — 单所有者触控选择/打开/长按、Flickable 滚动归属、预览双指缩放与翻页、拖拽 ghost/中转、双指菜单、中文翻译及既有 QML/JS 回归 fixture。
- `b5c9062` `perf(startup): load dialogs, menus and the theme probe on demand` — 对话框、顶栏菜单、覆盖侧栏、右键菜单行与排序下拉改为首次使用时加载；portal 配色监听异步启动，避免阻塞 daemon 冷启动。
- `dfc1ea1` `feat(selection): open the item context menu from the action bar` — 选择操作栏新增“更多”按钮，在按钮上方打开选中项右键菜单，保持选择/触控选择状态与焦点。
- `90aaa8a` `test(touch): cover action-bar menu and lazy first-use controls` — 覆盖操作栏菜单按钮、首次使用下拉/菜单/侧栏/对话框路径。
- 文档提交（本文件与 README、Y900 截图/GIF）：更新 fork 现状、冷启动与菜单入口说明，移除写死的 release/包版本。

`dux-qml-common` 同步提交：`7c994943` `perf(filebrowser): load the sort dropdown on first open [skip ci]`（`FileSortButton` 首次打开时才实例化 `DDropdown`）。

## 开发与验证规则

- 不在 Y900 平板上编译；平板只接收 `desktop-env-forks` 发布或分发渠道的预编译包。
- 不混装不同 release/架构的包；测试改动优先在主机用 QML/JS/Go 测试验证，再按发布流程到平板做运行时回归。
- 不自动 push、不触发 GitHub Actions、不 force-push 已发布分支；`pr/touch-scroll` 保持 `deb063a` 不动。
- 现有自动验证在 x86_64 主机完成：`go test ./...`、`node --test quickshell/tests/*.test.mjs`、`python3 quickshell/tests/run-qml.py`、`dux-qml-common` 的 `node tests/run.mjs`/`npm test` 等。Y900 触摸屏实机回归未在本次主机验证中执行。
