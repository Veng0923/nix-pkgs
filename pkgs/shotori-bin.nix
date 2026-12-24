# shotori 的预编译包：nixpkgs 未收录，本仓库照 AUR 的 shotori-bin 转写。
# 上游每个 release 发两个架构的 tar.gz（shotori-v<版本>-x86_64.tar.gz / -aarch64.tar.gz），
# 里面是编译好的单一二进制 shotori（资源与图标已内嵌）、LICENSE、desktop 与 hicolor 图标，
# 所以只做「解包 + 补动态库 + 改写 desktop 的 Exec」，不编译。
# 支持 x86_64-linux 与 aarch64-linux：按 stdenv.hostPlatform 选对应架构的 tar.gz。
{
  lib,
  stdenv,
  stdenvNoCC,
  curl,
  cacert,
  autoPatchelfHook,
  dbus,
  fontconfig,
  freetype,
  glib,
  gtk4,
  gtk4-layer-shell,
  harfbuzz,
  libglvnd,
  libxcb,
  libxkbcommon,
  vulkan-loader,
  wayland,
  # 下载代理：默认空串 = 不用代理（直连、或系统级走 TUN 时都不该再叠一层代理）。
  # 只有调用方**注入**代理时才走代理，两种注入方式：
  #   1) 包参数：`shotori-bin.override { proxy = "socks5://127.0.0.1:7897"; }`
  #   2) 环境变量：SHOTORI_PROXY / https_proxy / all_proxy（见下面 src 的 impureEnvVars）
  proxy ? "",
}:
let
  version = "0.22.1";

  # 上游每个 release 的两个架构资产，sha256 分别钉住（值与上游 SHA256SUMS 一致）。
  # 这两行是 update.sh 的固定锚点，改格式前先看 update.sh。
  outputHash_x86_64 = "3bfb46c04a181b3040d61d57c8c54729ed5d6ad71201c434c3c8e0c8dfcc70c4";
  outputHash_aarch64 = "e958390f297c0147cef73802df78002ac1f5c3b6c7371ca7aad5b77b9cbd3894";

  isAarch64 = stdenv.hostPlatform.isAarch64;
  tarArch = if isAarch64 then "aarch64" else "x86_64";

  url = "https://github.com/shotori-screenshot/shotori/releases/download/v${version}/shotori-v${version}-${tarArch}.tar.gz";

  # 下载单独做成一个固定输出派生（FOD）：沙箱里只有它能联网。
  # 不用 fetchurl 而手写，是为了自己掌握「代理从哪来」——
  #   impureEnvVars 只列了 SHOTORI_PROXY 这类本包专属名字，
  #   别的包的派生根本没声明它们，所以用
  #     --option impure-env "SHOTORI_PROXY=socks5://127.0.0.1:1080"
  #   注入的值**只作用于 shotori**，不会影响同一次构建里其它包的下载
  #   （Nix 只把 impureEnvVars 里列出的变量交给对应的构建器）。
  #   注意这条要生效，调用方得启用 configurable-impure-env 实验特性；
  #   没启用时改地址请用包参数 proxy（`shotori-bin.override { proxy = "…"; }`）。
  # 优先级：SHOTORI_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）。
  src = stdenvNoCC.mkDerivation {
    # 这里必须用 name 而不是 pname/version：store 路径带 .tar.gz 后缀便于排查，
    # 外层 stdenv 的 unpackPhase 靠后缀识别压缩格式。
    name = "shotori-${version}-${tarArch}.tar.gz";

    outputHashMode = "flat"; # $out 就是那个 .tar.gz 本体
    outputHashAlgo = "sha256";
    outputHash = if isAarch64 then outputHash_aarch64 else outputHash_x86_64;

    nativeBuildInputs = [ curl ];
    # 沙箱里没有 /etc/ssl，curl 得显式指向 CA 包
    SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";

    impureEnvVars = [
      "SHOTORI_PROXY"
      "proxy"
      "https_proxy"
      "all_proxy"
      "no_proxy"
    ];

    buildCommand = ''
      effective=${lib.escapeShellArg proxy}
      if [ -n "''${SHOTORI_PROXY:-}" ]; then effective="$SHOTORI_PROXY"
      elif [ -n "''${proxy:-}" ]; then effective="$proxy"
      elif [ -n "''${https_proxy:-}" ]; then effective="$https_proxy"
      elif [ -n "''${all_proxy:-}" ]; then effective="$all_proxy"
      fi

      proxy_args=()
      if [ -n "$effective" ]; then proxy_args=(--proxy "$effective"); fi

      echo "shotori-bin: 下载 ${url}（代理：''${effective:-不使用}）"
      curl --fail --location --retry 3 --retry-delay 2 --connect-timeout 20 \
        "''${proxy_args[@]}" \
        --output "$out" \
        ${lib.escapeShellArg url}
    '';
  };
