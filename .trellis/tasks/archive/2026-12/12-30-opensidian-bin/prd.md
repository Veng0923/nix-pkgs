# 新增 opensidian-bin 预编译 Nix 包

## Goal

把 Opensidian 1.0.1（jpzk/opensidian，Rust + Tauri 2 写的 vault 兼容 Markdown PKM 应用：
图谱 / canvas / 社区插件，直接打开 Obsidian vault）的上游预编译 deb 封装成本仓库的
`opensidian-bin`，支持 x86_64 与 aarch64（上游两个架构的 deb 都有）。

## 已确认事实（带证据）

| 事实 | 证据 |
|------|------|
| 上游 `jpzk/opensidian` v1.0.1，GPL-3.0-or-later | GitHub release latest（tag `v1.0.1`）；deb 的 `usr/share/doc/opensidian/copyright` 写明 `License: GPL-3.0-or-later` |
| 资产 `opensidian-1.0.1-x86_64.deb` sha256 = `8ac40df4c4c2e93dfac4477eb3f24785239bea25a5511c9387d4f31817fd1d68` | 本机下载 `sha256sum`，与 GitHub API asset digest 一致 |
| 资产 `opensidian-1.0.1-aarch64.deb` sha256 = `84d723e402a12575cce3e3dc2d106a1ada0d1bd839a37aecc78b6f2b458d3ace` | 同上（经代理 127.0.0.1:7890 下载核对） |
| deb 布局：`usr/bin/opensidian`（单二进制，UI 资产内嵌）+ `usr/share/applications/com.madewithtea.opensidian.desktop` + `usr/share/metainfo/com.madewithtea.opensidian.metainfo.xml` + hicolor 图标（48–512 png + svg）+ doc | `bsdtar -tf data.tar.xz` 实测 |
| deb Depends：libcairo2 / libdbus-1-3 / libgcc-s1 / libgdk-pixbuf / libglib2.0 / libgtk-3 / libjavascriptcoregtk-4.1 / libpango / libpangocairo / libsoup-3.0 / libwebkit2gtk-4.1 / gstreamer1.0-plugins-good | deb `control` 实测 |
| x86_64 DT_NEEDED：pangocairo / gdk-3 / pango / gdk_pixbuf / cairo / gobject / glib / dbus / webkit2gtk-4.1 / gtk-3 / soup-3 / gio / javascriptcoregtk-4.1 / gcc_s；aarch64 多一条 `libcairo-gobject.so.2` | `readelf -d` 实测（两架构都查了） |
| 二进制要求 glibc ≥ 2.43（Ubuntu 26 构建，deb control 的 `>= 2.39` 低报了） | `readelf -V` 两个架构均出现 `GLIBC_2.43`；上游 README「glibc ≥ 2.43」 |
| 本仓库 nixpkgs（nixos-26.11）glibc = 2.44 ≥ 2.43，可运行 | `nix eval nixpkgs#glibc.version` |
| 无托盘 / 无 dlopen 的 appindicator、无内嵌 GStreamer 插件（与 openidea 不同） | `strings` 查 `appindicator`/`gst` 均无命中 |
| desktop：`Exec=opensidian`，`Icon=com.madewithtea.opensidian`，`StartupWMClass=com.madewithtea.opensidian`，`Categories=Utility;TextEditor;` | 解包文本实测 |
| 上游同时发 AppImage（slim/portable）/ flatpak / rpm，deb 是 FHS 布局，最适合本仓库 autoPatchelf 转写（与 openidea-bin 同栈：Rust + Tauri 2 / GTK 3 / WebKitGTK 4.1） | 上游 README 下载表；`pkgs/openidea-bin.nix` 既有模式 |
| 上游资产无逐文件 `.sha256` sidecar（只有整包 `SHA256SUMS`），update.sh 沿用「下载本体算 sha256」路径 | release 资产清单 |
| 运行时无需外部工具（Templater 明确不支持系统命令；无 git 集成） | 上游 README 1.0 说明 |
| nixpkgs 未收录 opensidian | `nix eval nixpkgs#opensidian` 报无此属性 |

## Spec 依据

- 无知识库子仓库（`.trellis/` 只有 tasks，无 spec 目录）；探测路径：`ls .trellis/`、
  `git config -f .gitmodules` 无子模块。编码/打包约定取自仓库既有模式：
  `pkgs/openidea-bin.nix`（同栈 Tauri 2 deb 转写）、`update.sh`、`README.md`。

## Requirements（含用户后续确认）

- **R1** 新增 `pkgs/opensidian-bin.nix`：双架构 FOD 下载（`OPENSIDIAN_PROXY` 代理优先级
  同其它包、默认直连）、`unpackPhase` 自解 deb、`autoPatchelfHook` + `wrapGAppsHook3`、
  buildInputs 覆盖两架构 DT_NEEDED、`dontStrip`、postInstall 改写 desktop 的 `Exec`。
- **R2** `flake.nix`：`overlays.default` 加 `opensidian-bin`；`packages.x86_64-linux` 与
  `packages.aarch64-linux` 各加一行。
- **R3** `README.md`：包表加行；双架构说明；代理变量表加 `OPENSIDIAN_PROXY`；
  glibc ≥ 2.43（需 nixpkgs glibc ≥ 2.43，本仓库 26.11 满足）的备注。
- **R4** `update.sh`：`all_pkgs`、`pkg_repo`（`jpzk/opensidian`）、两个架构的 `pkg_assets`
  锚点（下载本体算 sha256，与上游 tag `v<version>` 对齐）。
- **R5**（用户指示）构建/下载走代理 `127.0.0.1:7890`；验证后不留 `result` / `result-*`
  GC root（一律 `nix build --no-link`）。
- **R6**（用户确认）资产选 deb 而非 rpm：内容与 rpm/AppImage 同源同布局，且与
  openidea-bin 既有转写模式一致。

## Acceptance Criteria

- [x] `nix build .#opensidian-bin`（x86_64）能构建，只下载 deb + patchelf，不编译
- [x] 构建时走 127.0.0.1:7890 代理（`https_proxy` 注入 FOD 的 impureEnvVars）
- [x] 构建产物 `bin/opensidian` 为 wrapGAppsHook3 包装器、`bin/.opensidian-wrapped` 为
      真实 ELF，RPATH 含 webkitgtk 等 store 路径，`ldd` 无缺库
- [x] GUI 冒烟：Wayland 会话下窗口创建、WebView 加载、SIGTERM 干净退出
- [x] desktop 文件的 `Exec` 已改写为 `$out/bin/opensidian`；图标 / metainfo 就位
- [x] `bash -n update.sh` 通过；`./update.sh opensidian-bin` 输出「全部已是最新」
- [x] aarch64 一侧 `nix eval .#packages.aarch64-linux.opensidian-bin` 求值通过
      （本机无 binfmt 未全量构建；FOD 哈希已用真实下载核对）
- [x] 仓库无 `result` / `result-*` 软链残留（构建均用 `--no-link`）

## Out of scope

- 源码构建（上游有 flake.nix，但用户选预编译包，与仓库其余 -bin 包一致）。
- Flatpak / AppImage / rpm 形态。
- macOS / Windows 资产。
