# OpenXplorer 的预编译包：nixpkgs 未收录，本仓库照上游 release 的 Arch 包转写。
# 上游（AKolenda/openxplorer）是 Rust + GTK 4 + GIO/GVfs 写的 Windows 11 风格文件管理器。
# 每个 release 发 x86_64 的 Arch 包（openxplorer-<版本>-1-x86_64.pkg.tar.zst，里面已经是
# 编译好的 usr/ 树），所以只做「解包 + 补动态库 + 改写 desktop / dbus / polkit 里的绝对路径」，
# 不编译。上游只发 x86_64 资产，不导出 aarch64。
# 许可证 AGPL-3.0-only；包里同时带 Rust 依赖的许可证（share/licenses/openxplorer）。
{
  lib,
  stdenv,
  stdenvNoCC,
  curl,
  cacert,
  zstd,
  autoPatchelfHook,
  wrapGAppsHook4,
  glib,
  gtk4,
  pango,
  gdk-pixbuf,
  cairo,
  graphene,
  gst_all_1,
  gvfs,
  libsoup_3,
  sqlite,
  # 下载代理：默认空串 = 不用代理（直连、或系统级走 TUN 时都不该再叠一层代理）。
  # 只有调用方**注入**代理时才走代理，两种注入方式：
  #   1) 包参数：`openxplorer-bin.override { proxy = "socks5://127.0.0.1:7897"; }`
  #   2) 环境变量：OPENXPLORER_PROXY / https_proxy / all_proxy（见下面 src 的 impureEnvVars）
  proxy ? "",
}:
let
  version = "2.1.7";

  url = "https://github.com/AKolenda/openxplorer/releases/download/v${version}/openxplorer-${version}-1-x86_64.pkg.tar.zst";

  # 下载单独做成一个固定输出派生（FOD）：沙箱里只有它能联网。
  # 不用 fetchurl 而手写，是为了自己掌握「代理从哪来」——
  #   impureEnvVars 只列了 OPENXPLORER_PROXY 这类本包专属名字，
  #   别的包的派生根本没声明它们，所以用
  #     --option impure-env "OPENXPLORER_PROXY=socks5://127.0.0.1:1080"
  #   注入的值**只作用于 openxplorer**，不会影响同一次构建里其它包的下载
  #   （Nix 只把 impureEnvVars 里列出的变量交给对应的构建器）。
  #   注意这条要生效，调用方得启用 configurable-impure-env 实验特性；
  #   没启用时改地址请用包参数 proxy（`openxplorer-bin.override { proxy = "…"; }`）。
  # 优先级：OPENXPLORER_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）。
  src = stdenvNoCC.mkDerivation {
    # 这里必须用 name 而不是 pname/version：store 路径带 .pkg.tar.zst 后缀便于排查；
    # 外层 stdenv 的 unpackPhase 靠后缀识别压缩格式（zstd 在 PATH 上）。
    name = "openxplorer-${version}-1-x86_64.pkg.tar.zst";

    outputHashMode = "flat"; # $out 就是那个 .pkg.tar.zst 本体
    outputHashAlgo = "sha256";
    # 上游 release 资产的 sha256（由 update.sh 下载重算核对）
    outputHash = "3bb81f4380d848a52bbb715eaa40b11746523bb54693299e6e497c01fb5920f7";

    nativeBuildInputs = [ curl ];
    # 沙箱里没有 /etc/ssl，curl 得显式指向 CA 包
    SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";

    impureEnvVars = [
      "OPENXPLORER_PROXY"
      "proxy"
      "https_proxy"
      "all_proxy"
      "no_proxy"
    ];

    buildCommand = ''
      effective=${lib.escapeShellArg proxy}
      if [ -n "''${OPENXPLORER_PROXY:-}" ]; then effective="$OPENXPLORER_PROXY"
      elif [ -n "''${proxy:-}" ]; then effective="$proxy"
      elif [ -n "''${https_proxy:-}" ]; then effective="$https_proxy"
      elif [ -n "''${all_proxy:-}" ]; then effective="$all_proxy"
      fi

      proxy_args=()
      if [ -n "$effective" ]; then proxy_args=(--proxy "$effective"); fi

      echo "openxplorer-bin: 下载 ${url}（代理：''${effective:-不使用}）"
      curl --fail --location --retry 3 --retry-delay 2 --connect-timeout 20 \
        "''${proxy_args[@]}" \
        --output "$out" \
        ${lib.escapeShellArg url}
    '';
  };
