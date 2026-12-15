# 新增 shotori-bin 预编译 Nix 包

## Goal

把 Shotori 0.20.1（Wayland 原生截图工具）的上游预编译包封装成本仓库的 `shotori-bin`，
支持 x86_64 与 aarch64（上游两个 tar.gz 资产都有），照 AUR 的 `shotori-bin` 转写。

## 已确认事实（带证据）

| 事实 | 证据 |
|------|------|
| 上游 `shotori-screenshot/shotori` v0.20.1，MIT | GitHub release；`LICENSE` |
| 资产 `shotori-v0.20.1-x86_64.tar.gz` sha256 = `0fc666f43ef66fc50ec9ee383a820d7eb37a51d58a3fd93581377a7d0515c1cb` | 本机下载后 `sha256sum`，与上游 `SHA256SUMS` 一致 |
| 资产 `shotori-v0.20.1-aarch64.tar.gz` sha256 = `61a69c5052c1d5376b26b78a3fa2fc004076a9b3050bc9a00d1863271e969055` | 同上（已下载核对） |
| tar.gz 内容：`shotori`（单二进制）、`LICENSE`、`assets/`（桌面与 hicolor 图标、desktop）、`scripts/install-desktop.sh` | `tar tzf` 实测 |
| x86_64 NEEDED：`libstdc++`、`libxcb`、`libxkbcommon`、`libxkbcommon-x11`、`libgcc_s`、`libm`、`libc`；aarch64 多一条 `libfreetype` | `readelf -d` 实测 |
| dlopen：`libwayland-client.so.0`、`libwayland-egl.so.1`、`libvulkan.so.1`、`libEGL.so.1`、`libdbus-1.so.3` | `grep -a` 实测 |
| desktop 里是裸 `Exec=shotori tray` / `Exec=shotori gui` / `TryExec=shotori` | 解包文本实测 |
| `install-desktop.sh` 的 prefix 参数拼在 `$DESTDIR$prefix/share`，Nix 应传 `/` 而不是 `/usr` | 脚本源码 + 实测 staging |

## Requirements

- **R1** 新增 `pkgs/shotori-bin.nix`：双架构 FOD（`SHOTORI_PROXY` 代理优先级同其它包）、
  `buildInputs` 解 DT_NEEDED（freetype / libxcb / libxkbcommon / stdenv.cc.cc.lib）、
  `runtimeDependencies` 覆盖 dlopen 库（wayland / vulkan-loader / libglvnd / dbus）、
  `appendRunpaths = [ "/run/opengl-driver/lib" ]`、`dontStrip`；postInstall 改写 desktop 路径。
- **R2** `flake.nix`：`overlays.default` 加 `shotori-bin`；`packages.x86_64-linux` 与
  `packages.aarch64-linux` 各加一行。
- **R3** `README.md`：包表加行；双架构说明；代理变量表加 `SHOTORI_PROXY`；新增 `shotori-bin 备注`。
- **R4** `update.sh`：`all_pkgs`、`pkg_repo`（`shotori-screenshot/shotori`）、两个架构的 `pkg_assets` 锚点。

## Acceptance Criteria

- [ ] `nix build .#shotori-bin` 能构建（只下载 tar.gz + patchelf，不编译 Rust）
- [ ] `bash -n update.sh` 通过；`./update.sh shotori-bin` 在本版本时输出「已是最新」
- [ ] 提交包含新包定义、flake、README、update.sh

## Out of scope

- 源码构建（用户选用预编译包）。
- aarch64 实机/remote builder 验证（只做定义，本机无 nix，由用户在 NixOS 上跑）。
