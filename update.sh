# 把 pkgs/<包名>.nix 的 version 与 outputHash 更新到上游最新 release。
#
# 用法：
#   ./update.sh                    # 更新全部 -bin 包
#   ./update.sh winc-bin           # 只更新指定的包（bennu-bin / winc-bin）
#   # 直连 GitHub 不通时（例如本机要走 clash）：https_proxy=socks5://127.0.0.1:7897 ./update.sh
#
# 只改 version 与 outputHash 两行，改完请 `git diff` 看一眼，再 `nix build .#<包名>` 验证。
set -euo pipefail
cd "$(dirname "$0")"

all_pkgs=(bennu-bin winc-bin)

pkg_repo() {
  case "$1" in
    bennu-bin) echo "nsjsv/Bennu" ;;
    winc-bin) echo "DEEIX-AI/Winc" ;;
  esac
}

# $1 包名，$2 版本号（去掉 v 前缀），$3 上游原始 tag
pkg_url() {
  case "$1" in
    bennu-bin)
      printf 'https://github.com/nsjsv/Bennu/releases/download/%s/bennu-%s-x86_64.tar.xz\n' "$3" "$2"
      ;;
    winc-bin)
      printf 'https://github.com/DEEIX-AI/Winc/releases/download/%s/winc-%s-1-x86_64.pkg.tar.zst\n' "$3" "$2"
      ;;
  esac
}

update_one() {
  local pkg=$1
  local file=pkgs/$pkg.nix

  local repo latest tag version current url sha
  repo=$(pkg_repo "$pkg")

  latest=$(curl -fsSL --max-time 30 "https://api.github.com/repos/$repo/releases/latest")
  tag=$(printf '%s' "$latest" | python3 -c 'import json, sys; print(json.load(sys.stdin)["tag_name"])')
  version=${tag#v}

  current=$(sed -n 's/^  version = "\(.*\)";$/\1/p' "$file")
  if [ "$version" = "$current" ]; then
    echo "$pkg 已是最新：$version"
    return 0
  fi

  url=$(pkg_url "$pkg" "$version" "$tag")
  echo "$pkg: 下载 $url"
  sha=$(curl -fsSL --max-time 600 "$url" | sha256sum | cut -d' ' -f1)

  sed -i "s|^  version = \".*\";$|  version = \"$version\";|" "$file"
  sed -i "s|^    outputHash = \".*\";$|    outputHash = \"$sha\";|" "$file"

  echo "$pkg: $current -> $version"
  echo "sha256: $sha"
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