in
stdenv.mkDerivation {
  pname = "openxplorer-bin";
  inherit version src;

  # 包内没有单一顶层目录（usr/ 加上隐藏的 .PKGINFO/.MTREE/.BUILDINFO），unpackPhase 会把
  # 唯一的可见目录 usr 当成 sourceRoot，所以显式钉成当前目录。
  sourceRoot = ".";

  nativeBuildInputs = [
    autoPatchelfHook
    # unpackPhase 靠 GNU tar 自己识别压缩格式，zstd 得在 PATH 上
    zstd
    # GTK 4 程序的 GSettings schema / gdk-pixbuf loader / GIO 模块 / GStreamer
    # 插件路径由 wrapGAppsHook4 生成的包装二进制补齐；main 二进制因此变成执行
    # `.openxplorer-wrapped` 的包装器（见下面 admin-delete 助手路径的说明）。
    wrapGAppsHook4
  ];

  # 依赖表取自上游 PKGBUILD 的 depends 与 ELF 实测（readelf -d 的 DT_NEEDED）：
  #   libgtk-4 / libpango / libgdk_pixbuf / libcairo / libgraphene / libgio / libgobject /
  #   libglib / libgstpbutils / libgstreamer / libsoup-3 / libsqlite3 / libgcc_s / libm / libc。
  # autoPatchelfHook 会把它们写进 RPATH（只装真实 ELF，不靠 LD_LIBRARY_PATH）。
  buildInputs = [
    glib
    gtk4
    pango
    gdk-pixbuf
    cairo
    graphene
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    # gvfs 提供 GIO 模块（libgvfsdbus.so，经 wrapGAppsHook4 的 GIO_EXTRA_MODULES）
    # 与挂载定义（share/gvfs/mounts，下面 postInstall 补进 XDG_DATA_DIRS）；
    # NixOS 侧还需要 services.gvfs.enable = true 才会起 gvfsd / dbus 激活。
    gvfs
    libsoup_3
    sqlite
    stdenv.cc.cc.lib
  ];

  # 发行包的二进制已经 strip 过，再 strip 一遍只会报错
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -a usr/. $out/
    runHook postInstall
  '';

  postInstall = ''
    # 主程序用 current_exe() 找管理员永久删除助手（openxplorer-admin-delete）：
    #   候选 1：<prefix>/libexec/<程序文件名>/openxplorer-admin-delete
    #   候选 2：<prefix>/libexec/openxplorer-admin-delete
    # 上游 Arch 包放在 libexec/openxplorer/；wrapGAppsHook4 包装后 current_exe 的
    # 文件名变成 `.openxplorer-wrapped`，候选 1 不再匹配，所以把它挪到候选 2 的位置，
    # 并把 polkit action 里的 exec.path 同步改成 store 路径（pkexec 按它匹配助手，
    # 包装后的 openxplorer-admin-delete 本身也是这个路径上的可执行包装器）。
    mkdir -p "$out/libexec"
    mv "$out/libexec/openxplorer/openxplorer-admin-delete" "$out/libexec/openxplorer-admin-delete"
    rmdir "$out/libexec/openxplorer"
    sed -i \
      "s|/usr/libexec/openxplorer/openxplorer-admin-delete|$out/libexec/openxplorer-admin-delete|g" \
      "$out/share/polkit-1/actions/io.winspace.Development.policy"

    # desktop 里的裸 `openxplorer`（含 --new-window / --windows / --settings 三个快捷动作）
    # 改成 store 绝对路径，%U 参数原样保留；TryExec 也一起改。
    sed -i \
      -e "s|^Exec=openxplorer|Exec=$out/bin/openxplorer|" \
      -e "s|^TryExec=openxplorer$|TryExec=$out/bin/openxplorer|" \
      "$out/share/applications/io.winspace.Development.desktop"

    # D-Bus 会话激活文件里的 /usr/bin/openxplorer 改成 store 绝对路径。
    sed -i \
      "s|^Exec=/usr/bin/openxplorer|Exec=$out/bin/openxplorer|" \
      "$out/share/dbus-1/services/io.winspace.Development.service"

    # wrapGAppsHook4 会把 buildInputs 里各包的 GIO 模块（gvfs 的 libgvfsdbus.so）
    # 加进 GIO_EXTRA_MODULES，但不会把 gvfs 的 share 加进 XDG_DATA_DIRS；
    # 补上它，GIO 才能找到 gvfs 的 /gvfs/mounts/*.mount 等数据。
    gappsWrapperArgs+=(--prefix XDG_DATA_DIRS : "${gvfs}/share")
  '';

  meta = {
    description = "Windows 11 File Explorer-inspired file manager for Linux, built with GTK 4 (prebuilt release)";
    homepage = "https://openxplorer.app";
    license = lib.licenses.agpl3Only;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "openxplorer";
  };
}
