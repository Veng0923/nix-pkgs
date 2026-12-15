# 设计：shotori-bin

## 方案

1. **FOD 下载**：`src` 是 `stdenvNoCC.mkDerivation`（`outputHashMode = "flat"`），
   URL `https://github.com/shotori-screenshot/shotori/releases/download/v${version}/shotori-v${version}-${tarArch}.tar.gz`，
   `tarArch` 按 `stdenv.hostPlatform.isAarch64` 取 `aarch64` / `x86_64`；两份 sha256 钉在
   `outputHash_x86_64` / `outputHash_aarch64`；代理变量 `SHOTORI_PROXY`（+ 通用变量）与包参数 `proxy`
   写进 `impureEnvVars`，默认直连。
2. **解包**：tar.gz 顶层有 assets/ 与 scripts/ 多个目录，`sourceRoot = "."`。
3. **补库**：
   - `buildInputs`（DT_NEEDED）：`freetype`、`libxcb`、`libxkbcommon`、`stdenv.cc.cc.lib` → autoPatchelfHook 写 RPATH；
   - `runtimeDependencies`（dlopen）：`wayland`、`vulkan-loader`、`libglvnd`、`dbus`；
   - `appendRunpaths = [ "/run/opengl-driver/lib" ]`（Vulkan ICD / 驱动）；
   - `dontStrip = true`（上游二进制已 strip）。
4. **安装**：`install -Dm0755 shotori $out/bin/shotori`、LICENSE 放
   `$out/share/licenses/shotori/LICENSE`；`DESTDIR="$out" sh scripts/install-desktop.sh /`
   装 desktop 与 hicolor 图标（传 `/` 是因为脚本把 prefix 拼成 `$DESTDIR$prefix/share`）。
5. **改路径**：postInstall 把 desktop 的 `Exec=shotori...` 与 `TryExec=shotori` 改成 `$out/bin/shotori`。
6. **不用 wrapper**：保持 `bin/shotori` 为 ELF 本体。

## 风险 / 回滚

- 若 `autoPatchelfHook` 报缺 soname：按报错补进 `buildInputs`（DT_NEEDED）或 `runtimeDependencies`（dlopen）。
- 本机无 nix，未执行 `nix build`；需在 NixOS 上验证。
- 回滚：删 `pkgs/shotori-bin.nix`，去掉 flake.nix 的 overlay/package 行，README/update.sh 同步回退。
