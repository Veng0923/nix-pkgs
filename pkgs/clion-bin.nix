# CLion 的预编译包：nixpkgs 的 clion 卡在 2026.2.4.1 且被标 knownVulnerabilities
# （CVE-2026-111497 捆绑的 .NET runtime 里的 Brotli 越界写，CISA KEV；CVE-2026-114938 JBR），
# 新版本 nixpkgs 里升不上去（2026.3.x 新增对已删包 libsoup_2_4 / webkitgtk_4_0 的依赖，
# 见 https://github.com/NixOS/nixpkgs/issues/590447，暂无维护者）。所以这里照 JetBrains
# 官方 Linux tarball 转写，直接取最新 release（2026.3.x 起自带修好的 .NET runtime 与 JBR）。
#
# 与 nixpkgs 的 clion 的差别：
#   - **保留 tarball 自带的 jbr 与 .NET runtime**：nixpkgs 会把 jbr 换成 nixpkgs 的
#     jetbrains-jdk、把 clion-radler 的 dotnet 换成 nixpkgs 的 dotnet sdk；这里要的正是
#     2026.3.x 里那套已修复的运行时，所以一个都不换，自包含。
#   - 只做「解包 + 补动态库 + 写 wrapper + 装 desktop/图标」，不编译。
#   - 只发 x86_64 与 aarch64 两个 Linux 资产（没有 mac/win 的 dmg/zip）。
{
  lib,
  stdenv,
  stdenvNoCC,
  curl,
  cacert,
  autoPatchelfHook,
  patchelf,
  makeWrapper,
  makeDesktopItem,
  unzip,
  zip,
  # 下面这组只补 tarball 里没有的那几个库（其余靠 tarball 自带 + rpath 补）：
  #   libmsalruntime.so（Microsoft.Identity.Client.NativeInterop，.NET 侧 MSAL 登录）
  #   要 curl / openssl / gtk3 / webkitgtk_4_1 / libsoup_3 / libsecret / p11-kit /
  #   harfbuzz / pango / cairo / gdk-pixbuf；libcef.so（JCEF）要 libudev；
  #   libcef.so（JCEF）还要 nss / nspr / libasound / libudev，JBR 的 libawt_xawt 要 libXtst，
  #   捆绑 Python 的 _crypt 要 libcrypt.so.1（nixpkgs 里是 libxcrypt-legacy）；
  #   .NET 的 libcoreclrtraceptprovider.so 要 lttng-ust；musl 目标那份 libdbgshim.so
  #   要 libc.musl-*.so.1（libgcc_s 由 stdenv.cc.cc.lib 提供）。
  openssl,
  alsa-lib,
  libxcrypt-legacy,
  libxtst,
  nspr,
  nss,
  gtk3,
  webkitgtk_4_1,
  libsoup_3,
  libsecret,
  p11-kit,
  harfbuzz,
  pango,
  cairo,
  gdk-pixbuf,
  udev,
  lttng-ust_2_12,
  musl,
  fontconfig,
  icu,
  # 下面这组只进 wrapper 的 LD_LIBRARY_PATH：CLion 平台核心用 FFM（不是 JNA）加载
  # 系统库，这些不在 ELF 的 DT_NEEDED 里，autoPatchelfHook 抓不到。
  e2fsprogs,
  libnotify,
  coreutils,
  git,
  gnugrep,
  which,
  # 下载代理：默认空串 = 不用代理（直连、或系统级走 TUN 时都不该再叠一层代理）。
  # 只有调用方**注入**代理时才走代理，两种注入方式：
  #   1) 包参数：`clion-bin.override { proxy = "socks5://127.0.0.1:7897"; }`
  #   2) 环境变量：CLION_PROXY / https_proxy / all_proxy（见下面 src 的 impureEnvVars）
  # 注意：download.jetbrains.com 在国内直连会 302 到 download-cdn.clf.jetbrains.com.cn，
  # 实测比走代理快得多（几十 MB/s vs 几百 KB/s），这里默认直连就是最优解。
  proxy ? "",
}:
let
  version = "2026.3.2.1";

  # 上游每个架构资产一个 sha256，分别钉住（值与 JetBrains 自己的
  # CLion-<版本>[-aarch64].tar.gz.sha256 里的 hex 一致）。
  # 这两行是 update.sh 的固定锚点，改格式前先看 update.sh。
  outputHash_x86_64 = "5d49fcf318a7fe14c07bb823453baa72c9fc462aa480a10580522957de171650";
  outputHash_aarch64 = "fa7d99c0ae15d65f9d4ed9ef7fc10f6fb3b6122f3b636bded4180fecf6e1e08f";

  isAarch64 = stdenv.hostPlatform.isAarch64;
  jbArch = if isAarch64 then "-aarch64" else "";

  url = "https://download.jetbrains.com/cpp/CLion-${version}${jbArch}.tar.gz";

  # 下载单独做成一个固定输出派生（FOD）：沙箱里只有它能联网。
  # 不用 fetchurl 而手写，是为了自己掌握「代理从哪来」——
  #   impureEnvVars 只列了 CLION_PROXY 这类本包专属名字，
  #   别的包的派生根本没声明它们，所以用
  #     --option impure-env "CLION_PROXY=socks5://127.0.0.1:1080"
  #   注入的值**只作用于 clion**，不会影响同一次构建里其它包的下载
  #   （Nix 只把 impureEnvVars 里列出的变量交给对应的构建器）。
  #   注意这条要生效，调用方得启用 configurable-impure-env 实验特性；
  #   没启用时改地址请用包参数 proxy（`clion-bin.override { proxy = "…"; }`）。
  # 优先级：CLION_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）。
  src = stdenvNoCC.mkDerivation {
    # 这里必须用 name 而不是 pname/version：store 路径要带 .tar.gz 后缀，
    # 否则外层 stdenv 的 unpackPhase 认不出压缩格式（匹配的是 *.tar.* 分支）。
    # 文件名与上游资产一致，nix-store --add-fixed 预置时路径也能对得上。
    name = "CLion-${version}${jbArch}.tar.gz";

    outputHashMode = "flat"; # $out 就是那个 .tar.gz 本体
    outputHashAlgo = "sha256";
    outputHash = if isAarch64 then outputHash_aarch64 else outputHash_x86_64;

    nativeBuildInputs = [ curl ];
    # 沙箱里没有 /etc/ssl，curl 得显式指向 CA 包
    SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";

    impureEnvVars = [
      "CLION_PROXY"
      "proxy"
      "https_proxy"
      "all_proxy"
      "no_proxy"
    ];

    buildCommand = ''
      effective=${lib.escapeShellArg proxy}
      if [ -n "''${CLION_PROXY:-}" ]; then effective="$CLION_PROXY"
      elif [ -n "''${proxy:-}" ]; then effective="$proxy"
      elif [ -n "''${https_proxy:-}" ]; then effective="$https_proxy"
      elif [ -n "''${all_proxy:-}" ]; then effective="$all_proxy"
      fi

      proxy_args=()
      if [ -n "$effective" ]; then proxy_args=(--proxy "$effective"); fi

      echo "clion-bin: 下载 ${url}（代理：''${effective:-不使用}）"
      curl --fail --location --retry 3 --retry-delay 2 --connect-timeout 20 \
        "''${proxy_args[@]}" \
        --output "$out" \
        ${lib.escapeShellArg url}
    '';
  };

  # wrapper 里要补的运行时库：既写 LD_LIBRARY_PATH（FFM 与 dlopen 走这个），
  # 也写进 clion64.vmoptions 的 -Djna.library.path（插件里的 JNA 走这个）。
  #   - e2fsprogs / libnotify / libsecret / udev：CLion 平台核心用 FFM 加载的系统库
  #     （不在 ELF 的 DT_NEEDED 里，autoPatchelfHook 抓不到）；
  #   - icu：clion-radler 的 .NET 后端（Rider.Backend，PID 在 backend.*-err.log 里）启动时
  #     自己找 libicu，找不到就 FailFast：
  #       Couldn't find a valid ICU package installed on the system. Please install libicu ...
  #     （同样是 dlopen 探版本号，不在 DT_NEEDED 里）；
  #   - openssl：clion-radler 的 .NET 后端（Rider.Backend）的 crypto 原生库运行时探
  #     OpenSSL，探不到就 FailFast：No usable version of libssl was found；
  #   - fontconfig：JBR 的 libfontmanager.so 不是 DT_NEEDED 链接它，而是运行时
  #     dlopen("libfontconfig.so.1") 调 FcInitLoadConfigAndFonts。libfontmanager.so 又没有
  #     .note.dlopen 段，autoPatchelfHook 既看不见这个 dlopen、也不会把 runtimeDependencies
  #     写进共享库的 RPATH（那个只作用于可执行文件），所以只能靠 LD_LIBRARY_PATH。
  #     缺了它 CLion 启动即抛
  #       java.lang.RuntimeException: Fontconfig head is null, check your fonts or fonts configuration
  #     （nixpkgs 的 clion 不踩是因为它换成自己编译的 jetbrains-jdk，那份 JBR 的 rpath
  #      里直接带了 nixpkgs 的 fontconfig，见 nixpkgs 的 jetbrains-jdk/common.nix）。
  platformLibs = [
    e2fsprogs
    fontconfig
    icu
    libnotify
    libsecret
    openssl
    udev
  ];
  libPath = lib.makeLibraryPath platformLibs;

  # tarball 里没有 .desktop（只有 bin/clion.png 与 bin/clion.svg），照 nixpkgs 的
  # clion desktop 项自己生成；StartupWMClass 与 JetBrains 的 wmClass（jetbrains-clion）一致。
  desktopItem = makeDesktopItem {
    name = "clion";
    exec = "clion";
    icon = "clion";
    desktopName = "CLion";
    comment = "C/C++ IDE from JetBrains";
    genericName = "C/C++ IDE";
    categories = [ "Development" ];
    startupWMClass = "jetbrains-clion";
  };
