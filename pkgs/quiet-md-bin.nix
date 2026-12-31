# Quiet 的预编译包：nixpkgs 未收录，本仓库照上游 Linux Debian 包转写。
# 上游（s1dashu/quiet-md）是用 Rust + GPUI 写的本地优先笔记应用（MIT），
# 笔记留在普通文件夹里，支持 Markdown、白板、数据表、PDF 与 AI agent 使用的
# `quiet` 命令行；Linux 目前只有实验性的 x86_64 包。
#
# 上游从 0.2 起把 Linux 的 AppImage / deb 放在自己的 download.quiet.md，而不是
# GitHub Release 附件里；版本也以 download.quiet.md/latest 实际提供的包为准。
# 当前最新 GitHub tag 已是 0.2.19，但 Linux 仍在发布 0.2.17，所以这里固定到
# 不可变的 v0.2.17/ URL，并取 FHS 布局的 deb（里面同时带 quiet_md 与 quiet CLI）。
#
# 只做「解包 + 补动态库 + 前置 xdg-open + 改写 desktop 的 Exec」，不编译；
# 上游没有 aarch64 Linux 资产，因此只导出 x86_64-linux。
{
  lib,
  stdenv,
  stdenvNoCC,
  curl,
  cacert,
  binutils,
  libarchive,
  autoPatchelfHook,
  makeWrapper,
  fontconfig,
  libxcb,
  libxkbcommon,
  wayland,
  libglvnd,
  vulkan-loader,
  webkitgtk_4_1,
  xdg-utils,
  # 下载代理：默认空串 = 不用代理（直连、或系统级走 TUN 时都不该再叠一层代理）。
  # 只有调用方**注入**代理时才走代理，两种注入方式：
  #   1) 包参数：`quiet-md-bin.override { proxy = "socks5://127.0.0.1:7897"; }`
  #   2) 环境变量：QUIET_MD_PROXY / https_proxy / all_proxy（见下面 src 的 impureEnvVars）
  proxy ? "",
}:
let
  version = "0.2.17";

  url = "https://download.quiet.md/v${version}/quiet-md_${version}_amd64.deb";

  # 下载单独做成一个固定输出派生（FOD）：沙箱里只有它能联网。
  # 不用 fetchurl 而手写，是为了自己掌握「代理从哪来」——
  #   impureEnvVars 只列了 QUIET_MD_PROXY 这类本包专属名字，
  #   别的包的派生根本没声明它们，所以用
  #     --option impure-env "QUIET_MD_PROXY=socks5://127.0.0.1:1080"
  #   注入的值**只作用于 quiet-md**，不会影响同一次构建里其它包的下载
  #   （Nix 只把 impureEnvVars 里列出的变量交给对应的构建器）。
  #   注意这条要生效，调用方得启用 configurable-impure-env 实验特性；
  #   没启用时改地址请用包参数 proxy（`quiet-md-bin.override { proxy = "…"; }`）。
  # 优先级：QUIET_MD_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）。
  src = stdenvNoCC.mkDerivation {
    # 这里必须用 name 而不是 pname/version：store 路径带 .deb 后缀便于排查，
    # 解包由下面自定义的 unpackPhase 处理。文件名与上游资产一致。
    name = "quiet-md_${version}_amd64.deb";

    outputHashMode = "flat"; # $out 就是那个 .deb 本体
    outputHashAlgo = "sha256";
    # 与上游同目录的 quiet-md_0.2.17_amd64.deb.sha256 一致。
    # 这行是 update.sh 的固定锚点，改格式前先看 update.sh。
    outputHash = "97adcd837e71ddb3c56dcfafcf2f9722db0db0a843f2e73deb2166717f3740db";

    nativeBuildInputs = [ curl ];
    # 沙箱里没有 /etc/ssl，curl 得显式指向 CA 包
    SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";

    impureEnvVars = [
      "QUIET_MD_PROXY"
      "proxy"
      "https_proxy"
      "all_proxy"
      "no_proxy"
    ];

    buildCommand = ''
      effective=${lib.escapeShellArg proxy}
      if [ -n "''${QUIET_MD_PROXY:-}" ]; then effective="$QUIET_MD_PROXY"
      elif [ -n "''${proxy:-}" ]; then effective="$proxy"
      elif [ -n "''${https_proxy:-}" ]; then effective="$https_proxy"
      elif [ -n "''${all_proxy:-}" ]; then effective="$all_proxy"
      fi

      proxy_args=()
      if [ -n "$effective" ]; then proxy_args=(--proxy "$effective"); fi

      echo "quiet-md-bin: 下载 ${url}（代理：''${effective:-不使用}）"
      curl --fail --location --retry 3 --retry-delay 2 --connect-timeout 20 \
        "''${proxy_args[@]}" \
        --output "$out" \
        ${lib.escapeShellArg url}
    '';
  };
