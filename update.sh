# 把 pkgs/<包名>.nix 的 version 与各资产 outputHash* 更新到上游最新 release。
#
# 用法：
#   ./update.sh                    # 更新全部 -bin 包
#   ./update.sh navop-bin          # 只更新指定的包（bennu-bin / winc-bin / navop-bin / lamco-rdp-server-bin / shotori-bin / transom-bin / openxplorer-bin / kuku-remote-lite-bin / openidea-bin / plinth-bin / clion-bin）
#   # 直连 GitHub 不通时（例如本机要走 clash）：https_proxy=socks5://127.0.0.1:7897 ./update.sh
#
# 只改 version 与各资产的 outputHash* 行，改完请 `git diff` 看一眼，再 `nix build .#<包名>` 验证。
# navop-bin / lamco-rdp-server-bin / shotori-bin / transom-bin / kuku-remote-lite-bin / openidea-bin / plinth-bin / clion-bin 一个版本有两个架构资产，会一行一行地下载、重算、替换各自那行；
# openxplorer-bin / bennu-bin / winc-bin 只有一个 x86_64 资产。
# clion-bin 的资产不在 GitHub、而在 JetBrains（版本号取自 data.services.jetbrains.com），
# 且各架构资产旁就有 .sha256 文件，所以它不下载 2.1GB 本体、只取校验和（见 pkg_assets 第三列）。
set -euo pipefail
cd "$(dirname "$0")"

all_pkgs=(bennu-bin winc-bin navop-bin lamco-rdp-server-bin shotori-bin transom-bin openxplorer-bin kuku-remote-lite-bin openidea-bin plinth-bin clion-bin)

pkg_repo() {
  case "$1" in
    bennu-bin) echo "nsjsv/Bennu" ;;
    winc-bin) echo "DEEIX-AI/Winc" ;;
    navop-bin) echo "feigeCode/navop" ;;
    lamco-rdp-server-bin) echo "lamco-admin/lamco-rdp-server" ;;
    shotori-bin) echo "shotori-screenshot/shotori" ;;
    transom-bin) echo "jm2/transom" ;;
    openxplorer-bin) echo "AKolenda/openxplorer" ;;
    kuku-remote-lite-bin) echo "kukuvm/kuku-remote" ;;
    openidea-bin) echo "l0ng-ai/openidea" ;;
    plinth-bin) echo "DEEIX-AI/plinth" ;;
    # 非 GitHub：update_one 见到 jetbrains/ 前缀就去查 JetBrains 的 release 接口
    clion-bin) echo "jetbrains/CL" ;;
  esac
}

# 每个包的一组下载资产：每行「哈希行锚点|URL|校验和文件 URL（可选）」。
# 锚点是 pkgs/<包>.nix 里「到 = 之前」的整行前缀（含缩进），update_one 按它 sed 替换。
# 第三列非空时不下载 URL 本体（上游在旁边放了 .sha256 文件，例如 clion-bin 的 2.1GB tarball），
# 直接读那个文件里的 hex；为空则照旧下载 URL 全量算 sha256。
# $1 包名，$2 版本号（去掉 v 前缀），$3 上游原始 tag
pkg_assets() {
  case "$1" in
    bennu-bin)
      printf '    outputHash|https://github.com/nsjsv/Bennu/releases/download/%s/bennu-%s-x86_64.tar.xz\n' "$3" "$2"
      ;;
    winc-bin)
      printf '    outputHash|https://github.com/DEEIX-AI/Winc/releases/download/%s/winc-%s-1-x86_64.pkg.tar.zst\n' "$3" "$2"
      ;;
    navop-bin)
      printf '  outputHash_x86_64|https://github.com/feigeCode/navop/releases/download/v%s/navop_%s_amd64.deb\n' "$2" "$2"
      printf '  outputHash_aarch64|https://github.com/feigeCode/navop/releases/download/v%s/navop_%s_arm64.deb\n' "$2" "$2"
      ;;
    lamco-rdp-server-bin)
      printf '  outputHash_x86_64|https://github.com/lamco-admin/lamco-rdp-server/releases/download/v%s/lamco-rdp-server_%s-1_amd64.deb\n' "$2" "$2"
      printf '  outputHash_aarch64|https://github.com/lamco-admin/lamco-rdp-server/releases/download/v%s/lamco-rdp-server_%s-1_arm64.deb\n' "$2" "$2"
      ;;
    shotori-bin)
      printf '  outputHash_x86_64|https://github.com/shotori-screenshot/shotori/releases/download/v%s/shotori-v%s-x86_64.tar.gz\n' "$2" "$2"
      printf '  outputHash_aarch64|https://github.com/shotori-screenshot/shotori/releases/download/v%s/shotori-v%s-aarch64.tar.gz\n' "$2" "$2"
      ;;
    transom-bin)
      printf '  outputHash_x86_64|https://github.com/jm2/transom/releases/download/%s/transom-linux-x86_64.AppImage\n' "$3"
      printf '  outputHash_aarch64|https://github.com/jm2/transom/releases/download/%s/transom-linux-aarch64.AppImage\n' "$3"
      ;;
    openxplorer-bin)
      printf '    outputHash|https://github.com/AKolenda/openxplorer/releases/download/%s/openxplorer-%s-1-x86_64.pkg.tar.zst\n' "$3" "$2"
      ;;
    kuku-remote-lite-bin)
      printf '  outputHash_x86_64|https://github.com/kukuvm/kuku-remote/releases/download/%s/KuKu-Remote-Lite-linux-amd64.deb\n' "$3"
      printf '  outputHash_aarch64|https://github.com/kukuvm/kuku-remote/releases/download/%s/KuKu-Remote-Lite-linux-arm64.deb\n' "$3"
      ;;
    openidea-bin)
      printf '  outputHash_x86_64|https://github.com/l0ng-ai/openidea/releases/download/v%s/OpenIDEA_%s_amd64.deb\n' "$2" "$2"
      printf '  outputHash_aarch64|https://github.com/l0ng-ai/openidea/releases/download/v%s/OpenIDEA_%s_arm64.deb\n' "$2" "$2"
      ;;
    plinth-bin)
      printf '  outputHash_x86_64|https://github.com/DEEIX-AI/plinth/releases/download/v%s/plinth-%s-1-x86_64.pkg.tar.zst\n' "$2" "$2"
      printf '  outputHash_aarch64|https://github.com/DEEIX-AI/plinth/releases/download/v%s/plinth-%s-1-aarch64.pkg.tar.zst\n' "$2" "$2"
      ;;
    clion-bin)
      printf '  outputHash_x86_64|https://download.jetbrains.com/cpp/CLion-%s.tar.gz|https://download.jetbrains.com/cpp/CLion-%s.tar.gz.sha256\n' "$2" "$2"
      printf '  outputHash_aarch64|https://download.jetbrains.com/cpp/CLion-%s-aarch64.tar.gz|https://download.jetbrains.com/cpp/CLion-%s-aarch64.tar.gz.sha256\n' "$2" "$2"
      ;;
  esac
}

