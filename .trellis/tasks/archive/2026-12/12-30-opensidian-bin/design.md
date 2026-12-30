# 设计：opensidian-bin

## 方案

照 `pkgs/openidea-bin.nix`（同栈：Rust + Tauri 2 / GTK 3 / WebKitGTK 4.1 的 deb 转写）
复刻，差异点：

1. **FOD 下载**：`src` 是 `stdenvNoCC.mkDerivation`（`outputHashMode = "flat"`），
   URL `https://github.com/jpzk/opensidian/releases/download/v${version}/opensidian-${version}-${debArch}.deb`
   （`debArch` 取 `x86_64` / `aarch64`，注意上游资产名用的是 **x86_64/aarch64** 而不是
   amd64/arm64）；两份 sha256 钉在 `outputHash_x86_64` / `outputHash_aarch64`；
   代理变量 `OPENSIDIAN_PROXY`（+ 通用变量）与包参数 `proxy` 写进 `impureEnvVars`，
   默认直连。
2. **解包**：deb 是 ar 归档，`unpackPhase` 用 `ar x` + `bsdtar -xf data.tar.*` 自解
   （与 openidea 相同），`installPhase` 把 `usr/.` 拷进 `$out/`。
   FOD 的 name 直接用上游资产文件名（`opensidian-1.0.1-<arch>.deb`）。
3. **补库**：`buildInputs` 覆盖两架构 DT_NEEDED：`glib`、`gtk3`、`gdk-pixbuf`、
   `cairo`（含 aarch64 的 libcairo-gobject）、`pango`、`dbus`、`webkitgtk_4_1`、
   `libsoup_3`、`gst_all_1.gstreamer`、`gst_all_1.gst-plugins-base`（webkit 媒体栈、
   上游 deb Depends gstreamer 的对应）、`stdenv.cc.cc.lib`（libgcc_s）。
   **不放 `wayland`**：本包 DT_NEEDED 没有 libwayland（openidea 有），少一个不必要依赖；
   webkitgtk 自身传递。**不放 `libayatana-appindicator`**：无托盘、无 appindicator 字符串。
4. **GApps**：`wrapGAppsHook3` 生成 GSettings schema / gdk-pixbuf loader / GIO 模块 /
   GStreamer 插件路径包装（`bin/opensidian` 变成执行 `.opensidian-wrapped` 的包装器，
   与 openidea 一致）。
5. **desktop / metainfo / 图标**：deb 自带，随 `usr/.` 一起安装；postInstall 只把
   `Exec=opensidian` 改成 `$out/bin/opensidian`（Icon / StartupWMClass / Categories 原样）。
6. `dontStrip = true`；`meta.license = lib.licenses.gpl3Plus`（deb copyright 明示
   GPL-3.0-or-later）；`meta.mainProgram = "opensidian"`。

## glibc 门限（重要约束）

上游在 Ubuntu 26 上构建，二进制符号要求 `GLIBC_2.43`；本仓库 flake 钉的 nixos-26.11
glibc 是 2.44，满足。消费方 `inputs.nixpkgs.follows = "nixpkgs"` 同源，无额外风险；
但如果有人拿老 nixpkgs（glibc < 2.43）挂这个 overlay 会运行时报符号缺失——在包注释与
README 里写明。

## 风险 / 回滚

- autoPatchelf 缺 soname：按报错补 buildInputs（已按两架构 readelf 全量核对，预期无）。
- 上游未来改资产命名（x86_64/aarch64 → amd64/arm64）：update.sh 的 pkg_assets 锚点会
  404，更新时再对齐。
- WebKitGTK 大版本 ABI（soname 仍是 4.1）不受上游构建环境影响。
- 回滚：删 `pkgs/opensidian-bin.nix`，去掉 flake.nix 的 overlay/package 行，
  README / update.sh 同步回退。
