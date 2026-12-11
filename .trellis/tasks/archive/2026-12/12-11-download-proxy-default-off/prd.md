# 下载代理：默认不用，注入才用

## 目标

`bennu-bin` / `winc-bin` 两个 FOD 的下载**默认不叠代理**；只有调用方注入代理时才走代理。

用户价值：直连能通、或已在系统级走 TUN / 透明代理的环境，不该再被写死的
`socks5://127.0.0.1:7897` 拦住（本机没有 clash 时旧默认会直接让 FOD 下载失败）。

## 现状（改动前）

- `pkgs/bennu-bin.nix`、`pkgs/winc-bin.nix` 的包参数是 `proxy ? "socks5://127.0.0.1:7897"`，
  即默认强制走本机 clash 混合口。
- 选择链：`<PKG>_PROXY > proxy > https_proxy > all_proxy > 默认值`，
  变量经 `impureEnvVars` 白名单透传给 FOD 构建器。
- README「下载代理」段把默认值写成 clash 口，`override { proxy = ""; }` 才是直连。

## 需求

1. 两个包的 `proxy` 默认值改为空串（`proxy ? ""`），默认直连。
2. 保留全部注入路径，不改变优先级：
   `BENNU_PROXY/WINC_PROXY > proxy（含 override）> https_proxy > all_proxy`，
   `no_proxy` 仍在 `impureEnvVars` 里透传。
3. `buildCommand` 的选代理逻辑不变：`effective` 为空时不加 `--proxy`。
4. 同步注释与 README，使文档与新默认一致。

## 验收标准

- 无任何注入（无 `BENNU_PROXY`/`WINC_PROXY`/`https_proxy`/`all_proxy`、不 override）时，
  下载命令**不带** `--proxy`。
- 注入 `https_proxy` 或 `BENNU_PROXY` 或 `override { proxy = "…"; }` 时，
  下载命令带 `--proxy <注入值>`，且优先级与改动前一致。
- README「下载代理」段不再把 clash 口写成默认值。

## 范围外

- 不改 `update.sh`：它自身的 curl 直接吃调用方环境里的 `https_proxy`，与包内 FOD 无关。
- 不改 FOD 的 `outputHash` / `version`：`outputHashMode = "flat"` 下输出路径由哈希决定，
  改默认代理不会让已下载的 store 产物失效。
- 不动 dlopen 库、wrapper、桌面入口改写等与代理无关的部分。

## Spec 依据

- 无知识库子仓库：项目根无 `starnet_knowledge/`，`.gitmodules` 无知识库条目。
  依据取仓库内 `pkgs/*.nix`、`README.md`、`.trellis/tasks/archive/2026-12/12-10-winc-bin/` 的历史决策。
- 历史决策对本任务的约束：`12-10-winc-bin/prd.md` 曾把 `socks5://127.0.0.1:7897` 定为默认，
  本任务即撤销该默认（注入链保留）。
