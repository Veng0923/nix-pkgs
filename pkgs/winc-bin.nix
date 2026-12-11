# Winc 代码编辑器的预编译包：nixpkgs 未收录，本仓库照上游 release 的 Arch 包转写
# （上游每个 release 都发 makepkg 产物 winc-<version>-1-x86_64.pkg.tar.zst，
#  里面已经是编译好的 usr/ 树，所以只做「解包 + 补动态库 + 改写 desktop 的 Exec」，不编译）。
# 需要从源码构建时是另一件事：要 cargoHash 和 xtask icons 步骤，见 Arch 的 PKGBUILD。
# 发行包只出 x86_64。
{
  lib,
  stdenv,
  stdenvNoCC,
  curl,
  cacert,
  zstd,
  autoPatchelfHook,
  makeWrapper,
  fontconfig,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxrandr,
  libxkbcommon,
  wayland,
  # 下载代理：默认空串 = 不用代理（直连、或系统级走 TUN 时都不该再叠一层代理）。
  # 只有调用方**注入**代理时才走代理，两种注入方式：
  #   1) 包参数：`winc-bin.override { proxy = "socks5://127.0.0.1:7897"; }`
  #   2) 环境变量：WINC_PROXY / https_proxy / all_proxy（见下面 src 的 impureEnvVars）
  proxy ? "",
}:
let
  version = "0.2.719";

  # 这些库不在 ELF 的 DT_NEEDED 里，是 winit / CPUI / fontconfig 运行时 dlopen 的
  # （二进制里能查到 libX11.so.6、libX11-xcb.so.1、libXcursor.so.1、libXi.so.6、
  #  libxkbcommon.so、libxkbcommon-x11.so、libwayland-client.so、libfontconfig.so）。
  # autoPatchelfHook 只按 DT_NEEDED 解析并写 RPATH，把它们放进 buildInputs 并不能让
  # dlopen 找到 —— 必须经 LD_LIBRARY_PATH（见下面 postInstall 的 wrapProgram）。
  # libxrandr 在二进制里查不到 XRR* 符号，但 Arch 的依赖表列了它，这里对齐保留（多给一条
  # 搜索路径无副作用）。
  dlopenLibs = [
    fontconfig
    libx11
    libxcb
    libxcursor
    libxi
    libxrandr
    libxkbcommon
    wayland
  ];

  url = "https://github.com/DEEIX-AI/Winc/releases/download/v${version}/winc-${version}-1-x86_64.pkg.tar.zst";

  # 下载单独做成一个固定输出派生（FOD）：沙箱里只有它能联网。
  # 不用 fetchurl 而手写，是为了自己掌握「代理从哪来」——impureEnvVars 只列了
  # WINC_PROXY 这类 winc 专属名字，别的包的派生根本没声明它们，所以用
  #   --option impure-env "WINC_PROXY=socks5://127.0.0.1:1080"
  # 注入的值**只作用于 winc**，不会影响同一次构建里其它包的下载
  # （Nix 只把 impureEnvVars 里列出的变量交给对应的构建器）。
  # 注意这条要生效，调用方得启用 configurable-impure-env 实验特性；
  # 没启用时改地址请用包参数 proxy（`winc-bin.override { proxy = "…"; }`）。
  # 优先级：WINC_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）。
  src = stdenvNoCC.mkDerivation {
    # 这里必须用 name 而不是 pname/version：store 路径要带 .pkg.tar.zst 后缀，
    # 否则外层 stdenv 的 unpackPhase 认不出压缩格式
    # （匹配的是 *.tar.* 分支，见 nixpkgs 的 _defaultUnpack）。
    name = "winc-${version}-1-x86_64.pkg.tar.zst";

    outputHashMode = "flat"; # $out 就是那个 .pkg.tar.zst 本体
    outputHashAlgo = "sha256";
    # 上游 release 资产的 sha256（已下载核对，与 Arch extra 的 0.2.719 同版本）
    outputHash = "3a7402d47b7e530dcf8e09f44b6232da5ae7b6370bcda0191cc74363c946b1e5";

    nativeBuildInputs = [ curl ];
    # 沙箱里没有 /etc/ssl，curl 得显式指向 CA 包
    SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";

    impureEnvVars = [
      "WINC_PROXY"
      "proxy"
      "https_proxy"
      "all_proxy"
      "no_proxy"
    ];

    buildCommand = ''
      effective=${lib.escapeShellArg proxy}
      if [ -n "''${WINC_PROXY:-}" ]; then effective="$WINC_PROXY"
      elif [ -n "''${proxy:-}" ]; then effective="$proxy"
      elif [ -n "''${https_proxy:-}" ]; then effective="$https_proxy"
      elif [ -n "''${all_proxy:-}" ]; then effective="$all_proxy"
      fi

      proxy_args=()
      if [ -n "$effective" ]; then proxy_args=(--proxy "$effective"); fi

      echo "winc-bin: 下载 ${url}（代理：''${effective:-不使用}）"
      curl --fail --location --retry 3 --retry-delay 2 --connect-timeout 20 \
        "''${proxy_args[@]}" \
        --output "$out" \
        ${lib.escapeShellArg url}
    '';
  };
in
stdenv.mkDerivation {
  pname = "winc-bin";
  inherit version src;

  # 包内没有单一顶层目录（usr/ 加上隐藏的 .PKGINFO/.MTREE），unpackPhase 会把
  # 唯一的可见目录 usr 当成 sourceRoot，所以显式钉成当前目录。
  sourceRoot = ".";

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    # unpackPhase 靠 GNU tar 自己识别压缩格式，zstd 得在 PATH 上
    zstd
  ];

  # 只有 glibc/libgcc_s/libm/libdl/libpthread/libutil 在 DT_NEEDED 里：
  # libgcc_s 由 stdenv.cc.cc.lib 提供，其余在 glibc 里；
  # dlopen 的那批见上面的 dlopenLibs（走 wrapper，不走 RPATH）。
  buildInputs = [ stdenv.cc.cc.lib ];

  # 发行包的二进制已经 strip 过，再 strip 一遍只会报错
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -a usr/. $out/
    runHook postInstall
  '';

  # 包里的 .desktop、Dolphin 服务菜单、Nemo 动作都写的是裸 `winc`（靠 PATH 找），
  # 改成 store 绝对路径，%F / %u / %P 参数原样保留。
  # 另外给两个可执行文件套一层 LD_LIBRARY_PATH wrapper，否则 dlopen 找不到
  # libX11 / libwayland-client 等，启动即失败。
  postInstall = ''
    find $out/share -type f -name "*.desktop" \
      -exec sed -i "s|^Exec=winc|Exec=$out/bin/winc|" {} +
    find $out/share -type f -name "*.nemo_action" \
      -exec sed -i "s|^Exec=winc|Exec=$out/bin/winc|" {} +

    for exe in $out/bin/winc $out/bin/winc-pty; do
      wrapProgram "$exe" --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath dlopenLibs}"
    done
  '';

  meta = {
    description = "A lighter, faster desktop code editor (prebuilt release)";
    homepage = "https://winc.si";
    # 主体 GPL-3.0-or-later，CPUI 渲染层 Apache-2.0，另有 MIT 组件（与 Arch 的 license 列表一致）
    license = with lib.licenses; [
      gpl3Plus
      asl20
      mit
    ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "winc";
  };
}
