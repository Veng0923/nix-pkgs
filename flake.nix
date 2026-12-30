{
  description = "Veng0923 的自定义 Nix 包集合：nixpkgs 未收录的包（多为 AUR / Arch 官方仓库转写）集中在这里";

  # 独立构建/验证（nix build .#bennu-bin）时用得上；作为 overlay 被配置仓库消费时，
  # 消费方会写 inputs.nixpkgs.follows = "nixpkgs"，不会求值第二份 nixpkgs。
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs = { self, nixpkgs }: {
    # 消费方式（在 NixOS / home-manager 配置的 flake.nix 里）：
    #   inputs.nix-pkgs = {
    #     url = "github:Veng0923/nix-pkgs";
    #     inputs.nixpkgs.follows = "nixpkgs";
    #   };
    #   modules = [ { nixpkgs.overlays = [ nix-pkgs.overlays.default ]; } ];
    # 之后包列表里直接写包名（如 `bennu-bin`、`winc-bin`、`navop-bin`、`lamco-rdp-server-bin`、`shotori-bin`、`transom-bin`、`openxplorer-bin`、`kuku-remote-lite-bin`、`openidea-bin`、`plinth-bin`、`apifox-bin`、`clion-bin`、`ironrdp-viewer-bin`、`pure-clash-bin`、`clashlite-bin`、`skwir-bin`、`scoria-bin`、`opensidian-bin`）。
    overlays.default = final: _prev: {
      bennu-bin = final.callPackage ./pkgs/bennu-bin.nix { };
      winc-bin = final.callPackage ./pkgs/winc-bin.nix { };
      navop-bin = final.callPackage ./pkgs/navop-bin.nix { };
      lamco-rdp-server-bin = final.callPackage ./pkgs/lamco-rdp-server-bin.nix { };
      shotori-bin = final.callPackage ./pkgs/shotori-bin.nix { };
      transom-bin = final.callPackage ./pkgs/transom-bin.nix { };
      openxplorer-bin = final.callPackage ./pkgs/openxplorer-bin.nix { };
      kuku-remote-lite-bin = final.callPackage ./pkgs/kuku-remote-lite-bin.nix { };
      openidea-bin = final.callPackage ./pkgs/openidea-bin.nix { };
      plinth-bin = final.callPackage ./pkgs/plinth-bin.nix { };
      apifox-bin = final.callPackage ./pkgs/apifox-bin.nix { };
      clion-bin = final.callPackage ./pkgs/clion-bin.nix { };
      ironrdp-viewer-bin = final.callPackage ./pkgs/ironrdp-viewer-bin.nix { };
      pure-clash-bin = final.callPackage ./pkgs/pure-clash-bin.nix { };
      clashlite-bin = final.callPackage ./pkgs/clashlite-bin.nix { };
      skwir-bin = final.callPackage ./pkgs/skwir-bin.nix { };
      scoria-bin = final.callPackage ./pkgs/scoria-bin.nix { };
      opensidian-bin = final.callPackage ./pkgs/opensidian-bin.nix { };
    };

    # 单独构建与验证用：nix build .#bennu-bin / .#winc-bin / .#navop-bin / .#lamco-rdp-server-bin / .#shotori-bin / .#transom-bin / .#openxplorer-bin / .#kuku-remote-lite-bin / .#openidea-bin / .#plinth-bin / .#apifox-bin / .#clion-bin / .#ironrdp-viewer-bin / .#pure-clash-bin / .#clashlite-bin / .#skwir-bin / .#scoria-bin / .#opensidian-bin
    # （apifox-bin、clion-bin 与 clashlite-bin 是 unfree，单独构建时还要 NIXPKGS_ALLOW_UNFREE=1 与 --impure）
    packages.x86_64-linux = {
      bennu-bin = (nixpkgs.legacyPackages.x86_64-linux.extend self.overlays.default).bennu-bin;
      winc-bin = (nixpkgs.legacyPackages.x86_64-linux.extend self.overlays.default).winc-bin;
      navop-bin = (nixpkgs.legacyPackages.x86_64-linux.extend self.overlays.default).navop-bin;
      lamco-rdp-server-bin = (nixpkgs.legacyPackages.x86_64-linux.extend self.overlays.default).lamco-rdp-server-bin;
      shotori-bin = (nixpkgs.legacyPackages.x86_64-linux.extend self.overlays.default).shotori-bin;
      transom-bin = (nixpkgs.legacyPackages.x86_64-linux.extend self.overlays.default).transom-bin;
      openxplorer-bin = (nixpkgs.legacyPackages.x86_64-linux.extend self.overlays.default).openxplorer-bin;
      kuku-remote-lite-bin = (nixpkgs.legacyPackages.x86_64-linux.extend self.overlays.default).kuku-remote-lite-bin;
      openidea-bin = (nixpkgs.legacyPackages.x86_64-linux.extend self.overlays.default).openidea-bin;
      plinth-bin = (nixpkgs.legacyPackages.x86_64-linux.extend self.overlays.default).plinth-bin;
      apifox-bin = (nixpkgs.legacyPackages.x86_64-linux.extend self.overlays.default).apifox-bin;
      clion-bin = (nixpkgs.legacyPackages.x86_64-linux.extend self.overlays.default).clion-bin;
      ironrdp-viewer-bin = (nixpkgs.legacyPackages.x86_64-linux.extend self.overlays.default).ironrdp-viewer-bin;
      pure-clash-bin = (nixpkgs.legacyPackages.x86_64-linux.extend self.overlays.default).pure-clash-bin;
      clashlite-bin = (nixpkgs.legacyPackages.x86_64-linux.extend self.overlays.default).clashlite-bin;
      skwir-bin = (nixpkgs.legacyPackages.x86_64-linux.extend self.overlays.default).skwir-bin;
      scoria-bin = (nixpkgs.legacyPackages.x86_64-linux.extend self.overlays.default).scoria-bin;
      opensidian-bin = (nixpkgs.legacyPackages.x86_64-linux.extend self.overlays.default).opensidian-bin;
    };

    # navop-bin / lamco-rdp-server-bin / shotori-bin / transom-bin / kuku-remote-lite-bin / openidea-bin / plinth-bin / apifox-bin / clion-bin / ironrdp-viewer-bin / clashlite-bin / skwir-bin / opensidian-bin 的上游同时发 aarch64 资产，
    # 所以在 aarch64 配置里也能直接写包名；bennu-bin / winc-bin / openxplorer-bin / pure-clash-bin / scoria-bin 的上游只有 x86_64 资产，不在此导出。
    # 在 x86_64 机器上构建 aarch64 目标需要 aarch64 真机 / remote builder / binfmt。
    packages.aarch64-linux = {
      navop-bin = (nixpkgs.legacyPackages.aarch64-linux.extend self.overlays.default).navop-bin;
      lamco-rdp-server-bin = (nixpkgs.legacyPackages.aarch64-linux.extend self.overlays.default).lamco-rdp-server-bin;
      shotori-bin = (nixpkgs.legacyPackages.aarch64-linux.extend self.overlays.default).shotori-bin;
      transom-bin = (nixpkgs.legacyPackages.aarch64-linux.extend self.overlays.default).transom-bin;
      kuku-remote-lite-bin = (nixpkgs.legacyPackages.aarch64-linux.extend self.overlays.default).kuku-remote-lite-bin;
      openidea-bin = (nixpkgs.legacyPackages.aarch64-linux.extend self.overlays.default).openidea-bin;
      plinth-bin = (nixpkgs.legacyPackages.aarch64-linux.extend self.overlays.default).plinth-bin;
      apifox-bin = (nixpkgs.legacyPackages.aarch64-linux.extend self.overlays.default).apifox-bin;
      clion-bin = (nixpkgs.legacyPackages.aarch64-linux.extend self.overlays.default).clion-bin;
      ironrdp-viewer-bin = (nixpkgs.legacyPackages.aarch64-linux.extend self.overlays.default).ironrdp-viewer-bin;
      clashlite-bin = (nixpkgs.legacyPackages.aarch64-linux.extend self.overlays.default).clashlite-bin;
      skwir-bin = (nixpkgs.legacyPackages.aarch64-linux.extend self.overlays.default).skwir-bin;
      opensidian-bin = (nixpkgs.legacyPackages.aarch64-linux.extend self.overlays.default).opensidian-bin;
    };
  };
}
