# Pure Clash 的预编译包：nixpkgs 未收录，本仓库照上游 release 的 Debian 包转写。
# 上游（prime-zt/pure-clash）是 Rust + Zed GPUI 写的轻量原生 Mihomo 桌面客户端
# （GPL-3.0），管理订阅 / 代理组 / 连接 / 实时流量，并带系统代理与 TUN 支持。
# 每个 release 发 Linux 的 deb / rpm / AppImage（只有 x86_64，没有 aarch64），
# 且每个包都带随包 Mihomo 内核（这里 1.19.34 的静态 Go 二进制 pc-mihomo）与
# 离线 Geo 数据（GeoSite.dat / GeoIP.dat / Country.mmdb）。这里取 FHS 布局的 deb，
# 只做「解包 + 补动态库 + 改写 desktop 的 Exec」，不编译。
# 上游只发 x86_64 二进制，不导出 aarch64。
{
  lib,
  stdenv,
  stdenvNoCC,
  curl,
  cacert,
  binutils,
  libarchive,
  autoPatchelfHook,
  python3,
  noto-fonts-cjk-sans,
  libxcb,
  libxkbcommon,
  libglvnd,
  vulkan-loader,
  wayland,
  # 界面字重：上游 Linux 字体逻辑用 GPUI/cosmic-text 加载 Noto Sans CJK SC
  # 这种可变字体时总按 Regular(400) 光栅化（font_medium / font_semibold 都会
  # 被压回 400），所以默认字重看起来偏细。这里在构建期从 Noto Sans CJK SC
  # 可变字体切出静态字重，并把字体族改成专用名 PureClashUIFont1（同时改写
  # 主程序里的首选字体名）；可用 override { fontWeight = 600; } 调整。
  # 消费方需要把 pure-clash-bin 加进 NixOS 的 fonts.packages，字体才会被
  # 系统 fontconfig 收录并被应用发现。
  fontWeight ? 500,
  # 下载代理：默认空串 = 不用代理（直连、或系统级走 TUN 时都不该再叠一层代理）。
  # 只有调用方**注入**代理时才走代理，两种注入方式：
  #   1) 包参数：`pure-clash-bin.override { proxy = "socks5://127.0.0.1:7897"; }`
  #   2) 环境变量：PURE_CLASH_PROXY / https_proxy / all_proxy（见下面 src 的 impureEnvVars）
  proxy ? "",
}:
let
  version = "0.3.4";

  url = "https://github.com/prime-zt/pure-clash/releases/download/v${version}/pure-clash_${version}-1_amd64.deb";

  # 下载单独做成一个固定输出派生（FOD）：沙箱里只有它能联网。
  # 不用 fetchurl 而手写，是为了自己掌握「代理从哪来」——
  #   impureEnvVars 只列了 PURE_CLASH_PROXY 这类本包专属名字，
  #   别的包的派生根本没声明它们，所以用
  #     --option impure-env "PURE_CLASH_PROXY=socks5://127.0.0.1:1080"
  #   注入的值**只作用于 pure-clash**，不会影响同一次构建里其它包的下载
  #   （Nix 只把 impureEnvVars 里列出的变量交给对应的构建器）。
  #   注意这条要生效，调用方得启用 configurable-impure-env 实验特性；
  #   没启用时改地址请用包参数 proxy（`pure-clash-bin.override { proxy = "…"; }`）。
  # 优先级：PURE_CLASH_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）。
  src = stdenvNoCC.mkDerivation {
    # 这里必须用 name 而不是 pname/version：store 路径带 .deb 后缀便于排查，
    # 解包由下面自定义的 unpackPhase 处理（不靠 stdenv 猜格式）。
    # 文件名与上游资产一致，nix-store --add-fixed 预置时路径也能对得上。
    name = "pure-clash_${version}-1_amd64.deb";

    outputHashMode = "flat"; # $out 就是那个 .deb 本体
    outputHashAlgo = "sha256";
    # 上游 release 资产的 sha256（由 update.sh 下载重算核对）
    outputHash = "a6c1ad8227d8f4535540396facc52eb4d07965542057b25732726220a5a67802";

    nativeBuildInputs = [ curl ];
    # 沙箱里没有 /etc/ssl，curl 得显式指向 CA 包
    SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";

    impureEnvVars = [
      "PURE_CLASH_PROXY"
      "proxy"
      "https_proxy"
      "all_proxy"
      "no_proxy"
    ];

    buildCommand = ''
      effective=${lib.escapeShellArg proxy}
      if [ -n "''${PURE_CLASH_PROXY:-}" ]; then effective="$PURE_CLASH_PROXY"
      elif [ -n "''${proxy:-}" ]; then effective="$proxy"
      elif [ -n "''${https_proxy:-}" ]; then effective="$https_proxy"
      elif [ -n "''${all_proxy:-}" ]; then effective="$all_proxy"
      fi

      proxy_args=()
      if [ -n "$effective" ]; then proxy_args=(--proxy "$effective"); fi

      echo "pure-clash-bin: 下载 ${url}（代理：''${effective:-不使用}）"
      curl --fail --location --retry 3 --retry-delay 2 --connect-timeout 20 \
        "''${proxy_args[@]}" \
        --output "$out" \
        ${lib.escapeShellArg url}
    '';
  };
