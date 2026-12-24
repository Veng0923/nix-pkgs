# Apifox 的预编译包：nixpkgs 未收录，本仓库照上游官网的 Linux AppImage 包装。
# 上游（Apifox）是 API 文档 / 调试 / Mock / 自动化测试一体化工具（闭源、unfree），
# 官网每个架构提供一个 zip，里面各含一个 AppImage
# （Apifox-linux-latest.zip / Apifox-linux-arm64-latest.zip ->
#  Apifox.AppImage / Apifox-<版本>-arm64.AppImage）。
# 所以这里只做「从 zip 取出 AppImage + appimageTools.wrapType2（解包 + buildFHSEnv 运行）
# + 装上游自带的 desktop / 全部 hicolor 图标」，不编译。
# 支持 x86_64-linux 与 aarch64-linux：按 stdenv.hostPlatform 选对应架构的 zip。
#
# 注意：上游下载地址没有版本号（永远是 latest），版本号只能从包内 desktop 的
# X-AppImage-Version（或 resources/app.asar 里的 package.json）读到；这里把当前
# 版本号钉成 2.8.59，update.sh 用 AUR 的 apifox-bin 版本号来发现更新，
# 再重新下载两个 latest.zip 更新各自的 outputHash。
{
  lib,
  stdenv,
  stdenvNoCC,
  appimageTools,
  runCommand,
  unzip,
  curl,
  cacert,
  # 下载代理：默认空串 = 不用代理（直连、或系统级走 TUN 时都不该再叠一层代理）。
  # 只有调用方**注入**代理时才走代理，两种注入方式：
  #   1) 包参数：`apifox-bin.override { proxy = "socks5://127.0.0.1:7897"; }`
  #   2) 环境变量：APIFOX_PROXY / https_proxy / all_proxy（见下面 src 的 impureEnvVars）
  proxy ? "",
}:
let
  version = "2.8.59";

  # 上游每个架构的 AppImage zip，sha256 分别钉住。
  # 这两行是 update.sh 的固定锚点，改格式前先看 update.sh。
  outputHash_x86_64 = "3085518a3689f41d1ff28c4cd8cf0e9d5b0d54c5c77bb839f8327e1ddd719a1c";
  outputHash_aarch64 = "da2bccffab6dfbe8193e29f85febc8c7e3ed9fe502979c8734f5324e0aa7ec99";

  isAarch64 = stdenv.hostPlatform.isAarch64;

  # 上游资产名固定是 ...-latest.zip（不带版本号）。
  url = "https://file-assets.apifox.com/download/Apifox-linux-${if isAarch64 then "arm64-" else ""}latest.zip";

  # 下载单独做成一个固定输出派生（FOD）：沙箱里只有它能联网。
  # 不用 fetchurl 而手写，是为了自己掌握「代理从哪来」——
  #   impureEnvVars 只列了 APIFOX_PROXY 这类本包专属名字，
  #   别的包的派生根本没声明它们，所以用
  #     --option impure-env "APIFOX_PROXY=socks5://127.0.0.1:1080"
  #   注入的值**只作用于 apifox**，不会影响同一次构建里其它包的下载
  #   （Nix 只把 impureEnvVars 里列出的变量交给对应的构建器）。
  #   注意这条要生效，调用方得启用 configurable-impure-env 实验特性；
  #   没启用时改地址请用包参数 proxy（`apifox-bin.override { proxy = "…"; }`）。
  # 优先级：APIFOX_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）。
  src = stdenvNoCC.mkDerivation {
    # 这里必须用 name 而不是 pname/version：store 路径带 .zip 后缀，
    # 且与上游资产文件名一致（nix-store --add-fixed 预置时路径也能对得上）。
    name = if isAarch64 then "Apifox-linux-arm64-latest.zip" else "Apifox-linux-latest.zip";

    outputHashMode = "flat"; # $out 就是那个 .zip 本体
    outputHashAlgo = "sha256";
    outputHash = if isAarch64 then outputHash_aarch64 else outputHash_x86_64;

    nativeBuildInputs = [ curl ];
    # 沙箱里没有 /etc/ssl，curl 得显式指向 CA 包
    SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";

    impureEnvVars = [
      "APIFOX_PROXY"
      "proxy"
      "https_proxy"
      "all_proxy"
      "no_proxy"
    ];

    buildCommand = ''
      effective=${lib.escapeShellArg proxy}
      if [ -n "''${APIFOX_PROXY:-}" ]; then effective="$APIFOX_PROXY"
      elif [ -n "''${proxy:-}" ]; then effective="$proxy"
      elif [ -n "''${https_proxy:-}" ]; then effective="$https_proxy"
      elif [ -n "''${all_proxy:-}" ]; then effective="$all_proxy"
      fi

      proxy_args=()
      if [ -n "$effective" ]; then proxy_args=(--proxy "$effective"); fi

      echo "apifox-bin: 下载 ${url}（代理：''${effective:-不使用}）"
      curl --fail --location --retry 3 --retry-delay 2 --connect-timeout 20 \
        "''${proxy_args[@]}" \
        --output "$out" \
        ${lib.escapeShellArg url}
    '';
  };

  # zip 里就是一个 AppImage（x86_64 叫 Apifox.AppImage，aarch64 叫
  # Apifox-<版本>-arm64.AppImage），用 unzip -p 直接把唯一的 *.AppImage 流出来。
  appimage = runCommand "Apifox-${version}-${if isAarch64 then "arm64" else "x86_64"}.AppImage" {
    nativeBuildInputs = [ unzip ];
  } ''
    unzip -p ${src} '*.AppImage' > $out
    chmod +x $out
  '';

  # wrapType2 的产物只有 bin/apifox（buildFHSEnv 的 bwrap 包装，解包结果在它内部的
  # -extracted 派生里）；desktop 与图标要另从同一个解包结果取，故显式再解一次。
  # 同一组 {pname, version, src} 求值出的解包派生路径相同，build 时不会重复解包。
  extracted = appimageTools.extract {
    pname = "apifox";
    inherit version;
    src = appimage;
  };
  wrapped = appimageTools.wrapType2 {
    pname = "apifox";
    inherit version;
    src = appimage;
  };
in
stdenvNoCC.mkDerivation {
  pname = "apifox-bin";
  inherit version;

  # 不编译：只把 wrapType2 的包装产物与上游 AppDir 里的 desktop / 图标拼起来
  dontUnpack = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm0755 ${wrapped}/bin/apifox $out/bin/apifox
    install -Dm0644 ${extracted}/apifox.desktop $out/share/applications/apifox.desktop
    for f in ${extracted}/usr/share/icons/hicolor/*/apps/apifox.*; do
      size=$(basename "$(dirname "$(dirname "$f")")")
      install -Dm0644 "$f" "$out/share/icons/hicolor/$size/apps/$(basename "$f")"
    done
    runHook postInstall
  '';

  # 上游 desktop 里是裸 `AppRun --no-sandbox %U`，改成 store 绝对路径；
  # Icon / StartupWMClass / Categories 原样保留。
  postInstall = ''
    sed -i \
      -e "s|^Exec=AppRun |Exec=$out/bin/apifox |" \
      "$out/share/applications/apifox.desktop"
  '';

  meta = {
    description = "API documentation, debugging, mocking and automated testing platform (prebuilt AppImage)";
    homepage = "https://apifox.com/";
    license = lib.licenses.unfree;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "apifox";
  };
}
