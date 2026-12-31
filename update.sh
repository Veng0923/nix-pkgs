# 把 pkgs/<包名>.nix 的 version 与各资产 outputHash* 更新到上游最新 release。
#
# 用法：
#   ./update.sh                    # 检查全部 -bin 包，列出可更新项后由用户按序号挑选
#   ./update.sh navop-bin          # 只检查指定的包（winc-bin / navop-bin / lamco-rdp-server-bin / shotori-bin / transom-bin / kuku-remote-lite-bin / openidea-bin / plinth-bin / apifox-bin / clion-bin / ironrdp-viewer-bin / clashlite-bin / skwir-bin / scoria-bin / opensidian-bin / quiet-md-bin）
#   # 挑选规则仿照 yay：输入序号，空格或逗号分隔（如 1 3）、区间（如 1-3）、^ 表示全部，回车取消。
#   # 直连 GitHub 不通时（例如本机要走 clash）：https_proxy=socks5://127.0.0.1:7897 ./update.sh
#
# 只改 version 与各资产的 outputHash* 行，改完请 `git diff` 看一眼，再 `nix build .#<包名>` 验证。
# navop-bin / lamco-rdp-server-bin / shotori-bin / transom-bin / kuku-remote-lite-bin / openidea-bin / plinth-bin / apifox-bin / clion-bin / ironrdp-viewer-bin / clashlite-bin / skwir-bin / opensidian-bin 一个版本有两个架构资产，会一行一行地下载、重算、替换各自那行；
# winc-bin / scoria-bin / quiet-md-bin 只有一个 x86_64 资产。
# clion-bin 的资产不在 GitHub、而在 JetBrains（版本号取自 data.services.jetbrains.com），
# 且各架构资产旁就有 .sha256 文件，所以它不下载 2.1GB 本体、只取校验和（见 pkg_assets 第三列）；
# ironrdp-viewer-bin 上游也提供 .sha256 sidecar，同样只取校验和文件。
# apifox-bin 也不在 GitHub：版本号取自 AUR 的 apifox-bin，资产是官网不带版本号的 latest.zip；
# 官网下载有 IP 频率限制/验证码，若本次下载拿到的是验证页而不是 zip，请手动下载并改两个 outputHash。
# quiet-md-bin 的 Linux 包在 download.quiet.md；版本号从 latest 响应的文件名取，
# 资产 URL 固定到 v<版本>/，并从同目录的 .sha256 sidecar 取校验和。
set -euo pipefail
cd "$(dirname "$0")"

all_pkgs=(winc-bin navop-bin lamco-rdp-server-bin shotori-bin transom-bin kuku-remote-lite-bin openidea-bin plinth-bin apifox-bin clion-bin ironrdp-viewer-bin clashlite-bin skwir-bin scoria-bin opensidian-bin quiet-md-bin)

pkg_repo() {
  case "$1" in
    winc-bin) echo "DEEIX-AI/Winc" ;;
    navop-bin) echo "feigeCode/navop" ;;
    lamco-rdp-server-bin) echo "lamco-admin/lamco-rdp-server" ;;
    shotori-bin) echo "shotori-screenshot/shotori" ;;
    transom-bin) echo "jm2/transom" ;;
    kuku-remote-lite-bin) echo "kukuvm/kuku-remote" ;;
    openidea-bin) echo "l0ng-ai/openidea" ;;
    plinth-bin) echo "DEEIX-AI/plinth" ;;
    # 非 GitHub：update_one 见到 aur/ 前缀就去查 AUR RPC 的 Version
    apifox-bin) echo "aur/apifox-bin" ;;
    # 非 GitHub：update_one 见到 jetbrains/ 前缀就去查 JetBrains 的 release 接口
    clion-bin) echo "jetbrains/CL" ;;
    # 同一个仓库按包前缀分别发 tag，repo#tag前缀 的形式让 fetch_latest 过滤对应包的 release
    ironrdp-viewer-bin) echo "Devolutions/IronRDP#ironrdp-viewer-v" ;;
    clashlite-bin) echo "ClashLite/Clash-Lite" ;;
    skwir-bin) echo "skwir-org/skwir" ;;
    scoria-bin) echo "RAGTUX-COM/Scoria" ;;
    opensidian-bin) echo "jpzk/opensidian" ;;
    # 非 GitHub：Linux 包由 download.quiet.md 分发，版本取 latest 下载的文件名
    quiet-md-bin) echo "download/quiet-md" ;;
  esac
}

