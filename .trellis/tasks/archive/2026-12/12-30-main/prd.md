# 移除 bennu-bin / openxplorer-bin / pure-clash-bin

## 背景

用户要求从 nix-pkgs 移除三个包：`pkgs/bennu-bin.nix`、`openxplorer-bin`、`pure-clash-bin`。

## 范围

- 删除三个包定义文件
- 清理 flake.nix、update.sh、README.md 中的全部引用（overlay、packages 导出、包列表注释、代理变量、备注章节）
- 验证 flake 求值正常、消费方 nixos-config 无引用
