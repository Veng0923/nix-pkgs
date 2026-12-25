# ironrdp-viewer 的预编译包：nixpkgs 未收录，本仓库照上游 release 的 Linux tar.gz 转写。
# IronRDP 是 Devolutions 用 Rust 写的 RDP 协议实现（MIT OR Apache-2.0），
# ironrdp-viewer 是其中带窗口的 RDP 客户端（winit + softbuffer 软件渲染，无需 GPU / GTK）。
# 上游每个 release 发两个架构的 tar.gz
# （ironrdp-viewer-<版本>-linux-x64.tar.gz / -linux-arm64.tar.gz），
# 里面只有一个编译好的裸二进制 ironrdp-viewer（没有 desktop / 图标），
# 所以只做「解包 + 补动态库」，不编译。
# 支持 x86_64-linux 与 aarch64-linux：按 stdenv.hostPlatform 选对应架构的 tar.gz。
{
  lib,
  stdenv,
  stdenvNoCC,
  curl,
  cacert,
  autoPatchelfHook,
  alsa-lib,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxkbcommon,
  wayland,
  zlib,
  # 下载代理：默认空串 = 不用代理（直连、或系统级走 TUN 时都不该再叠一层代理）。
  # 只有调用方**注入**代理时才走代理，两种注入方式：
  #   1) 包参数：`ironrdp-viewer-bin.override { proxy = "socks5://127.0.0.1:7897"; }`
  #   2) 环境变量：IRONRDP_VIEWER_PROXY / https_proxy / all_proxy（见下面 src 的 impureEnvVars）
  proxy ? "",
}:
let
  version = "0.2.0";

  # 上游每个 release 的两个架构资产，sha256 分别钉住（值与上游 release 的
  # *.tar.gz.sha256 一致）。
  # 这两行是 update.sh 的固定锚点，改格式前先看 update.sh。
  outputHash_x86_64 = "85e32b2cf25aac94b2cda9963764da0d1e4e3be4de98154dbc77912af3059f13";
  outputHash_aarch64 = "3f35c929958bb333a39d90b828c18eb582f08b5193bc6c29967f4fa026737a6d";

  isAarch64 = stdenv.hostPlatform.isAarch64;
  assetArch = if isAarch64 then "arm64" else "x64";

  # 注意上游的 release tag 带包名前缀（ironrdp-viewer-v<版本>），
  # 而且同一个仓库还发 ironrdp-agent / ironrdp-activex，不能依赖 releases/latest。
  url = "https://github.com/Devolutions/IronRDP/releases/download/ironrdp-viewer-v${version}/ironrdp-viewer-${version}-linux-${assetArch}.tar.gz";

  # 下载单独做成一个固定输出派生（FOD）：沙箱里只有它能联网。
  # 不用 fetchurl 而手写，是为了自己掌握「代理从哪来」——
  #   impureEnvVars 只列了 IRONRDP_VIEWER_PROXY 这类本包专属名字，
  #   别的包的派生根本没声明它们，所以用
  #     --option impure-env "IRONRDP_VIEWER_PROXY=socks5://127.0.0.1:1080"
  #   注入的值**只作用于 ironrdp-viewer**，不会影响同一次构建里其它包的下载
  #   （Nix 只把 impureEnvVars 里列出的变量交给对应的构建器）。
  #   注意这条要生效，调用方得启用 configurable-impure-env 实验特性；
  #   没启用时改地址请用包参数 proxy（`ironrdp-viewer-bin.override { proxy = "…"; }`）。
  # 优先级：IRONRDP_VIEWER_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）。
  src = stdenvNoCC.mkDerivation {
    # 这里必须用 name 而不是 pname/version：store 路径带 .tar.gz 后缀便于排查，
    # 外层 stdenv 的 unpackPhase 靠后缀识别压缩格式。
    name = "ironrdp-viewer-${version}-linux-${assetArch}.tar.gz";

    outputHashMode = "flat"; # $out 就是那个 .tar.gz 本体
    outputHashAlgo = "sha256";
    outputHash = if isAarch64 then outputHash_aarch64 else outputHash_x86_64;

    nativeBuildInputs = [ curl ];
    # 沙箱里没有 /etc/ssl，curl 得显式指向 CA 包
    SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";

    impureEnvVars = [
      "IRONRDP_VIEWER_PROXY"
      "proxy"
      "https_proxy"
      "all_proxy"
      "no_proxy"
    ];

    buildCommand = ''
      effective=${lib.escapeShellArg proxy}
      if [ -n "''${IRONRDP_VIEWER_PROXY:-}" ]; then effective="$IRONRDP_VIEWER_PROXY"
      elif [ -n "''${proxy:-}" ]; then effective="$proxy"
      elif [ -n "''${https_proxy:-}" ]; then effective="$https_proxy"
      elif [ -n "''${all_proxy:-}" ]; then effective="$all_proxy"
      fi

      proxy_args=()
      if [ -n "$effective" ]; then proxy_args=(--proxy "$effective"); fi

      echo "ironrdp-viewer-bin: 下载 ${url}（代理：''${effective:-不使用}）"
      curl --fail --location --retry 3 --retry-delay 2 --connect-timeout 20 \
        "''${proxy_args[@]}" \
        --output "$out" \
        ${lib.escapeShellArg url}
    '';
  };
in
stdenv.mkDerivation {
  pname = "ironrdp-viewer-bin";
  inherit version src;

  # tar.gz 顶层只有一个裸文件 ironrdp-viewer，没有目录；显式钉成当前目录。
  sourceRoot = ".";

  nativeBuildInputs = [
    autoPatchelfHook
  ];

  # DT_NEEDED 直接要的库（实测 readelf -d）：
  #   libz / libm / libasound / libgcc_s / libc（libgcc_s 由 stdenv.cc.cc.lib 提供）。
  # autoPatchelfHook 会把它们写进 RPATH。
  buildInputs = [
    alsa-lib
    zlib
    stdenv.cc.cc.lib
  ];

  # 运行时 dlopen 的库（不在 DT_NEEDED 里，autoPatchelfHook 默认不会给它们写 RPATH）。
  # 名字取自二进制里的字符串，winit 按平台选择 Wayland 或 X11 后端：
  #   libwayland-client.so.0（wayland）
  #   libxkbcommon.so.0 / libxkbcommon-x11.so.0（libxkbcommon）
  #   libX11.so.6 / libX11-xcb.so.1（libx11）
  #   libxcb.so.1（libxcb）
  #   libXcursor.so.1（libxcursor）
  #   libXi.so.6（libxi）
  # 写进 RPATH（runtimeDependencies）而不是 makeWrapper 的 LD_LIBRARY_PATH：
  # 保持 bin/ironrdp-viewer 是 ELF 本体，行为与上游原生包一致。
  runtimeDependencies = [
    wayland
    libxkbcommon
    libx11
    libxcb
    libxcursor
    libxi
  ];

  # 发行包的二进制已经 strip 过，再 strip 一遍只会报错
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    install -Dm0755 ironrdp-viewer $out/bin/ironrdp-viewer
    runHook postInstall
  '';

  meta = {
    description = "Portable windowed RDP client from IronRDP, software rendering (prebuilt release)";
    homepage = "https://github.com/Devolutions/IronRDP";
    license = with lib.licenses; [ mit asl20 ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "ironrdp-viewer";
  };
}
