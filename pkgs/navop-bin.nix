# Navop 的预编译包：nixpkgs 未收录，本仓库照 AUR 的 navop-bin 转写。
# 上游每个 release 发两个架构的 Debian 包（navop_<版本>_amd64.deb / navop_<版本>_arm64.deb），
# 里面已经是编译好的 usr/ 树（单一自包含二进制 + desktop + 图标 + mime），所以只做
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
  makeWrapper,
  freetype,
  libglvnd,
  libxcb,
  libxkbcommon,
  udev,
  vulkan-loader,
  wayland,
  # 下载代理：默认空串 = 不用代理（直连、或系统级走 TUN 时都不该再叠一层代理）。
  # 只有调用方**注入**代理时才走代理，两种注入方式：
  #   1) 包参数：`navop-bin.override { proxy = "socks5://127.0.0.1:7897"; }`
  #   2) 环境变量：NAVOP_PROXY / https_proxy / all_proxy（见下面 src 的 impureEnvVars）
  proxy ? "",
}:
let
  version = "0.28.0";

  # 上游每个 release 的两个架构资产，sha256 分别钉住。
  # 这两行是 update.sh 的固定锚点（它按资产表逐个替换），改格式前先看 update.sh。
  outputHash_x86_64 = "35a1c099a6c78725353ad0b4a1bec6090c89b336e41a8d937b980b735923148e";
  outputHash_aarch64 = "bdc9d372a58c470b4bc4e8abee6b6d3130a4fd89bad7c6444c03029a0a7b1b6a";

  isAarch64 = stdenv.hostPlatform.isAarch64;
  debArch = if isAarch64 then "arm64" else "amd64";

  # 这些库不在 ELF 的 DT_NEEDED 里，是 wgpu / winit 运行时 dlopen 的：
  #   libEGL.so.1 / libEGL.so（libglvnd 提供；wgpu 的 GLES 后端）
  #   libwayland-client.so.0 / libwayland-egl.so.1（wayland 提供；Wayland 后端）
  #   libvulkan.so.1（vulkan-loader 提供；arm64 二进制实测要 dlopen 它，x86_64 用不上，
  #     但多一条 LD_LIBRARY_PATH 无副作用，两个架构统一处理）
  # autoPatchelfHook 只按 DT_NEEDED 解析并写 RPATH，把它们放进 buildInputs 并不能让
  # dlopen 找到 —— 必须经 LD_LIBRARY_PATH（见下面 postInstall 的 wrapProgram）。
  dlopenLibs = [
    libglvnd
    vulkan-loader
    wayland
  ];

  url = "https://github.com/feigeCode/navop/releases/download/v${version}/navop_${version}_${debArch}.deb";

  # 下载单独做成一个固定输出派生（FOD）：沙箱里只有它能联网。
  # 不用 fetchurl 而手写，是为了自己掌握「代理从哪来」——
  #   impureEnvVars 只列了 NAVOP_PROXY 这类 navop 专属名字，
  #   别的包的派生根本没声明它们，所以用
  #     --option impure-env "NAVOP_PROXY=socks5://127.0.0.1:1080"
  #   注入的值**只作用于 navop**，不会影响同一次构建里其它包的下载
  #   （Nix 只把 impureEnvVars 里列出的变量交给对应的构建器）。
  #   注意这条要生效，调用方得启用 configurable-impure-env 实验特性；
  #   没启用时改地址请用包参数 proxy（`navop-bin.override { proxy = "…"; }`）。
  # 优先级：NAVOP_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）。
  src = stdenvNoCC.mkDerivation {
    # 这里必须用 name 而不是 pname/version：store 路径带 .deb 后缀便于排查，
    # 解包由下面自定义的 unpackPhase 处理（不靠 stdenv 猜格式）。
    name = "navop-${version}-${debArch}.deb";

    outputHashMode = "flat"; # $out 就是那个 .deb 本体
    outputHashAlgo = "sha256";
    outputHash = if isAarch64 then outputHash_aarch64 else outputHash_x86_64;

    nativeBuildInputs = [ curl ];
    # 沙箱里没有 /etc/ssl，curl 得显式指向 CA 包
    SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";

    impureEnvVars = [
      "NAVOP_PROXY"
      "proxy"
      "https_proxy"
      "all_proxy"
      "no_proxy"
    ];

    buildCommand = ''
      effective=${lib.escapeShellArg proxy}
      if [ -n "''${NAVOP_PROXY:-}" ]; then effective="$NAVOP_PROXY"
      elif [ -n "''${proxy:-}" ]; then effective="$proxy"
      elif [ -n "''${https_proxy:-}" ]; then effective="$https_proxy"
      elif [ -n "''${all_proxy:-}" ]; then effective="$all_proxy"
      fi

      proxy_args=()
      if [ -n "$effective" ]; then proxy_args=(--proxy "$effective"); fi

      echo "navop-bin: 下载 ${url}（代理：''${effective:-不使用}）"
      curl --fail --location --retry 3 --retry-delay 2 --connect-timeout 20 \
        "''${proxy_args[@]}" \
        --output "$out" \
        ${lib.escapeShellArg url}
    '';
  };
