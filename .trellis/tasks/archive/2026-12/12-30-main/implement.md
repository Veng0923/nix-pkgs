# 实现记录

- `git rm pkgs/bennu-bin.nix pkgs/openxplorer-bin.nix pkgs/pure-clash-bin.nix`
- `flake.nix` / `update.sh` / `README.md` 按设计清理全部引用（19 处 README 编辑 + sed 删除两个备注大节）
- 验证结果：
  - `nix eval .#packages.x86_64-linux`：15 包，三包已消失，求值通过
  - `nix eval .#packages.aarch64-linux`：13 包，求值通过
  - overlay 属性集求值确认三包已移除
  - `bash -n update.sh` 语法通过
  - 全仓 `rg`（排除 `.git` / `.trellis` 归档）无残留引用
  - `nixos-config` 无这三个包的消费引用，无需联动修改
