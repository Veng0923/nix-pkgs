# 实施计划：navop-bin 改用 RPATH

## 步骤

1. `pkgs/navop-bin.nix`：
   - 参数列表去掉 `makeWrapper`；
   - `nativeBuildInputs = [ autoPatchelfHook binutils libarchive ]`；
   - 在 derivation 上加 `runtimeDependencies = [ libglvnd wayland ] ++ lib.optionals isAarch64 [ vulkan-loader ];`
   - `postInstall` 删除最后的 `wrapProgram`（保留 desktop `Exec` 改写 + 图标尺寸修正）；
   - 同步注释：说明为何用 RPATH（`current_exe()` 要指向 `bin/navop`）。
2. `README.md`：navop-bin 备注补充「运行时会写 `~/.local/share/applications/navop.desktop`，
   Exec 跟随当前运行路径；升级后运行一次刷新；不要手动编辑」。
3. 质量检查 → 归档 → 提交。

## 验证

本机（Arch x86_64，无 nix）：

```bash
nixfmt --verify pkgs/navop-bin.nix flake.nix
nixfmt --check  pkgs/navop-bin.nix flake.nix
bash -n update.sh
```

NixOS 侧：

```bash
nix build .#navop-bin
out=$(nix build .#navop-bin --no-link --print-out-paths)
file "$out/bin/navop"                                  # 期望 ELF，不是 script
grep '^Exec=' "$out/share/applications/navop.desktop"  # 期望 $out/bin/navop %U
readelf -d "$out/bin/navop" | grep -E 'RPATH|RUNPATH'   # 期望含 libglvnd/wayland 路径
# 运行一次 navop，然后
grep '^Exec=' ~/.local/share/applications/navop.desktop # 期望同一 $out/bin/navop
nix path-info -r .#navop-bin | grep -i vulkan           # x86_64 期望无输出
```

## 风险与回滚

- 回滚：把 `runtimeDependencies` 换回 `makeWrapper` + `wrapProgram`（单文件改动）。
- 若 `runtimeDependencies` 未生效（构建期报 dlopen 库缺失或运行期找不到 `libEGL`），
  先检查 `readelf -d` 的 RPATH；仍是空则回退 wrapper 方案。