# 每个包的一组下载资产：每行「哈希行锚点|URL|校验和文件 URL（可选）」。
# 锚点是 pkgs/<包>.nix 里「到 = 之前」的整行前缀（含缩进），update_one 按它 sed 替换。
# 第三列非空时不下载 URL 本体（上游在旁边放了 .sha256 文件，例如 clion-bin 的 2.1GB tarball），
# 直接读那个文件里的 hex；为空则照旧下载 URL 全量算 sha256。
# $1 包名，$2 版本号（去掉 v 前缀），$3 上游原始 tag
pkg_assets() {
  case "$1" in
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
    apifox-bin)
      printf '  outputHash_x86_64|https://file-assets.apifox.com/download/Apifox-linux-latest.zip\n'
      printf '  outputHash_aarch64|https://file-assets.apifox.com/download/Apifox-linux-arm64-latest.zip\n'
      ;;
    clion-bin)
      printf '  outputHash_x86_64|https://download.jetbrains.com/cpp/CLion-%s.tar.gz|https://download.jetbrains.com/cpp/CLion-%s.tar.gz.sha256\n' "$2" "$2"
      printf '  outputHash_aarch64|https://download.jetbrains.com/cpp/CLion-%s-aarch64.tar.gz|https://download.jetbrains.com/cpp/CLion-%s-aarch64.tar.gz.sha256\n' "$2" "$2"
      ;;
    ironrdp-viewer-bin)
      printf '  outputHash_x86_64|https://github.com/Devolutions/IronRDP/releases/download/%s/ironrdp-viewer-%s-linux-x64.tar.gz|https://github.com/Devolutions/IronRDP/releases/download/%s/ironrdp-viewer-%s-linux-x64.tar.gz.sha256\n' "$3" "$2" "$3" "$2"
      printf '  outputHash_aarch64|https://github.com/Devolutions/IronRDP/releases/download/%s/ironrdp-viewer-%s-linux-arm64.tar.gz|https://github.com/Devolutions/IronRDP/releases/download/%s/ironrdp-viewer-%s-linux-arm64.tar.gz.sha256\n' "$3" "$2" "$3" "$2"
      ;;
    clashlite-bin)
      printf '  outputHash_x86_64|https://github.com/ClashLite/Clash-Lite/releases/download/%s/ClashLite-%s-linux-x64.deb\n' "$3" "$2"
      printf '  outputHash_aarch64|https://github.com/ClashLite/Clash-Lite/releases/download/%s/ClashLite-%s-linux-arm64.deb\n' "$3" "$2"
      ;;
    skwir-bin)
      printf '  outputHash_x86_64|https://github.com/skwir-org/skwir/releases/download/%s/skwir-%s-linux-x86_64.tar.zst\n' "$3" "$2"
      printf '  outputHash_aarch64|https://github.com/skwir-org/skwir/releases/download/%s/skwir-%s-linux-aarch64.tar.zst\n' "$3" "$2"
      ;;
    scoria-bin)
      printf '    outputHash|https://github.com/RAGTUX-COM/Scoria/releases/download/v%s/scoria-v%s-x86_64-unknown-linux-gnu.tar.gz\n' "$2" "$2"
      ;;
    opensidian-bin)
      printf '  outputHash_x86_64|https://github.com/jpzk/opensidian/releases/download/v%s/opensidian-%s-x86_64.deb\n' "$2" "$2"
      printf '  outputHash_aarch64|https://github.com/jpzk/opensidian/releases/download/v%s/opensidian-%s-aarch64.deb\n' "$2" "$2"
      ;;
    quiet-md-bin)
      printf '    outputHash|https://download.quiet.md/v%s/quiet-md_%s_amd64.deb|https://download.quiet.md/v%s/quiet-md_%s_amd64.deb.sha256\n' "$2" "$2" "$2" "$2"
      ;;
  esac
}

