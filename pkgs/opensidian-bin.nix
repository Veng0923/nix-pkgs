# Opensidian 的预编译包：nixpkgs 未收录，本仓库照上游 release 的 Debian 包转写。
# 上游（jpzk/opensidian）是 Rust + Tauri 2（GTK 3 / WebKitGTK 4.1）写的 vault 兼容
# Markdown 笔记应用（图谱 / canvas / 社区插件，直接打开 Obsidian vault，
# GPL-3.0-or-later）。每个 release 发 Linux 的 deb / rpm / AppImage / flatpak，
# 这里取 FHS 布局的 deb（opensidian-<版本>-<x86_64|aarch64>.deb，deb 装的就是与
# AppImage 字节一致的同一份二进制，UI 资产全部内嵌），只做
# 「解包 + 补动态库 + 改写 desktop 的 Exec」，不编译。
# 支持 x86_64-linux 与 aarch64-linux：按 stdenv.hostPlatform 选对应架构的 deb。
#
# glibc 门限：上游在 Ubuntu 26 上构建，二进制符号要求 GLIBC_2.43
# （deb control 里的 libc6 >= 2.39 低报了）；本仓库 flake 钉的 nixos-26.11 是
# glibc 2.44，消费方 follows 同一份 nixpkgs 时没问题，
# 但拿老 nixpkgs（glibc < 2.43）挂这个 overlay 会在运行时报符号缺失。
{
  lib,
  stdenv,
  stdenvNoCC,
  curl,
  cacert,
  binutils,
  libarchive,
  autoPatchelfHook,
  wrapGAppsHook3,
  glib,
  gtk3,
  gdk-pixbuf,
  cairo,
  dbus,
  webkitgtk_4_1,
  libsoup_3,
  gst_all_1,
  # 下载代理：默认空串 = 不用代理（直连、或系统级走 TUN 时都不该再叠一层代理）。
  # 只有调用方**注入**代理时才走代理，两种注入方式：
  #   1) 包参数：`opensidian-bin.override { proxy = "socks5://127.0.0.1:7897"; }`
  #   2) 环境变量：OPENSIDIAN_PROXY / https_proxy / all_proxy（见下面 src 的 impureEnvVars）
  proxy ? "",
}:
let
  version = "1.0.1";

  # 上游每个 release 的两个架构资产，sha256 分别钉住（值与上游 release 的
  # GitHub API asset digest / SHA256SUMS 一致）。
  # 这两行是 update.sh 的固定锚点，改格式前先看 update.sh。
  outputHash_x86_64 = "8ac40df4c4c2e93dfac4477eb3f24785239bea25a5511c9387d4f31817fd1d68";
  outputHash_aarch64 = "84d723e402a12575cce3e3dc2d106a1ada0d1bd839a37aecc78b6f2b458d3ace";

  isAarch64 = stdenv.hostPlatform.isAarch64;
  # 上游资产名用的是 x86_64 / aarch64（不是 amd64 / arm64）
  debArch = if isAarch64 then "aarch64" else "x86_64";

  url = "https://github.com/jpzk/opensidian/releases/download/v${version}/opensidian-${version}-${debArch}.deb";

  # 下载单独做成一个固定输出派生（FOD）：沙箱里只有它能联网。
  # 不用 fetchurl 而手写，是为了自己掌握「代理从哪来」——
  #   impureEnvVars 只列了 OPENSIDIAN_PROXY 这类本包专属名字，
  #   别的包的派生根本没声明它们，所以用
  #     --option impure-env "OPENSIDIAN_PROXY=socks5://127.0.0.1:1080"
  #   注入的值**只作用于 opensidian**，不会影响同一次构建里其它包的下载
  #   （Nix 只把 impureEnvVars 里列出的变量交给对应的构建器）。
  #   注意这条要生效，调用方得启用 configurable-impure-env 实验特性；
  #   没启用时改地址请用包参数 proxy（`opensidian-bin.override { proxy = "…"; }`）。
  # 优先级：OPENSIDIAN_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）。
  src = stdenvNoCC.mkDerivation {
    # 这里必须用 name 而不是 pname/version：store 路径带 .deb 后缀便于排查，
    # 解包由下面自定义的 unpackPhase 处理（不靠 stdenv 猜格式）。
    # 文件名与上游资产一致，nix-store --add-fixed 预置时路径也能对得上。
    name = "opensidian-${version}-${debArch}.deb";

    outputHashMode = "flat"; # $out 就是那个 .deb 本体
    outputHashAlgo = "sha256";
    outputHash = if isAarch64 then outputHash_aarch64 else outputHash_x86_64;

    nativeBuildInputs = [ curl ];
    # 沙箱里没有 /etc/ssl，curl 得显式指向 CA 包
    SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";

    impureEnvVars = [
      "OPENSIDIAN_PROXY"
      "proxy"
      "https_proxy"
      "all_proxy"
      "no_proxy"
    ];

    buildCommand = ''
      effective=${lib.escapeShellArg proxy}
      if [ -n "''${OPENSIDIAN_PROXY:-}" ]; then effective="$OPENSIDIAN_PROXY"
      elif [ -n "''${proxy:-}" ]; then effective="$proxy"
      elif [ -n "''${https_proxy:-}" ]; then effective="$https_proxy"
      elif [ -n "''${all_proxy:-}" ]; then effective="$all_proxy"
      fi

      proxy_args=()
      if [ -n "$effective" ]; then proxy_args=(--proxy "$effective"); fi

      echo "opensidian-bin: 下载 ${url}（代理：''${effective:-不使用}）"
      curl --fail --location --retry 3 --retry-delay 2 --connect-timeout 20 \
        "''${proxy_args[@]}" \
        --output "$out" \
        ${lib.escapeShellArg url}
    '';
  };
