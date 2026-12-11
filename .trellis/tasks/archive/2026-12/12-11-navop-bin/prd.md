# 新增 navop-bin 预编译 Nix 包（x86_64 + aarch64）

## Goal

把 [feigeCode/navop](https://github.com/feigeCode/navop)（GPUI/Rust 写的「数据库 + SSH + SFTP +
终端 + 远程桌面 + 监控 + AI」一体化桌面工具）的预编译 `.deb` 发行包封装成本仓库的 `navop-bin`，
让消费方（`nixos-config`）挂上 overlay 后直接写 `navop-bin` 即可安装。

nixpkgs 未收录该包，AUR 已有 `navop-bin`（`zxp19821005` 维护，0.28.0-1）；本任务照仓库既有约定
（`bennu-bin` / `winc-bin`）补一个预编译封装，不引入源码构建路线。**同时支持 x86_64 与 aarch64**：
包定义按宿主平台选对应 deb，`flake.nix` 两个平台入口都导出。

## 已确认事实（带证据）

| 事实 | 证据 |
|------|------|
| 上游 `feigeCode/navop`，最新 release `v0.28.0`（2026-12-09 发布），Apache-2.0 | GitHub API `repos/feigeCode/navop/releases/latest`；AUR `.SRCINFO` 的 `license = Apache-2.0` |
| AUR `navop-bin` 版本 `0.28.0-1`，`depends = libxkbcommon-x11 libxcb systemd-libs libappindicator libayatana-appindicator`，x86_64 用 `navop_0.28.0_amd64.deb`、aarch64 用 `navop_0.28.0_arm64.deb` | AUR RPC v5 + `cgit .../PKGBUILD` + `.SRCINFO`（本机 `~/.cache/yay/navop-bin/` 有同版本） |
| release 资产 `navop_0.28.0_amd64.deb` 的 sha256 = `35a1c099a6c78725353ad0b4a1bec6090c89b336e41a8d937b980b735923148e` | GitHub release assets 的 `digest` 字段 + 本机 `sha256sum` 实测（两者一致） |
| release 资产 `navop_0.28.0_arm64.deb`（58.4 MB）的 sha256 = `bdc9d372a58c470b4bc4e8abee6b6d3130a4fd89bad7c6444c03029a0a7b1b6a` | GitHub release assets 的 `digest` + 本机下载 `sha256sum` 实测 + AUR `.SRCINFO` 三方一致 |
| 两个 deb 结构相同：`usr/bin/navop`（x86_64 186 MB / aarch64 209 MB 单一自包含二进制）、`usr/share/applications/navop.desktop`、hicolor 图标 128/256/512、`usr/share/mime/packages/navop.xml`；**都没有** `usr/lib` | `ar x` + `bsdtar -xf data.tar.zst` 两个架构分别实测 |
| deb 是标准 ar 归档，`data.tar.zst` 为 zstd；`ar x` + `bsdtar` 两步可解，两个架构都验证通过 | 本机模拟解包实测（`/tmp/navop-analysis`） |
| AUR 的 makepkg 产物包内图标目录被重命名为 `512x512`（上游 deb 里目录名是笔误的 `512x515`，两个架构都一样） | `od -An -tu4 --endian=big -j16 -N8` 读 PNG 头实测：两个 deb 的该 PNG 都是 512×512；对比 AUR pkg.tar.zst 内的 `hicolor/512x512/` |
| amd64 ELF `NEEDED`：`libfreetype.so.6`、`libudev.so.1`、`libxkbcommon.so.0`、`libxkbcommon-x11.so.0`、`libxcb.so.1` + glibc 系列 | `readelf -d` 实测 |
| arm64 ELF `NEEDED` 与 amd64 相同，但**多一条 `ld-linux-aarch64.so.1`**（interpreter 同时出现在 NEEDED 里），`Machine: AArch64` | `readelf -h/-d`、`file` 实测（本机 x86_64 的 binutils 可读 aarch64 ELF） |
| dlopen（不在 DT_NEEDED）：两个架构都有 `libEGL.so.1`/`libEGL.so`、`libwayland-client.so(.0)`、`libwayland-egl.so(.1)`；**arm64 还额外有 `libvulkan.so.1`**（amd64 二进制里没有）；另有 Oracle 客户端 `libclntsh.so*`（可选，用户自备） | `grep -aoE 'lib[A-Za-z0-9._+-]*\.so[0-9.]*'` / `strings` 两个架构分别实测 |
| 技术栈是 GPUI（Rust 自绘 UI）+ wgpu；系统托盘用纯 Rust 的 `ksni`（StatusNotifierItem over D-Bus），二进制里**没有** `libappindicator`/`libayatana-appindicator` 引用 | `strings` 命中 `gpui_linux::*`、`wgpu_hal::*`、`ksni-0.3.6/src/tray.rs`、`org.kde.StatusNotifierItem`；反例：全量提取 `.so` 名无 appindicator |
| `.desktop` 的 `Exec=navop %U`、`Icon=navop`、`StartupWMClass=navop`，含 `ssh`/`sftp`/`jms` 的 scheme handler 与 sqlite/duckdb/markdown/asciicast MimeType（两个架构相同） | 包内 `navop.desktop` 实测 |
| **本机（远程工作区）没有 nix**：无 `/nix`，`nix`/`nix-build` 不存在，系统是 Arch x86_64 | `ls /nix`、`command -v nix`、`/etc/os-release`、`uname -m` |
| nixpkgs（`nixos-26.11`）中：`libxkbcommon = libxkbcommon_8`（1.13.2，默认带 X11，构建出 `libxkbcommon-x11.so`）；`udev = systemdLibs`（提供 `libudev.so.1`）；`libglvnd` 1.7.0、`wayland`、`libxcb`、`freetype`、`vulkan-loader` 均为顶层属性，且都有 aarch64-linux 构建 | GitHub API 读 nixpkgs `all-packages.nix`、`pkgs/by-name/li/libxkbcommon_8/package.nix`、`pkgs/by-name/li/libglvnd/package.nix` |
| 本机 GitHub 直连可用（arm64 deb 4.8 s 下完）；本次两个架构都用同一 release 资产核对 | 本机 `curl` / `sha256sum` 实测 |

## Requirements

- **R1 包定义**：新增 `pkgs/navop-bin.nix`，按 `stdenv.hostPlatform` 选 `navop_<version>_amd64.deb`
  或 `navop_<version>_arm64.deb`，安装出 `$out/bin/navop` 与 desktop/图标/mime。
- **R2 下载**：沿用 `bennu-bin`/`winc-bin` 的固定输出派生（FOD）模式，两个架构的 sha256 分别写死
  （固定行 `outputHash_x86_64` / `outputHash_aarch64`，便于 `update.sh` 稳定替换）；代理变量独立
  （`NAVOP_PROXY` > `proxy` 参数 > `https_proxy` > `all_proxy` > 包参数默认值空 = 直连），
  只影响 navop 自己的那次下载。
- **R3 解包**：deb 不是 stdenv 默认能识别的归档，自定义 `unpackPhase`：`ar x` 取出 `data.tar.zst`
  再 `bsdtar -xf`；不引入 `dpkg` 依赖。
- **R4 运行期库**：ELF `NEEDED` 的 `freetype`/`libxcb`/`libxkbcommon`/`udev` 交给 `autoPatchelfHook`
  写 RPATH（arm64 的 `ld-linux-aarch64.so.1` 由 stdenv 的 glibc 解析）；dlopen 的
  `libEGL`（`libglvnd`）、wayland 库、以及 **`vulkan-loader`**（arm64 二进制实测要 dlopen
  `libvulkan.so.1`；x86_64 用不上但同一条路径无害）经 `wrapProgram --prefix LD_LIBRARY_PATH` 供给。
- **R5 桌面集成**：`.desktop` 的 `Exec=navop %U` 改写成 `$out/bin/navop %U`（保留 `%U`）；
  把上游笔误的 `hicolor/512x515/` 按 PNG 实际宽高重命名到 `hicolor/512x512/`，否则主题找不到图标。
- **R6 接线**：`flake.nix` 的 `overlays.default` 加 `navop-bin`；`packages.x86_64-linux` 与
  **新增的 `packages.aarch64-linux`** 各导出 `navop-bin`（供 `nix build .#navop-bin`）。
- **R7 版本维护**：`update.sh` 增加 `navop-bin`（repo `feigeCode/navop`、资产两个 deb），
  把「每包一个 outputHash 行」泛化成「每包一组资产 → 每组一个哈希行」，升级时同时更新两个架构的 sha256；
  保持 `bennu-bin` / `winc-bin` 现有行为不变。
- **R8 文档**：README 的包表、结构、单独构建、下载代理（`NAVOP_PROXY`）、更新章节同步更新；
  说明 navop 的特殊点：单二进制内嵌资源、**x86_64/aarch64 双架构资产**、应用内「检查更新」在
  Nix store 下不可用（升级走 `update.sh`）、可选组件（`git`/`ssh`/`tmux`/keyring/portal/字体/GPU 驱动）由系统提供。
- **R9 Trellis 收尾**：`.trellis/` 本地文件不入库；任务三件套随提交归档。

## Acceptance Criteria

- [ ] `nix build .#navop-bin` 在 x86_64 NixOS 机器上成功；在 aarch64 NixOS 机器（或 remote builder）上成功。
- [ ] `nix shell .#navop-bin -c navop --version` 在对应架构上能起来，无 `error while loading shared libraries`。
- [ ] 图形会话里从应用菜单启动 Navop：出窗口、能开终端/连 SSH（Wayland 与 X11 会话各试一次；x86_64 与 aarch64 至少各验一台）。
- [ ] `$out/share/applications/navop.desktop` 的 `Exec` 指向 `/nix/store/.../bin/navop`。
- [ ] `$out/share/icons/hicolor/512x512/apps/navop.png` 存在且是 512×512。
- [ ] `./update.sh navop-bin` 能查到上游最新版并**同时**重算 `outputHash_x86_64` 与 `outputHash_aarch64`
  （已是最新时打印「已是最新」）。
- [ ] 仓库干净：`git status` 只剩本次新增/修改的文件，`.trellis/config.yaml`、`.developer` 不出现。

## 不在范围

- 不做源码构建路线（`buildRustPackage` / `cargoHash`）：本机无 nix、无法算 hash，且上游只发预编译包。
- 不打包 `bennu-bin` / `winc-bin` 的 aarch64 版本：它们的上游 release 没有 aarch64 资产，本次只给 navop 加。
- 不打包 AUR `depends` 里的 `libappindicator` / `libayatana-appindicator`：二进制里没有引用（托盘是纯 Rust `ksni`），
  属于 AUR 依赖表的冗余项；README 里写明理由。
- 不内置 Oracle Instant Client（`libclntsh`）：navop 的 Oracle 支持要求用户自备客户端，对应 Arch 包的可选依赖。
- 不做应用内更新：Nix store 只读，升级走 `update.sh`。

## Spec 依据

- 仓库内**没有** `starnet_knowledge/` 知识库子仓库（`ls starnet_knowledge` 不存在、`.gitmodules` 无记录），
  `.trellis/spec/` 也不存在——因此无模块知识包可读，规范来源为仓库既有包（`pkgs/bennu-bin.nix`、
  `pkgs/winc-bin.nix`）与 README 的既有约定。
- 探测路径：`.trellis/` 已接入（`task.py ensure-project` → `[OK] 已接入 Trellis`），无知识库 → 无 scheme。
