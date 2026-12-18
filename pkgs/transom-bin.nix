# transom 的预编译包：nixpkgs 未收录，本仓库照上游 release 的 AppImage 包装。
# 上游（jm2/transom）是 Rust + GTK4/libadwaita + FreeRDP 3 写的 RDP 客户端（只做 RDP），
# 每个 release 发两个架构的 AppImage（transom-linux-x86_64.AppImage / -aarch64.AppImage），
# AppImage 里已自带 FreeRDP 与 GTK 运行时（内含 FHS 风格的 AppDir）。
# 所以这里只做「AppImage 套 appimageTools.wrapType2（解包 + buildFHSEnv 运行）+ 装上游自带的
# desktop / 图标 / mime」，不编译。
# 支持 x86_64-linux 与 aarch64-linux：按 stdenv.hostPlatform 选对应架构的 AppImage。
{
  lib,
  stdenv,
  stdenvNoCC,
  appimageTools,
  curl,
  cacert,
  # 下载代理：默认空串 = 不用代理（直连、或系统级走 TUN 时都不该再叠一层代理）。
  # 只有调用方**注入**代理时才走代理，两种注入方式：
  #   1) 包参数：`transom-bin.override { proxy = "socks5://127.0.0.1:7897"; }`
  #   2) 环境变量：TRANSOM_PROXY / https_proxy / all_proxy（见下面 src 的 impureEnvVars）
  proxy ? "",
}:
let
  version = "0.1.4";

  # 上游每个 release 的两个架构资产，sha256 分别钉住（值与上游 SHA256SUMS.txt 一致）。
  # 这两行是 update.sh 的固定锚点，改格式前先看 update.sh。
  outputHash_x86_64 = "3611cb93cf9b6e00dc7f41e90f4c7cdb788e4887e70c261557b079d156f26e20";
  outputHash_aarch64 = "c243e3d5f67b66a59ca9c2533285cfcab47e692d34343668a064cc5bcc2dbe4c";

  isAarch64 = stdenv.hostPlatform.isAarch64;
  appimageArch = if isAarch64 then "aarch64" else "x86_64";

  url = "https://github.com/jm2/transom/releases/download/v${version}/transom-linux-${appimageArch}.AppImage";

  # 下载单独做成一个固定输出派生（FOD）：沙箱里只有它能联网。
  # 不用 fetchurl 而手写，是为了自己掌握「代理从哪来」——
  #   impureEnvVars 只列了 TRANSOM_PROXY 这类本包专属名字，
  #   别的包的派生根本没声明它们，所以用
  #     --option impure-env "TRANSOM_PROXY=socks5://127.0.0.1:1080"
  #   注入的值**只作用于 transom**，不会影响同一次构建里其它包的下载
  #   （Nix 只把 impureEnvVars 里列出的变量交给对应的构建器）。
  #   注意这条要生效，调用方得启用 configurable-impure-env 实验特性；
  #   没启用时改地址请用包参数 proxy（`transom-bin.override { proxy = "…"; }`）。
  # 优先级：TRANSOM_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）。
  src = stdenvNoCC.mkDerivation {
    # 这里必须用 name 而不是 pname/version：store 路径带 .AppImage 后缀便于排查。
    name = "transom-${version}-${appimageArch}.AppImage";

    outputHashMode = "flat"; # $out 就是那个 .AppImage 本体
    outputHashAlgo = "sha256";
    outputHash = if isAarch64 then outputHash_aarch64 else outputHash_x86_64;

    nativeBuildInputs = [ curl ];
    # 沙箱里没有 /etc/ssl，curl 得显式指向 CA 包
    SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";

    impureEnvVars = [
      "TRANSOM_PROXY"
      "proxy"
      "https_proxy"
      "all_proxy"
      "no_proxy"
    ];

    buildCommand = ''
      effective=${lib.escapeShellArg proxy}
      if [ -n "''${TRANSOM_PROXY:-}" ]; then effective="$TRANSOM_PROXY"
      elif [ -n "''${proxy:-}" ]; then effective="$proxy"
      elif [ -n "''${https_proxy:-}" ]; then effective="$https_proxy"
      elif [ -n "''${all_proxy:-}" ]; then effective="$all_proxy"
      fi

      proxy_args=()
      if [ -n "$effective" ]; then proxy_args=(--proxy "$effective"); fi

      echo "transom-bin: 下载 ${url}（代理：''${effective:-不使用}）"
      curl --fail --location --retry 3 --retry-delay 2 --connect-timeout 20 \
        "''${proxy_args[@]}" \
        --output "$out" \
        ${lib.escapeShellArg url}
    '';
  };

  # wrapType2 的产物只有 bin/transom（buildFHSEnv 的 bwrap 包装，解包结果在它内部的
  # -extracted 派生里）；desktop 与图标要另从同一个解包结果取，故显式再解一次。
  # 同一组 {pname, version, src} 求值出的解包派生路径相同，build 时不会重复下载/解包。
  extracted = appimageTools.extract {
    pname = "transom";
    inherit version src;
  };
  wrapped = appimageTools.wrapType2 {
    pname = "transom";
    inherit version src;
  };
in
stdenvNoCC.mkDerivation {
  pname = "transom-bin";
  inherit version;

  # 不编译：只把 wrapType2 的包装产物与上游 AppDir 里的 desktop/图标/mime 拼起来
  dontUnpack = true;
  dontBuild = true;

  # 只装 transom 自己的 share 数据：AppDir 的 usr/share/icons 里还有一整套 Adwaita
  # （几千个文件），没必要复制进 store。
  installPhase = ''
    runHook preInstall
    install -Dm0755 ${wrapped}/bin/transom $out/bin/transom
    install -Dm0644 ${extracted}/usr/share/applications/io.github.jm2.Transom.desktop \
      $out/share/applications/io.github.jm2.Transom.desktop
    for f in ${extracted}/usr/share/icons/hicolor/*/apps/io.github.jm2.Transom.*; do
      size=$(basename "$(dirname "$(dirname "$f")")")
      install -Dm0644 "$f" "$out/share/icons/hicolor/$size/apps/$(basename "$f")"
    done
    install -Dm0644 ${extracted}/usr/share/mime/packages/io.github.jm2.Transom.xml \
      $out/share/mime/packages/io.github.jm2.Transom.xml
    install -Dm0644 ${extracted}/usr/share/metainfo/io.github.jm2.Transom.metainfo.xml \
      $out/share/metainfo/io.github.jm2.Transom.metainfo.xml
    runHook postInstall
  '';

  # 上游 desktop 里是裸 `transom %U`（依赖 PATH），改成 store 绝对路径；
  # MimeType=application/x-rdp;x-scheme-handler/rdp 与 StartupWMClass 原样保留。
  postInstall = ''
    sed -i \
      -e "s|^Exec=transom|Exec=$out/bin/transom|" \
      "$out/share/applications/io.github.jm2.Transom.desktop"
  '';

  meta = {
    description = "HiDPI-correct RDP client (GTK4/libadwaita, Rust, FreeRDP 3) — prebuilt AppImage";
    homepage = "https://github.com/jm2/transom";
    license = lib.licenses.gpl3Plus;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "transom";
  };
}
