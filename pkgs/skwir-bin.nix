# Skwir 的预编译包：nixpkgs 未收录，本仓库照上游 release 的 Linux tarball 转写。
# 上游（skwir-org/skwir）是 Rust + GPUI 写的文件管理器（Apache-2.0），
# release 同时发 x86_64 与 aarch64 的 AppImage 和同一棵 usr 树的
# skwir-<版本>-linux-<arch>.tar.zst。这个 tarball 是把全部 helper 打包在一起的
# 完整树（skwir、skw、skwird、各 worker、随包库、GStreamer 插件、字体、
# desktop / metainfo / portal 定义，相当于上游 skwir / skwir-full tier 的合集），
# 所以取它而不是拆分的 deb / Arch 包：一次下载、双架构一致。
# 树内除「宿主 ABI」库（libGL / libxcb / libX11 / libasound / fontconfig /
# libfreetype / libgbm / libdrm / libstdc++ / glibc 等）外都自带，因此只做
# 「解包 + 补动态库 + 改写 desktop / portal 里的可执行路径」，不编译。
# 随包的 libvulkan.so.1 是旧的 loader，在 NixOS 上找不到 /run/opengl-driver
# 里的 ICD；删掉它改链 nixpkgs 的 vulkan-loader（上游 Nix 包也是这么做的）。
{
  lib,
  stdenv,
  stdenvNoCC,
  curl,
  cacert,
  zstd,
  autoPatchelfHook,
  makeWrapper,
  glib,
  alsa-lib,
  libdrm,
  libgbm,
  libGL,
  vulkan-loader,
  fontconfig,
  freetype,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxrandr,
  wayland,
  # 下载代理：默认空串 = 不用代理（直连、或系统级走 TUN 时都不该再叠一层代理）。
  # 只有调用方**注入**代理时才走代理，两种注入方式：
  #   1) 包参数：`skwir-bin.override { proxy = "socks5://127.0.0.1:7897"; }`
  #   2) 环境变量：SKWIR_PROXY / https_proxy / all_proxy（见下面 src 的 impureEnvVars）
  proxy ? "",
}:
let
  version = "0.11.0";

  # 上游每个 release 的两个架构资产，sha256 分别钉住（值与上游 release 的
  # *.tar.zst.sha256 一致）。
  # 这两行是 update.sh 的固定锚点，改格式前先看 update.sh。
  outputHash_x86_64 = "1507cd73c92d53abdf51c20cbafc513a9cc388bf834141d07c7dec9cb99b7286";
  outputHash_aarch64 = "992e743e70d2457b9347467561e4240786a2aafd8e7252bc1b791ba860a622b6";

  isAarch64 = stdenv.hostPlatform.isAarch64;
  assetArch = if isAarch64 then "aarch64" else "x86_64";

  url = "https://github.com/skwir-org/skwir/releases/download/v${version}/skwir-${version}-linux-${assetArch}.tar.zst";

  # 下载单独做成一个固定输出派生（FOD）：沙箱里只有它能联网。
  # 不用 fetchurl 而手写，是为了自己掌握「代理从哪来」——
  #   impureEnvVars 只列了 SKWIR_PROXY 这类本包专属名字，
  #   别的包的派生根本没声明它们，所以用
  #     --option impure-env "SKWIR_PROXY=socks5://127.0.0.1:1080"
  #   注入的值**只作用于 skwir**，不会影响同一次构建里其它包的下载
  #   （Nix 只把 impureEnvVars 里列出的变量交给对应的构建器）。
  #   注意这条要生效，调用方得启用 configurable-impure-env 实验特性；
  #   没启用时改地址请用包参数 proxy（`skwir-bin.override { proxy = "…"; }`）。
  # 优先级：SKWIR_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）。
  src = stdenvNoCC.mkDerivation {
    # 这里必须用 name 而不是 pname/version：store 路径带 .tar.zst 后缀，
    # 否则外层 stdenv 的 unpackPhase 认不出压缩格式。
    name = "skwir-${version}-linux-${assetArch}.tar.zst";

    outputHashMode = "flat"; # $out 就是那个 .tar.zst 本体
    outputHashAlgo = "sha256";
    outputHash = if isAarch64 then outputHash_aarch64 else outputHash_x86_64;

    nativeBuildInputs = [ curl ];
    # 沙箱里没有 /etc/ssl，curl 得显式指向 CA 包
    SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";

    impureEnvVars = [
      "SKWIR_PROXY"
      "proxy"
      "https_proxy"
      "all_proxy"
      "no_proxy"
    ];

    buildCommand = ''
      effective=${lib.escapeShellArg proxy}
      if [ -n "''${SKWIR_PROXY:-}" ]; then effective="$SKWIR_PROXY"
      elif [ -n "''${proxy:-}" ]; then effective="$proxy"
      elif [ -n "''${https_proxy:-}" ]; then effective="$https_proxy"
      elif [ -n "''${all_proxy:-}" ]; then effective="$all_proxy"
      fi

      proxy_args=()
      if [ -n "$effective" ]; then proxy_args=(--proxy "$effective"); fi

      echo "skwir-bin: 下载 ${url}（代理：''${effective:-不使用}）"
      curl --fail --location --retry 3 --retry-delay 2 --connect-timeout 20 \
        "''${proxy_args[@]}" \
        --output "$out" \
        ${lib.escapeShellArg url}
    '';
  };

  # 宿主 ABI 的库（上游 AppImage 构建时明确不打包、由系统提供的那一份清单），
  # 以及 winit / wgpu 运行时 dlopen 的 X11 / Wayland 库。
  # DT_NEEDED 与 dlopen 的完整清单由 readelf -d 与上游 test-deps 核对。
  systemLibs = [
    alsa-lib
    libdrm
    libgbm
    libGL
    vulkan-loader
    fontconfig
    freetype
    libx11
    libxcb
    libxcursor
    libxi
    libxrandr
    wayland
    stdenv.cc.cc.lib
  ];
