# nix-pkgs

Veng0923 的自定义 Nix 包集合：**nixpkgs 里没有、又确实要用的包**集中放这里，
以 flake overlay 的形式供个人配置仓库（[nixos-config](https://github.com/Veng0923/nixos-config)）消费。

当前包含：

| 包 | 说明 |
|----|------|
| `bennu-bin` | Bennu 文件管理器（Rust + Iced）的预编译发行包，照 AUR 的 `bennu-bin` 转写 |
| `winc-bin` | Winc 代码编辑器（Rust + 自研 CPUI 工具包）的预编译发行包，照上游 release 的 Arch 包转写 |
| `navop-bin` | Navop 一体化远程工作台（数据库 / SSH / SFTP / 终端 / 远程桌面 / 监控 / AI）的预编译发行包，照 AUR 的 `navop-bin` 转写；**x86_64 与 aarch64 双架构** |
| `lamco-rdp-server-bin` | lamco-rdp-server（Wayland 原生 RDP 服务端，BUSL-1.1）的预编译发行包，照上游 release 的 Debian 包转写；**x86_64 与 aarch64 双架构** |
| `shotori-bin` | Shotori（Wayland 原生截图工具：标注 / 贴图 / 长截图 / 本地 OCR）的预编译发行包，照 AUR 的 `shotori-bin` 转写；**x86_64 与 aarch64 双架构** |
| `transom-bin` | Transom（GTK4/libadwaita + FreeRDP 3 的 RDP 客户端，原生 Wayland、剪贴板支持图片/文件）的预编译发行包，照上游 release 的 AppImage 包装；**x86_64 与 aarch64 双架构** |

## 结构

```
flake.nix            # 导出 overlays.default，以及 packages.x86_64-linux / packages.aarch64-linux
pkgs/<包名>.nix      # 一个文件一个包
update.sh            # 把各包的 version/sha256 升到上游最新 release（navop-bin / lamco-rdp-server-bin / shotori-bin / transom-bin 各含两个架构）
.trellis/            # 任务记录（prd/design/implement 三件套），本地态文件已在 .trellis/.gitignore 里忽略
```

只放包定义，不放任何主机或用户配置；NixOS 的接线在 `nixos-config` 里。

## 消费

```nix
inputs.nix-pkgs = {
  url = "github:Veng0923/nix-pkgs";
  inputs.nixpkgs.follows = "nixpkgs";   # 复用消费方的 nixpkgs，避免求值两份
};

# 挂 overlay 之后包名直接可用（`bennu-bin`、`winc-bin`、`navop-bin`、`lamco-rdp-server-bin`、`shotori-bin`、`transom-bin`）
modules = [ { nixpkgs.overlays = [ nix-pkgs.overlays.default ]; } ];
```

`navop-bin`、`lamco-rdp-server-bin`、`shotori-bin` 与 `transom-bin` 的包定义按宿主平台（`stdenv.hostPlatform`）自动选
x86_64 / aarch64 的资产，所以在 x86_64 与 aarch64 的 NixOS 配置里写同一个包名即可。

## 单独构建

```bash
nix build .#bennu-bin      # 只构建这个包，比整机 build 快得多
nix shell .#bennu-bin      # 临时试用
nix build .#winc-bin
nix build .#navop-bin      # 当前机器的架构
nix build .#lamco-rdp-server-bin
nix build .#shotori-bin
nix build .#transom-bin
```

aarch64 入口单独导出（`packages.aarch64-linux.navop-bin`、`packages.aarch64-linux.lamco-rdp-server-bin`、`packages.aarch64-linux.shotori-bin`、`packages.aarch64-linux.transom-bin`）：

```bash
nix build .#packages.aarch64-linux.navop-bin
nix build .#packages.aarch64-linux.lamco-rdp-server-bin   # 在 aarch64 机器上，或配了 remote builder / binfmt 时
nix build .#packages.aarch64-linux.shotori-bin            # 同上
nix build .#packages.aarch64-linux.transom-bin            # 同上
```

`bennu-bin` / `winc-bin` 上游只发 x86_64 资产，没有 aarch64 入口。

## 下载代理

六个 `-bin` 包的发布包都在 GitHub Releases 上，国内直连不通。`pkgs/bennu-bin.nix`、
`pkgs/winc-bin.nix`、`pkgs/navop-bin.nix`、`pkgs/lamco-rdp-server-bin.nix`、`pkgs/shotori-bin.nix` 与 `pkgs/transom-bin.nix` 里的 `src` 都是**手写的固定输出派生**（不是 `fetchurl`），
它把代理变量列在 `impureEnvVars` 里，所以只有对应包的那次下载会认这些变量——同一次构建里别的包看不到它们。

**默认不用代理**（包参数 `proxy` 的默认值是空串）：直连能通、或系统级已经走 TUN/透明代理时，
不该再叠一层代理。需要代理时由调用方**注入**，优先级（变量按包分开、`no_proxy` 同表透传）：

```
BENNU_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）       # bennu-bin
WINC_PROXY  > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）       # winc-bin
NAVOP_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）       # navop-bin
LAMCO_RDP_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）   # lamco-rdp-server-bin
SHOTORI_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）      # shotori-bin
TRANSOM_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）      # transom-bin
```

### 命令行注入（只影响对应的包）

> 前提：调用方的 `nix.settings.experimental-features` 里要有 `configurable-impure-env`，
> 否则 Nix 只会打一条 `Ignoring setting 'impure-env'` 然后丢弃设置。
> 目前的消费方（nixos-config）**没有**启用这个实验特性，所以实际改地址请走下面的「改包参数」。

```bash
sudo nixos-rebuild switch --flake .#kvm \
  --option impure-env "NAVOP_PROXY=socks5://127.0.0.1:1080"
# 其余同理，把变量名换成 BENNU_PROXY / WINC_PROXY / LAMCO_RDP_PROXY / SHOTORI_PROXY / TRANSOM_PROXY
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
systemd.services.nix-daemon.environment.NAVOP_PROXY = "socks5://127.0.0.1:1080";
systemd.services.nix-daemon.environment.LAMCO_RDP_PROXY = "socks5://127.0.0.1:1080";
systemd.services.nix-daemon.environment.SHOTORI_PROXY = "socks5://127.0.0.1:1080";
systemd.services.nix-daemon.environment.TRANSOM_PROXY = "socks5://127.0.0.1:1080";
```

### 改包参数（要改文件）

```nix
bennu-bin.override { proxy = "socks5://127.0.0.1:1080"; }   # 用代理
bennu-bin.override { proxy = ""; }                          # 显式直连（与默认一致，写出来只为自证）
winc-bin.override { proxy = "socks5://127.0.0.1:1080"; }    # winc 同理
navop-bin.override { proxy = "socks5://127.0.0.1:1080"; }   # navop 同理
lamco-rdp-server-bin.override { proxy = "socks5://127.0.0.1:1080"; }   # lamco-rdp-server 同理
shotori-bin.override { proxy = "socks5://127.0.0.1:1080"; }           # shotori 同理
transom-bin.override { proxy = "socks5://127.0.0.1:1080"; }           # transom 同理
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

## navop-bin 备注

- **单二进制 + 内嵌资源**：包内只有 `bin/navop`（186 MB / aarch64 209 MB，资源已内嵌）、
  `share/applications/navop.desktop`、hicolor 图标与 mime 定义；没有 `usr/lib`，也没有第二个可执行文件。
- **双架构**：上游每个 release 同时发 `navop_<版本>_amd64.deb` 与 `navop_<版本>_arm64.deb`，
  包内按 `stdenv.hostPlatform` 选资产，两份 sha256 各自钉住；`update.sh` 会一起重算。
- **别用应用内的「检查更新」**：Nix 下 store 只读，应用没法自装。升级走 `update.sh`
  + `nix flake update nix-pkgs`。
- **桌面入口与图标已修正**：`.desktop` 的 `Exec=navop %U` 改写成 store 绝对路径；
  上游把 512 图标放在笔误的 `hicolor/512x515/` 目录里，构建时按 PNG 实际宽高重命名到 `512x512`。
- **运行时会写用户级 desktop**：navop 启动后会注册文件关联，自己写
  `~/.local/share/applications/navop.desktop`（Exec 跟随当前运行路径）并调 `update-desktop-database`。
  包里的 dlopen 库（`libEGL` / wayland / arm64 的 `libvulkan`）通过 **RPATH** 提供、不用 wrapper，
  所以 `bin/navop` 是 ELF 本体，它自动写出的 Exec 也是同一个 `$out/bin/navop`。
  升级后 store 路径会变，运行一次新版 navop 即可刷新这个用户级文件；**不要手动编辑它**。
- **不打包 appindicator**：AUR 的依赖表列了 `libappindicator` / `libayatana-appindicator`，
  但两个架构的二进制里都没有引用（系统托盘走纯 Rust 的 `ksni`，D-Bus StatusNotifierItem），
  所以这里不引入它们。
- **可选组件不打包**：Git 集成要系统里有 `git`，SSH / SFTP 要 `openssh`，tmux 会话要 `tmux`，
  凭证库与密钥环要 D-Bus + Secret Service（gnome-keyring / kwallet），原生文件对话框要
  `xdg-desktop-portal`，字体由系统 fontconfig 提供，GPU 渲染要系统 `hardware.graphics` 的
  mesa / Vulkan 驱动；Oracle 支持要用户自备 Instant Client（`libclntsh`）。

## lamco-rdp-server-bin 备注

- **双架构**：上游每个 release 同时发 `lamco-rdp-server_<版本>-1_amd64.deb` 与 `_arm64.deb`，
  包内按 `stdenv.hostPlatform` 选资产，两份 sha256 各自钉住；`update.sh` 会一起重算。
  sha256 与上游 release 的 `SHA256SUMS` 一致。
- **许可证**：BUSL-1.1，nixpkgs 记为 unfree（`unfreeRedistributable`）——消费方的
  `nixpkgs.config.allowUnfree` 必须为 `true`，否则在求值期就报错；单机自用属于其免费范围。
- **包里内容**：`bin/lamco-rdp-server`、`bin/lamco-rdp-server-gui`、
  `lib/systemd/user/app-io.lamco.rdp-server.{service,socket}`、`share/applications`、
  `share/icons/hicolor/*`、metainfo。构建时把 unit 的 `ExecStart=/usr/bin/lamco-rdp-server`
  与 desktop 的 `Exec=lamco-rdp-server-gui` 改成 store 绝对路径，并补上上游仓库里的
  D-Bus 会话激活文件 `share/dbus-1/services/io.lamco.RdpServer.service`（deb 没带）。
- **PAM 与 /etc 不打包**：deb 里的 `etc/pam.d/lamco-rdp-server` 是 Debian 的 `@include common-auth`
  写法，NixOS 上不用它；由 NixOS 模块声明 `security.pam.services.lamco-rdp-server = {}` 生成
  `/etc/pam.d/lamco-rdp-server`（服务名与二进制里写死的 `lamco-rdp-server` 一致）。
- **运行时库**：DT_NEEDED 的 `libpam` / `libva`(-drm) / `libpipewire-0.3` / `libxkbcommon` /
  `libstdc++` 由 autoPatchelfHook 写进 RPATH；dlopen 的 `libEGL`（libglvnd）、wayland、
  `libopenh264`、vulkan-loader、libgbm、`libX11`/`libxcb`/`libXcursor`/`libXi`、`libdbus-1`
  走 `runtimeDependencies`；`/run/opengl-driver/lib`（NVIDIA 的 `libcuda` / `libnvidia-encode`、
  VA-API 驱动）走 `appendRunpaths`。不用 wrapper，`bin/lamco-rdp-server` 保持为 ELF 本体。
- **软件 H.264 靠运行时加载的 OpenH264**：包里带的是 nixpkgs 的 `openh264`（走 RPATH）；
  KVM 这类没有硬件 H.264 编码器的机器会回落到它，纯 CPU 编码。
- **用户级状态不进包**：`~/.config/lamco-rdp-server/`（config.toml、首次启动自签的
  cert.pem/key.pem）由服务端自己写；worker 用户级配置在 NixOS 的 `home/<用户>.nix` 或手工，不在这里。

## shotori-bin 备注

- **双架构**：上游每个 release 同时发 `shotori-v<版本>-x86_64.tar.gz` 与
  `shotori-v<版本>-aarch64.tar.gz`，包内按 `stdenv.hostPlatform` 选资产，两份 sha256 各自钉住
  （与上游 release 的 `SHA256SUMS` 一致）；`update.sh` 会一起重算。
- **包里内容**：`bin/shotori`（单一二进制，约 90MB，资源 / 托盘与通知图标已内嵌）、
  `share/applications/shotori.desktop`、`share/icons/hicolor/*/apps/shotori.{svg,png}`、
  `share/licenses/shotori/LICENSE`。构建时把 desktop 里裸的 `Exec=shotori tray` /
  `Exec=shotori gui` 与 `TryExec=shotori` 改成 store 绝对路径。
- **Wayland 专用**：要求支持 `zwlr-screencopy-v1` 与 `wlr-layer-shell-v1` 的合成器
  （niri / Hyprland / sway / river / labwc / Wayfire / KWin / COSMIC）；GNOME Mutter 与 X11 不支持。
- **运行时库**：DT_NEEDED 的 `libxcb` / `libxkbcommon`(-x11) / `libstdc++` / `libgcc_s`
  以及 aarch64 多出的 `libfreetype` 由 autoPatchelfHook 写进 RPATH；dlopen 的 `libwayland-client` /
  `libwayland-egl`、`libvulkan`、`libEGL`、`libdbus-1` 走 `runtimeDependencies`；
  `/run/opengl-driver/lib`（Vulkan ICD / 驱动）走 `appendRunpaths`。不用 wrapper，
  `bin/shotori` 保持为 ELF 本体。
- **OCR 模型不进包**：内置的 PP-OCRv6 模型由「`shotori ocr --download`」或设置页首次使用时
  下载到用户目录（约 31MB，SHA-256 校验），nixpkgs 里没有可预置的模型包；
  Nix store 只读不影响写入 `$HOME`。
- **可选组件不打包**：原生保存对话框要 `xdg-desktop-portal`（`export.auto_save = true` 时跳过），
  通知要通知守护进程（mako / dunst / swaync 等，可选），GPU 渲染要系统 `hardware.graphics`
  的 mesa / Vulkan 驱动，字体由系统 fontconfig 提供。
- **别用应用内的自更新**：Nix 下 store 只读，应用没法自装。升级走 `update.sh`
  + `nix flake update nix-pkgs`。

## transom-bin 备注

- **双架构**：上游每个 release 同时发 `transom-linux-x86_64.AppImage` 与
  `transom-linux-aarch64.AppImage`，包内按 `stdenv.hostPlatform` 选资产，两份 sha256 各自钉住
  （与上游 release 的 `SHA256SUMS.txt` 一致）；`update.sh` 会一起重算。
- **AppImage 包装而不是解包重打包**：`appimageTools.wrapType2` 把 AppImage 解包后套一层
  `buildFHSEnv`（bwrap）运行，FreeRDP 3 与 GTK 运行时用 AppImage 自带的那套（不依赖系统 FreeRDP，
  也不依赖 `programs.appimage` 的 binfmt / `appimage-run`）。
- **包里内容**：`bin/transom`（指向 bwrap 包装脚本）、
  `share/applications/io.github.jm2.Transom.desktop`（`Exec` 改成 store 绝对路径，
  保留 `.rdp` / `rdp://` 关联与 `StartupWMClass`）、`share/icons/hicolor/*/apps/io.github.jm2.Transom.{svg,png}`、
  `share/mime/packages/io.github.jm2.Transom.xml`、`share/metainfo/`。AppDir 里那整棵 Adwaita 图标不搬。
- **只做 RDP**，没有 VNC/SSH/SPICE，也没有插件；界面是 GTK4/libadwaita。
- **目前是 0.1.x Alpha**（上游自己标的），发布节奏快；升级走 `update.sh` + `nix flake update nix-pkgs`。

## 加一个包

1. 在 `pkgs/<包名>.nix` 写包定义（AUR / Arch 官方仓库的 PKGBUILD 是最好的参考：源地址、sha256、
   `depends` 直接对应 `src` 与 `buildInputs`）。
2. 在 `flake.nix` 的 `overlays.default` 里加一行；`packages.x86_64-linux`（有 aarch64 资产时再加
   `packages.aarch64-linux`）各加一行。
3. `nix build .#<包名>` 验证，提交。

## 更新版本

Nix 的构建必须知道固定的 `sha256`，所以不存在「构建时自己抓最新版」——
版本号永远钉在这里的文件里，但不需要手算：

```bash
./update.sh                                    # 自动查六个包的最新 release、重算 sha256
./update.sh navop-bin                          # 只更新其中一个（navop / lamco-rdp-server / shotori / transom 会更新两个架构的 sha256）
https_proxy=http://127.0.0.1:7897 ./update.sh  # 直连 GitHub 不通时
git diff && nix build .#navop-bin              # 验证后提交
```

消费方（`nixos-config`）拿到新版只需 `nix flake update nix-pkgs`。
