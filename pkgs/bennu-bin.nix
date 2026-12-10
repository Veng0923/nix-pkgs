# Bennu 文件管理器（Rust + Iced）的预编译包：nixpkgs 未收录，本仓库照 AUR 的 bennu-bin 转写。
# 上游发布的是编译好的 usr/ 树（不是源码），所以只做「解包 + 补动态库 + 改死路径」，不编译。
# 发行包只出 x86_64。
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  acl,
  alsa-lib,
  dav1d,
  fontconfig,
  glib,
  libjpeg_turbo,
  libnotify,
  libxkbcommon,
  vulkan-loader,
  wayland,
  xorg,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "bennu-bin";
  version = "0.6.1";

  src = fetchurl {
    url = "https://github.com/nsjsv/Bennu/releases/download/v${finalAttrs.version}/bennu-${finalAttrs.version}-x86_64.tar.xz";
    # 与 AUR bennu-bin 的 sha256sums_x86_64 一致（已下载核对）
    sha256 = "a0bfd1b5ce8915c1f640c05b728b2103e8e1a41cbefb98bb3fe15f31632d7441";
  };

  sourceRoot = "bennu-${finalAttrs.version}-x86_64";

  nativeBuildInputs = [ autoPatchelfHook ];

  # 依赖表取自 AUR PKGBUILD 的 depends：
  #   alsa-lib / glib / acl / libjpeg-turbo / dav1d 是 ELF 里 DT_NEEDED 直接要的；
  #   wayland / libxkbcommon / libX11 等由 winit 在运行时 dlopen（autoPatchelf 会把
  #   buildInputs 全塞进 RPATH，dlopen 也能找到）；fontconfig 给字体、vulkan-loader 给 wgpu。
  # libjpeg 要开 JPEG8：上游按 v8 ABI 编译（libjpeg.so.8），而 nixpkgs 的 libjpeg_turbo
  # 默认出 libjpeg.so.62，不开的话 bennu-decoder 起不来、预览全废。
  buildInputs = [
    acl
    alsa-lib
    dav1d
    fontconfig
    glib
    (libjpeg_turbo.override { enableJpeg8 = true; })
    libnotify
    libxkbcommon
    vulkan-loader
    wayland
    xorg.libX11
    xorg.libXcursor
    xorg.libXi
    xorg.libxcb
  ];

  # 发行包的二进制已经 strip 过，再 strip 一遍只会报错
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -a usr/. $out/
    runHook postInstall
  '';

  # dbus 服务与 systemd 用户单元里写死了 Arch 的 /usr 前缀（/usr/bin/bennu、
  # /usr/lib/bennu/bennu-searchd），NixOS 上没有 /usr，改成 store 路径。
  postInstall = ''
    find $out/share/dbus-1 $out/lib/systemd -name '*.service' -exec \
      sed -i -e "s|/usr/bin/bennu|$out/bin/bennu|g" \
             -e "s|/usr/lib/bennu/|$out/lib/bennu/|g" {} +
  '';

  meta = {
    description = "Linux desktop file manager written in Rust and Iced (prebuilt release)";
    homepage = "https://github.com/nsjsv/Bennu";
    license = with lib.licenses; [ gpl3Plus mit isc ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "bennu";
  };
})