in
stdenv.mkDerivation {
  pname = "quiet-md-bin";
  inherit version src;

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    # deb 是 ar 归档（debian-binary + control.tar.* + data.tar.*），
    # stdenv 默认的 unpackPhase 不认 .deb，只能自己拆：ar 取成员、bsdtar 解 data.tar.*。
    binutils
    libarchive
  ];

  # 依赖表取自上游 deb 的 Depends 与 ELF 实测（readelf -d 的 DT_NEEDED）：
  #   quiet_md：libxcb / libfontconfig / libxkbcommon(-x11) / libgcc_s / libm / libc；
  #   quiet CLI：libgcc_s / libm / libc。
  # autoPatchelfHook 会把它们写进 RPATH。
  buildInputs = [
    fontconfig
    libxcb
    libxkbcommon
    stdenv.cc.cc.lib
  ];

  # 运行时 dlopen 的库（不在 DT_NEEDED 里，autoPatchelfHook 默认不会给它们写 RPATH）：
  #   libwayland-client / libwayland-egl（Wayland 后端）
  #   libvulkan（GPUI / Blade 的 Vulkan 渲染）
  #   libEGL（OpenGL/EGL 兜底）
  #   libwebkit2gtk-4.1（打印与「下载为 PDF」；上游 deb 把它列为 Recommends，
  #   缺失时应用仍能启动，但相应功能不可用）
  # 写进 RPATH（runtimeDependencies）而不是 makeWrapper 的 LD_LIBRARY_PATH，
  # 保持可执行文件自身行为与上游原生包一致。
  runtimeDependencies = [
    wayland
    vulkan-loader
    libglvnd
    webkitgtk_4_1
  ];

  # Vulkan ICD 与 NVIDIA/VA-API 驱动在 NixOS 上位于 /run/opengl-driver/lib，
  # 不是 store 路径，补不进 runtimeDependencies，用 appendRunpaths 写进 RPATH。
  appendRunpaths = [ "/run/opengl-driver/lib" ];

  # 发行包二进制已经 strip 过，再 strip 一遍只会报错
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

  # 打开链接 / 文件夹走 xdg-open；NixOS 的登录 PATH 不保证包含它，
  # 用 wrapper 把 nixpkgs 的 xdg-utils 前置进 PATH。`quiet` CLI 不需要外部命令，保持 ELF 原样。
  postFixup = ''
    wrapProgram $out/bin/quiet_md \
      --prefix PATH : ${lib.makeBinPath [ xdg-utils ]}
  '';

  # desktop 里的裸 `quiet_md %U` 改成 store 绝对路径，%U 参数与
  # Icon / StartupWMClass / MimeType 原样保留。
  postInstall = ''
    sed -i \
      -e "s|^Exec=quiet_md|Exec=$out/bin/quiet_md|" \
      "$out/share/applications/com.s1dashu.quietmd.desktop"
  '';

  meta = {
    description = "Beautiful, lightweight, high-performance local notes built in Rust (prebuilt release)";
    homepage = "https://quiet.md";
    license = lib.licenses.mit;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "quiet_md";
  };
}
