# Bennu 文件管理器（Rust + Iced）的预编译包：nixpkgs 未收录，本仓库照 AUR 的 bennu-bin 转写。
# 上游发布的是编译好的 usr/ 树（不是源码），所以只做「解包 + 补动态库 + 改死路径」，不编译。
# 发行包只出 x86_64。
{
  lib,
  stdenv,
  stdenvNoCC,
  curl,
  cacert,
  autoPatchelfHook,
  makeWrapper,
  acl,
  alsa-lib,
  dav1d,
  fontconfig,
  glib,
  gvfs,
  libjpeg_turbo,
  libnotify,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxkbcommon,
  vulkan-loader,
  wayland,
  # 下载代理：默认空串 = 不用代理（直连、或系统级走 TUN 时都不该再叠一层代理）。
  # 只有调用方**注入**代理时才走代理，两种注入方式：
  #   1) 包参数：`bennu-bin.override { proxy = "socks5://127.0.0.1:7897"; }`
  #   2) 环境变量：BENNU_PROXY / https_proxy / all_proxy（见下面 src 的 impureEnvVars）
  proxy ? "",
}:
let
  version = "0.6.2";

  # 这些库不在 ELF 的 DT_NEEDED 里，是 winit / iced / wgpu 运行时 dlopen 的：
  #   libwayland-client.so.0 / libwayland-cursor.so.0 / libwayland-egl.so.1（wayland）
  #   libxkbcommon.so.0、libX11/libxcb/libXcursor/libXi、libvulkan.so.1、fontconfig
  # autoPatchelfHook 只按 DT_NEEDED 解析并写 RPATH，把它们放进 buildInputs 并不能让
  # dlopen 找到 —— 必须经 LD_LIBRARY_PATH（见下面 postInstall 的 wrapProgram）。
  dlopenLibs = [
    wayland
    libxkbcommon
    libx11
    libxcb
    libxcursor
    libxi
    vulkan-loader
    fontconfig
  ];
  url = "https://github.com/nsjsv/Bennu/releases/download/v${version}/bennu-${version}-x86_64.tar.xz";

  # 下载单独做成一个固定输出派生（FOD）：沙箱里只有它能联网。
  # 这里不用 fetchurl 而手写，是为了自己掌握「代理从哪来」——
  #   impureEnvVars 只列了 BENNU_PROXY / proxy 这类 bennu 专属名字，
  #   别的包的派生根本没声明它们，所以用
  #     --option impure-env "BENNU_PROXY=socks5://127.0.0.1:1080"
  #   注入的值**只作用于 bennu**，不会影响同一次构建里其它包的下载
  #   （Nix 只把 impureEnvVars 里列出的变量交给对应的构建器）。
  #   注意这条要生效，调用方得启用 configurable-impure-env 实验特性；
  #   没启用时改地址请用包参数 proxy（`bennu-bin.override { proxy = "…"; }`）。
  # 优先级：BENNU_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）。
  src = stdenvNoCC.mkDerivation {
    # 这里必须用 name 而不是 pname/version：store 路径要带 .tar.xz 后缀，
    # 否则外层 stdenv 的 unpackPhase 认不出压缩格式，报
    # "do not know how to unpack source archive"。
    name = "bennu-${version}-x86_64.tar.xz";

    outputHashMode = "flat"; # $out 就是那个 .tar.xz 本体
    outputHashAlgo = "sha256";
    # 与 AUR bennu-bin 的 sha256sums_x86_64 一致（已下载核对）
    outputHash = "117cd4c1fb2b2abe1e885a49f42baede6c4a8ea02004ef9e8d8c2b21810b831b";

    nativeBuildInputs = [ curl ];
    # 沙箱里没有 /etc/ssl，curl 得显式指向 CA 包
    SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";

    impureEnvVars = [
      "BENNU_PROXY"
      "proxy"
      "https_proxy"
      "all_proxy"
      "no_proxy"
    ];

    buildCommand = ''
      effective=${lib.escapeShellArg proxy}
      if [ -n "''${BENNU_PROXY:-}" ]; then effective="$BENNU_PROXY"
      elif [ -n "''${proxy:-}" ]; then effective="$proxy"
      elif [ -n "''${https_proxy:-}" ]; then effective="$https_proxy"
      elif [ -n "''${all_proxy:-}" ]; then effective="$all_proxy"
      fi

      proxy_args=()
      if [ -n "$effective" ]; then proxy_args=(--proxy "$effective"); fi

      echo "bennu-bin: 下载 ${url}（代理：''${effective:-不使用}）"
      curl --fail --location --retry 3 --retry-delay 2 --connect-timeout 20 \
        "''${proxy_args[@]}" \
        --output "$out" \
        ${lib.escapeShellArg url}
    '';
  };