in
stdenv.mkDerivation {
  pname = "pure-clash-bin";
  inherit version src;

  nativeBuildInputs = [
    autoPatchelfHook
    # 构建期用 fonttools 把 Noto Sans CJK SC 可变字体切成静态字重（见上面 fontWeight）
    (python3.withPackages (ps: [ ps.fonttools ]))
    noto-fonts-cjk-sans
    # deb 是 ar 归档（debian-binary + control.tar.xz + data.tar.xz），
    # stdenv 默认的 unpackPhase 不认 .deb，只能自己拆：ar 取成员、bsdtar 解 data.tar.*。
    binutils
    libarchive
  ];

  # 依赖表取自上游 deb 的 Depends 与 ELF 实测（readelf -d 的 DT_NEEDED）：
  #   libxcb.so.1 / libxkbcommon.so.0 / libxkbcommon-x11.so.0 / libgcc_s.so.1 /
  #   libm.so.6 / libc.so.6；libgcc_s 由 stdenv.cc.cc.lib 提供。
  # autoPatchelfHook 会把它们写进 RPATH（只装真实 ELF，不靠 LD_LIBRARY_PATH）。
  buildInputs = [
    libxcb
    libxkbcommon
    stdenv.cc.cc.lib
  ];

  # 运行时 dlopen 的库（不在 DT_NEEDED 里，autoPatchelfHook 默认不会给它们写 RPATH）：
  #   libwayland-client.so.0 / libwayland-egl.so.1（wayland；Wayland 后端）
  #   libvulkan.so.1（vulkan-loader；wgpu 的 Vulkan 后端）
  #   libEGL.so.1（libglvnd；wgpu 的 GLES 后端）
  # 写进 RPATH（runtimeDependencies）而不是 makeWrapper 的 LD_LIBRARY_PATH：
  # 保持 bin/pure-clash 是 ELF 本体（通过 libexec 下的真实 ELF 的符号链接），
  # 上游按 current_exe() 的父目录找随包 kernel/ 与 geodata/，
  # 也用于 Linux TUN 服务安装器校验当前可执行文件路径。
  runtimeDependencies = [
    wayland
    vulkan-loader
    libglvnd
  ];

  # Vulkan ICD 与 NVIDIA/EGL 驱动在 NixOS 上位于 /run/opengl-driver/lib，
  # 不是 store 路径，补不进 runtimeDependencies，用 appendRunpaths 写进 RPATH。
  appendRunpaths = [ "/run/opengl-driver/lib" ];

  # 发行包的二进制（主程序与随包内核）已经 strip 过，再 strip 一遍只会报错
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
    # 上游在 Linux 按 current_exe() 的父目录解析随包资源：
    #   <program_dir>/kernel/<mihomo 版本>/pc-mihomo
    #   <program_dir>/geodata/{GeoSite.dat,GeoIP.dat,Country.mmdb,manifest.json,...}
    # 所以把 deb 的 /opt/pure-clash 整棵树放进 libexec/pure-clash/（内核与 Geo 数据
    # 保持与主程序同级），bin/pure-clash 只做符号链接；current_exe() 解析到真实路径后
    # 仍能找齐资源。随包 pc-mihomo 是静态 Go ELF，autoPatchelfHook 会跳过它，
    # 其 SHA-256 与二进制里编译进去的期望值保持一致（Linux TUN 服务安装时会校验）。
    mkdir -p $out/libexec/pure-clash $out/bin
    cp -a opt/pure-clash/. $out/libexec/pure-clash/
    ln -s ../libexec/pure-clash/pure-clash $out/bin/pure-clash

    install -Dm0644 usr/share/applications/pure-clash.desktop \
      $out/share/applications/pure-clash.desktop
    install -Dm0644 usr/share/icons/hicolor/64x64/apps/pure-clash.png \
      $out/share/icons/hicolor/64x64/apps/pure-clash.png
    install -Dm0644 usr/share/doc/pure-clash/copyright \
      $out/share/licenses/pure-clash/copyright
    runHook postInstall
  '';

  # desktop 里的裸 `pure-clash` 改成 store 绝对路径；
  # Icon / StartupWMClass / Categories 原样保留。
  # 另外生成静态字重字体并原地替换主程序里的首选字体名：
  #   1) 从随 nixpkgs 的 Noto Sans CJK SC 可变字体切出静态 fontWeight 字重，
  #      改名为 PureClashUIFont1，装进 share/fonts/（消费方加入 fonts.packages
  #      后系统 fontconfig 会收录，不影响系统自带的其他字体）；
  #   2) 主程序里只有一处 "Noto Sans CJK SC"（PREFERRED_UI_FAMILIES 与
  #      FALLBACK_CANDIDATES 被 rustc 合并成同一份 16 字节字面量），原地替换为
  #      等长的 "PureClashUIFont1"。静态字体没有 wght 可变轴，GPUI 的
  #      Weight::NORMAL 不会再把字重压回 400。
  postInstall = ''
    sed -i \
      -e "s|^Exec=pure-clash$|Exec=$out/bin/pure-clash|" \
      "$out/share/applications/pure-clash.desktop"

    mkdir -p "$out/share/fonts/pure-clash"
    TTC_PATH="${noto-fonts-cjk-sans}/share/fonts/opentype/noto-cjk/NotoSansCJK-VF.otf.ttc" \
    OUT_PATH="$out/share/fonts/pure-clash/PureClashUIFont1.otf" \
    WEIGHT=${toString fontWeight} \
    python3 - <<'PYFONT'
import os
from fontTools.ttLib import TTCollection
from fontTools.varLib.instancer import instantiateVariableFont

ttc = TTCollection(os.environ["TTC_PATH"], lazy=False)
font = next(f for f in ttc.fonts if f["name"].getDebugName(1) == "Noto Sans CJK SC")
weight = int(os.environ["WEIGHT"])
inst = instantiateVariableFont(font, {"wght": weight}, inplace=False, updateFontNames=False)

new_family = "PureClashUIFont1"
for rec in inst["name"].names:
    if rec.nameID in (1, 16):
        rec.string = new_family
    elif rec.nameID == 2:
        rec.string = "Regular"
    elif rec.nameID == 4:
        rec.string = f"{new_family} Regular"
    elif rec.nameID == 6:
        rec.string = f"{new_family}-Regular"
    elif rec.nameID == 17:
        rec.string = "Regular"
inst["OS/2"].usWeightClass = weight
inst.save(os.environ["OUT_PATH"])
PYFONT

    python3 - "$out/libexec/pure-clash/pure-clash" <<'PYPATCH'
import sys

path = sys.argv[1]
data = open(path, "rb").read()
old = b"Noto Sans CJK SC"
new = b"PureClashUIFont1"
assert len(old) == len(new) == 16
assert data.count(old) == 1, data.count(old)
with open(path, "wb") as f:
    f.write(data.replace(old, new))
PYPATCH
  '';

  meta = {
    description = "A lightweight native Mihomo desktop client built with Rust and Zed GPUI (prebuilt release)";
    homepage = "https://github.com/prime-zt/pure-clash";
    license = lib.licenses.gpl3Only;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "pure-clash";
  };
}
