# 实施：opensidian-bin

## 清单（已完成）

1. `pkgs/opensidian-bin.nix`（新增，照 openidea-bin.nix 起草；去掉 wayland 与
   libayatana-appindicator，debArch 用上游的 x86_64 / aarch64 命名）
2. `flake.nix`：`overlays.default` + `packages.x86_64-linux` + `packages.aarch64-linux`
   （含各处注释包名清单同步）
3. `README.md`：包表、结构说明、消费注释、按平台选资产清单、单独构建示例、
   aarch64 入口、代理变量表（OPENSIDIAN_PROXY）、nix-daemon 环境变量示例、
   override 示例、opensidian-bin 备注一节（含 glibc ≥ 2.43 门限）、更新版本说明
4. `update.sh`：`all_pkgs` / `pkg_repo`（jpzk/opensidian）/ `pkg_assets` 两个架构锚点
   / 头部注释同步
5. `.trellis/.gitignore`：忽略 init_developer 生成的本地 `workspace/` 目录

## 验证结果（本机实测）

| 检查 | 命令 | 结果 |
|------|------|------|
| shell 语法 | `bash -n update.sh` | 通过 |
| 空白/冲突标记 | `git diff --check` | 通过 |
| 占位残留 | `grep -rn "TODO\|FIXME"` 新改动 | 无 |
| x86_64 构建 | `https_proxy=http://127.0.0.1:7890 nix build .#opensidian-bin --no-link --print-out-paths` | 成功 → `/nix/store/32wnbc85…-opensidian-bin-1.0.1`（构建下载走代理，API 查询直连） |
| 产物结构 | `ls`/`find` | `bin/opensidian`（wrapGAppsHook3 包装器）+ `bin/.opensidian-wrapped`（50MB 真实 ELF）+ desktop / metainfo / hicolor 图标（48–512 png + svg）/ doc |
| 缺库检查 | `ldd bin/.opensidian-wrapped \| grep -c 'not found'` | 0 |
| RPATH | `readelf -d` | pango / gtk+3 / gdk-pixbuf / cairo / glib / dbus / webkitgtk-4.1 / libsoup / gcc-libgcc 全在 RUNPATH |
| desktop 改写 | `cat share/applications/…desktop` | `Exec=/nix/store/…/bin/opensidian`，Icon/StartupWMClass/Categories 原样 |
| GUI 冒烟 | 复用当前 niri Wayland 会话 `timeout 10 bin/opensidian` | 窗口创建（WindowState TILED/FOCUSED）、WebView 页面加载（`realm clean (page load started)`）、CSP 生效、SIGTERM 干净退出，无缺库/崩溃 |
| aarch64 求值 | `nix eval .#packages.aarch64-linux.opensidian-bin.{version,meta.platforms}` | `1.0.1` / 双平台（本机无 qemu binfmt，未全量构建；aarch64 FOD 哈希已用真实下载核对 = GitHub digest） |
| 版本检测 | `./update.sh opensidian-bin` | 「全部已是最新」（fetch_latest 解析 v1.0.1 与钉住的版本一致） |
| GC root 清理 | 仓库 `result*` 软链 | 无（构建用 `--no-link`） |

## 用户侧后续（可选）

```bash
# aarch64 真机 / binfmt 下全量构建
nix build .#packages.aarch64-linux.opensidian-bin
# 消费方（nixos-config）：加包名 + nix flake update nix-pkgs
```

## 回滚点

- 删 `pkgs/opensidian-bin.nix`，`git checkout` flake.nix / update.sh / README.md /
  .trellis/.gitignore 四个纯增量修改文件即可。
