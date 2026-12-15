# 设计：lamco-rdp-server-bin

## 方案

照 `navop-bin.nix` 的 deb 转写模板：

1. **FOD 下载**：`src` 是 `stdenvNoCC.mkDerivation`（`outputHashMode = "flat"`），
   URL `https://github.com/lamco-admin/lamco-rdp-server/releases/download/v${version}/lamco-rdp-server_${version}-1_${debArch}.deb`，
   `debArch` 按 `stdenv.hostPlatform.isAarch64` 取 `arm64` / `amd64`；两份 sha256 钉在
   `outputHash_x86_64` / `outputHash_aarch64`；代理变量 `LAMCO_RDP_PROXY`（+ 通用 `https_proxy`/`all_proxy`）
   与包参数 `proxy`，都在 `impureEnvVars` 里，默认直连。
2. **解包**：`ar x "$src"` → `bsdtar -xf data.tar.*` → `cp -a usr/. $out/`
   （deb 还有 `etc/pam.d/lamco-rdp-server`，但那是 Debian `@include common-auth` 写法，
   NixOS 侧由模块的 `security.pam.services.lamco-rdp-server` 生成，不拷）。
3. **补库**：
   - `buildInputs`（DT_NEEDED）：`pam`、`libva`、`pipewire`、`libxkbcommon`、`stdenv.cc.cc.lib`
     → `autoPatchelfHook` 写 RPATH；
   - `runtimeDependencies`（dlopen）：`libglvnd`（libEGL）、`libgbm`、`wayland`、`openh264`、
     `vulkan-loader`、`libx11`、`libxcb`、`libxcursor`、`libxi`、`dbus`；
   - `appendRunpaths = [ "/run/opengl-driver/lib" ]`：NVIDIA 的 `libcuda`/`libnvidia-encode` 与
     VA-API 驱动在这个 NixOS 目录里，等价于上游 nix 包的 `LD_LIBRARY_PATH` 后缀；
   - `dontStrip = true`（deb 二进制已 strip）。
4. **改路径**：postInstall 把
   `$out/lib/systemd/user/app-io.lamco.rdp-server.service` 的 `/usr/bin/lamco-rdp-server` 与
   `$out/share/applications/io.lamco.rdp-server.desktop` 的 `Exec=lamco-rdp-server-gui` 改成
   `$out/bin/...`；并补 `share/dbus-1/services/io.lamco.RdpServer.service`
   （`Exec=$out/bin/lamco-rdp-server --dbus-service`，`SystemdService=app-io.lamco.rdp-server.service`）。
5. **不用 wrapper**：保持 `bin/lamco-rdp-server` 为 ELF 本体（`navop-bin` 的同类考虑）。
6. **NixOS 侧消费方式**（在 nixos-config 里）：
   `modules/services/lamco-rdp-server.nix` 自写系统级模块（不引上游 flake input），直接写
   `environment.systemPackages`、`services.dbus.packages`、`systemd.packages`（都是
   `pkgs.lamco-rdp-server-bin`）、`security.pam.services.lamco-rdp-server = { }`、
   `systemd.user.targets.graphical-session.wants = [ "app-io.lamco.rdp-server.service" ]`、
   `networking.firewall.allowedTCPPorts / allowedUDPPorts = [ 3389 ]`。

## 风险 / 回滚

- 若 `autoPatchelfHook` 报缺 soname：按报错把对应包加进 `buildInputs`（DT_NEEDED）或
  `runtimeDependencies`（dlopen）；本机无 nix，无法在这里验证，需要用户在 NixOS 上跑 `nix build`。
- arm64 的 sha 取自上游 `SHA256SUMS`，未单独下载核对；若 TDE 403 会立刻暴露在 `nix build` 的哈希校验。
- 回滚：删 `pkgs/lamco-rdp-server-bin.nix`，去掉 flake.nix 的 overlay/package 行，README/update.sh 同步回退。
