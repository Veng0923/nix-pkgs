# 实施计划：winc-bin

## 前置事实（已完成，无需重做）

- 上游资产已下载核对：`winc-0.2.719-1-x86_64.pkg.tar.zst`，
  sha256 `3a7402d47b7e530dcf8e09f44b6232da5ae7b6370bcda0191cc74363c946b1e5`。
- ELF 依赖、dlopen 库清单、desktop `Exec` 形态、`winc-server` 内嵌机制均已实测（见 `prd.md` / `design.md`）。

## 执行清单

1. **`.trellis/.gitignore`**（本地文件不入库）
   - 照 `nixos-config/.trellis/.gitignore` 建一份：`.developer`、`.current-task`、`.runtime/`、
     `.ralph-state.json`、`.agents/`、`.agent-log`、`.session-id`、`.plan-log`、`*.tmp`、
     `.backup-*`、`*.new`、`**/__pycache__/`、`**/*.pyc`，**另加 `config.yaml`**（技能约定：本地配置不提交）。

2. **`pkgs/winc-bin.nix`**
   - 参数：`lib stdenv stdenvNoCC curl cacert autoPatchelfHook makeWrapper fontconfig libx11 libxcb
     libxcursor libxi libxrandr libxkbcommon wayland`，外加 `proxy ? "socks5://127.0.0.1:7897"`。
   - `version = "0.2.719"`；`url` 按 design 的模板拼；`src` = `stdenvNoCC.mkDerivation`（FOD，
     `outputHashMode = "flat"`、`outputHashAlgo = "sha256"`、上面的 sha256、
     `impureEnvVars = [ "WINC_PROXY" "proxy" "https_proxy" "all_proxy" "no_proxy" ]`，
     `buildCommand` 按 `WINC_PROXY > proxy > https_proxy > all_proxy > 默认` 选代理后 `curl --fail -L --retry 3`）。
   - 外层：`sourceRoot = "."`、`nativeBuildInputs = [ autoPatchelfHook makeWrapper ]`、
     `buildInputs = [ stdenv.cc.cc.lib ]`、`dontStrip = true`、
     `installPhase`（`cp -a usr/. $out/`）、`postInstall`（sed 改写 Exec + 对 `winc`/`winc-pty` 做
     `wrapProgram --prefix LD_LIBRARY_PATH`）、`meta`（description/homepage/license
     `[ gpl3Plus asl20 mit ]`/`sourceProvenance = [ binaryNativeCode ]`/`platforms = [ "x86_64-linux" ]`/
     `mainProgram = "winc"`）。
   - 文件头注释写清：为什么不用 fetchurl（代理隔离）、为什么 wrapper（dlopen）、为什么 `sourceRoot = "."`。

3. **`flake.nix`**
   - `overlays.default` 加 `winc-bin = final.callPackage ./pkgs/winc-bin.nix { };`
   - `packages.x86_64-linux` 加 `winc-bin = (…extend self.overlays.default).winc-bin;`

4. **`update.sh` 泛化**
   - 加 `pkg_repo()` / `pkg_url()` 两个 `case`；加 `update_one()`；`main` 支持 `./update.sh [包名...]`（缺省两个包）。
   - bennu 的版本查询、URL、下载、sed 行为与输出文案保持不变；winc 复用同一套逻辑。

5. **`README.md`**
   - 包表加 `winc-bin` 行（说明「Winc 代码编辑器的预编译发行包，照上游 Arch 包转写」）。
   - 结构段更新 `update.sh` 描述；「单独构建」加 `nix build .#winc-bin`。
   - 「下载代理」段改为通用表述：`BENNU_PROXY` / `WINC_PROXY` 两组变量、优先级、`-bin.override { proxy = …; }`。
   - 「更新版本」段改为 `./update.sh`（全部）/ `./update.sh winc-bin`（单个）。
   - 新增一小节「winc 相关注意」：内置 `winc-server` 释放到 `$HOME/.winc-server`；应用内更新在 Nix 下不可用，
     升级走 `update.sh`；可选组件（git/openssh/polkit/xdg-desktop-portal/xdg-utils、字体）由系统提供。

6. **收尾**
   - `python3 "$TR/task.py" ensure-docs` → `python3 "$TR/task.py" archive 12-10-winc-bin`
     → `python3 "$TR/task.py" verify-archive 12-10-winc-bin`。
   - 提交前按 `trellis-commit`：分类脏文件、给出一次性提交计划等用户确认。

