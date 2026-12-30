# Scoria 的预编译包：nixpkgs 未收录，本仓库照上游 release 的 Linux tarball 转写。
# 上游（RAGTUX-COM/Scoria）是 Rust + GPUI 写的本地知识库（MIT），
# 直接打开 Obsidian vault：同一个文件夹、同一份 .obsidian 配置、同一套
# Markdown / .canvas / .base 文件，没有导入与转换，是独立实现、与 Obsidian 无关联。
# 每个 release 发 Linux x86_64 的 scoria-<版本>-x86_64-unknown-linux-gnu.tar.gz
# （另有同内容、无版本号的 scoria-linux-x86_64.tar.gz 别名，这里取带版本的稳定 URL），
# tarball 是裸发布树：单个 scoria 二进制 + scoria.desktop + 图标 + LICENSE + install.sh，
# 只做「解包 + 补动态库 + 改写 desktop 的 Exec」，不编译。
# 上游 Linux 只发 x86_64（macOS 是 aarch64-apple-darwin、与 Linux 无关），不导出 aarch64。
{
  lib,
  stdenv,
  stdenvNoCC,
  curl,
  cacert,
  autoPatchelfHook,
  makeWrapper,
  alsa-lib,
  libxcb,
  libxkbcommon,
  libglvnd,
  vulkan-loader,
  wayland,
  git,
  xdg-utils,
  # 下载代理：默认空串 = 不用代理（直连、或系统级走 TUN 时都不该再叠一层代理）。
  # 只有调用方**注入**代理时才走代理，两种注入方式：
  #   1) 包参数：`scoria-bin.override { proxy = "socks5://127.0.0.1:7897"; }`
  #   2) 环境变量：SCORIA_PROXY / https_proxy / all_proxy（见下面 src 的 impureEnvVars）
  proxy ? "",
}:
let
  version = "0.9.0";

  url = "https://github.com/RAGTUX-COM/Scoria/releases/download/v${version}/scoria-v${version}-x86_64-unknown-linux-gnu.tar.gz";

  # 下载单独做成一个固定输出派生（FOD）：沙箱里只有它能联网。
  # 不用 fetchurl 而手写，是为了自己掌握「代理从哪来」——
  #   impureEnvVars 只列了 SCORIA_PROXY 这类本包专属名字，
  #   别的包的派生根本没声明它们，所以用
  #     --option impure-env "SCORIA_PROXY=socks5://127.0.0.1:1080"
  #   注入的值**只作用于 scoria**，不会影响同一次构建里其它包的下载
  #   （Nix 只把 impureEnvVars 里列出的变量交给对应的构建器）。
  #   注意这条要生效，调用方得启用 configurable-impure-env 实验特性；
  #   没启用时改地址请用包参数 proxy（`scoria-bin.override { proxy = "…"; }`）。
  # 优先级：SCORIA_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）。
  src = stdenvNoCC.mkDerivation {
    # 这里必须用 name 而不是 pname/version：store 路径带 .tar.gz 后缀，
    # 否则外层 stdenv 的 unpackPhase 认不出压缩格式。
    name = "scoria-v${version}-x86_64-unknown-linux-gnu.tar.gz";

    outputHashMode = "flat"; # $out 就是那个 .tar.gz 本体
    outputHashAlgo = "sha256";
    # 上游 release 资产的 sha256（与 release 的 SHA256SUMS 一致；
    # scoria-linux-x86_64.tar.gz 与带版本号的资产同内容、同哈希）
    # 这行是 update.sh 的固定锚点，改格式前先看 update.sh。
    outputHash = "4af540bef398df9f0045b810b45a4f1766ec8645fc0a39439bcc99f666a0ec12";

    nativeBuildInputs = [ curl ];
    # 沙箱里没有 /etc/ssl，curl 得显式指向 CA 包
    SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";

    impureEnvVars = [
      "SCORIA_PROXY"
      "proxy"
      "https_proxy"
      "all_proxy"
      "no_proxy"
    ];

    buildCommand = ''
      effective=${lib.escapeShellArg proxy}
      if [ -n "''${SCORIA_PROXY:-}" ]; then effective="$SCORIA_PROXY"
      elif [ -n "''${proxy:-}" ]; then effective="$proxy"
      elif [ -n "''${https_proxy:-}" ]; then effective="$https_proxy"
      elif [ -n "''${all_proxy:-}" ]; then effective="$all_proxy"
      fi

      proxy_args=()
      if [ -n "$effective" ]; then proxy_args=(--proxy "$effective"); fi

      echo "scoria-bin: 下载 ${url}（代理：''${effective:-不使用}）"
      curl --fail --location --retry 3 --retry-delay 2 --connect-timeout 20 \
        "''${proxy_args[@]}" \
        --output "$out" \
        ${lib.escapeShellArg url}
    '';
  };
