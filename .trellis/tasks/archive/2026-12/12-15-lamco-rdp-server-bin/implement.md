# 实施：lamco-rdp-server-bin

## 清单（已完成）

1. `pkgs/lamco-rdp-server-bin.nix`（新增）
2. `flake.nix`：overlay + `packages.x86_64-linux` + `packages.aarch64-linux`
3. `README.md`：包表、双架构说明、代理变量表、备注一节、构建示例
4. `update.sh`：`all_pkgs` / `pkg_repo` / `pkg_assets` 两个架构锚点

## 静态校验（本机无 nix）

| 检查 | 命令 | 结果 |
|------|------|------|
| 空白/冲突标记 | `git diff --check` | 通过 |
| shell 语法 | `bash -n update.sh` | 通过 |
| 占位残留 | `grep -rn "TODO\|FIXME" --include='*.nix' .` | 无 |
| Nix 括号平衡 | 自写剥注释/字符串脚本 | `flake.nix`、`pkgs/lamco-rdp-server-bin.nix` 平衡 |
| Nix 求值 / 构建 | `nix build .#lamco-rdp-server-bin` | **未执行**（本机无 nix，由用户在 NixOS 上跑） |

## 用户侧验证

```bash
cd ~/code/nix-pkgs
nix build .#lamco-rdp-server-bin   # 需允许 unfree（该包 meta.license = unfreeRedistributable）
bash -n update.sh
./update.sh lamco-rdp-server-bin   # 当前为 1.4.6 时应打印「已是最新」
git add . && git commit && git push # 推到 main 后 nixos-config 才能锁到

cd ~/code/nixos-config
nix flake lock --update-input nix-pkgs
nixos-rebuild build --flake .#kvm
sudo nixos-rebuild switch --flake .#kvm
```