## 验证

本机（远程工作区）**没有 nix**，只能做静态核对；运行时验证落到用户的 NixOS 机器：

```bash
# 本机可做（无 nix，只能静态核对）
bash -n update.sh                      # 脚本语法
sha256sum /tmp/wincinspect/winc-arch.pkg.tar.zst   # 与 .nix 内 outputHash 对照
git diff --stat && git diff -- flake.nix update.sh # 确认 bennu 行为未被改坏

# 需在 NixOS 上执行（首个验收项）
nix build .#winc-bin -L
nix shell .#winc-bin -c winc --version
ls $(nix-build -A libxkbcommon)/lib | grep x11          # 确认 libxkbcommon-x11.so
nix eval .#winc-bin.meta.mainProgram
```

图形验收：应用菜单启动 → 出窗口、开文件、终端面板（`winc-pty`）、`$HOME/.winc-server/` 出现 digest 目录。

## 风险点 / 回滚

- `flake.nix` 与 `update.sh` 是唯一被改动的既有文件：`git diff` 逐行核对 bennu 行为未被改坏。
- 若 `nix build` 报属性名不存在（如 `libxrandr`），改成 `xorg.libXrandr` 或删除该项（该库无 `XRR*` 引用）。
- 若 `winc` 启动报找不到 `libxkbcommon-x11.so.0`，把 `libxkbcommon` 换成带 x11 的变体再验证。
- 回滚：本次全为新增 + 小改，`git revert <sha>` 即可；`update.sh` 恢复为单包版本不影响已提交的包定义。

## 质量检查（2026-12-10）

本机（远程工作区）无 nix，**做不到** `nix build` / `nix eval`；能做的静态检查全部执行：

| 检查项 | 命令 | 结果 |
|--------|------|------|
| Shell 语法 | `bash -n update.sh` | 通过 |
| Nix 解析 + 格式 | `nixfmt --check pkgs/winc-bin.nix flake.nix`（nixfmt 1.5.0 静态二进制） | 两个文件均通过（既解析合法又已是 nixfmt 格式） |
| 空白/补丁卫生 | `git diff --check` | 干净 |
| 资产 hash 自洽 | `.nix` 里的 `outputHash` vs `sha256sum` 实测资产 | 一致：`3a7402d4…b1e5` |
| 源地址自洽 | 比对 `.nix` 内 URL 与实际下载成功的 URL | 一致：`.../v0.2.719/winc-0.2.719-1-x86_64.pkg.tar.zst` |
| update.sh 幂等 | `./update.sh`（两包均在上游最新） | 输出两行「已是最新」，工作区无改动 |
| update.sh 单包 | `./update.sh winc-bin` | 只处理 winc-bin，退出码 0 |
| update.sh 参数校验 | `./update.sh foo` | `未知包：foo（可用：bennu-bin winc-bin）`，退出码 2 |
| sed 改写命中面 | 在 `cp` 出的副本上跑两条 `sed` 后 `diff` 原文 | 只改到 `version` 与 `outputHash` 两行 |
| nixpkgs 属性存在性 | 探测 `nixos-26.11` 的 by-name 路径 + 抓 `all-packages.nix` | `libx11`/`libxcb`/`libxcursor`/`libxi`/`libxrandr`/`wayland`/`zstd` 的 `package.nix` 均 200；`fontconfig` 在 `development/libraries`；`all-packages.nix` 有 `libxkbcommon = libxkbcommon_8` |
| `libxkbcommon-x11` 是否同包提供 | 读 `libxkbcommon_8/package.nix` | `pkgConfigModules` 含 `"xkbcommon-x11"`，buildInputs 有 `libxcb` → 同一包提供该 `.so` |
| 归档三件套 | `task.py verify-archive 12-10-winc-bin` | 通过 |

**未覆盖**（只能由用户在 NixOS 上做）：`nix build .#winc-bin` 的求值与构建、GUI 启动、`winc-pty`
终端面板、`libxkbcommon-x11.so` 运行时存在性——均已写进 `prd.md` 的验收标准。

**spec 同步**：本仓库未配置知识库、也没有 `.trellis/spec/`（探测结论见 `prd.md` 的「Spec 依据」），
本轮无 spec 需要沉淀，不产生知识库提交。