in
stdenv.mkDerivation {
  pname = "navop-bin";
  inherit version src;

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    # deb 是 ar 归档（debian-binary + control.tar.zst + data.tar.zst），
    # stdenv 默认的 unpackPhase 不认 .deb，只能自己拆：ar 取成员、bsdtar 解 data.tar.zst。
    binutils
    libarchive
  ];

  # 依赖表取自 AUR PKGBUILD 的 depends 与 ELF 实测：
  #   libfreetype / libxcb / libxkbcommon(-x11) / libudev 是 DT_NEEDED 直接要的，
  #   autoPatchelfHook 会把它们写进 RPATH（arm64 二进制 NEEDED 里多一条
  #   ld-linux-aarch64.so.1，由 stdenv 的 glibc 解析）。
  #   dlopen 的那批见上面的 dlopenLibs（走 wrapper，不走 RPATH）。
  buildInputs = [
    freetype
    libxcb
    libxkbcommon
    udev
  ];

  # 发行包的二进制已经 strip 过，再 strip 一遍只会报错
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

  # 两件事：
  # 1. .desktop 里是裸 `navop`（依赖 PATH），改成 store 绝对路径（%U 参数保留）。
  # 2. 上游 deb 的图标目录名是笔误的 `hicolor/512x515/`，PNG 实际 512×512；
  #    按 PNG 头里的宽高重命名，否则 hicolor 主题按尺寸目录查找会找不到。
  #    另外给二进制套 LD_LIBRARY_PATH wrapper，否则 dlopen 找不到
  #    libEGL / libwayland-client / libvulkan，启动即失败。
  postInstall = ''
    for f in "$out"/share/applications/*.desktop; do
      [ -f "$f" ] && sed -i "s|^Exec=navop|Exec=$out/bin/navop|" "$f"
    done

    for icon in "$out"/share/icons/hicolor/*/apps/*; do
      [ -f "$icon" ] || continue
      read -r iconW iconH < <(od -An -tu4 --endian=big -j16 -N8 "$icon")
      if [ -z "$iconW" ] || [ -z "$iconH" ]; then
        continue # 非 PNG（读不出宽高）就不动
      fi
      case "$iconW" in *[!0-9]*) continue ;; esac
      case "$iconH" in *[!0-9]*) continue ;; esac
      dest="$out/share/icons/hicolor/''${iconW}x''${iconH}/apps/$(basename "$icon")"
      if [ "$icon" != "$dest" ]; then
        mkdir -p "$(dirname "$dest")"
        mv "$icon" "$dest"
        rmdir "$(dirname "$icon")" "$(dirname "$(dirname "$icon")")" 2>/dev/null || true
      fi
    done

    wrapProgram "$out/bin/navop" --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath dlopenLibs}"
  '';

  meta = {
    description = "A native, all-in-one workspace for databases, SSH, SFTP, terminals, remote desktop, monitoring, and AI (prebuilt release)";
    homepage = "https://navop.dev/";
    license = lib.licenses.asl20;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "navop";
  };
}
