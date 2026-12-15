# lamco-rdp-server 的预编译包：nixpkgs 未收录（BUSL-1.1，属 unfree），本仓库照上游 release 的
# Debian 包转写。上游每个 release 发两个架构的 deb
# （lamco-rdp-server_<版本>-1_amd64.deb / lamco-rdp-server_<版本>-1_arm64.deb），里面已经是
# 编译好的 usr/ 树（bin/lamco-rdp-server、bin/lamco-rdp-server-gui、lib/systemd/user 单元、
# desktop、图标），所以只做「解包 + 补动态库 + 改写 Exec 路径」，不编译。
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
  pam,
  libva,
  pipewire,
  libxkbcommon,
  libglvnd,
  libgbm,
  wayland,
  openh264,
  vulkan-loader,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  dbus,
  # 下载代理：默认空串 = 不用代理（直连、或系统级走 TUN 时都不该再叠一层代理）。
  # 只有调用方**注入**代理时才走代理，两种注入方式：
  #   1) 包参数：`lamco-rdp-server-bin.override { proxy = "socks5://127.0.0.1:7897"; }`
  #   2) 环境变量：LAMCO_RDP_PROXY / https_proxy / all_proxy（见下面 src 的 impureEnvVars）
  proxy ? "",
}:
let
  version = "1.4.6";

  # 上游每个 release 的两个架构资产，sha256 分别钉住（值取自上游 SHA256SUMS，
  # 与 release 资产本体下载后算的一致）。这两行是 update.sh 的固定锚点，改格式前先看 update.sh。
  outputHash_x86_64 = "5fcf58db6fb0bd3d4716ef38b9fa369382351c2f3512d4da46f273aee5c70d28";
  outputHash_aarch64 = "d0ae05ca54afda686236ea2ef130d23fb2e69cc6196ccd34090d094cb763f75c";

  isAarch64 = stdenv.hostPlatform.isAarch64;
  debArch = if isAarch64 then "arm64" else "amd64";

  url = "https://github.com/lamco-admin/lamco-rdp-server/releases/download/v${version}/lamco-rdp-server_${version}-1_${debArch}.deb";

  # 下载单独做成一个固定输出派生（FOD）：沙箱里只有它能联网。
  # 不用 fetchurl 而手写，是为了自己掌握「代理从哪来」——
  #   impureEnvVars 只列了 LAMCO_RDP_PROXY 这类本包专属名字，
  #   别的包的派生根本没声明它们，所以用
  #     --option impure-env "LAMCO_RDP_PROXY=socks5://127.0.0.1:1080"
  #   注入的值**只作用于 lamco-rdp-server**，不会影响同一次构建里其它包的下载
  #   （Nix 只把 impureEnvVars 里列出的变量交给对应的构建器）。
  #   注意这条要生效，调用方得启用 configurable-impure-env 实验特性；
  #   没启用时改地址请用包参数 proxy（`lamco-rdp-server-bin.override { proxy = "…"; }`）。
  # 优先级：LAMCO_RDP_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）。
  src = stdenvNoCC.mkDerivation {
    # 这里必须用 name 而不是 pname/version：store 路径带 .deb 后缀便于排查，
    # 解包由下面自定义的 unpackPhase 处理（不靠 stdenv 猜格式）。
    name = "lamco-rdp-server-${version}-${debArch}.deb";

    outputHashMode = "flat"; # $out 就是那个 .deb 本体
    outputHashAlgo = "sha256";
    outputHash = if isAarch64 then outputHash_aarch64 else outputHash_x86_64;

    nativeBuildInputs = [ curl ];
    # 沙箱里没有 /etc/ssl，curl 得显式指向 CA 包
    SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";

    impureEnvVars = [
      "LAMCO_RDP_PROXY"
      "proxy"
      "https_proxy"
      "all_proxy"
      "no_proxy"
    ];

    buildCommand = ''
      effective=${lib.escapeShellArg proxy}
      if [ -n "''${LAMCO_RDP_PROXY:-}" ]; then effective="$LAMCO_RDP_PROXY"
      elif [ -n "''${proxy:-}" ]; then effective="$proxy"
      elif [ -n "''${https_proxy:-}" ]; then effective="$https_proxy"
      elif [ -n "''${all_proxy:-}" ]; then effective="$all_proxy"
      fi

      proxy_args=()
      if [ -n "$effective" ]; then proxy_args=(--proxy "$effective"); fi

      echo "lamco-rdp-server-bin: 下载 ${url}（代理：''${effective:-不使用}）"
      curl --fail --location --retry 3 --retry-delay 2 --connect-timeout 20 \
        "''${proxy_args[@]}" \
        --output "$out" \
        ${lib.escapeShellArg url}
    '';
  };
