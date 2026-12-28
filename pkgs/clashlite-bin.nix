# Clash Lite 的预编译包：nixpkgs 未收录，本仓库照上游 release 的 Debian 包转写。
# 上游（ClashLite/Clash-Lite）是 Rust + NSH（GTK4）写的轻量桌面代理客户端，
# 内置 Concord 内核与离线 Geo 数据（PolyForm Noncommercial 1.0.0，非自由软件；
# 随包 Concord 内核是 GPL-3.0-or-later）。每个 release 同时发 Linux 的 x64 与
# arm64 的 deb / rpm / AppImage / tar.gz / zip，这里取 FHS 布局的 deb，
# 只做「解包 + 补动态库 + 改写 desktop 的 Exec」，不编译。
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
  makeWrapper,
  gtk4,
  glib,
  pango,
  cairo,
  graphene,
  gdk-pixbuf,
  harfbuzz,
  fontconfig,
  libsecret,
  python3,
  # 下载代理：默认空串 = 不用代理（直连、或系统级走 TUN 时都不该再叠一层代理）。
  # 只有调用方**注入**代理时才走代理，两种注入方式：
  #   1) 包参数：`clashlite-bin.override { proxy = "socks5://127.0.0.1:7897"; }`
  #   2) 环境变量：CLASHLITE_PROXY / https_proxy / all_proxy（见下面 src 的 impureEnvVars）
  proxy ? "",
}:
let
  version = "0.6.1-fix";

  # 上游每个 release 的两个架构资产，sha256 分别钉住。
  # 这两行是 update.sh 的固定锚点（它按资产表逐个替换），改格式前先看 update.sh。
  outputHash_x86_64 = "82a384f203471141d431bdf576bab365e47ec8092a291640c30f296e481d09c8";
  outputHash_aarch64 = "05bb67e6e549f1dc25eb6f9cd6f665e067cdbe7eb122ffad28d881f1671e367d";

  isAarch64 = stdenv.hostPlatform.isAarch64;
  debArch = if isAarch64 then "arm64" else "amd64";

  url = "https://github.com/ClashLite/Clash-Lite/releases/download/v${version}/ClashLite-${version}-linux-${debArch}.deb";

  # 下载单独做成一个固定输出派生（FOD）：沙箱里只有它能联网。
  # 不用 fetchurl 而手写，是为了自己掌握「代理从哪来」——
  #   impureEnvVars 只列了 CLASHLITE_PROXY 这类本包专属名字，
  #   别的包的派生根本没声明它们，所以用
  #     --option impure-env "CLASHLITE_PROXY=socks5://127.0.0.1:1080"
  #   注入的值**只作用于 clashlite**，不会影响同一次构建里其它包的下载
  #   （Nix 只把 impureEnvVars 里列出的变量交给对应的构建器）。
  #   注意这条要生效，调用方得启用 configurable-impure-env 实验特性；
  #   没启用时改地址请用包参数 proxy（`clashlite-bin.override { proxy = "…"; }`）。
  # 优先级：CLASHLITE_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）。
  src = stdenvNoCC.mkDerivation {
    # 这里必须用 name 而不是 pname/version：store 路径带 .deb 后缀便于排查，
    # 解包由下面自定义的 unpackPhase 处理（不靠 stdenv 猜格式）。
    name = "clashlite-${version}-${debArch}.deb";

    outputHashMode = "flat"; # $out 就是那个 .deb 本体
    outputHashAlgo = "sha256";
    outputHash = if isAarch64 then outputHash_aarch64 else outputHash_x86_64;

    nativeBuildInputs = [ curl ];
    # 沙箱里没有 /etc/ssl，curl 得显式指向 CA 包
    SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";

    impureEnvVars = [
      "CLASHLITE_PROXY"
      "proxy"
      "https_proxy"
      "all_proxy"
      "no_proxy"
    ];

    buildCommand = ''
      effective=${lib.escapeShellArg proxy}
      if [ -n "''${CLASHLITE_PROXY:-}" ]; then effective="$CLASHLITE_PROXY"
      elif [ -n "''${proxy:-}" ]; then effective="$proxy"
      elif [ -n "''${https_proxy:-}" ]; then effective="$https_proxy"
      elif [ -n "''${all_proxy:-}" ]; then effective="$all_proxy"
      fi

      proxy_args=()
      if [ -n "$effective" ]; then proxy_args=(--proxy "$effective"); fi

      echo "clashlite-bin: 下载 ${url}（代理：''${effective:-不使用}）"
      curl --fail --location --retry 3 --retry-delay 2 --connect-timeout 20 \
        "''${proxy_args[@]}" \
        --output "$out" \
        ${lib.escapeShellArg url}
    '';
  };
