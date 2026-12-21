# OpenIDEA 的预编译包：nixpkgs 未收录，本仓库照上游 release 的 Debian 包转写。
# 上游（l0ng-ai/openidea）是 Rust + Tauri 2（GTK 3 / WebKitGTK 4.1）写的 IDE
# （IntelliJ IDEA 风格键位 / 工具窗口，Apache-2.0）。每个 release 发 Linux 的
# deb / rpm / AppImage，这里取 FHS 布局的 deb
# （OpenIDEA_<版本>_amd64.deb / OpenIDEA_<版本>_arm64.deb），只做
# 「解包 + 补动态库 + 改写 desktop 的 Exec」，不编译。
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
  wrapGAppsHook3,
  glib,
  gtk3,
  gdk-pixbuf,
  cairo,
  dbus,
  wayland,
  webkitgtk_4_1,
  libsoup_3,
  libayatana-appindicator,
  gst_all_1,
  # 下载代理：默认空串 = 不用代理（直连、或系统级走 TUN 时都不该再叠一层代理）。
  # 只有调用方**注入**代理时才走代理，两种注入方式：
  #   1) 包参数：`openidea-bin.override { proxy = "socks5://127.0.0.1:7897"; }`
  #   2) 环境变量：OPENIDEA_PROXY / https_proxy / all_proxy（见下面 src 的 impureEnvVars）
  proxy ? "",
}:
let
  version = "0.1.62";

  # 上游每个 release 的两个架构资产，sha256 分别钉住（值与上游 release 的
  # latest.json / GitHub API asset digest 一致）。
  # 这两行是 update.sh 的固定锚点，改格式前先看 update.sh。
  outputHash_x86_64 = "12b67d2bb57a7b80d8e6995c976f610a1c499d4b5609cf3b80ec214e9d7d8b56";
  outputHash_aarch64 = "62ffd20a57365cf27e5bd66b17d5590e57620f08717319fdf8093062e58824fd";

  isAarch64 = stdenv.hostPlatform.isAarch64;
  debArch = if isAarch64 then "arm64" else "amd64";

  url = "https://github.com/l0ng-ai/openidea/releases/download/v${version}/OpenIDEA_${version}_${debArch}.deb";

  # 下载单独做成一个固定输出派生（FOD）：沙箱里只有它能联网。
  # 不用 fetchurl 而手写，是为了自己掌握「代理从哪来」——
  #   impureEnvVars 只列了 OPENIDEA_PROXY 这类本包专属名字，
  #   别的包的派生根本没声明它们，所以用
  #     --option impure-env "OPENIDEA_PROXY=socks5://127.0.0.1:1080"
  #   注入的值**只作用于 openidea**，不会影响同一次构建里其它包的下载
  #   （Nix 只把 impureEnvVars 里列出的变量交给对应的构建器）。
  #   注意这条要生效，调用方得启用 configurable-impure-env 实验特性；
  #   没启用时改地址请用包参数 proxy（`openidea-bin.override { proxy = "…"; }`）。
  # 优先级：OPENIDEA_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）。
  src = stdenvNoCC.mkDerivation {
    # 这里必须用 name 而不是 pname/version：store 路径带 .deb 后缀便于排查，
    # 解包由下面自定义的 unpackPhase 处理（不靠 stdenv 猜格式）。
    # 文件名与上游资产一致，nix-store --add-fixed 预置时路径也能对得上。
    name = "OpenIDEA_${version}_${debArch}.deb";

    outputHashMode = "flat"; # $out 就是那个 .deb 本体
    outputHashAlgo = "sha256";
    outputHash = if isAarch64 then outputHash_aarch64 else outputHash_x86_64;

    nativeBuildInputs = [ curl ];
    # 沙箱里没有 /etc/ssl，curl 得显式指向 CA 包
    SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";

    impureEnvVars = [
      "OPENIDEA_PROXY"
      "proxy"
      "https_proxy"
      "all_proxy"
      "no_proxy"
    ];

    buildCommand = ''
      effective=${lib.escapeShellArg proxy}
      if [ -n "''${OPENIDEA_PROXY:-}" ]; then effective="$OPENIDEA_PROXY"
      elif [ -n "''${proxy:-}" ]; then effective="$proxy"
      elif [ -n "''${https_proxy:-}" ]; then effective="$https_proxy"
      elif [ -n "''${all_proxy:-}" ]; then effective="$all_proxy"
      fi

      proxy_args=()
      if [ -n "$effective" ]; then proxy_args=(--proxy "$effective"); fi

      echo "openidea-bin: 下载 ${url}（代理：''${effective:-不使用}）"
      curl --fail --location --retry 3 --retry-delay 2 --connect-timeout 20 \
        "''${proxy_args[@]}" \
        --output "$out" \
        ${lib.escapeShellArg url}
    '';
  };
in
stdenv.mkDerivation {
  pname = "openidea-bin";
  inherit version src;

  nativeBuildInputs = [
    autoPatchelfHook
    # deb 是 ar 归档（debian-binary + control.tar.gz + data.tar.gz），
    # stdenv 默认的 unpackPhase 不认 .deb，只能自己拆：ar 取成员、bsdtar 解 data.tar.*。
    binutils
    libarchive
    # GTK 3 / WebKitGTK 程序的 GSettings schema / gdk-pixbuf loader / GIO 模块 /
    # GStreamer 插件路径由 wrapGAppsHook3 生成的包装脚本补齐；main 二进制因此变成
    # 执行 `.openidea-wrapped` 的包装器。
    wrapGAppsHook3
  ];

  # 依赖表取自上游 deb 的 Depends 与 ELF 实测（readelf -d 的 DT_NEEDED）：
  #   libwayland-client / libgdk-3 / libgdk_pixbuf / libcairo / libgobject /
  #   libglib / libgio / libdbus-1 / libwebkit2gtk-4.1 / libgtk-3 / libsoup-3 /
  #   libjavascriptcoregtk-4.1 / libgcc_s。
  # autoPatchelfHook 会把它们写进 RPATH（只装真实 ELF，不靠 LD_LIBRARY_PATH）。
  buildInputs = [
    glib
    gtk3
    gdk-pixbuf
    cairo
    dbus
    wayland
    webkitgtk_4_1
    libsoup_3
    # libgsttauriasset.so（Tauri 的 asset:// 媒体 GStreamer 插件）的 DT_NEEDED
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    stdenv.cc.cc.lib
  ];

  # 托盘图标用 dlopen 加载 libayatana-appindicator3.so.1（不在 DT_NEEDED 里，
  # autoPatchelfHook 默认不会把它写进 RPATH）。放进 runtimeDependencies 写进 RPATH，
  # 保持 bin/openidea 的 ELF 本体（实际是 `.openidea-wrapped`）不靠 LD_LIBRARY_PATH。
  runtimeDependencies = map lib.getLib [ libayatana-appindicator ];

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

  # desktop 里的裸 `openidea`（含 --new-window 快捷动作）改成 store 绝对路径；
  # Icon / StartupWMClass / Categories 原样保留。
  postInstall = ''
    sed -i \
      -e "s|^Exec=openidea$|Exec=$out/bin/openidea|" \
      -e "s|^Exec=openidea --new-window$|Exec=$out/bin/openidea --new-window|" \
      "$out/share/applications/OpenIDEA.desktop"
  '';

  meta = {
    description = "The IDE you know, rebuilt in Rust — IntelliJ IDEA-style IDE (prebuilt release)";
    homepage = "https://openidea.sh";
    license = lib.licenses.asl20;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "openidea";
  };
}