in
stdenv.mkDerivation {
  pname = "scoria-bin";
  inherit version src;

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];

  # 依赖表取自 ELF 实测（readelf -d 的 DT_NEEDED）：
  #   libxkbcommon.so.0 / libxkbcommon-x11.so.0（GPUI 键盘，X11 与 Wayland 两条路都走它）/
  #   libxcb.so.1（GPUI 的 X11 后端建在 XCB 上，不经过 libX11）/
  #   libasound.so.2（音频：录音与播放走 ALSA）/
  #   libgcc_s.so.1（由 stdenv.cc.cc.lib 提供）/ libm / libc。
  # autoPatchelfHook 会把它们写进 RPATH（只装真实 ELF，不靠 LD_LIBRARY_PATH）。
  buildInputs = [
    libxkbcommon
    libxcb
    alsa-lib
    stdenv.cc.cc.lib
  ];

  # 运行时 dlopen 的库（不在 DT_NEEDED 里，autoPatchelfHook 默认不会给它们写 RPATH）：
  #   libwayland-client.so.0 / libwayland-egl.so.1（wayland；Wayland 后端）
  #   libEGL.so.1（libglvnd；blade-graphics 的 GLES 渲染）
  #   libvulkan.so.1（vulkan-loader；blade-graphics 的 Vulkan 渲染）
  # 写进 RPATH（runtimeDependencies）而不是 makeWrapper 的 LD_LIBRARY_PATH：
  # 保持 bin/scoria 是 ELF 本体，与上游原生包一致。
  runtimeDependencies = [
    wayland
    libglvnd
    vulkan-loader
  ];

  # Vulkan ICD 与 NVIDIA/EGL 驱动在 NixOS 上位于 /run/opengl-driver/lib，
  # 不是 store 路径，补不进 runtimeDependencies，用 appendRunpaths 写进 RPATH。
  appendRunpaths = [ "/run/opengl-driver/lib" ];

  # 发行包的二进制已经 strip 过，再 strip 一遍只会报错
  dontStrip = true;

  # tarball 顶层是 scoria-<版本>-x86_64-unknown-linux-gnu/，默认 unpack 会
  # cd 进这个顶层目录，安装时直接取其中的文件（其余照 install.sh 的布局）。
  installPhase = ''
    runHook preInstall

    install -Dm0755 scoria $out/bin/scoria
    install -Dm0644 scoria.desktop $out/share/applications/scoria.desktop
    mkdir -p $out/share/icons
    cp -a icons/hicolor $out/share/icons/hicolor
    install -Dm0644 LICENSE $out/share/licenses/scoria/LICENSE

    # desktop 里写的是裸 `scoria %u`（install.sh 会改写成绝对路径，
    # 这里做同一件事：URL 与 vault 文件夹参数原样保留），Icon / StartupWMClass /
    # MimeType（inode/directory、text/markdown、x-scheme-handler/scoria）原样保留。
    sed -i "s|^Exec=scoria |Exec=$out/bin/scoria |" $out/share/applications/scoria.desktop

    runHook postInstall
  '';

  # vault 的 Git 同步（scoria-git:status / diff / commit / pull / push / sync）
  # 与「用默认应用打开」（open-with-default-app、下载附件）是外部命令：
  # scoria 子进程调 `git` 与 `xdg-open`，NixOS 上不一定在登录 PATH 里，前置进 wrapper。
  # 通知走 notify-rust 的纯 Rust zbus（D-Bus 会话总线），不需要外部命令。
  postFixup = ''
    wrapProgram $out/bin/scoria \
      --prefix PATH : ${lib.makeBinPath [ git xdg-utils ]}
  '';

  meta = {
    description = "A native knowledge base in Rust and GPUI that opens Obsidian vaults unchanged (prebuilt release)";
    homepage = "https://github.com/RAGTUX-COM/Scoria";
    # 字体发现用 fontdb 直读 /etc/fonts 的 fontconfig 配置（不 dlopen libfontconfig），
    # NixOS 的 fonts.fontconfig 默认开启即可；KaTeX / IBM Plex 等随二进制内嵌。
    license = lib.licenses.mit;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "scoria";
  };
}
