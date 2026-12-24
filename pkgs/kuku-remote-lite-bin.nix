# kuku-remote-lite 的预编译包：nixpkgs 未收录，本仓库照上游 release 的 Debian 包转写。
# 上游（kukuvm/kuku-remote）的 KuKu Remote Lite 是用 Rust + cpui 写的纯 CPU 渲染版本
# （无 GTK / WebKitGTK，glibc >= 2.28，AGPL-3.0-only），既是远程桌面主控也是被控端。
# 每个 release 发两个架构的 deb
# （KuKu-Remote-Lite-linux-amd64.deb / KuKu-Remote-Lite-linux-arm64.deb），里面是编译好的
# usr/ 树（bin/kuku-remote-lite、desktop、hicolor 图标），所以只做「解包 + 补动态库 +
# 改写 Exec」，不编译。
# 支持 x86_64-linux 与 aarch64-linux：按 stdenv.hostPlatform 选对应架构的 deb。
{
  lib,
  stdenv,
  stdenvNoCC,
  curl,
  cacert,
  binutils,
  libarchive,
  autoPatchelfHook,
  fontconfig,
  pipewire,
  libva,
  ffmpeg_8,
  wayland,
  libglvnd,
  libgbm,
  libx11,
  libxcb,
  libxext,
  libxfixes,
  libxcursor,
  libxi,
  libxtst,
  libxkbcommon,
  libei,
  libopus,
  pcsclite,
  # 下载代理：默认空串 = 不用代理（直连、或系统级走 TUN 时都不该再叠一层代理）。
  # 只有调用方**注入**代理时才走代理，两种注入方式：
  #   1) 包参数：`kuku-remote-lite-bin.override { proxy = "socks5://127.0.0.1:7897"; }`
  #   2) 环境变量：KUKU_REMOTE_PROXY / https_proxy / all_proxy（见下面 src 的 impureEnvVars）
  proxy ? "",
}:
let
  version = "0.1.9.039";

  # 上游每个 release 的两个架构资产，sha256 分别钉住（值与上游 SHA256SUMS.txt 一致）。
  # 这两行是 update.sh 的固定锚点，改格式前先看 update.sh。
  outputHash_x86_64 = "9905ad6ded1be04643c58320359a67f5fd8e7f7c260eb2dcd6c81b81f97c3da5";
  outputHash_aarch64 = "d9f1c3d2236970c69075a70800ce7408ebbae024004458c46b8b24a3408474ca";

  isAarch64 = stdenv.hostPlatform.isAarch64;
  debArch = if isAarch64 then "arm64" else "amd64";

  url = "https://github.com/kukuvm/kuku-remote/releases/download/v${version}/KuKu-Remote-Lite-linux-${debArch}.deb";

  # 下载单独做成一个固定输出派生（FOD）：沙箱里只有它能联网。
  # 不用 fetchurl 而手写，是为了自己掌握「代理从哪来」——
  #   impureEnvVars 只列了 KUKU_REMOTE_PROXY 这类本包专属名字，
  #   别的包的派生根本没声明它们，所以用
  #     --option impure-env "KUKU_REMOTE_PROXY=socks5://127.0.0.1:1080"
  #   注入的值**只作用于 kuku-remote-lite**，不会影响同一次构建里其它包的下载
  #   （Nix 只把 impureEnvVars 里列出的变量交给对应的构建器）。
  #   注意这条要生效，调用方得启用 configurable-impure-env 实验特性；
  #   没启用时改地址请用包参数 proxy（`kuku-remote-lite-bin.override { proxy = "…"; }`）。
  # 优先级：KUKU_REMOTE_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）。
  src = stdenvNoCC.mkDerivation {
    # 这里必须用 name 而不是 pname/version：store 路径带 .deb 后缀便于排查，
    # 解包由下面自定义的 unpackPhase 处理（不靠 stdenv 猜格式）。
    name = "kuku-remote-lite-${version}-${debArch}.deb";

    outputHashMode = "flat"; # $out 就是那个 .deb 本体
    outputHashAlgo = "sha256";
    outputHash = if isAarch64 then outputHash_aarch64 else outputHash_x86_64;

    nativeBuildInputs = [ curl ];
    # 沙箱里没有 /etc/ssl，curl 得显式指向 CA 包
    SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";

    impureEnvVars = [
      "KUKU_REMOTE_PROXY"
      "proxy"
      "https_proxy"
      "all_proxy"
      "no_proxy"
    ];

    buildCommand = ''
      effective=${lib.escapeShellArg proxy}
      if [ -n "''${KUKU_REMOTE_PROXY:-}" ]; then effective="$KUKU_REMOTE_PROXY"
      elif [ -n "''${proxy:-}" ]; then effective="$proxy"
      elif [ -n "''${https_proxy:-}" ]; then effective="$https_proxy"
      elif [ -n "''${all_proxy:-}" ]; then effective="$all_proxy"
      fi

      proxy_args=()
      if [ -n "$effective" ]; then proxy_args=(--proxy "$effective"); fi

      echo "kuku-remote-lite-bin: 下载 ${url}（代理：''${effective:-不使用}）"
      curl --fail --location --retry 3 --retry-delay 2 --connect-timeout 20 \
        "''${proxy_args[@]}" \
        --output "$out" \
        ${lib.escapeShellArg url}
    '';
  };