in
stdenv.mkDerivation {
  pname = "clion-bin";
  inherit version src;

  # tarball 顶层是单目录 clion-<版本>/，unpackPhase 会自己把它当 sourceRoot。
  nativeBuildInputs = [
    autoPatchelfHook
    patchelf
    makeWrapper
    # 下面 installPhase 里重打 IDE 运行时自己解包的两个压缩包要用
    unzip
    zip
  ];

  # 只列 tarball 里确实缺的那几个（详见文件头的参数注释）：
  # autoPatchelfHook 会优先用 $out 里自带的同名库（jbr/lib、bin/lldb/... 里那堆），
  # 找不到才落到这里。
  buildInputs = [
    stdenv.cc.cc.lib
    curl
    openssl
    alsa-lib
    libxcrypt-legacy
    libxtst
    nspr
    nss
    gtk3
    webkitgtk_4_1
    libsoup_3
    libsecret
    p11-kit
    harfbuzz
    pango
    cairo
    gdk-pixbuf
    udev
    lttng-ust_2_12
    musl
    fontconfig
  ];


  # 发行包二进制保持原样，不再 strip
  dontStrip = true;

  postPatch = ''
    # 1) 远程开发后端的「自包含运行时」删掉：里面的 Xvfb 要 libpam / libaudit（X11 服务端
    #    才用得上），nixpkgs 的 jetbrains builder 也是同样处理（不打包 remote-dev-server
    #    的 selfcontained）。删掉后 Remote Development 后端不可用，其它功能不受影响。
    rm -rf plugins/remote-dev-server/selfcontained

    # 2) 移动端 .NET 调试代理（ICorDebugMobile/agent/android/*）是给 Android 设备用的
    #    预编译 .so，依赖 Android 的 Bionic（unversioned liblog.so / libc.so / libm.so /
    #    libdl.so），在桌面上既跑不了也用不上；留在包里只会让 autoPatchelfHook 报缺依赖。
    rm -rf plugins/clion-radler/DotFiles/ICorDebugMobile

    # 3) 捆绑的 lldb / gdb 里那份 Python 3.12 的 lib-dynload 是按 OpenSSL 1.1 编译的
    #    （_ssl / _hashlib 要 libssl.so.1.1 / libcrypto.so.1.1），nixpkgs 的 openssl 只给
    #    .so.3；照 nixpkgs 的 jetbrains shared-libs hook 做同样的 soname 改写。
    find . -path '*lib-dynload/*.so' -print0 | xargs -0 -r -n1 patchelf \
      --replace-needed libssl.so.1.1 libssl.so.3 \
      --replace-needed libcrypto.so.1.1 libcrypto.so.3

    # 4) libjcef.so 的 rpath 里带 "."，autoPatchelfHook 会把 "." 解析成构建目录、
    #    从而优先用 tarball 里自带的库并往 rpath 里写构建期路径（nixpkgs 同款处理）。
    if [ -e plugins/jcef-plugin/jcef/libjcef.so ]; then
      patchelf --set-rpath '$ORIGIN' plugins/jcef-plugin/jcef/libjcef.so
    fi

    # 5) JNA 的库搜索路径写进 vmoptions（FFM 那条走 wrapper 的 LD_LIBRARY_PATH）
    echo "-Djna.library.path=${libPath}" >> bin/clion64.vmoptions
  '';

  # tarball 里剩下的缺依赖项都是「跨平台/跨架构资产里那几样桌面上用不到的」：
  #   - libnsl.so.1：捆绑 Python 的 nis 模块（glibc 2.26 起已移除 libnsl.so.1）
  #   - libc.musl-*.so.1 / libc.so / libm.so / libdl.so / liblog.so：musl 与 Android 目标的
  #     调试辅助库（arm/aarch64 的 ELF 会被 autoPatchelfHook 按架构跳过，x86_64 的跳过不了）
  autoPatchelfIgnoreMissingDeps = [
    "libnsl.so.1"
    "libc.so"
    "libm.so"
    "libdl.so"
    "liblog.so"
    "libc.musl-*.so.1"
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/{clion,bin,share/icons/hicolor/scalable/apps,share/icons/hicolor/128x128/apps}

    # tarball 内容是 clion-<版本>/ 一整棵树，原样放到 $out/clion
    cp -a . $out/clion

    # IDE 运行时会把这两个压缩包解到 ~/.cache（可写）再跑里面的原生二进制，而它们是通用
    # 发行版二进制，ELF interpreter 写死 /lib64/ld-linux-x86-64.so.2 —— NixOS 上没有这个路径，
    # 一启动就 ENOENT（idea.log 里表现为 DaemonClient 连续 10 次重试 + exit 127）。
    # 这里构建期解包 → autoPatchelf（改 interpreter + 补 RPATH 到 nixpkgs 的 glibc 等）→
    # 按原文件名打回去，运行时照旧解包即可跑：
    #   - plugins/platform-daemon-plugin/jetbrainsd_linux_*.tar.gz（jetbrainsd + askpass）
    #   - plugins/fullLine/full-line-native-server-linux-*.zip（full-line-inference）
    patch_runtime_archive() {
      local archive=$1 work
      work=$(mktemp -d)
      case "$archive" in
        *.zip) unzip -q "$archive" -d "$work" ;;
        *.tar.gz) tar -xzf "$archive" -C "$work" ;;
        *) echo "patch_runtime_archive: 不认识的归档 $archive" >&2; return 1 ;;
      esac
      autoPatchelf "$work"
      case "$archive" in
        *.zip) (cd "$work" && zip -qr "$archive" .) ;;
        *.tar.gz) tar -czf "$archive" -C "$work" . ;;
      esac
      rm -rf "$work"
    }
    for archive in \
      "$out"/clion/plugins/platform-daemon-plugin/jetbrainsd_linux_*.tar.gz \
      "$out"/clion/plugins/fullLine/full-line-native-server-linux-*.zip; do
      [ -f "$archive" ] && patch_runtime_archive "$archive"
    done

    # desktop 与图标（tarball 里没有 .desktop，图标是 bin/clion.{png,svg}）
    ln -s $out/clion/bin/clion.svg $out/share/icons/hicolor/scalable/apps/clion.svg
    ln -s $out/clion/bin/clion.png $out/share/icons/hicolor/128x128/apps/clion.png
    # $out/share 已存在（下面两个图标目录），所以这里建的是 share/applications 本身这个软链
    ln -s ${desktopItem}/share/applications $out/share/applications

    # 与 nixpkgs 的 clion 一致：bin/clion（原生 launcher ELF）与 bin/clion.sh
    # 都套 wrapper —— 两个都可能在别处被直接调用（例如 bin/clion 里再 exec clion.sh）。
    for launcher in "$out/clion/bin/clion" "$out/clion/bin/clion.sh"; do
      wrapProgram "$launcher" \
        --prefix PATH : "${
          lib.makeBinPath [
            coreutils
            git
            gnugrep
            which
          ]
        }:$out/clion/jbr/bin" \
        --prefix LD_LIBRARY_PATH : "${libPath}" \
        --set-default CLION_JDK "$out/clion/jbr" \
        --set-default JDK_HOME "$out/clion/jbr" \
        --set-default JAVA_HOME "$out/clion/jbr"
    done

    ln -s $out/clion/bin/clion $out/bin/clion

    runHook postInstall
  '';

  meta = {
    description = "C/C++ IDE from JetBrains (prebuilt release, bundled fixed JBR + .NET runtime)";
    homepage = "https://www.jetbrains.com/clion/";
    license = lib.licenses.unfree;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "clion";
  };
}
