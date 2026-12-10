# nix-pkgs

Veng0923 的自定义 Nix 包集合：**nixpkgs 里没有、又确实要用的包**集中放这里，
以 flake overlay 的形式供个人配置仓库（[nixos-config](https://github.com/Veng0923/nixos-config)）消费。

当前包含：

| 包 | 说明 |
|----|------|
| `bennu-bin` | Bennu 文件管理器（Rust + Iced）的预编译发行包，照 AUR 的 `bennu-bin` 转写 |

## 结构

```
flake.nix            # 导出 overlays.default 与 packages.x86_64-linux
pkgs/<包名>.nix      # 一个文件一个包
update.sh            # 把 bennu-bin 的 version/sha256 升到上游最新 release
```

只放包定义，不放任何主机或用户配置；NixOS 的接线在 `nixos-config` 里。

## 消费

```nix
inputs.nix-pkgs = {
  url = "github:Veng0923/nix-pkgs";
  inputs.nixpkgs.follows = "nixpkgs";   # 复用消费方的 nixpkgs，避免求值两份
};

# 挂 overlay 之后包名直接可用（`bennu-bin`）
modules = [ { nixpkgs.overlays = [ nix-pkgs.overlays.default ]; } ];
```

## 单独构建

```bash
nix build .#bennu-bin      # 只构建这个包，比整机 build 快得多
nix shell .#bennu-bin      # 临时试用
```

## 下载代理

`bennu-bin` 的源码包在 GitHub Releases 上，国内直连不通，所以 `pkgs/bennu-bin.nix` 里
默认给 `src` 塞了 `socks5://127.0.0.1:7897`（clash 的混合口）。curl 会自己读
`http_proxy`/`https_proxy`/`all_proxy`，值里带 `socks5://` 也能识别。

要改的话，按优先级：

1. **环境变量注入**：这三个变量是 fetchurl 的 `impureEnvVars`，Nix 在启动构建时才把它们
   追加进构建环境，因此**优先于**包里的默认值。注意走 nix-daemon（NixOS 默认）时，变量要
   设在 daemon 上，而不是 `nixos-rebuild` 那层 shell：

   ```nix
   systemd.services.nix-daemon.environment = {
     https_proxy = "socks5://127.0.0.1:7897";
     all_proxy = "socks5://127.0.0.1:7897";
   };
   ```

   只想临时加一个 curl 参数时，fetchurl 还认 `NIX_CURL_FLAGS`（同样是 impure 变量）。

2. **换端口/换协议**：`bennu-bin.override { proxy = "socks5://127.0.0.1:1080"; }`。

3. **不用代理**（例如走 TUN 透明代理，或换了网络）：`bennu-bin.override { proxy = null; }`，
   派生里一个代理变量都不会写。

## 加一个包

1. 在 `pkgs/<包名>.nix` 写包定义（AUR 的 PKGBUILD 是最好的参考：源地址、sha256、
   `depends` 直接对应 `src` 与 `buildInputs`）。
2. 在 `flake.nix` 的 `overlays.default` 与 `packages.x86_64-linux` 各加一行。
3. `nix build .#<包名>` 验证，提交。

## 更新版本

Nix 的构建必须知道固定的 `sha256`，所以不存在「构建时自己抓最新版」——
版本号永远钉在这里的文件里，但不需要手算：

```bash
./update.sh                                  # 自动查最新 release、重算 sha256
https_proxy=http://127.0.0.1:7897 ./update.sh  # 直连 GitHub 不通时
git diff && nix build .#bennu-bin            # 验证后提交
```

消费方（`nixos-config`）拿到新版只需 `nix flake update nix-pkgs`。