in
stdenv.mkDerivation {
  pname = "lamco-rdp-server-bin";
  inherit version src;

  nativeBuildInputs = [
    autoPatchelfHook
    # deb 是 ar 归档（debian-binary + control.tar.xz + data.tar.xz），
    # stdenv 默认的 unpackPhase 不认 .deb，只能自己拆：ar 取成员、bsdtar 解 data.tar.xz。
    binutils
    libarchive
  ];

  # DT_NEEDED 直接要的库（实测 readelf -d）：libpam / libva(-drm) / libpipewire-0.3 /
  # libxkbcommon / libstdc++ / libgcc_s / glibc。autoPatchelfHook 会把它们写进 RPATH。
  buildInputs = [
    pam
    libva
    pipewire
    libxkbcommon
    stdenv.cc.cc.lib
  ];

  # 运行时 dlopen 的库（不在 DT_NEEDED 里，autoPatchelfHook 默认不会给它们写 RPATH）。
  # 名字取自上两进制里的字符串：
  #   libEGL.so.1（libglvnd；EGL 显存路径）
  #   libwayland-client.so.0（wayland）
  #   libopenh264.so / libopenh264-*.so（openh264；软件 H.264 编码，运行时动态加载）
  #   libX11 / libxcb / libXcursor / libXi（GUI 的 X11 后端）
  #   libdbus-1.so.3（GUI 的 D-Bus）
  #   libvulkan.so.1 / libgbm.so.1（上游 nix 包同样把它们放进运行时库路径；dlopen 时名字由别处拼出）
  # 写进 RPATH（runtimeDependencies）而不是 makeWrapper 的 LD_LIBRARY_PATH：
  # 保持 bin/lamco-rdp-server 是 ELF 本体，行为与上游原生包一致。
  runtimeDependencies = [
    libglvnd
    libgbm
    wayland
    openh264
    vulkan-loader
    libx11
    libxcb
    libxcursor
    libxi
    dbus
  ];

  # NVIDIA 的 libcuda.so.1 / libnvidia-encode.so.1 与 VA-API 驱动在 NixOS 上位于
  # /run/opengl-driver/lib（不是 store 路径，补不进 runtimeDependencies），
  # 用 appendRunpaths 写进 RPATH —— 与上游 nix 包的 LD_LIBRARY_PATH 后缀 /run/opengl-driver/lib 等价。
  appendRunpaths = [ "/run/opengl-driver/lib" ];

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

  postInstall = ''
    # systemd 用户单元的 ExecStart（/usr/bin/lamco-rdp-server）与 desktop 的 Exec
    # （裸命令名 lamco-rdp-server-gui）都改成 store 绝对路径。
    sed -i "s|/usr/bin/lamco-rdp-server|$out/bin/lamco-rdp-server|g" \
      "$out/lib/systemd/user/app-io.lamco.rdp-server.service"
    sed -i "s|^Exec=lamco-rdp-server-gui$|Exec=$out/bin/lamco-rdp-server-gui|" \
      "$out/share/applications/io.lamco.rdp-server.desktop"

    # deb 里没有 D-Bus 会话激活文件；按上游 packaging/dbus/io.lamco.RdpServer.service 补一份，
    # Exec 同样换成 store 路径（用户单元已在跑时用不到它，缺了它 D-Bus 激活找不到服务）。
    mkdir -p "$out/share/dbus-1/services"
    cat > "$out/share/dbus-1/services/io.lamco.RdpServer.service" <<EOF
[D-BUS Service]
Name=io.lamco.RdpServer
Exec=$out/bin/lamco-rdp-server --dbus-service
SystemdService=app-io.lamco.rdp-server.service
EOF
  '';

  meta = {
    description = "Native Wayland RDP server for Linux desktop sharing (prebuilt release)";
    homepage = "https://lamco.ai/";
    # BUSL-1.1：源码可得但非自由（nixpkgs 记为 unfreeRedistributable），单机自用免费
    license = lib.licenses.unfreeRedistributable;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "lamco-rdp-server";
  };
}