in
stdenv.mkDerivation {
  pname = "bennu-bin";
  inherit version src;

  sourceRoot = "bennu-${version}-x86_64";

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];

  # 依赖表取自 AUR PKGBUILD 的 depends：
  #   alsa-lib / glib / acl / libjpeg-turbo / dav1d 是 ELF 里 DT_NEEDED 直接要的，
  #   autoPatchelfHook 会把它们写进 RPATH；wayland / libX11 等 dlopen 的库见上面的
  #   dlopenLibs（靠 wrapper 的 LD_LIBRARY_PATH，不靠 RPATH）。
  # libjpeg 要开 JPEG8：上游按 v8 ABI 编译（libjpeg.so.8），而 nixpkgs 的 libjpeg_turbo
  # 默认出 libjpeg.so.62，不开的话 bennu-decoder 起不来、预览全废。
  #
  # gvfs：对应 Arch 的 gvfs-smb（nixpkgs 没有拆成独立包，gvfs 默认带 Samba 后端，
  # 提供 gvfsd-smb / gvfsd-smb-browse 与 smb.mount）。bennu 通过 GIO 挂载 smb://，
  # 必须让 GLib 找到 gvfs 的 GIO 模块（libgvfsdbus.so）和 D-Bus/挂载定义，
  # 所以下面 postInstall 的 wrapper 会补 GIO_EXTRA_MODULES 与 XDG_DATA_DIRS。
  buildInputs = [
    acl
    alsa-lib
    dav1d
    fontconfig
    glib
    gvfs
    (libjpeg_turbo.override { enableJpeg8 = true; })
    libnotify
    libx11
    libxcb
    libxcursor
    libxi
    libxkbcommon
    vulkan-loader
    wayland
  ];

  # 发行包的二进制已经 strip 过，再 strip 一遍只会报错
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -a usr/. $out/
    runHook postInstall
  '';

  # dbus 服务与 systemd 用户单元里写死了 Arch 的 /usr 前缀（/usr/bin/bennu、
  # /usr/lib/bennu/bennu-searchd），NixOS 上没有 /usr，改成 store 路径。
  # 另外给每个可执行文件套一层 wrapper：
  #   - LD_LIBRARY_PATH：否则 dlopen 找不到 libwayland-client，启动即 panic：
  #     WaylandError(Connection(NoWaylandLib))；
  #   - GIO_EXTRA_MODULES：让 GLib 加载 gvfs 的 libgvfsdbus.so，smb:// 才能走 gvfs；
  #   - XDG_DATA_DIRS：让 gvfsd 能找到 gvfs 自带的 D-Bus 服务文件和 /gvfs/mounts/*.mount。
  # 若系统级服务没开，NixOS 侧还需要 `services.gvfs.enable = true`（dbus/systemd 接线）。
  postInstall = ''
    find $out/share/dbus-1 $out/lib/systemd -name '*.service' -exec \
      sed -i -e "s|/usr/bin/bennu|$out/bin/bennu|g" \
             -e "s|/usr/lib/bennu/|$out/lib/bennu/|g" {} +

    for exe in "$out"/bin/* "$out"/lib/bennu/*; do
      if [ -f "$exe" ] && [ -x "$exe" ]; then
        wrapProgram "$exe" \
          --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath dlopenLibs}" \
          --prefix GIO_EXTRA_MODULES : "${gvfs}/lib/gio/modules" \
          --prefix XDG_DATA_DIRS : "${gvfs}/share"
      fi
    done
  '';

  meta = {
    description = "Linux desktop file manager written in Rust and Iced (prebuilt release)";
    homepage = "https://github.com/nsjsv/Bennu";
    license = with lib.licenses; [ gpl3Plus mit isc ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "bennu";
  };
}
