# navop-bin: 用 RPATH 替代 wrapper，修正自动生成的 desktop Exec

## Goal

navop 运行时会把 `~/.local/share/applications/navop.desktop` 写成自己 `current_exe()` 的路径。
现在 `bin/navop` 是 `wrapProgram` 生成的 shell wrapper，它 `exec` 到 `bin/.navop-wrapped`，
因此 navop 自动生成的 desktop 里 `Exec` 指向 `.navop-wrapped`——一个绕过 wrapper 的裸 ELF，
从菜单启动时拿不到 dlopen 库的 `LD_LIBRARY_PATH`。本任务改为用 RPATH 提供 dlopen 库，
让 `bin/navop` 本身就是 ELF，从而 `current_exe()` 与包内 desktop 的 `Exec` 一致。

## 已确认事实（带证据）

| 事实 | 证据 |
|------|------|
| navop 运行时会写用户级 desktop 并刷新数据库 | 二进制 strings 命中 `association refresh command is unavailable`、`resolve user data directory`、`update-mime-database`、`applications`、`update-desktop-database`、`com.navop.desktop` / `com.navop.desktop.dev` |
| 用户实测运行后自动生成的文件 | 用户截图：`~/.local/share/applications/navop.desktop` 普通文件（499 B），`Exec="…/bin/.navop-wrapped" %U`；同一 store 内包产物 `Exec=…/bin/navop %U` |
| `.navop-wrapped` 是 `wrapProgram` 的中间产物 | `makeWrapper` 把 `$out/bin/navop` 重命名为 `.navop-wrapped` 再生成 wrapper 脚本；`exec` 后进程的 `/proc/self/exe` 是 ELF 本体 |
| 当前 dlopen 库：x86_64 为 `libEGL`/`libwayland-client`/`libwayland-egl`，arm64 另加 `libvulkan` | 两个架构二进制 `grep -aoE 'lib…\.so[0-9.]*'` 实测 |
| 方案可用性 | nixpkgs 的 `autoPatchelfHook` 支持 `runtimeDependencies`：把这些包的 lib 路径写入被 patch 二进制的 RPATH（专为 dlopen 设计） |

## Requirements

- **R1**：移除 `makeWrapper` 与 `wrapProgram`，`$out/bin/navop` 保持为 ELF 本体。
- **R2**：用 `runtimeDependencies` 把 dlopen 库写进 RPATH：`libglvnd`、`wayland`，
  arm64 另加 `vulkan-loader`（x86_64 二进制不引用 libvulkan，不引入该依赖）。
- **R3**：`NEEDED` 的 `freetype`/`libxcb`/`libxkbcommon`/`udev` 仍由 `buildInputs` + `autoPatchelfHook`
  自动处理；desktop 的 `Exec` 改写与图标目录修正保持不变。
- **R4**：README 的 navop-bin 备注补充「运行时会写用户级 desktop（Exec 跟随当前运行路径），
  升级后运行一次刷新，不要手动编辑」。

## Acceptance Criteria

- [ ] `nix build .#navop-bin` 成功；`$out/bin/navop` 是 ELF（`file` 输出 executable，不是 script）。
- [ ] `grep '^Exec=' $out/share/applications/navop.desktop` → `…/bin/navop %U`。
- [ ] 运行 navop 后自动生成的 `~/.local/share/applications/navop.desktop` 的 Exec 也是 `…/bin/navop`。
- [ ] 从菜单启动 navop 正常出窗口（Wayland 与 X11 各试一次）。
- [ ] x86_64 构建的 closure 不包含 `vulkan-loader`（只有 aarch64 需要）。

## 不在范围

- 不改 navop 应用本身的 desktop 写入行为（无法从包层面禁用）。
- 不改 desktop 的 MimeType / deep-link 处理逻辑。