# 查询上游最新版本，输出「version|tag」（clion-bin 没有 tag，第二列为空）
fetch_latest() {
  local pkg=$1 repo code json tag version
  repo=$(pkg_repo "$pkg")

  case "$repo" in
    aur/*)
      # 上游没有 GitHub release，只能取 AUR 包版本（形如 2.8.59-1，去掉 pkgrel）
      version=$(curl -fsSL --max-time 30 \
        "https://aur.archlinux.org/rpc/v5/info?arg[]=${repo#aur/}" \
        | python3 -c 'import json, sys; print(json.load(sys.stdin)["results"][0]["Version"].rsplit("-", 1)[0])') || return 1
      tag=""
      ;;
    jetbrains/*)
      # 取该产品最新正式 release 的版本号（type=release 不含 EAP）；没有 tag，version 直接用
      code=${repo#jetbrains/}
      version=$(curl -fsSL --max-time 30 \
        "https://data.services.jetbrains.com/products/releases?code=$code&type=release&latest=true" \
        | python3 -c 'import json, sys; print(json.load(sys.stdin)[sys.argv[1]][0]["version"])' "$code") || return 1
      tag=""
      ;;
    download/quiet-md)
      # download.quiet.md/latest 指向当前实际发布的 Linux 包；GitHub 的最新 tag
      # 可能先于 Linux 打包完成，因此用响应头里的文件名确定版本。
      version=$(curl -fsSI --max-time 30 \
        "https://download.quiet.md/latest/quiet-md_amd64.deb" \
        | python3 -c '
import re, sys
headers = sys.stdin.read()
m = re.search(r"filename=\"quiet-md_([^\"]+)_amd64\.deb\"", headers, re.I)
print(m.group(1) if m else "")
') || return 1
      tag="v$version"
      ;;
    *'#'*)
      # 同一个 GitHub 仓库按包前缀分别发 tag（如 Devolutions/IronRDP 的
      # ironrdp-viewer-v*），releases/latest 可能指向别的包，
      # 所以列出 releases 取第一条匹配前缀的正式 release。
      repo_base=${repo%%#*}
      tag_prefix=${repo#*#}
      json=$(curl -fsSL --max-time 30 "https://api.github.com/repos/$repo_base/releases?per_page=100") || return 1
      tag=$(printf '%s' "$json" | python3 -c '
import json, sys
prefix = sys.argv[1]
rels = json.load(sys.stdin)
print(next(r["tag_name"] for r in rels if not r["draft"] and not r["prerelease"] and r["tag_name"].startswith(prefix)))
' "$tag_prefix") || return 1
      version=${tag#"$tag_prefix"}
      version=${version#v}
      ;;
    *)
      json=$(curl -fsSL --max-time 30 "https://api.github.com/repos/$repo/releases/latest") || return 1
      tag=$(printf '%s' "$json" | python3 -c 'import json, sys; print(json.load(sys.stdin)["tag_name"])') || return 1
      version=${tag#v}
      ;;
  esac

  [ -n "$version" ] || return 1
  printf '%s|%s\n' "$version" "$tag"
}

# 把用户输入的序号串解析成 0 基下标（每行一个）；格式不合法返回非 0
decode_selection() {
  local input=$1 total=$2
  local token start end i
  input=${input//,/ }
  for token in $input; do
    if [ "$token" = "^" ]; then
      for ((i = 0; i < total; i++)); do printf '%s\n' "$i"; done
      return 0
    fi
    case "$token" in
      *-*)
        start=${token%%-*}
        end=${token#*-}
        [[ "$start" =~ ^[0-9]+$ && "$end" =~ ^[0-9]+$ ]] || return 1
        if [ "$start" -lt 1 ] || [ "$start" -gt "$end" ] || [ "$end" -gt "$total" ]; then
          return 1
        fi
        for ((i = start; i <= end; i++)); do printf '%s\n' "$((i - 1))"; done
        ;;
      *)
        [[ "$token" =~ ^[0-9]+$ ]] || return 1
        if [ "$token" -lt 1 ] || [ "$token" -gt "$total" ]; then
          return 1
        fi
        printf '%s\n' "$((token - 1))"
        ;;
    esac
  done
  return 0
}

# $1 包名，$2 最新版本号，$3 上游原始 tag
update_one() {
  local pkg=$1 version=$2 tag=$3
  local file=pkgs/$pkg.nix

  local current anchor url shaurl sha found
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

# 第一阶段：检查更新
upd_pkgs=()
upd_versions=()
upd_tags=()
failed_pkgs=()

echo "检查更新中..."
for pkg in "${targets[@]}"; do
  current=$(sed -n 's/^  version = "\(.*\)";$/\1/p' "pkgs/$pkg.nix")
  if latest=$(fetch_latest "$pkg"); then
    version=${latest%%|*}
    tag=${latest#*|}
    if [ "$version" != "$current" ]; then
      upd_pkgs+=("$pkg")
      upd_versions+=("$version")
      upd_tags+=("$tag")
    fi
  else
    echo "$pkg: 检查最新版本失败（跳过）" >&2
    failed_pkgs+=("$pkg")
  fi
done

if [ ${#upd_pkgs[@]} -eq 0 ]; then
  echo "全部已是最新。"
  exit 0
fi

echo
echo "可更新软件："
for i in "${!upd_pkgs[@]}"; do
  pkg=${upd_pkgs[$i]}
  current=$(sed -n 's/^  version = "\(.*\)";$/\1/p' "pkgs/$pkg.nix")
  printf ' %2d) %-24s %s -> %s\n' "$((i + 1))" "$pkg" "$current" "${upd_versions[$i]}"
done
echo

# 第二阶段：让用户按序号挑选（yay 风格）
selected_indices=()
while true; do
  printf '选择要升级的序号（如 1 3 / 1-3 / ^ 全部，回车取消）: '
  IFS= read -r answer || answer=""
  if [ -z "${answer//[[:space:]]/}" ]; then
    echo "已取消。"
    exit 0
  fi
  if picked=$(decode_selection "$answer" "${#upd_pkgs[@]}"); then
    mapfile -t selected_indices < <(printf '%s\n' "$picked" | sort -nu)
    break
  fi
  echo "无效选择，请重新输入。"
done

for i in "${selected_indices[@]}"; do
  update_one "${upd_pkgs[$i]}" "${upd_versions[$i]}" "${upd_tags[$i]}"
done