in
stdenv.mkDerivation {
  pname = "skwir-bin";
  inherit version src;

  # tarball 顶层是 skwir-<版本>-linux-<arch>/，下面只有 usr/；默认 unpack 会
  # cd 进这个顶层目录，安装时把 usr/ 的内容铺到 $out（bin / lib / share）。
  # $out/bin/skwir 的 RUNPATH 是 $ORIGIN:$ORIGIN/../lib，worker 在
  # $out/lib/skwir/（RUNPATH $ORIGIN:$ORIGIN/..），平铺后相对布局不变。

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    # unpackPhase 靠 GNU tar 自己识别压缩格式，zstd 得在 PATH 上
    zstd
  ];

  # DT_NEEDED 直接要的宿主库（实测 readelf -d）：
  #   libasound / libdrm / libgbm / libEGL / libGL / libfontconfig /
  #   libfreetype / libX11 / libX11-xcb / libxcb / libgcc_s / libstdc++ /
  #   libc 系列（libc / libm / libdl / libpthread / libresolv 由 glibc 提供）。
  # 其余全部来自 tarball 自带的 $out/lib，autoPatchelf 会在缓存里优先找到它们。
  buildInputs = systemLibs;

  # 运行时 dlopen 的库（不在 DT_NEEDED 里，autoPatchelfHook 默认不会给它们写 RPATH）：
  #   libvulkan.so.1（wgpu，改成 nixpkgs vulkan-loader，见 installPhase）
  #   libwayland-client.so.0（wayland）
  #   libXcursor / libXi / libXrandr（winit 的 X11 后端）
  #   libGL / libEGL / libgbm / libdrm / libasound / libxcb / libX11 /
  #   libfontconfig / libfreetype
  # 写进 RPATH（runtimeDependencies）而不是 makeWrapper 的 LD_LIBRARY_PATH：
  # 保持 bin/skwir 与 $out/lib/skwir/* 都是 ELF 本体，行为与上游原生包一致。
  runtimeDependencies = map lib.getLib systemLibs;

  # 保留原有的 $ORIGIN / $ORIGIN/../lib，让随包库仍从 tarball 自己的树里找，
  # 只有宿主 ABI 的库才指向 Nix store。
  autoPatchelfFlags = [ "--preserve-origin" ];

  # 发行包的二进制已经 strip 过，再 strip 一遍只会报错
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out
    cp -a usr/. $out/

    # 删掉随包的旧 vulkan loader：NixOS 上驱动 ICD 在 /run/opengl-driver，
    # 只有 nixpkgs 打了补丁的 vulkan-loader 会去那里找；删掉后 autoPatchelf
    # 会把 wgpu dlopen 的 libvulkan.so.1 指到 Nix 的 vulkan-loader。
    rm -f $out/lib/libvulkan.so.* $out/lib/libvulkan.so

    # `skw` 是 `skwir view` 的入口（按 argv[0] 判定），软链即可：
    # execve 的 argv[0] 就是调用时的路径，与上游 AppRun 的 ARGV0 分流等价。
    ln -sf skwir $out/bin/skw

    # desktop / portal 里写的是裸 `skwir` 或 /usr/bin/skwir，改成 store 绝对路径。
    sed -i 's|^Exec=skwir|Exec='$out'/bin/skwir|' \
      $out/share/applications/org.skwir.skwir.desktop \
      $out/share/applications/org.skwir.skwir.view.desktop
    substituteInPlace $out/share/dbus-1/services/org.freedesktop.impl.portal.desktop.skwir.service \
      --replace-fail /usr/bin/skwir $out/bin/skwir

    runHook postInstall
  '';

  # 远程位置（尤其 smb://）靠 GVfs：上游的 remote 连接器先在自己 PATH 里找 `gio`
  # （crates/plugins/remote/src/gvfs.rs 的 find_program("gio")），找不到就跳过 gvfs，
  # 一路落到 fstab，报「/etc/fstab 中没有指向它且您可以挂载的条目」。
  # Debian 包里 gio 来自 libglib2.0-bin（随 gvfs 依赖装进系统），但 NixOS 的
  # services.gvfs 只装 gvfs 守护进程与 D-Bus 激活文件，不把 glib 的 bin 放进 PATH，
  # 所以这里给 skwir 的 PATH 前置 nixpkgs 的 glib（gio）；gvfs 守护进程仍走系统的
  # services.gvfs。wrapProgram 会 --inherit-argv0，bin/skw 软链的 view 模式不受影响。
  postFixup = ''
    wrapProgram $out/bin/skwir \
      --prefix PATH : ${lib.makeBinPath [ glib ]}
  '';

  meta = {
    description = "Fast file manager driven equally by humans and AI agents (prebuilt release, full feature bundle)";
    homepage = "https://skwir.org";
    changelog = "https://github.com/skwir-org/skwir/blob/main/CHANGELOG.md";
    # 上游主体 Apache-2.0；随包的 STEP reader (ogeom) LGPL-2.1-only、
    # libheif 相关 LGPL-3.0-or-later、DjVu/Poppler 相关 GPL-3.0-only、
    # MuPDF 相关 AGPL-3.0-or-later（与上游 Nix 包的 license 列表一致）。
    license = with lib.licenses; [
      asl20
      lgpl21Only
      lgpl3Plus
      gpl3Only
      agpl3Plus
    ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "skwir";
  };
}
