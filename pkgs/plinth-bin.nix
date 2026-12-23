# Plinth 的预编译包：nixpkgs 未收录，本仓库照上游 release 的 Arch 包转写。
# 上游（DEEIX-AI/plinth）是纯 Rust 写的本地优先 Markdown 编辑器（无 WebView，
# 自绘字体排版，GPL-3.0-or-later，早期版本为 Apache-2.0）。每个 release 同时发
# x86_64 与 aarch64 的 Arch 包（plinth-<版本>-1-<arch>.pkg.tar.zst，里面已经是
# 编译好的 usr/ 树），所以只做「解包 + 补动态库 + 改写 desktop / 文件管理器模板里的 Exec」，
# 不编译。按 stdenv.hostPlatform 选对应架构的包。
{
  lib,
  stdenv,
  stdenvNoCC,
  curl,
  cacert,
  zstd,
  autoPatchelfHook,
  fontconfig,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxrandr,
  libxkbcommon,
  wayland,
  # 下载代理：默认空串 = 不用代理（直连、或系统级走 TUN 时都不该再叠一层代理）。
  # 只有调用方**注入**代理时才走代理，两种注入方式：
  #   1) 包参数：`plinth-bin.override { proxy = "socks5://127.0.0.1:7897"; }`
  #   2) 环境变量：PLINTH_PROXY / https_proxy / all_proxy（见下面 src 的 impureEnvVars）
  proxy ? "",
}:
let
  version = "0.1.0";

  # 上游每个 release 的两个架构资产，sha256 分别钉住（值与上游 release 的
  # SHA256SUMS / GitHub API asset digest 一致）。
  # 这两行是 update.sh 的固定锚点，改格式前先看 update.sh。
  outputHash_x86_64 = "52b26276cc16c3b15c0f31f17d3d5868390ee8009871be0cedeb6ea6401f3a84";
  outputHash_aarch64 = "456dbba3fdc61c89ddbd78351b035fce477a6a24de8d2fc9ff509f211efd99d6";

  isAarch64 = stdenv.hostPlatform.isAarch64;
  pkgArch = if isAarch64 then "aarch64" else "x86_64";

  url = "https://github.com/DEEIX-AI/plinth/releases/download/v${version}/plinth-${version}-1-${pkgArch}.pkg.tar.zst";

  # 下载单独做成一个固定输出派生（FOD）：沙箱里只有它能联网。
  # 不用 fetchurl 而手写，是为了自己掌握「代理从哪来」——
  #   impureEnvVars 只列了 PLINTH_PROXY 这类本包专属名字，
  #   别的包的派生根本没声明它们，所以用
  #     --option impure-env "PLINTH_PROXY=socks5://127.0.0.1:1080"
  #   注入的值**只作用于 plinth**，不会影响同一次构建里其它包的下载
  #   （Nix 只把 impureEnvVars 里列出的变量交给对应的构建器）。
  #   注意这条要生效，调用方得启用 configurable-impure-env 实验特性；
  #   没启用时改地址请用包参数 proxy（`plinth-bin.override { proxy = "…"; }`）。
  # 优先级：PLINTH_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）。
  src = stdenvNoCC.mkDerivation {
    # 这里必须用 name 而不是 pname/version：store 路径要带 .pkg.tar.zst 后缀，
    # 否则外层 stdenv 的 unpackPhase 认不出压缩格式
    # （匹配的是 *.tar.* 分支，见 nixpkgs 的 _defaultUnpack）。
    name = "plinth-${version}-1-${pkgArch}.pkg.tar.zst";

    outputHashMode = "flat"; # $out 就是那个 .pkg.tar.zst 本体
    outputHashAlgo = "sha256";
    outputHash = if isAarch64 then outputHash_aarch64 else outputHash_x86_64;

    nativeBuildInputs = [ curl ];
    # 沙箱里没有 /etc/ssl，curl 得显式指向 CA 包
    SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";

    impureEnvVars = [
      "PLINTH_PROXY"
      "proxy"
      "https_proxy"
      "all_proxy"
      "no_proxy"
    ];

    buildCommand = ''
      effective=${lib.escapeShellArg proxy}
      if [ -n "''${PLINTH_PROXY:-}" ]; then effective="$PLINTH_PROXY"
      elif [ -n "''${proxy:-}" ]; then effective="$proxy"
      elif [ -n "''${https_proxy:-}" ]; then effective="$https_proxy"
      elif [ -n "''${all_proxy:-}" ]; then effective="$all_proxy"
      fi

      proxy_args=()
      if [ -n "$effective" ]; then proxy_args=(--proxy "$effective"); fi

      echo "plinth-bin: 下载 ${url}（代理：''${effective:-不使用}）"
      curl --fail --location --retry 3 --retry-delay 2 --connect-timeout 20 \
        "''${proxy_args[@]}" \
        --output "$out" \
        ${lib.escapeShellArg url}
    '';
  };
in
stdenv.mkDerivation {
  pname = "plinth-bin";
  inherit version src;

  # 包内没有单一顶层目录（usr/ 加上隐藏的 .PKGINFO/.MTREE），unpackPhase 会把
  # 唯一的可见目录 usr 当成 sourceRoot，所以显式钉成当前目录。
  sourceRoot = ".";

  nativeBuildInputs = [
    autoPatchelfHook
    # unpackPhase 靠 GNU tar 自己识别压缩格式，zstd 得在 PATH 上
    zstd
  ];

  # DT_NEEDED 只有 glibc / libgcc_s / libm / libdl / libpthread / librt
  # （plinth-pty 另需 libutil，也在 glibc 里）；libgcc_s 由 stdenv.cc.cc.lib 提供。
  buildInputs = [ stdenv.cc.cc.lib ];

  # 这些库不在 ELF 的 DT_NEEDED 里，是 winsys / fontconfig 运行时 dlopen 的
  # （二进制里能查到 libX11.so.6、libX11-xcb.so.1、libxcb.so.1、libXcursor.so.1、
  #  libXi.so.6、libxkbcommon.so.0、libxkbcommon-x11.so.0、libwayland-client.so.0、
  #  libfontconfig.so.1）。放进 runtimeDependencies 让 autoPatchelfHook 写进 RPATH，
  # 保持 bin/plinth 为 ELF 本体（上游会按 current_exe 定位同目录的 plinth-pty，
  # 不套 wrapper）。
  runtimeDependencies = map lib.getLib [
    fontconfig
    libx11
    libxcb
    libxcursor
    libxi
    libxrandr
    libxkbcommon
    wayland
  ];

  # 发行包二进制已经 strip 过，再 strip 一遍只会报错
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -a usr/. $out/
    runHook postInstall
  '';

  # 包里 desktop / Dolphin 服务菜单 / Nemo 动作模板都写的是裸 `plinth`
  # （靠 PATH 找），改成 store 绝对路径，%F / %u / %P 参数原样保留。
  # 包括 share/plinth/file-manager/ 下由 configure 脚本按用户软链的模板。
  postInstall = ''
    find $out/share -type f \( -name "*.desktop" -o -name "*.nemo_action" \) \
      -exec sed -i "s|^Exec=plinth|Exec=$out/bin/plinth|" {} +
  '';

  meta = {
    description = "Fast, calm, local-first Markdown writing app built in pure Rust (prebuilt release)";
    homepage = "https://plinthwrite.com";
    license = lib.licenses.gpl3Plus;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "plinth";
  };
}
