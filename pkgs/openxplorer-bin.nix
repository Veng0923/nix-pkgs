# OpenXplorer 的预编译包：nixpkgs 未收录，本仓库照上游 release 的 Debian 包转写。
# 上游（AKolenda/openxplorer）是 Rust + GTK 4 + GIO/GVfs 写的 Windows 11 风格文件管理器。
# 早期 release 会同时发 x86_64 的 Arch 包（openxplorer-<版本>-1-x86_64.pkg.tar.zst），
# 但 2.1.10 起不再发 Arch 资产，只剩 Debian 包（openxplorer_<版本>_all.deb；
# 虽然写着 Architecture: all，内容仍只有 x86_64 二进制）。deb 里是 /opt/openxplorer
# 的 bin/、libexec/ 与 /usr 下的 share/、lib/，所以解包后摊平到 $out 的 bin/、libexec/、
# share/、lib/，只做「补动态库 + 改写 desktop / dbus / polkit 里的绝对路径」，不编译。
# 上游只发 x86_64 二进制，不导出 aarch64。
# 许可证 AGPL-3.0-only；包里同时带 Rust 依赖的许可证（share/doc/openxplorer）。
{
  lib,
  stdenv,
  stdenvNoCC,
  curl,
  cacert,
  binutils,
  libarchive,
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
  version = "2.1.10";

  url = "https://github.com/AKolenda/openxplorer/releases/download/v${version}/openxplorer_${version}_all.deb";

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
    # 这里必须用 name 而不是 pname/version：store 路径带 .deb 后缀便于排查，
    # 解包由下面自定义的 unpackPhase 处理（不靠 stdenv 猜格式）。
    # 文件名与上游资产一致，nix-store --add-fixed 预置时路径也能对得上。
    name = "openxplorer_${version}_all.deb";

    outputHashMode = "flat"; # $out 就是那个 .deb 本体
    outputHashAlgo = "sha256";
    # 上游 release 资产的 sha256（由 update.sh 下载重算核对）
    outputHash = "02a736c995f43300ae6024e34304de04d34f63b883a2d4c6d54507324d0bebb7";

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

  nativeBuildInputs = [
    autoPatchelfHook
    # deb 是 ar 归档（debian-binary + control.tar.gz + data.tar.*），
    # stdenv 默认的 unpackPhase 不认 .deb，只能自己拆：ar 取成员、bsdtar 解 data.tar.*。
    binutils
    libarchive
    # GTK 4 程序的 GSettings schema / gdk-pixbuf loader / GIO 模块 / GStreamer
    # 插件路径由 wrapGAppsHook4 生成的包装二进制补齐；main 二进制因此变成执行
    # `.openxplorer-wrapped` 的包装器（见下面 admin-delete 助手路径的说明）。
    wrapGAppsHook4
  ];

  # 依赖表取自上游 deb 的 Depends 与 ELF 实测（readelf -d 的 DT_NEEDED）：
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

  # deb 不是 stdenv 认识的归档格式，替换默认解包。
  unpackPhase = ''
    runHook preUnpack
    ${binutils}/bin/ar x "$src"
    ${libarchive}/bin/bsdtar -xf data.tar.*
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall
    cd "$NIX_BUILD_TOP"
    mkdir -p $out/bin $out/libexec
    # deb 把程序装在 /opt/openxplorer（bin/ 与 libexec/），/usr/bin 下只是指向它的相对
    # 符号链接；Arch 包原本直接放在 usr/ 下，这里摊平到 $out/bin、$out/libexec，
    # 保持与旧包相同的布局（也方便 wrapGAppsHook4 包装 bin/openxplorer）。
    cp -a opt/openxplorer/bin/. $out/bin/
    ln -s openxplorer $out/bin/winspace
    ln -s openxplorer-mount-share $out/bin/winspace-mount-share
    cp -a opt/openxplorer/libexec/openxplorer-admin-delete $out/libexec/
    # usr/share 与 usr/lib（systemd 用户环境生成器）原样复制。
    cp -a usr/share usr/lib $out/
    # Debian 自更新助手是 apt-get 包装，NixOS 上用不了；对应的 polkit action 与
    # polkit 规则模板也一起删掉（Arch 包本来就不带它们）。
    rm -f "$out/libexec/openxplorer-install-update" \
          "$out/share/polkit-1/actions/io.winspace.Development.install-update.policy" \
          "$out/share/openxplorer/install-update.rules"
    rmdir "$out/share/openxplorer" 2>/dev/null || true
    runHook postInstall
  '';

  postInstall = ''
    # 主程序用 current_exe() 找管理员永久删除助手（openxplorer-admin-delete）：
    #   候选 1：<prefix>/libexec/<程序文件名>/openxplorer-admin-delete
    #   候选 2：<prefix>/libexec/openxplorer-admin-delete
    # deb 已经把它放在 libexec/ 下；wrapGAppsHook4 包装后 current_exe 的文件名变成
    # `.openxplorer-wrapped`，候选 1 不再匹配，但候选 2 正好命中，不用挪文件。
    # 只需把 polkit action 里的 exec.path 从 /opt/openxplorer/... 改成 store 路径
    # （pkexec 按它匹配助手，包装后的 openxplorer-admin-delete 本身也是该路径上的可执行包装器）。
    sed -i \
      "s|/opt/openxplorer/libexec/openxplorer-admin-delete|$out/libexec/openxplorer-admin-delete|g" \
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
