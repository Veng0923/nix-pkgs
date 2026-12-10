# 把 pkgs/bennu-bin.nix 的 version 与 outputHash 更新到上游最新 release。
#
# 用法：
#   ./update.sh
#   # 直连 GitHub 不通时（例如本机要走 clash）：https_proxy=socks5://127.0.0.1:7897 ./update.sh
#
# 只改 version 与 outputHash 两行，改完请 `git diff` 看一眼，再 `nix build .#bennu-bin` 验证。
set -euo pipefail
cd "$(dirname "$0")"

file=pkgs/bennu-bin.nix
repo=nsjsv/Bennu

latest=$(curl -fsSL --max-time 30 "https://api.github.com/repos/$repo/releases/latest")
tag=$(printf '%s' "$latest" | python3 -c 'import json, sys; print(json.load(sys.stdin)["tag_name"])')
version=${tag#v}

current=$(sed -n 's/^  version = "\(.*\)";$/\1/p' "$file")
if [ "$version" = "$current" ]; then
  echo "bennu-bin 已是最新：$version"
  exit 0
fi

url="https://github.com/$repo/releases/download/$tag/bennu-$version-x86_64.tar.xz"
echo "下载 $url"
sha=$(curl -fsSL --max-time 600 "$url" | sha256sum | cut -d' ' -f1)

sed -i "s|^  version = \".*\";$|  version = \"$version\";|" "$file"
sed -i "s|^    outputHash = \".*\";$|    outputHash = \"$sha\";|" "$file"

echo "bennu-bin: $current -> $version"
echo "sha256: $sha"
