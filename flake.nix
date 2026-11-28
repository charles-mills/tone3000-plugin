{
  description = "TONE3000 standalone app and audio plugins built from source";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  inputs.self.submodules = true;

  outputs =
    { nixpkgs, ... }:
    {
      overlays.default = final: _: {
        tone3000 = final.callPackage ./package.nix { };
      };

      packages = nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux" ] (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        rec {
          tone3000 = pkgs.callPackage ./package.nix { };
          default = tone3000;
        }
      );
    };
}