in
stdenv.mkDerivation {
  pname = "kuku-remote-lite-bin";
  inherit version src;

  nativeBuildInputs = [
    autoPatchelfHook
    # deb 是 ar 归档（debian-binary + control.tar.xz + data.tar.xz），
    # stdenv 默认的 unpackPhase 不认 .deb，只能自己拆：ar 取成员、bsdtar 解 data.tar.*。
    binutils
    libarchive
  ];

  # Lite 版没有 GTK / WebKitGTK，DT_NEEDED 只有 libstdc++ / libgcc_s / glibc
  # （libdl / librt / libpthread / libm / libc）；autoPatchelfHook 把 libstdc++ / libgcc_s
  # 写进 RPATH。
  buildInputs = [
    stdenv.cc.cc.lib
  ];

  # 运行时 dlopen 的库（不在 DT_NEEDED 里，autoPatchelfHook 默认不会给它们写 RPATH）。
  # 名字取自二进制里的字符串与 deb 的 Depends / Recommends：
  #   libfontconfig.so.1（纯 CPU 界面文字渲染）
  #   libpipewire-0.3.so.0（Wayland 屏幕采集）
  #   libva.so.2 / libva-drm.so.2（VA-API 硬件编码）
  #   libavcodec.so.{58..62} / libavutil.so.{56..60}（ffmpeg 软件 / NVENC / VA-API 编码与解码；
  #   nixpkgs 默认 ffmpeg 9 的 soname 已是 63 / 61，不匹配，故用 ffmpeg_8）
  #   libwayland-client.so.0（Wayland）
  #   libEGL.so.1 / libGLESv2.so.2（libglvnd；EGL 渲染与 DMA-BUF detile）
  #   libgbm.so.1（DMA-BUF 采集）
  #   libX11(-xcb) / libxcb / libXext / libXfixes / libXcursor / libXi / libXtst（X11 采集、
  #   窗口与输入注入；libX11-xcb.so.1 由 libx11 提供）
  #   libxkbcommon.so.0 / libxkbcommon-x11.so.0（键盘布局）
  #   libei.so.1（Wayland portal RemoteDesktop 输入）
  #   libopus.so.0（远程音频）
  #   libpcsclite.so.1（智能卡；deb 的 Recommends）
  # 写进 RPATH（runtimeDependencies）而不是 wrapper 的 LD_LIBRARY_PATH：
  # 保持 bin/kuku-remote-lite 为 ELF 本体（上游会按 current_exe 定位自身）。
  # 注意 nixpkgs 里部分包是多输出（libva 默认是 dev、ffmpeg_8 默认是 bin、fontconfig/pcsclite
  # 的库在 lib 输出），必须用 lib.getLib 取真正带 .so 的那个输出。
  runtimeDependencies = map lib.getLib [
    fontconfig
    pipewire
    libva
    ffmpeg_8
    wayland
    libglvnd
    libgbm
    libx11
    libxcb
    libxext
    libxfixes
    libxcursor
    libxi
    libxtst
    libxkbcommon
    libei
    libopus
    pcsclite
  ];

  # NVIDIA 的 libcuda.so.1 / libnvidia-encode.so.1 与 VA-API 驱动在 NixOS 上位于
  # /run/opengl-driver/lib（不是 store 路径），用 appendRunpaths 写进 RPATH。
  appendRunpaths = [ "/run/opengl-driver/lib" ];

  # 发行包二进制保持原样，不再 strip
  dontStrip = true;

  # deb 不是 stdenv 认识的归档格式，替换默认解包。
  # 自定义 unpackPhase 不再自动 cd 到 sourceRoot，安装阶段显式回构建目录。
  unpackPhase = ''
    runHook preUnpack
    ${binutils}/bin/ar x "$src"
    ${libarchive}/bin/bsdtar -xf data.tar.*
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall
    cd "$NIX_BUILD_TOP"
    mkdir -p $out
    cp -a usr/. $out/
    runHook postInstall
  '';

  # desktop 里的 Exec 是 Debian 的 /usr/bin/kuku-remote-lite，改成 store 绝对路径；
  # Icon / StartupWMClass / Categories 原样保留。
  postInstall = ''
    sed -i \
      "s|^Exec=/usr/bin/kuku-remote-lite$|Exec=$out/bin/kuku-remote-lite|" \
      "$out/share/applications/kuku-remote-lite.desktop"
  '';

  meta = {
    description = "Lightweight CPU-rendered KuKu Remote desktop host and controller (prebuilt release)";
    homepage = "https://remote.kukuvm.com";
    license = lib.licenses.agpl3Only;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "kuku-remote-lite";
  };
}
