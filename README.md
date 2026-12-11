# nix-pkgs

Veng0923 的自定义 Nix 包集合：**nixpkgs 里没有、又确实要用的包**集中放这里，
以 flake overlay 的形式供个人配置仓库（[nixos-config](https://github.com/Veng0923/nixos-config)）消费。

当前包含：

| 包 | 说明 |
|----|------|
| `bennu-bin` | Bennu 文件管理器（Rust + Iced）的预编译发行包，照 AUR 的 `bennu-bin` 转写 |
| `winc-bin` | Winc 代码编辑器（Rust + 自研 CPUI 工具包）的预编译发行包，照上游 release 的 Arch 包转写 |

## 结构

```
flake.nix            # 导出 overlays.default 与 packages.x86_64-linux
pkgs/<包名>.nix      # 一个文件一个包
update.sh            # 把 bennu-bin / winc-bin 的 version/sha256 升到上游最新 release
.trellis/            # 任务记录（prd/design/implement 三件套），本地态文件已在 .trellis/.gitignore 里忽略
```

只放包定义，不放任何主机或用户配置；NixOS 的接线在 `nixos-config` 里。

## 消费

```nix
inputs.nix-pkgs = {
  url = "github:Veng0923/nix-pkgs";
  inputs.nixpkgs.follows = "nixpkgs";   # 复用消费方的 nixpkgs，避免求值两份
};

# 挂 overlay 之后包名直接可用（`bennu-bin`、`winc-bin`）
modules = [ { nixpkgs.overlays = [ nix-pkgs.overlays.default ]; } ];
```

## 单独构建

```bash
nix build .#bennu-bin      # 只构建这个包，比整机 build 快得多
nix shell .#bennu-bin      # 临时试用
nix build .#winc-bin
```

## 下载代理

两个 `-bin` 包的发布包都在 GitHub Releases 上，国内直连不通。`pkgs/bennu-bin.nix` 与
`pkgs/winc-bin.nix` 里的 `src` 都是**手写的固定输出派生**（不是 `fetchurl`），它把代理变量列在
`impureEnvVars` 里，所以只有对应包的那次下载会认这些变量——同一次构建里别的包看不到它们。

**默认不用代理**（包参数 `proxy` 的默认值是空串）：直连能通、或系统级已经走 TUN/透明代理时，
不该再叠一层代理。需要代理时由调用方**注入**，优先级（变量按包分开、`no_proxy` 同表透传）：

```
BENNU_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）   # bennu-bin
WINC_PROXY  > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）   # winc-bin
```

### 命令行注入（只影响对应的包）

> 前提：调用方的 `nix.settings.experimental-features` 里要有 `configurable-impure-env`，
> 否则 Nix 只会打一条 `Ignoring setting 'impure-env'` 然后丢弃设置。
> 目前的消费方（nixos-config）**没有**启用这个实验特性，所以实际改地址请走下面的「改包参数」。

```bash
sudo nixos-rebuild switch --flake .#kvm \
  --option impure-env "BENNU_PROXY=socks5://127.0.0.1:1080"
# winc-bin 同理，把变量名换成 WINC_PROXY
```

`impure-env` 是 Nix 官方为「多用户安装 + FOD 下载 + 代理由构建时决定」提供的设置
（见 [conf-file 文档](https://nix.dev/manual/nix/latest/command-ref/conf-file.html)），
需要 `configurable-impure-env` 实验特性、且调用者在 `trusted-users` 里（root 满足）。
变量名必须是上面那一串之一，写别的（比如 `my_proxy=...`）会被静默忽略。

走 nix-daemon 时，这些变量由 **daemon** 在执行构建时收集，所以设置 daemon 的环境同样有效
（同样受上面那个实验特性约束）：

```nix
systemd.services.nix-daemon.environment.BENNU_PROXY = "socks5://127.0.0.1:1080";
systemd.services.nix-daemon.environment.WINC_PROXY = "socks5://127.0.0.1:1080";
```

### 改包参数（要改文件）

```nix
bennu-bin.override { proxy = "socks5://127.0.0.1:1080"; }   # 用代理
bennu-bin.override { proxy = ""; }                          # 显式直连（与默认一致，写出来只为自证）
winc-bin.override { proxy = "socks5://127.0.0.1:1080"; }    # winc 同理
```

## winc-bin 备注

- **内置 server 不进包**：`winc` 二进制里内嵌了 `winc-server`，需要时由它自己释放到
  `$HOME/.winc-server/<digest>/` 再执行。所以包里只有 `bin/winc` 与 `bin/winc-pty`，
  首次启动只要有可写的 `$HOME`（Nix store 只读不影响）。
- **别用应用内的「检查更新」**：Nix 下 store 只读，应用没法自装。升级走 `update.sh`
  + `nix flake update nix-pkgs`。
- **桌面入口已改写**：`.desktop`、Dolphin 服务菜单、Nemo 动作里的裸 `winc` 在构建时被改成
  store 绝对路径，不依赖登录环境的 `PATH`。
- **可选组件不打包**：Git 集成要系统里有 `git`，SSH 远程要 `openssh`，提权命令要 `polkit`，
  原生文件对话框要 `xdg-desktop-portal`，打开外链/目录要 `xdg-utils`；字体由系统 fontconfig 提供
  （对应 Arch 包里的 optdepends 与 `ttf-font`）。

## 加一个包

1. 在 `pkgs/<包名>.nix` 写包定义（AUR / Arch 官方仓库的 PKGBUILD 是最好的参考：源地址、sha256、
   `depends` 直接对应 `src` 与 `buildInputs`）。
2. 在 `flake.nix` 的 `overlays.default` 与 `packages.x86_64-linux` 各加一行。
3. `nix build .#<包名>` 验证，提交。

## 更新版本

Nix 的构建必须知道固定的 `sha256`，所以不存在「构建时自己抓最新版」——
版本号永远钉在这里的文件里，但不需要手算：

```bash
./update.sh                                    # 自动查两个包的最新 release、重算 sha256
./update.sh winc-bin                           # 只更新其中一个
https_proxy=http://127.0.0.1:7897 ./update.sh  # 直连 GitHub 不通时
git diff && nix build .#winc-bin               # 验证后提交
```

消费方（`nixos-config`）拿到新版只需 `nix flake update nix-pkgs`。
