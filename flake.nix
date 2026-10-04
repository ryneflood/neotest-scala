{
  description = "neotest-scala development environment";

  inputs = { nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable"; };

  outputs = { self, nixpkgs }:
    let
      systems =
        [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];
      forAllSystems = f:
        nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in {
      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          name = "neotest-scala";
          packages = with pkgs; [
            # Scala toolchain, used by the runner and the end-to-end fixtures
            jdk21
            scala-cli
            bloop
            metals
            mill
            sbt
            # Lua side: tests run in headless Neovim, and the tree-sitter-scala
            # parser is compiled from source by `just test`
            neovim
            gcc
            git
            stylua
            just
          ];
        };
      });
    };
}