in
stdenv.mkDerivation {
  pname = "opensidian-bin";
  inherit version src;

  nativeBuildInputs = [
    autoPatchelfHook
    # deb 是 ar 归档（debian-binary + control.tar.* + data.tar.*），
    # stdenv 默认的 unpackPhase 不认 .deb，只能自己拆：ar 取成员、bsdtar 解 data.tar.*。
    binutils
    libarchive
    # GTK 3 / WebKitGTK 程序的 GSettings schema / gdk-pixbuf loader / GIO 模块 /
    # GStreamer 插件路径由 wrapGAppsHook3 生成的包装脚本补齐；main 二进制因此变成
    # 执行 `.opensidian-wrapped` 的包装器。
    wrapGAppsHook3
  ];

  # 依赖表取自上游 deb 的 Depends 与两架构 ELF 实测（readelf -d 的 DT_NEEDED）：
  #   libpangocairo / libgdk-3 / libpango / libgdk_pixbuf / libcairo（aarch64 还有一条
  #   libcairo-gobject，同由 cairo 提供）/ libgobject / libglib / libgio / libdbus-1 /
  #   libwebkit2gtk-4.1 / libgtk-3 / libsoup-3 / libjavascriptcoregtk-4.1 / libgcc_s。
  # 本包 DT_NEEDED 没有 libwayland-client（与 openidea 不同），wayland 由 webkitgtk 传递；
  # 无托盘、二进制里也没有 appindicator 字符串，不放 libayatana-appindicator。
  # autoPatchelfHook 会把它们写进 RPATH（只装真实 ELF，不靠 LD_LIBRARY_PATH）。
  buildInputs = [
    glib
    gtk3
    gdk-pixbuf
    cairo
    dbus
    webkitgtk_4_1
    libsoup_3
    # WebKit 的媒体栈（上游 deb 的 Depends 有 gstreamer1.0-plugins-good；
    # 这里 base + gstreamer 与 openidea 同构，解码插件由 wrapGAppsHook 环境补）
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    stdenv.cc.cc.lib
  ];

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

  # desktop 里的裸 `opensidian` 改成 store 绝对路径；
  # Icon / StartupWMClass / Categories 原样保留。
  postInstall = ''
    sed -i \
      -e "s|^Exec=opensidian$|Exec=$out/bin/opensidian|" \
      "$out/share/applications/com.madewithtea.opensidian.desktop"
  '';

  meta = {
    description = "Privacy-first, open-source markdown PKM tool with graphs, canvas and community plugins (prebuilt release)";
    homepage = "https://github.com/jpzk/opensidian";
    license = lib.licenses.gpl3Plus;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "opensidian";
  };
}
