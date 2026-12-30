# 方案

纯删除操作，无新设计：

1. `git rm` 三个 `pkgs/*.nix` 包定义
2. `flake.nix`：从 `overlays.default`、`packages.x86_64-linux` 与各处包列表注释移除三包（均为 x86_64-only，aarch64 侧本就未导出）
3. `update.sh`：从 `all_pkgs`、`pkg_repo`、`pkg_assets` case 分支及头注释移除三包
4. `README.md`：删包表格三行、单独构建命令、下载代理章节的 `BENNU_PROXY` / `OPENXPLORER_PROXY` / `PURE_CLASH_PROXY`（优先级表 / impure-env 注释 / nix-daemon systemd 示例 / override 示例），整节删除「openxplorer-bin 备注」「pure-clash-bin 备注」；单架构说明改为 `winc-bin` / `scoria-bin`，示例改用 `winc-bin` 领头

验证：`nix eval` 两个 packages 集、overlay 属性集；全仓 rg 无残留；nixos-config 无消费。
