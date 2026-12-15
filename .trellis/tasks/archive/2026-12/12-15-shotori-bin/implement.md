# 实施：shotori-bin

## 清单（已完成）

1. `pkgs/shotori-bin.nix`（新增）
2. `flake.nix`：overlay + `packages.x86_64-linux` + `packages.aarch64-linux`
3. `README.md`：包表、双架构说明、代理变量表、备注一节、构建示例
4. `update.sh`：`all_pkgs` / `pkg_repo` / `pkg_assets` 两个架构锚点

## 静态校验（本机无 nix）

| 检查 | 命令 | 结果 |
|------|------|------|
| 空白/冲突标记 | `git diff --check` | 通过 |
| shell 语法 | `bash -n update.sh` | 通过 |
| 占位残留 | `grep -rn "TODO\|FIXME"` | 无 |
| Nix 括号平衡 | 自写剥注释/字符串脚本 | `flake.nix`、`pkgs/shotori-bin.nix` 平衡 |
| 版本检测 | `./update.sh shotori-bin` | 输出「已是最新：0.20.1」 |
| 安装 staging | 解包后跑 `install-desktop.sh /` + desktop sed | 路径与图标正确 |
| Nix 求值 / 构建 | `nix build .#shotori-bin` | **未执行**（本机无 nix，由用户在 NixOS 上跑） |

## 用户侧验证

```bash
cd ~/code/nix-pkgs
nix build .#shotori-bin
bash -n update.sh
./update.sh shotori-bin   # 当前为 0.20.1 时应打印「已是最新」
git add . && git commit && git push
```