in
stdenv.mkDerivation {
  pname = "clashlite-bin";
  inherit version src;

  nativeBuildInputs = [
    autoPatchelfHook
    # GTK4 应用的 GSettings schema、gdk-pixbuf loader 与 GIO 模块路径由包装器补齐；
    # 见下面 dontWrapGApps 的说明（不能让它自动包 concord）。
    wrapGAppsHook4
    makeWrapper
    # deb 是 ar 归档（debian-binary + control.tar.zst + data.tar.zst），
    # stdenv 默认的 unpackPhase 不认 .deb，只能自己拆：ar 取成员、bsdtar 解 data.tar.zst。
    binutils
    libarchive
    # 用来把主程序内嵌的 CONCORD_SHA256 改成 autoPatchelf 之后的 concord 哈希（见 preFixup）
    python3
  ];

  # 依赖表取自上游 deb 的 Depends 与 ELF 实测（readelf -d 的 DT_NEEDED）：
  #   clashlite：libgtk-4 / libgraphene-1.0 / libpango(-cairo/-ft2) / libcairo /
  #     libharfbuzz / libfontconfig / libglib / libgobject / libgio / libgcc_s / libm / libc；
  #   concord（随包内核）：libstdc++ / libgcc_s / libm / libc。
  # libgcc_s 与 libstdc++ 由 stdenv.cc.cc.lib 提供，autoPatchelfHook 把全部路径写进 RPATH。
  buildInputs = [
    gtk4
    glib
    pango
    cairo
    graphene
    gdk-pixbuf
    harfbuzz
    fontconfig
    stdenv.cc.cc.lib
  ];

  # 发行包的二进制（主程序与随包内核）已经 strip 过，再 strip 一遍只会报错
  dontStrip = true;

  # 不要自动 wrap：wrapGAppsHook4 会递归包住 $out/libexec 下所有可执行文件，
  # 包括随包 concord；concord 被换成 shell 包装脚本后，主程序启动内核时会按
  # SHA-256 校验失败。所以下面只手动包装 $out/bin/clashlite 这个入口。
  dontWrapGApps = true;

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
    # 上游 Linux 按 current_exe() 的父目录找随包资源：
    #   <program_dir>/concord
    #   <program_dir>/{GeoSite.dat,Country.mmdb}
    #   <program_dir>/assets/fonts/MiSansVF.ttf
    # 所以把 deb 的 /opt/clashlite 整棵树放进 libexec/clashlite/（真实 ELF 与资源同级），
    # bin/clashlite 由包装器指向它；/proc/self/exe 解析到 libexec 下真实路径后仍能找齐资源。
    mkdir -p $out/libexec/clashlite $out/bin
    cp -a opt/clashlite/. $out/libexec/clashlite/

    # 记录上游 concord 的原始 SHA-256（主程序编译时钉住的 verify_core 期望值）。
    # autoPatchelf 会改 interpreter 与 RUNPATH，fixup 之后要在主程序里改成新哈希。
    sha256sum $out/libexec/clashlite/concord | cut -d' ' -f1 \
      > "$NIX_BUILD_TOP/concord.orig.sha"

    # 桌面入口、图标、metainfo、许可证与文档保持上游 usr/share 布局。
    cp -a usr/share $out/share
    sed -i "s|^Exec=/usr/bin/clashlite$|Exec=$out/bin/clashlite|" \
      "$out/share/applications/clashlite.desktop"
    runHook postInstall
  '';

  # 包装入口脚本：
  #   1) 注入 wrapGAppsHook4 收集的 GTK4 schema / gdk-pixbuf / GIO 环境；
  #   2) PATH 前置 curl（订阅下载与检查更新用）、gsettings（GNOME 系统代理）
  #      与 secret-tool（libsecret，加密保存订阅链接用）。上游 deb 依赖 Debian
  #      基础系统的这些命令，NixOS 上不保证在 PATH 里。
  # 真实 ELF 保持在 libexec/clashlite/ 里不被包装，随包 concord 也不会被 shell 包装
  # （autoPatchelf 仍会改它的 interpreter / RUNPATH，见 preFixup）。
  postFixup = ''
    makeWrapper $out/libexec/clashlite/clashlite $out/bin/clashlite \
      "''${gappsWrapperArgs[@]}" \
      --prefix PATH : ${lib.makeBinPath [ curl (lib.getBin glib) libsecret ]}
  '';

  # 主程序启动 concord 前会校验它的 SHA-256（verify_core 对比编译进主程序的
  # CONCORD_SHA256），但 autoPatchelf 必须改 concord 的 interpreter（上游写死
  # /lib64/ld-linux-x86-64.so.2）并补上 libstdc++ / libgcc_s 的 RUNPATH，文件哈希
  # 随之改变。这里在 autoPatchelf 之后（postFixupHooks 里排在它后面）把主程序里
  # 内嵌的 64 字节哈希原地替换成新哈希，保持文件结构与校验一致。
  preFixup = ''
    fix_concord_hash() {
      local old_sha new_sha
      old_sha=$(cat "$NIX_BUILD_TOP/concord.orig.sha")
      new_sha=$(sha256sum $out/libexec/clashlite/concord | cut -d' ' -f1)
      [ "$old_sha" != "$new_sha" ] || return 0
      python3 - "$out/libexec/clashlite/clashlite" "$old_sha" "$new_sha" <<'PYCONCORD'
import sys

path, old, new = sys.argv[1], sys.argv[2].encode(), sys.argv[3].encode()
assert len(old) == len(new) == 64
data = open(path, "rb").read()
count = data.count(old)
if count == 0:
    raise SystemExit(f"concord upstream hash {old.decode()} not found in {path}")
with open(path, "wb") as f:
    f.write(data.replace(old, new))
print(f"clashlite-bin: rewrote CONCORD_SHA256 ({count}x) -> {new.decode()}")
PYCONCORD
    }
    postFixupHooks+=(fix_concord_hash)
  '';

  meta = {
    description = "Lightweight desktop proxy client with bundled Concord core (prebuilt release)";
    homepage = "https://github.com/ClashLite/Clash-Lite";
    # 上游主程序是 PolyForm Noncommercial 1.0.0（源可用但限制商用），
    # nixpkgs 没有对应 license 条目，按 unfree 处理；随包 Concord 内核是 GPL-3.0-or-later。
    license = lib.licenses.unfree;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "clashlite";
  };
}