in
stdenv.mkDerivation {
  pname = "shotori-bin";
  inherit version src;

  # tar.gz 顶层包含 assets/、scripts/、LICENSE、shotori，没有单一顶层目录，
  # 不固定 sourceRoot 时默认就停在解压根目录；显式写出来避免误解。
  sourceRoot = ".";

  nativeBuildInputs = [
    autoPatchelfHook
  ];

  # 依赖表取自 AUR PKGBUILD 的 depends 与 ELF 实测：
  #   基础 NEEDED：libstdc++ / libxcb / libxkbcommon / libxkbcommon-x11 / libgcc_s / libm / libc；
  #   0.21 起改用 GTK4 界面，新增 libgtk-4 / libgtk4-layer-shell / glib / pango /
  #   cairo / graphene / harfbuzz / fontconfig（gtk4 会传递其中多数，显式列出更稳）；
  #   aarch64 多一条 libfreetype.so.6（x86_64 里没有，freetype 对两边都无副作用）。
  # autoPatchelfHook 会把它们写进 RPATH。
  buildInputs = [
    fontconfig
    freetype
    glib
    gtk4
    gtk4-layer-shell
    harfbuzz
    libxcb
    libxkbcommon
    stdenv.cc.cc.lib
  ];

  # 运行时 dlopen 的库（不在 DT_NEEDED 里，autoPatchelfHook 默认不会给它们写 RPATH）：
  #   libwayland-client.so.0 / libwayland-egl.so.1（wayland；Wayland 后端）
  #   libvulkan.so.1（vulkan-loader；GPU 渲染）
  #   libEGL.so.1（libglvnd；EGL）
  #   libdbus-1.so.3（dbus；托盘 / 通知 / StatusNotifierItem）
  # 写进 RPATH（runtimeDependencies）而不是 makeWrapper 的 LD_LIBRARY_PATH：
  # 保持 bin/shotori 是 ELF 本体，行为与上游原生包一致。
  runtimeDependencies = [
    wayland
    vulkan-loader
    libglvnd
    dbus
  ];

  # Vulkan ICD 与 NVIDIA/VA-API 驱动在 NixOS 上位于 /run/opengl-driver/lib，
  # 不是 store 路径，补不进 runtimeDependencies，用 appendRunpaths 写进 RPATH。
  appendRunpaths = [ "/run/opengl-driver/lib" ];

  # 发行包的二进制已经 strip 过，再 strip 一遍只会报错
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    install -Dm0755 shotori $out/bin/shotori
    install -Dm0644 LICENSE $out/share/licenses/shotori/LICENSE
    # desktop 入口与 hicolor 图标。上游 scripts/install-desktop.sh 只认「无参数装到
    # $HOME/.local/share」或「DESTDIR=<dir> 且参数恰好是 /usr」两种调用，接口已经改过
    # 一次（0.22.1 起直接取 assets/ 下的文件，destination 写死 /usr/share），与其
    # 跟着它的命令行约定走，不如在这里按同一份 assets 直接装成 Nix 的 $out/share。
    install -Dm0644 assets/shotori.desktop $out/share/applications/shotori.desktop
    install -Dm0644 assets/app/shotori.svg \
      $out/share/icons/hicolor/scalable/apps/shotori.svg
    for icon in assets/app/shotori-*.png; do
      [ -f "$icon" ] || continue
      size=''${icon##*/shotori-}
      size=''${size%.png}
      install -Dm0644 "$icon" "$out/share/icons/hicolor/''${size}x''${size}/apps/shotori.png"
    done
    runHook postInstall
  '';

  # desktop 里是裸 `shotori`（依赖 PATH），改成 store 绝对路径（tray / gui 子命令原样保留）。
  postInstall = ''
    sed -i \
      -e "s|^Exec=shotori|Exec=$out/bin/shotori|" \
      -e "s|^TryExec=shotori$|TryExec=$out/bin/shotori|" \
      "$out/share/applications/shotori.desktop"
  '';

  meta = {
    description = "Wayland-native screenshot tool with annotations, pins, long-capture and on-device OCR (prebuilt release)";
    homepage = "https://github.com/shotori-screenshot/shotori";
    license = lib.licenses.mit;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "shotori";
  };
}
