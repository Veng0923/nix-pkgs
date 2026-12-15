# 新增 lamco-rdp-server-bin 预编译 Nix 包

## Goal

把 lamco-rdp-server 1.4.6 的上游 Debian 预编译包封装成本仓库的 `lamco-rdp-server-bin`，
让消费方（nixos-config）挂上 overlay 后 `package = pkgs.lamco-rdp-server-bin;` 即可用，
不再在 NixOS 上源码编译约 940 个 crate。支持 x86_64 与 aarch64（上游两个 deb 都有）。

## 已确认事实（带证据）

| 事实 | 证据 |
|------|------|
| 上游 `lamco-admin/lamco-rdp-server` v1.4.6，BUSL-1.1（unfree） | GitHub release v1.4.6；`package.nix` 的 `license = unfreeRedistributable` |
| release 资产 `lamco-rdp-server_1.4.6-1_amd64.deb`（21,993,228B）sha256 = `5fcf58db6fb0bd3d4716ef38b9fa369382351c2f3512d4da46f273aee5c70d28` | 本机下载后 `sha256sum`，与上游 `SHA256SUMS` 一致 |
| `lamco-rdp-server_1.4.6-1_arm64.deb` 的 sha256 = `d0ae05ca54afda686236ea2ef130d23fb2e69cc6196ccd34090d094cb763f75c` | 上游 `SHA256SUMS`（未单独下载验证） |
| deb 结构（amd64）：`usr/bin/lamco-rdp-server`（52.8MB）、`usr/bin/lamco-rdp-server-gui`（29.1MB）、`usr/lib/systemd/user/app-io.lamco.rdp-server.{service,socket}`、`etc/pam.d/lamco-rdp-server`、`usr/share/{applications,icons,metainfo,doc}`；**没有** D-Bus 服务文件 | `ar x` + `tar -xf data.tar.xz` 实测（`/tmp/lamco/deb`） |
| amd64 ELF NEEDED（两个二进制）：`libm`、`libpam`、`libstdc++`、`libva`、`libva-drm`、`libxkbcommon`、`libpipewire-0.3`、`libgcc_s`、`libc`、`ld-linux-x86-64` | `readelf -d` 实测 |
| dlopen（strings）：`libEGL.so.1`、`libwayland-client.so.0`、`libwayland-egl.so.1`、`libX11`/`libxcb`/`libXcursor`/`libXi`、`libdbus-1`、`libopenh264`、`libnvidia-encode.so.1`、`libcuda.so.1`；上游 nix 包另列 vulkan-loader、libgbm 与 `/run/opengl-driver/lib` | `strings` 实测 + 上游 `package.nix` 的 `postFixup` |
| unit 的 `ExecStart=/usr/bin/lamco-rdp-server --dbus-service`；desktop 的 `Exec=lamco-rdp-server-gui` | 解包文本实测，需在构建时改写为 store 路径 |
| 本机 Arch x86_64，无 nix；glibc 2.44 = nixos-26.11 glibc 2.44 | `ldd --version`、`command -v nix`、nixpkgs `glibc/common.nix` |
| `navop-bin.nix` 是 deb 转写模板：`ar`+`bsdtar` 解包、`autoPatchelfHook`、`runtimeDependencies` 写 RPATH、手写 FOD + `impureEnvVars` 代理 | 本仓库现有文件 |
| nixpkgs 26.11 里 `libgbm`、`libva`、`libglvnd`、`openh264`、`wayland`、`libx11`/`libxcb`/`libxcursor`/`libxi`、`vulkan-loader`、`libxkbcommon`、`pipewire`、`pam`、`dbus` 都是顶层属性 | 读 nixpkgs `all-packages.nix` / `by-name` |

## Requirements

- **R1** 新增 `pkgs/lamco-rdp-server-bin.nix`：双架构 FOD（`LAMCO_RDP_PROXY` 代理优先级同 `navop-bin`），
  `ar` + `bsdtar` 解 `data.tar.*`，`cp -a usr/. $out/`；`buildInputs` 解 DT_NEEDED；
  `runtimeDependencies` 覆盖 dlopen 库；`appendRunpaths = [ "/run/opengl-driver/lib" ]`；`dontStrip`；
  postInstall 改写 unit `ExecStart` 与 desktop `Exec` 为 `$out/bin/...`，并补
  `share/dbus-1/services/io.lamco.RdpServer.service`（按上游 `packaging/dbus` 内容）；`meta` 标 unfree。
- **R2** `flake.nix`：`overlays.default` 加 `lamco-rdp-server-bin`；`packages.x86_64-linux` 与
  `packages.aarch64-linux` 各加一行。
- **R3** `README.md`：包表加行；双架构说明；代理变量表加 `LAMCO_RDP_PROXY`；新增
  `lamco-rdp-server-bin 备注`（许可证、包内容、PAM 不打包、运行时库、CPU 编码回落、用户级状态）。
- **R4** `update.sh`：`all_pkgs`、`pkg_repo`（`lamco-admin/lamco-rdp-server`）、两个架构的 `pkg_assets` 锚点
  （`  outputHash_x86_64` / `  outputHash_aarch64`）。

## Acceptance Criteria

- [ ] `nix build .#lamco-rdp-server-bin` 能构建（只下载 deb + patchelf，不编译 Rust；）
- [ ] `bash -n update.sh` 通过；`./update.sh lamco-rdp-server-bin` 在本版本时输出「已是最新」
- [ ] `nix-pkgs` 提交包含新包定义、flake、README、update.sh；推送到 main 后消费方可
      `nix flake lock --update-input nix-pkgs` 拿到 `lamco-rdp-server-bin`
- [ ] nixos-config 的 `modules/services/lamco-rdp-server.nix` 直接引用 `pkgs.lamco-rdp-server-bin`
      （自写模块，不引上游 flake input），rebuild 不再触发 Rust 编译

## Out of scope

- 在 Arch 上自编译源码（用户已选用上游 deb）。
- aarch64 实机/remote builder 验证（只做定义，不在这里跑）。
- 上传二进制到本仓库（FOD 直接指上游 GitHub release）。

## Spec 依据

- 无知识库（单仓）；无 `.trellis/spec/`，以 README 约定与现有 `pkgs/navop-bin.nix` 为模板。
