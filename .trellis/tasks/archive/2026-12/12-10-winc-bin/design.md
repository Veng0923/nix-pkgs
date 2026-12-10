# 技术设计：winc-bin

## 架构与边界

本仓库只做「包定义」，不做主机接线。`winc-bin` 与既有 `bennu-bin` 的结构完全同构：

```
flake.nix            overlays.default + packages.x86_64-linux 各加一行
pkgs/winc-bin.nix    上游 release 的 Arch 包 → $out
update.sh            bennu-bin / winc-bin 的 version + outputHash 升级
README.md            包表 / 代理变量 / 更新方式 / winc 特有注意事项
```

三层职责划分：

1. **固定输出派生（FOD）**：只负责「把 GitHub release 资产下载成 store 里那个 `.pkg.tar.zst`」，
   代理变量按包隔离（`WINC_PROXY` 系列），别的包看不到。
2. **外层 stdenv 派生**：解包 → 铺 `usr/.` 到 `$out` → `autoPatchelfHook` 修 ELF →
   `postInstall` 改写 desktop 的 `Exec` 并给可执行文件套 `LD_LIBRARY_PATH` wrapper。
3. **消费方**：`nixos-config` 挂 overlay 后写 `winc-bin`，包名即 flake 输出名。

## 数据流 / 契约

| 环节 | 契约 |
|------|------|
| 源 | `https://github.com/DEEIX-AI/Winc/releases/download/v<version>/winc-<version>-1-x86_64.pkg.tar.zst`，sha256 写死 |
| FOD 名字 | `name = "winc-<version>-1-x86_64.pkg.tar.zst"`——store 路径必须保留 `.tar.zst` 后缀，否则 `unpackPhase` 认不出压缩格式（bennu 踩过：`do not know how to unpack source archive`） |
| 解包布局 | 包内没有单一顶层目录（`usr/` + 隐藏的 `.PKGINFO` 等），所以 `sourceRoot = "."` |
| 输出 | `$out/bin/{winc,winc-pty}`、`$out/share/{applications,icons,mime,kio,nemo,licenses}` |
| 安装切片 | `mkdir -p $out && cp -a usr/. $out/` |
| 版本维护 | `update.sh` 只改 `version` 与 `outputHash` 两行，hash 由脚本自己下载资产后算（`sha256sum` == flat FOD 的 `outputHash`） |

## 关键实现细节

### dlopen 库（必须 LD_LIBRARY_PATH）

`readelf -d` 只看到 glibc/libgcc/libm/libdl/libpthread/libutil；X11 那批是运行时 dlopen，
`autoPatchelfHook` 只按 `DT_NEEDED` 写 RPATH，因此和 bennu 一样走 wrapper：

```
buildInputs     = [ stdenv.cc.cc.lib ];            # libgcc_s.so.1
dlopenLibs      = [ fontconfig libx11 libxcb libxcursor libxi libxrandr
                    libxkbcommon wayland ];        # 二进制里实际出现的 dlopen 名字
postInstall     = wrapProgram <exe> --prefix LD_LIBRARY_PATH : $(makeLibraryPath dlopenLibs)
```

依据（实测 `strings`）：`libX11.so.6`、`libX11-xcb.so.1`、`libXcursor.so.1`、`libXi.so.6`、
`libxkbcommon.so`、`libxkbcommon-x11.so`、`libwayland-client.so`、`libfontconfig.so`。
`libxrandr` 在二进制里查不到 `XRR*` 符号，但 Arch 依赖表列了它，保持对齐一并放进 wrapper（无害）。

> `libxkbcommon-x11.so` 在 nixpkgs 里由 `libxkbcommon` 一并提供（Arch 拆两个包）；
> 首次构建后复核：`ls $(nix-build -A libxkbcommon)/lib | grep x11`。

### desktop / 文件管理器动作的 Exec

包内所有入口都是裸 `winc`（`winc.desktop` 的 `Exec=winc %F` 与 `[Desktop Action new-window]`、
`winc-url-handler.desktop` 的 `%u`、kio servicemenus、nemo actions）。统一改写为 store 绝对路径：

```
sed -i "s|^Exec=winc|Exec=$out/bin/winc|"  # %F / %u / %P 参数原样保留
```

`share/mime/packages/winc.xml` 只声明 `application/x-winc-project` 类型，无 `Exec`，不动。

### winc-server 不进包

`winc` 二进制内嵌 `winc-server`（清单里带 `Linux-x86_64:2760176:<sha256>`），运行时由内嵌脚本
释放到 `$HOME/.winc-server/<digest>/winc-server` 并 `exec`。所以：包内不需要 `lib/winc/winc-server`，
但**首次启动需要写 `$HOME`**（Nix store 只读不影响，因为写在 HOME）。

### 不改的部分

- 不做 `strip`（`dontStrip = true`）：上游已 strip，再 strip 会报错。
- 不加 optdepends：`git`/`openssh`/`polkit`/`xdg-desktop-portal`/`xdg-utils`/字体交给系统 profile；
  README 注明即可（用户主机若缺 git，Git 面板会不可用，属预期）。

## update.sh 泛化

保持「一个入口、按包名分派」：

```
./update.sh                 # 两个包都查（缺省）
./update.sh winc-bin        # 只更新 winc-bin（bennu 同理）
https_proxy=socks5://127.0.0.1:7897 ./update.sh   # 直连 GitHub 不通时
```

实现方式：`pkg_repo()` / `pkg_url()` 两个 `case` 分派 + `update_one()` 复用原有逻辑
（查 `/releases/latest` → 比 version → 下载算 sha256 → sed 两行）。bennu 的 URL 模板、行为与输出逐字保持。

## 兼容性与风险

| 风险 | 处理 |
|------|------|
| 本机无 nix，`.nix` 无法求值 | 人工核对属性名与语法；把 `nix build .#winc-bin` 列为首个验收项，由用户在 NixOS 上执行 |
| `libxkbcommon` 是否带 `-x11.so` | 构建后 `ls` 复核；缺则 `libxkbcommon.override` |
| 上游二进制依赖 glibc≥2.28 | NixOS 26.11 的 glibc 满足，无需处理 |
| 应用内「检查更新」不能自装（store 只读） | README 注明升级走 `update.sh` + `nix flake update nix-pkgs` |
| Arch 包由上游 makepkg 产出，布局可能随上游调整 | `installPhase` 依赖 `usr/` 前缀；若上游改布局，构建会在 `cp` 处显式失败而不是静默出错 |

## 回滚

只新增文件 + 两处小改（`flake.nix` 两行、`update.sh` 重构、README 若干段）。回滚 = `git revert`；
`update.sh` 重构若出问题，可先只留 `winc-bin` 分支，bennu 的 URL/资产模板保持原样即可复原。
