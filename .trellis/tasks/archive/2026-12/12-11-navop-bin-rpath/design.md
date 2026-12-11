# 设计：navop-bin 改用 RPATH

## 变更点

`pkgs/navop-bin.nix`：

- 参数去掉 `makeWrapper`。
- `nativeBuildInputs = [ autoPatchelfHook binutils libarchive ]`。
- 新增 `runtimeDependencies = [ libglvnd wayland ] ++ lib.optionals isAarch64 [ vulkan-loader ];`
  （`autoPatchelfHook` 会把这些库的 lib 目录写进被 patch ELF 的 RPATH）。
- `postInstall` 删除 `wrapProgram`，保留 desktop `Exec` 改写与图标修正。

## 为什么能同时修两个问题

- `current_exe()`：`bin/navop` 不再是 wrapper 脚本，而是被 patchelf 过的 ELF，
  navop 自写 desktop 时 `Exec` = `$out/bin/navop`，与包内 desktop 一致。
- dlopen：`libEGL` / `libwayland-client` / `libwayland-egl`（arm64 含 `libvulkan`）的路径
  在 RPATH 里，任何启动方式都能解析，不需要 wrapper 注入 `LD_LIBRARY_PATH`。

## 与旧方案的差异（取舍）

| 项 | wrapper（旧） | RPATH（新） |
|---|---|---|
| `current_exe()` | `.navop-wrapped` | `bin/navop` |
| dlopen 库来源 | `LD_LIBRARY_PATH`（wrapper 注入，前置） | 二进制 RPATH |
| 菜单/命令行/子进程启动 | 都走 wrapper 时才有库路径 | 都走 RPATH，一致 |
| 启动入口 | 脚本 → bash → exec | 直接 ELF |
| x86_64 额外依赖 | `vulkan-loader`（dlopenLibs 统一放） | 无（按平台条件） |
| 隐藏风险 | 绕过 wrapper 时缺库 | 若 patchelf 写的是 RUNPATH 且会话 `LD_LIBRARY_PATH` 有同名库（如 `/run/opengl-driver/lib` 的 libEGL），可能命中系统库——通常与 GPU 驱动更匹配，可接受 |

## 验证

- 本机（Arch、无 nix）：`nixfmt --verify/--check` 语法与格式；确认 `runtimeDependencies` 是
  nixpkgs `autoPatchelfHook` 的标准属性（官方文档语义：为 dlopen 库写 RPATH）。
- NixOS 侧：`nix build .#navop-bin` → `file $out/bin/navop` 应为 ELF；`grep '^Exec='` 指向
  `bin/navop`；运行一次后检查 `~/.local/share/applications/navop.desktop` 的 Exec 一致。
