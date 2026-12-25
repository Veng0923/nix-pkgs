# Nix 构建/测试约定

- 试构建包或系统时一律使用 `nix build .#pkg --no-link`（或 `nix-build --no-out-link`），不要在仓库里留下 `result` / `result-*` 软链占用 GC root。
- 需要临时运行构建产物时，用 `nix build .#pkg --no-link --print-out-paths` 拿 store 路径再运行。
- 如果发现仓库里有残留的 `result` / `result-*` 软链，主动清理掉。
