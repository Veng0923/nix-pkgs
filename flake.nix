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
    # 之后包列表里直接写包名（如 `bennu-bin`、`winc-bin`）。
    overlays.default = final: _prev: {
      bennu-bin = final.callPackage ./pkgs/bennu-bin.nix { };
      winc-bin = final.callPackage ./pkgs/winc-bin.nix { };
    };

    # 单独构建与验证用：nix build .#bennu-bin / .#winc-bin
    packages.x86_64-linux = {
      bennu-bin = (nixpkgs.legacyPackages.x86_64-linux.extend self.overlays.default).bennu-bin;
      winc-bin = (nixpkgs.legacyPackages.x86_64-linux.extend self.overlays.default).winc-bin;
    };
  };
}
