# 设计：navop-bin（x86_64 + aarch64）

## 包边界

跟随 `bennu-bin` / `winc-bin` 的单文件结构，不新建抽象层：

| 文件 | 改动 |
|------|------|
| `pkgs/navop-bin.nix` | 新增：按宿主平台选 deb 的 FOD + 解包 + autoPatchelf + wrapper |
| `flake.nix` | `overlays.default` 加 `navop-bin`；`packages.x86_64-linux` 与新增的 `packages.aarch64-linux` 各导出 |
| `update.sh` | 资产从「每包一个 URL/哈希」泛化为「每包一组资产」，navop 两个架构各一条 |
| `README.md` | 包表、结构、单独构建、下载代理、更新章节、navop 备注（含双架构） |

## 平台选择

包定义里用 `stdenv.hostPlatform` 选资产，overlay 在两种宿主上都能直接 `callPackage`：

```nix
version = "0.28.0";
isAarch64 = stdenv.hostPlatform.isAarch64;
debArch = if isAarch64 then "arm64" else "amd64";
url = "https://github.com/feigeCode/navop/releases/download/v${version}/navop_${version}_${debArch}.deb";
```

两个 sha256 写成**固定行**，让 `update.sh` 能用稳定锚点替换：

```nix
# 上游每个 release 发两个架构的 .deb；这两行由 update.sh 一起换
outputHash_x86_64 = "35a1c099a6c78725353ad0b4a1bec6090c89b336e41a8d937b980b735923148e";
outputHash_aarch64 = "bdc9d372a58c470b4bc4e8abee6b6d3130a4fd89bad7c6444c03029a0a7b1b6a";
```

`src` 是 `stdenvNoCC.mkDerivation`，`outputHash = if isAarch64 then outputHash_aarch64 else outputHash_x86_64`，
`name = "navop-${version}-${debArch}.deb"`（store 名带 `.deb` 后缀，与上游资产名对齐）。
`meta.platforms = [ "x86_64-linux" "aarch64-linux" ]`。

x86_64 主机上 `nix build .#packages.aarch64-linux.navop-bin` 属于交叉构建，需要 aarch64 真机 /
remote builder / binfmt；这在 Nix 侧是环境问题，包定义本身不设限。本机（Arch x86_64、无 nix）只能验证
x86_64 资产结构 + aarch64 deb 的静态结构（已做）。

## 下载（固定输出派生）

与现有两个包同构：手写 `buildCommand`，`outputHashMode = "flat"`，`$out` 就是 `.deb` 本体。

- `impureEnvVars = [ "NAVOP_PROXY" "proxy" "https_proxy" "all_proxy" "no_proxy" ]`，`proxy ? ""`。
- 优先级与 bennu/winc 一致：`NAVOP_PROXY > proxy > https_proxy > all_proxy > 包参数默认值（空 = 直连）`。
- 沙箱内无 `/etc/ssl`，显式 `SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt"`。

## 解包（deb → usr/ 树）

deb 是 ar 归档（`debian-binary`、`control.tar.zst`、`data.tar.zst`），stdenv 默认 `unpackPhase` 不认 `.deb`。
不引入 `dpkg`，两步：

```nix
unpackPhase = ''
  runHook preUnpack
  ${binutils}/bin/ar x "$src"
  ${libarchive}/bin/bsdtar -xf data.tar.*
  runHook postUnpack
'';
```

`ar` 由 `binutils`、`bsdtar` 由 `libarchive` 提供（都进 `nativeBuildInputs`），`bsdtar` 自己识别 zstd。
`ar x` 留下的 `control.tar.zst` / `debian-binary` 不参与安装。自定义 `unpackPhase` 不再 `cd $sourceRoot`，
安装阶段显式 `cd "$NIX_BUILD_TOP"`。

## 安装布局与运行期库

`cp -a usr/. $out/` 保留 `bin` / `share` 两个子树（没有 `usr/lib`，单一自包含二进制）。

| 类别 | 库 | 机制 | 输入 |
|------|----|------|------|
| `DT_NEEDED` | `libfreetype.so.6`、`libxcb.so.1`、`libxkbcommon.so.0`、`libxkbcommon-x11.so.0`、`libudev.so.1`（arm64 另有 `ld-linux-aarch64.so.1`） | `autoPatchelfHook` 写 RPATH | `freetype`、`libxcb`、`libxkbcommon`、`udev` |
| dlopen | `libEGL.so.1/.so`、`libwayland-client.so.0`、`libwayland-egl.so.1`；**arm64 另有 `libvulkan.so.1`** | `wrapProgram --prefix LD_LIBRARY_PATH` | `libglvnd`、`wayland`、`vulkan-loader` |

- `libxkbcommon` 在 nixpkgs 里是 `libxkbcommon_8`（1.13.2），上游 meson 默认 `enable-x11=true`，
  出 `libxkbcommon-x11.so.0`；与 `winc-bin` 已在用的同一个属性一致。
