> [!IMPORTANT]
> **Y900 / 8E (SM8750) fork modifications** — maintained by [KIDult2226](https://github.com/KIDult2226) · part of the [Y900 / TB522FU Linux porting hub](https://github.com/KIDult2226/y900-porting).
>
> **通用 / Universal**
> - Unified touch/mouse selection and scrolling, Flickable scroll ownership, long-press selection separated from the context menu, two-finger tap menu, selection action bar with an anchored context-menu button, 3px touch drag threshold, native drag ghost and touch drag launch.
> - Dialogs, menus, the overlay sidebar and the sort dropdown load on first use; the desktop portal theme probe runs asynchronously to cut cold start.
> - Host benchmark (7 restarts, real Wayland, isolated profile): window-mapped median 1072.6 ms → 964.0 ms (fresh runtime) and 670.8 ms → 572.8 ms (stable runtime/config extraction); fresh empty profile 1205.6 ms → 1001.1 ms. Qt 6 `make lint-qml` passes.
> - Chinese UI translations, QML regression fixtures and container QML test workflow.
>
> **Y900 / 8E (SM8750) 专用 / specific**
> - Y900 touch drag-and-drop ghost, right-edge transfer-shelf peek/drop, 3x HiDPI layout and keyboard/touch parity.
> - Packages are pinned by `desktop-env-forks` stack releases (aarch64/x86_64). The tablet never compiles and only installs prebuilt packages.
>
> **Branch**: `main`, rebased on `duxlabs-dev/dux-files` `cc5f8ec` (2026-12-25) · Upstream PRs: duxlabs-dev/dux-files#150 and duxlabs-dev/dux-qml-common#81 (history untouched; fork work continues on `main`).

---

## 总览 / Overview

![Y900 Dux Files 总览](docs/assets/y900/overview.png)

实机：Lenovo Y900 13"（TB522FU / SM8750）· Arch Linux ARM64 · niri + Dux Shell 2.0 · 3840×2560 @120Hz 3× HiDPI · 中文界面。

### 一眼看懂有什么改变 / At a glance

| 功能 | 上游原版 | Y900 / 本 fork |
| --- | --- | --- |
| 长按 | 弹出右键菜单，与触屏选择冲突 | 长按只进入选择；顶部显示“已选择 N 项”操作栏（复制/剪切/删除/更多菜单） |
| 多选与菜单 | 以鼠标右键为主 | 选择态轻点继续多选；操作栏“更多”按钮（菜单锚定在按钮上方）或双指轻点呼出选中项菜单 |
| 拖拽/中转 | 无触屏原生拖拽 | 长按超过 3 px 阈值即可拖拽：原生 Wayland ghost 跟随手指，右缘中转站 peek → 展开 → 落卡 |
| 触屏/鼠标 | 合成鼠标事件易重复触发 | 统一 touch/mouse 选择与 Flickable 滚动；中文界面与 3× HiDPI 布局 |

### GIF 演示 / Demos

| 功能 | 演示 |
| --- | --- |
| 长按选择 → 多选 → 双指菜单 | ![Touch selection and two-finger menu](docs/assets/y900/demo-selection.gif) |
| 触屏拖拽 ghost → 中转站 peek/展开/落卡 | ![Drag to transfer shelf](docs/assets/y900/demo-drag-shelf.gif) |

---

# Dux Files

<div align="center">
  <img src="assets/dev.duxlabs.files.svg" alt="Dux Files" width="160">

### A file manager for the dux desktop

Built with [Quickshell](https://quickshell.org/) and [Go](https://go.dev/)

</div>

Dux Files is a standalone file manager for Wayland. A small Go daemon does the file work and a Quickshell UI sits on top of it. It looks and feels like the rest of the dux desktop and picks up Dux Shell's colors when DMS is running, but it works fine on its own.

The [desktop fork](https://github.com/KIDult2226/desktop-env-forks) shares its file rows with Dux Shell. Tap to open, hold to enter selection, or swipe to scroll. A touch no longer also presses the mouse layer. This applies to list, grid and column views without a separate tablet mode.

## Features

**Tabs, panes and views**
Tabs, a split view with two panes, and list, grid and column views. Sort and view can be remembered per folder.

**Fast navigation**
Type to jump to a name or filter the folder, jump to any folder you have visited before, and reopen closed tabs.

**Search**
Recursive search by name or file contents, with filters and regular expressions. Uses [danksearch](https://github.com/duxlabs-dev/dux-search) when it is running and searches the disk when it isn't, with `fd` and `ripgrep` when they are installed.

**File operations**
Copy, move, rename, trash and delete run as jobs with progress and conflict handling, and most of them can be undone. Denied operations offer Retry as administrator through polkit.

**Archives**
Open an archive to browse it like a folder, nothing is unpacked until you ask. Copy or drag entries out, or extract the selection or the whole archive into a folder you pick. Extracting beside the archive on open, like Nautilus, is a setting. Reads zip (deflate, zstd, bzip2, lzma), tar (gz, bz2, xz, zst, lzma, lz), 7z, rar and cpio. Compress to zip, tar.gz, tar.xz and tar.zst. All pure Go, no external tools.

**Devices and network**
Mount, unmount and eject drives through udisks2. Connect to sftp, smb, ftp, WebDAV, nfs and afp shares through gvfs.

**Trash, recent files and bookmarks**
Browse and restore the trash, see recently used files, and keep bookmarks in the sidebar.

**Open and save dialogs**
Can serve the desktop portal's file chooser, so other apps get the same window, sidebar and keys when they open or save a file.

**Desktop integration**
Owns `org.freedesktop.FileManager1`, so "show in folder" from browsers and other apps lands here.

## Installation

### From source

You need Go and dux-qt-runtime, the Dux build of Quickshell that runs the UI (the `dux-qt-runtime` package, `libdux-qt-runtime0` on Debian and Ubuntu). When it is not installed, `make` builds it from the `dux-qt-runtime` submodule and embeds it in `dfiles`, which needs CMake, Ninja and its [build dependencies](https://github.com/duxlabs-dev/dux-qt-runtime/blob/master/BUILD.md#dependencies).

```bash
git clone --recurse-submodules https://github.com/duxlabs-dev/dux-files.git
cd dux-files
make
sudo make install
```

`make install` puts the `dfiles` binary (UI included), the desktop entry, icon, metainfo, polkit policy and the D-Bus activation files under `/usr/local`. `sudo make uninstall` removes them.

To keep it running in the background so windows open instantly:

```bash
make install-systemd
systemctl --user enable --now dfiles
```

### NixOS / home-manager

```nix
{
  inputs.dux-files.url = "github:duxlabs-dev/dux-files";

  # home-manager or NixOS
  imports = [ inputs.dux-files.homeModules.dux-files ];
  programs.dux-files.enable = true;
}
```

Use `nixosModules.dux-files` for a NixOS configuration. `programs.dux-files.systemd.enable` starts it with the session, and `programs.dux-files.portal.enable` registers the open and save dialogs.

### Flatpak

See [distro/flatpak/README.md](distro/flatpak/README.md).

### Optional dependencies

Picked up from `PATH` when the daemon starts:

| package | enables |
| --- | --- |
| `bubblewrap` | runs external thumbnailers in a sandbox, like gnome-desktop does |
| `ffmpegthumbnailer` | video thumbnails |
| `poppler` (`poppler-utils` on Debian) | pdf thumbnails |
| `gvfs` | network shares and the trash on removable drives |
| `udisks2` | the devices sidebar |
| `ripgrep` 12 or newer | searching file contents without a danksearch index |
| `fd` 8.7 or newer (`fdfind` on Debian) | faster name search on the disk |

Images in png, jpeg, gif, bmp, tiff and webp are decoded in-process. Anything else uses the freedesktop thumbnailers installed on the system, so packages that ship one (glycin, gsf, evince, totem) just work. `dfiles ipc system.capabilities` shows what was found. `ripgrep` and `fd` are looked up when a search runs, so installing them needs no restart.

PDF previews use the optional `QtQuick.Pdf` QML module: `qt6-webengine` on Arch, `qt6-qtpdf` on Fedora, `qt6-pdf-imports` on openSUSE, `qml6-module-qtquick-pdf` on Debian and Ubuntu. The nix package wires it in by default, `dux-files.override { withPdfPreview = false; }` drops it.
Without it, the preview shows an installation hint; image previews and the rest of the file manager still work.

## Usage

```bash
dfiles show                     # Show the window, starting dfiles if needed
dfiles ~/Downloads              # Open folders, one tab each
dfiles open ~/Downloads         # Same
dfiles open --new-window ~/src  # Same, in a new window
dfiles select ~/notes.txt       # Open the folder with the file selected
dfiles properties ~/notes.txt   # Properties dialog
```

`dfiles open` accepts plain paths and these locations:

| location | opens |
| --- | --- |
| `/path`, `relative/path`, `file:///path` | that path |
| `trash:///` | the trash |
| `computer:///` | `/` |
| `network:///` | the Connect to Server dialog |
| `admin:///path` | the path, with Retry as administrator on denied operations |
| `sftp:// ssh:// smb:// ftp:// ftps:// dav:// davs:// nfs:// afp://` | mounted through gvfs, then opened in a new tab |

Started by the systemd unit, closing the window just hides it. Started any other way, closing the last window quits unless Settings, Close behavior says otherwise.

### Command line

The CLI talks to the running dfiles when there is one and does the work itself when there isn't. `--json` gives machine-readable output.

```bash
dfiles trash put|list|count|restore|empty
dfiles mime query|default|set
dfiles devices list|mount|unmount|eject
dfiles search <root> <query>
dfiles ipc list                 # Every IPC method the daemon exposes
dfiles ipc <method> key=value...
```

Network and FUSE mounts made outside dfiles appear in the sidebar, and so do `/etc/fstab` entries for them, mounted or not. `x-gvfs-show`, `x-gvfs-hide`, `x-gvfs-name` and `x-gvfs-icon` in the fstab options are honored. `network.mount id=...` mounts an entry, `network.disconnect id=...` unmounts it, `network.mounts` lists them.

Jobs started from the CLI answer their own prompts. A restore that finds its original path taken keeps both (`--conflict skip|replace` changes that), and a failed item is skipped, reported, and makes the command exit 1.

## Default file manager

To open folders here from other apps:

```bash
xdg-mime default dev.duxlabs.files.desktop inode/directory
```

The installer doesn't do this for you.

While it runs, dfiles owns `org.freedesktop.FileManager1`, so `ShowFolders`, `ShowItems` and `ShowItemProperties` calls come here. Chromium based browsers go through the portal's `OpenDirectory`, which forwards to `ShowItems`. dfiles never takes the name from another file manager, it waits in line until that one quits. Turn it off with Settings, General, "Register as the session file manager".

`make install` also ships an activation file for the name, so a call can start dfiles when nothing owns it. Nautilus, Dolphin, Thunar and Nemo ship one too. dbus-daemon prefers the first service directory, and the default `PREFIX=/usr/local` comes before `/usr/share`.

## Open and save dialogs

Nothing changes until you turn it on. Use Settings, General, "Use Dux Files for open and save dialogs", or:

```bash
dfiles portal install
dfiles portal status
dfiles portal uninstall   # put things back
```

This puts dfiles first for the FileChooser in your `~/.config/xdg-desktop-portal/<desktop>-portals.conf`, keeps the old backend as a fallback, and remembers what it changed. xdg-desktop-portal only reads its config at startup, so it has to restart. Both the settings page and the CLI ask first, since a restart cancels dialogs other apps have open.

Apps that use the portal pick it up: Flatpak apps, Chromium browsers, Firefox with `widget.use-xdg-desktop-portal.file-picker` set to 1, GTK 4 apps with `GDK_DEBUG=portals` and Qt apps with `QT_QPA_PLATFORMTHEME=xdgdesktopportal`. Apps that draw their own dialogs are unchanged.

The dialog is its own window. Qt 6.12 and Quickshell can't attach it to the calling app's window, so `modal` is ignored. Without the systemd unit the first dialog is a cold start. A niri rule to float it:

```kdl
window-rule {
    match app-id=r#"^dev\.duxlabs\.files$"# title=r#"^(Open|Save|Select|Upload|Export|Import)"#
    open-floating true
}
```

Packagers: install `assets/portal/dfiles.portal` under `share/xdg-desktop-portal/portals/` and the service file under `share/dbus-1/services/` with the binary path substituted. Don't ship a `portals.conf` that prefers it. The Flatpak build can't register the backend because Flatpak exports no portal files.

## Repository Structure

```
dux-files/
├── core/               # Go daemon and the dfiles CLI
│   ├── cmd/dfiles/     # CLI commands and the daemon entrypoint
│   └── internal/       # File ops, IPC, devices, search, portal, D-Bus
├── quickshell/         # The UI
│   ├── Common/         # Theme, settings, i18n
│   ├── Services/       # Bridges to the daemon
│   ├── Modules/        # Windows, panes, dialogs, settings
│   └── translations/   # POEditor catalogs
├── dux-qml-common/    # Shared widget library (submodule, linked as quickshell/DCommon)
├── distro/             # Nix and Flatpak packaging
└── assets/             # Icon, desktop entry, D-Bus, portal and systemd files
```

## Development

```bash
make run                                                  # Build and run against the repo's QML
DFILES_ENABLE_HOTRELOAD=1 core/bin/dfiles run -c quickshell  # Hot reload the UI
make test                                                 # Go tests
make test-qml                                             # QML tests
```

See [CONTRIBUTING.md](CONTRIBUTING.md) for setup, the shared widget library, translations and our rules on AI generated code.

## License

MIT License - See [LICENSE](LICENSE) for details.
