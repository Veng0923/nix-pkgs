# 新增 winc-bin 预编译 Nix 包

## Goal

把 [DEEIX-AI/Winc](https://github.com/DEEIX-AI/Winc)（Rust + 自研 CPUI 工具包的桌面代码编辑器）
封装成本仓库的 `winc-bin`，让消费方（`nixos-config`）挂上 overlay 后直接写 `winc-bin` 即可安装。
用户价值：nixpkgs 未收录该包，而它已在 Arch 官方仓库（`extra`）里，属于日常要用的编辑器，
按本仓库既有约定（`bennu-bin`）补一个预编译封装。

## 已确认事实（带证据）

| 事实 | 证据 |
|------|------|
| 上游 `DEEIX-AI/Winc`，最新 release `v0.2.719`（2026-12-07），GPL-3.0-or-later（CPUI 部分 Apache-2.0） | GitHub API `repos/DEEIX-AI/Winc`、release 列表、包内 `usr/share/licenses/winc/NOTICE` |
| Arch 官方 `extra` 里是同版本 `0.2.719`，由 felixonmars **从源码**构建 | `archlinux.org/packages/search/json/?name=winc`、`gitlab.archlinux.org/archlinux/packaging/packages/winc/-/raw/main/PKGBUILD` |
| nixpkgs **未收录**（Arch / Gentoo guru / Homebrew cask / scoop 有，nix 系没有） | `repology.org/api/v1/project/winc` |
| 上游每个 release 都发预编译 Arch 包：`winc-0.2.719-1-x86_64.pkg.tar.zst`（11.7 MB，解包 25.5 MB） | release 资产列表；本机已下载核对 |
| 该资产 sha256 = `3a7402d47b7e530dcf8e09f44b6232da5ae7b6370bcda0191cc74363c946b1e5` | `curl --proxy socks5h://127.0.0.1:7897 …` 后 `sha256sum`（直连 GitHub release 超时，与 bennu 同） |
| 包内容：`usr/bin/{winc,winc-pty}`、两个 `.desktop`、hicolor 图标（png+svg）、mime xml、kio servicemenus、nemo actions、LICENSE/NOTICE；**没有** `usr/lib/winc` | `tar --zstd -tf` 实测 |
| ELF 只 `NEEDED` glibc/libgcc_s/libm/libdl/libpthread/libutil | `readelf -d` 实测 |
| X11/xcb/xcursor/xi/xrandr/xkbcommon(-x11)/wayland/fontconfig 全是 dlopen（二进制里能查到 `libX11.so.6`、`libX11-xcb.so.1`、`libXcursor.so.1`、`libXi.so.6`、`libxkbcommon.so`、`libxkbcommon-x11.so`、`libwayland-client.so`、`libfontconfig.so`；`XRR*` 符号不存在，`libxrandr` 以 Arch 依赖表为准保留） | `strings` 实测 |
| `winc-server` 不在包里：**内嵌在 winc 二进制**，运行时按 digest 释放到 `$HOME/.winc-server/<digest>/winc-server` | 二进制内嵌脚本常量 `…$HOME/.winc-server/$digest…` 与 `Linux-x86_64:2760176:<sha256>` 清单；Arch release 包也确实没有 `usr/lib/winc` |
| 所有 `.desktop` / kio / nemo 动作的 `Exec` 都是裸 `winc`（依赖 PATH） | 包内文件实测 |
| 源码可构建（`Cargo.lock` 已提交、无 git 依赖、16 个 path crate），但需 rustc ≥1.89（toolchain 钉 1.99.1）、要跑 `xtask icons`、Arch 另打测试补丁 | `Cargo.toml` / `rust-toolchain.toml` / PKGBUILD |
| **本机（远程工作区）没有 nix**：无 `/nix/store`、无 `nix`/`nix-build` | `ls /nix/store`、`command -v nix` |
| 本机 GitHub release 直连超时，`socks5h://127.0.0.1:7897` 可通 | 两次 curl 对比 |

## Requirements

- **R1 包定义**：新增 `pkgs/winc-bin.nix`，从上游 release 资产 `winc-<version>-1-x86_64.pkg.tar.zst`
  安装出 `$out/bin/winc`、`$out/bin/winc-pty` 及 desktop/图标/mime/许可文件。
- **R2 下载**：沿用 `bennu-bin` 的固定输出派生（FOD）模式，sha256 写死；代理变量独立
  （`WINC_PROXY` > `proxy` 参数 > `https_proxy` > `all_proxy` > 默认 `socks5://127.0.0.1:7897`），
  只影响 winc 自己的那次下载。
- **R3 运行期库**：ELF 动态库经 `autoPatchelfHook` 解析；dlopen 的 X11/wayland/xkbcommon/fontconfig
  经 `wrapProgram --prefix LD_LIBRARY_PATH` 供给（理由与 bennu 相同：dlopen 不走 DT_NEEDED 解析）。
- **R4 桌面集成**：`.desktop`、kio servicemenus、nemo actions 里的裸 `winc` 改写成 `$out/bin/winc`
  绝对路径（`%F`/`%u`/`%P` 参数保留），避免依赖登录环境 PATH。
- **R5 接线**：`flake.nix` 的 `overlays.default` 与 `packages.x86_64-linux` 各加一行 `winc-bin`。
- **R6 版本维护**：`update.sh` 泛化为可同时更新 `bennu-bin` 与 `winc-bin`（保留原有 bennu 行为），
  仍可注入 `https_proxy`/socks 代理。
- **R7 文档**：README 的包表、结构、下载代理（`BENNU_PROXY`/`WINC_PROXY`）、更新章节同步更新，
  并说明 winc 的两个特殊点：内置 `winc-server` 释放到 `$HOME/.winc-server`、升级走 `update.sh`
  而不是应用内更新。
- **R8 Trellis 收尾**：`.trellis/` 下的本地文件（`.developer`、`config.yaml` 等）不入库；
  任务三件套随提交归档。

## Acceptance Criteria

- [ ] `nix build .#winc-bin` 在你自己的 NixOS 机器上成功（本机无 nix，只能在那边验证）。
- [ ] `nix shell .#winc-bin -c winc --version` 能起来（无 `error while loading shared libraries`）。
- [ ] 图形会话里从应用菜单启动 Winc：出窗口、能开文件、终端面板可用（`winc-pty` 正常 spawn）。
- [ ] 包内 `$out/share/applications/winc.desktop` 的 `Exec` 指向 `/nix/store/.../bin/winc`。
- [ ] `./update.sh` 在已是最新时两个包都打印「已是最新」；`./update.sh winc-bin` 只处理 winc-bin。
- [ ] 仓库干净：`git status` 只剩本次新增/修改的文件，`.trellis/config.yaml`、`.developer` 不出现。

## 不在范围

- 不做源码构建路线（`buildRustPackage` / `cargoHash`）——本次由用户在两条路线中选择预编译；
  本机无 nix，`cargoHash` 无法计算，源码路线留作后续任务。
- 不做 aarch64（本仓库既有约定只出 `x86_64-linux`；上游虽有 aarch64 资产，但无机器验证）。
- 不改 `nixos-config` 的包列表（那是主机配置，README 已声明「接线在 nixos-config 里」）。
- 不打包 Arch 的 optdepends（`git`/`openssh`/`polkit`/`xdg-desktop-portal`/`xdg-utils`）与 `ttf-font`，
  这些交给系统 profile 提供；只在 README 注明。

## Key Decisions

- **路线：预编译 `winc-bin`**（用户选择）。理由：本机无 nix，源码路线的 `cargoHash` 算不出来、
  也无法 `nix build` 验证；且仓库已有 `bennu-bin` 先例。
- **包名 `winc-bin`**：遵循 `bennu-bin` 的命名（预编译发行包后缀 `-bin`），不占用未来的源码包名 `winc`。
- **复用代理 FOD 而不是 `fetchurl`**：与 bennu 保持一致，代理变量按包隔离。
- **x86_64 单架构**：与现有仓库一致。

## Risks / 待验证

- 本机无法求值 Nix 表达式，`.nix` 语法与属性名（`libxcursor`/`libxi`/`libxrandr`/`libxkbcommon` 等
  顶层 attr）只能人工核对 + 用户在 NixOS 上首次构建确认。
- nixpkgs 的 `libxkbcommon` 需自带 `libxkbcommon-x11.so`（Arch 拆成两个包，nixpkgs 通常合一）；
  首次构建后用 `ls $(nix-build -A libxkbcommon)/lib | grep x11` 复核，缺了再补 override。
- 应用内「检查更新」在 Nix 下无法自装（store 只读），属预期行为，README 注明。

## Spec 依据

- **知识库：无**。探测路径：`get_context.py --mode packages` 输出 `Status: disabled — 未配置 knowledge: 段`
  与 `Single-repo project (no packages configured)`；`git config -f .gitmodules --get-regexp path` 为空；
  `ls starnet_knowledge` 不存在。
- **`.trellis/spec/`：不存在**（本仓库本次才首次接入 Trellis，`ensure-project` 只生成 `tasks/` 与 `config.yaml`）。
- 因此本次「契约」来源依次为：仓库 README（包集合约定）→ `pkgs/bennu-bin.nix`（唯一先例，
  代理 FOD + autoPatchelf + wrapper 完整范式）→ 上游 release 资产与 Arch PKGBUILD（源地址/依赖/安装布局）。
- 产品事实以实测为准：所有 hash、库清单、包内文件均在本机实际下载/解包/`readelf`/`strings` 得到。