- `libudev.so.1` 由 nixpkgs 的 `udev`（`systemdLibs`，`buildLibsOnly = true`）提供。
- `vulkan-loader` 无条件放进 `dlopenLibs`：arm64 二进制实测要 dlopen `libvulkan.so.1`（wgpu 走 Vulkan 后端），
  x86_64 没有该引用，多一条 `LD_LIBRARY_PATH` 无副作用。
- **不加** `libappindicator` / `libayatana-appindicator`（AUR depends 里有）：两个架构的二进制全量提取 `.so`
  名都找不到它们，托盘走 `ksni`（纯 Rust D-Bus StatusNotifierItem）。
- `libclntsh.so*` 是 Oracle 支持的用户侧可选依赖，不做进包（对应 Arch optdepends）。
- 图形驱动（mesa / Vulkan ICD）由系统 `hardware.graphics` 提供，不做进包。

## 桌面集成

1. `.desktop`：`Exec=navop %U` → `Exec=$out/bin/navop %U`（`sed` 精确匹配行首 `Exec=navop`，`%U` 保留）。
2. 图标：两个 deb 的 `hicolor/512x515/` 目录名都是上游笔误，PNG 实际 512×512。安装后用 `od` 读 PNG 头
   （`-j16 -N8`，大端 u32 宽×高），按实际宽高把图标 `mv` 到 `hicolor/<WxH>/apps/`，再删空目录。
   与 AUR `_install_icons` 等价，但只针对已解出的图标，不做 png/svg 混排扫描。
3. `mime` 数据库、scheme handler 由桌面环境索引，不额外处理。

## 与 AUR navop-bin 的差异

| 项 | AUR | 本仓库 |
|----|-----|--------|
| 架构 | `arch=('aarch64' 'x86_64')`，两份 deb | 同样两架构：包内按 `hostPlatform` 选，flake 两个 packages 入口 |
| 依赖 | `libxkbcommon-x11`、`libxcb`、`systemd-libs`、`libappindicator`、`libayatana-appindicator` | 前三项对应 `libxkbcommon` / `libxcb` / `udev`；后两项不加（无引用）；dlopen 侧另补 `libglvnd`/`wayland`/`vulkan-loader` |
| 下载 | makepkg source | FOD + 独立代理变量，两架构 hash 分开 |
| 更新 | `pkgver` + `sha256sums`（两行） | `update.sh` 按资产列表重算两行 |

## update.sh 的泛化

每个包由「一组资产」描述，每项 = `哈希行锚点|URL`：

```bash
pkg_assets() {
  case "$1" in
    bennu-bin)  printf '    outputHash|https://github.com/nsjsv/Bennu/releases/download/%s/bennu-%s-x86_64.tar.xz\n' "$3" "$2" ;;
    winc-bin)   printf '    outputHash|https://github.com/DEEIX-AI/Winc/releases/download/%s/winc-%s-1-x86_64.pkg.tar.zst\n' "$3" "$2" ;;
    navop-bin)
      printf '  outputHash_x86_64|https://github.com/feigeCode/navop/releases/download/v%s/navop_%s_amd64.deb\n' "$2" "$2"
      printf '  outputHash_aarch64|https://github.com/feigeCode/navop/releases/download/v%s/navop_%s_arm64.deb\n' "$2" "$2"
      ;;
  esac
}
```

`update_one` 只改一处逻辑：版本不同后，遍历 `pkg_assets`，逐个「下载 → 算 sha256 → 用锚点 sed 替换该行」。
bennu/winc 的锚点仍是 `    outputHash`（4 空格，在 `src` 块里），navop 的两个锚点是 `  outputHash_x86_64` /
`  outputHash_aarch64`（2 空格，在 `let` 里）——按各自文件的实际缩进写，行为与现状一致。

## 风险与取舍

- **无法本地 build**：远程工作区是 Arch、无 nix。可静态验证的点（两个 deb 的解包、图标尺寸、ELF 依赖、
  sha256、URL）已全部实测；`nix build` 由用户在 NixOS 侧执行，aarch64 还需 aarch64 机器/remote builder。
- **`libxkbcommon_8` 的 X11 支持**是推断（上游 meson 默认 + nixpkgs 该包 buildInputs 带 libx11/libxcb）。
  若不成立，`autoPatchelfHook` 会以「找不到 libxkbcommon-x11.so.0」在构建期直接报错，不会静默产坏包。
- **arm64 的 `ld-linux-aarch64.so.1` 在 NEEDED 里**：由 stdenv 的 glibc 解析，autoPatchelfHook 会重设
  interpreter 并把 glibc 的 lib 纳入搜索；若被判定为缺失，可在包内显式
  `autoPatchelfIgnoreMissingDeps = [ "ld-linux-aarch64.so.1" ]`（预期不需要）。
- **体积**：x86_64 186 MB / aarch64 209 MB 单二进制，store 占用与 bennu/winc 不同量级；这是上游发布形态。
- **回滚**：纯新增文件（除 flake/update.sh/README 的接线），`git revert` 即恢复。