update_one() {
  local pkg=$1
  local file=pkgs/$pkg.nix

  local repo latest tag version current anchor url sha found
  repo=$(pkg_repo "$pkg")

  case "$repo" in
    jetbrains/*)
      # 取该产品最新正式 release 的版本号（type=release 不含 EAP）；没有 tag，version 直接用
      local code=${repo#jetbrains/}
      tag=""
      version=$(curl -fsSL --max-time 30 \
        "https://data.services.jetbrains.com/products/releases?code=$code&type=release&latest=true" \
        | python3 -c 'import json, sys; print(json.load(sys.stdin)[sys.argv[1]][0]["version"])' "$code")
      ;;
    *)
      latest=$(curl -fsSL --max-time 30 "https://api.github.com/repos/$repo/releases/latest")
      tag=$(printf '%s' "$latest" | python3 -c 'import json, sys; print(json.load(sys.stdin)["tag_name"])')
      version=${tag#v}
      ;;
  esac

  current=$(sed -n 's/^  version = "\(.*\)";$/\1/p' "$file")
  if [ "$version" = "$current" ]; then
    echo "$pkg 已是最新：$version"
    return 0
  fi

  found=0
  while IFS='|' read -r anchor url shaurl; do
    [ -n "$anchor" ] || continue
    found=1
    if [ -n "${shaurl:-}" ]; then
      echo "$pkg: 取校验和 $shaurl"
      sha=$(curl -fsSL --max-time 60 "$shaurl" | awk '{print $1}')
    else
      echo "$pkg: 下载 $url"
      sha=$(curl -fsSL --max-time 600 "$url" | sha256sum | cut -d' ' -f1)
    fi
    sed -i "s|^${anchor} = \".*\";$|${anchor} = \"$sha\";|" "$file"
    echo "$pkg: $(printf '%s' "$anchor" | tr -d ' ') sha256=$sha"
  done < <(pkg_assets "$pkg" "$version" "$tag")

  if [ "$found" -eq 0 ]; then
    echo "$pkg: 没有资产定义（检查 pkg_assets）" >&2
    return 3
  fi

  sed -i "s|^  version = \".*\";$|  version = \"$version\";|" "$file"
  echo "$pkg: $current -> $version"
}

targets=("$@")
if [ ${#targets[@]} -eq 0 ]; then
  targets=("${all_pkgs[@]}")
fi

for pkg in "${targets[@]}"; do
  if [ -z "$(pkg_repo "$pkg")" ]; then
    echo "未知包：$pkg（可用：${all_pkgs[*]}）" >&2
    exit 2
  fi
  if [ ! -f "pkgs/$pkg.nix" ]; then
    echo "缺文件：pkgs/$pkg.nix" >&2
    exit 2
  fi
done

for pkg in "${targets[@]}"; do
  update_one "$pkg"
done
