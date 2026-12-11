# 实施计划：navop-bin（x86_64 + aarch64）

## 步骤

1. `pkgs/navop-bin.nix`：照 `design.md` 写包定义
   - `version = "0.28.0"`；`outputHash_x86_64 = "35a1c099…148e"`、`outputHash_aarch64 = "bdc9d372…b6ab"`
   - `isAarch64 = stdenv.hostPlatform.isAarch64`，`debArch` 选 `amd64`/`arm64`，FOD `name` 带 `.deb`
   - `unpackPhase`：`ar x $src` + `bsdtar -xf data.tar.*`
   - `nativeBuildInputs = [ binutils libarchive autoPatchelfHook makeWrapper ]`
   - `buildInputs = [ freetype libxcb libxkbcommon udev ]`
   - `dlopenLibs = [ libglvnd wayland vulkan-loader ]`（arm64 需要 `libvulkan.so.1`）
   - `postInstall`：desktop `Exec` 改写、图标按 PNG 尺寸重命名、`wrapProgram` 补 `LD_LIBRARY_PATH`
   - `dontStrip = true`；`meta.platforms = [ "x86_64-linux" "aarch64-linux" ]`
2. `flake.nix`：`overlays.default` 加 `navop-bin`；`packages.x86_64-linux` 加 `navop-bin`；
   新增 `packages.aarch64-linux = { navop-bin = ...; }`（其他两个包上游没有 aarch64 资产，不加）。
3. `update.sh`：`all_pkgs` 加 `navop-bin`；`pkg_url` 改成 `pkg_assets`（每行 `锚点|URL`，navop 两行：
   `outputHash_x86_64` / `outputHash_aarch64`）；`update_one` 改为遍历资产、逐个算 sha256 并按锚点替换。
4. `README.md`：包表加行、结构、单独构建（含 aarch64 说明）、下载代理变量 `NAVOP_PROXY`、更新命令、
   「navop-bin 备注」小节（单二进制、双架构、应用内更新不可用、可选组件、与 AUR 差异）。
5. 收尾：`task.py ensure-docs` → archive → 提交（提交走 trellis-commit）。

## 验证

本机（Arch x86_64，无 nix）能做的静态验证：

```bash
# 1. 两个架构的 deb 解包链路（与包内 unpackPhase 相同命令）
cd /tmp/navop-analysis && ar x navop_0.28.0_amd64.deb && bsdtar -xf data.tar.zst && ls usr/{bin,share}
cd /tmp/navop-analysis/arm64 && ar x navop_0.28.0_arm64.deb && bsdtar -xf data.tar.zst && file usr/bin/navop
# 2. 图标尺寸读取（两个架构都该得到 512 512）
od -An -tu4 --endian=big -j16 -N8 usr/share/icons/hicolor/512x515/apps/navop.png
# 3. sha256
sha256sum navop_0.28.0_amd64.deb   # → 35a1c099…148e
sha256sum navop_0.28.0_arm64.deb   # → bdc9d372…b6ab
# 4. update.sh 语法与分支（已是最新应打印「已是最新」）
bash -n update.sh && ./update.sh navop-bin
```

用户侧（NixOS）：

```bash
# x86_64 机器
nix build .#navop-bin
nix shell .#navop-bin -c navop --version
out=$(nix build .#navop-bin --no-link --print-out-paths)
grep '^Exec=' $out/share/applications/navop.desktop
file $out/share/icons/hicolor/512x512/apps/navop.png
# aarch64 机器（或 remote builder）
nix build .#packages.aarch64-linux.navop-bin
nix shell .#packages.aarch64-linux.navop-bin -c navop --version
```

## 风险文件与回滚点

- `flake.nix`、`update.sh`、`README.md` 是共享文件；`flake.nix` 只追加 `packages.aarch64-linux` 新块与两处一行。
- `update.sh` 的泛化要保证 `bennu-bin` / `winc-bin` 输出与现状一致（`./update.sh` 在已是最新时不改文件）。
- 回滚：`git revert` 本次提交（纯新增 + 接线）。

## 开工前确认

- [x] 用户批准本规划摘要（`prd.md` + `design.md` + 本文件）。
- [x] 不改动 `bennu-bin` / `winc-bin` 的既有行为。

## 质量检查（实现后实测，2026-12-11）

- [x] Nix 语法：`nixfmt --verify pkgs/navop-bin.nix flake.nix` → exit 0
- [x] Nix 格式：`nixfmt --check pkgs/navop-bin.nix flake.nix` → 通过（现有 `bennu-bin.nix` 未过，
      说明这项是加分项而非仓库门槛）
- [x] Shell 语法：`bash -n update.sh` → 通过
- [x] update.sh 资产锚点：3 个包的每个资产锚点都在对应包文件里命中（bennu 1/1、winc 1/1、navop 2/2）
- [x] update.sh 行为：`./update.sh navop-bin` → `navop-bin 已是最新：0.28.0`（不下载、不改文件）
- [x] deb 解包链路：`ar x` + `bsdtar -xf data.tar.zst` 对 amd64 / arm64 两个 deb 都成功
- [x] 图标修正：模拟 postInstall 后 `hicolor/512x515/` → `hicolor/512x512/`，128/256 目录不变
- [x] desktop 改写：`Exec=navop %U` → `Exec=<out>/bin/navop %U`
- [x] 资产 sha256：amd64 `35a1c099…148e`、arm64 `bdc9d372…b6ab`，与 GitHub release digest、
      AUR SRCINFO 三方一致
- [x] 空白检查：`git diff --check` 通过
- [x] 范围：只新增 `pkgs/navop-bin.nix` 并接线 `flake.nix` / `update.sh` / `README.md`；
      `bennu-bin` / `winc-bin` 的定义与哈希未动
- [x] 跨层 / 数据流：不适用（单仓库、无 spec 与知识库）
- [ ] `nix build .#navop-bin`（x86_64）与 `nix build .#packages.aarch64-linux.navop-bin`（aarch64）：
      本机无 nix，待用户在 NixOS 侧执行；aarch64 还需 aarch64 机器 / remote builder
