{
  description = "Development environment for linux-wallpaperengine-gui";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs =
    {
      self,
      nixpkgs,
      flake-utils,
    }:
    flake-utils.lib.eachDefaultSystem (
      system:
      let
        pkgs = import nixpkgs { inherit system; };
      in
      {
        devShells.default = pkgs.mkShell {
          packages = with pkgs; [
            go
            xmake
            gcc
            clang
            lld

            pkg-config
            qt6.qtbase
            qt6.qtdeclarative
            qt6.qtwayland

            curl
            gnutar
            gzip

            libayatana-appindicator
            gtk3

            golangci-lint
          ];

          shellHook = ''
            echo "Dev-shell ready with $(go version), $(xmake --version | head -n1)"
          '';
        };
      }
    );
}
