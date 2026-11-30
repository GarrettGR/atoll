{
  description = "Atoll: a notch-aware Material 3 desktop shell for Quickshell (bar, control center, notifications, media, OSD)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
  };

  outputs = inputs @ {
    self,
    flake-parts,
    ...
  }:
    flake-parts.lib.mkFlake {inherit inputs;} {
      systems = ["aarch64-linux" "x86_64-linux"];

      flake = {
        # Use both: the NixOS one adds UPower, the fonts and the per-process
        # CPU exporter; the Home Manager one runs the shell. Exported under
        # both Home Manager output names in use (homeModules is the newer
        # convention `nix flake check` knows).
        homeModules.default = import ./nix/hm-module.nix self;
        homeManagerModules.default = self.homeModules.default;
        nixosModules.default = ./nix/nixos-module.nix;
      };

      perSystem = {pkgs, ...}: let
        quickshell = pkgs.quickshell;
        # Qt's QML tooling, from the same Qt as Quickshell so the language
        # server and linter see the same QtQuick the shell runs on.
        qtdeclarative = pkgs.kdePackages.qtdeclarative;
        qmlImportPath = "${quickshell}/lib/qt-6/qml";
        shell = ./shell;
      in {
        packages = {
          inherit quickshell;
          # `nix run`: the shell straight from this tree. It reads the same
          # ~/.config/atoll/settings.json as the installed one, and falls
          # back to built-in defaults without it.
          default = pkgs.writeShellApplication {
            name = "atoll";
            runtimeInputs = [quickshell];
            text = ''exec qs -p ${shell} "$@"'';
          };
        };

        devShells.default = pkgs.mkShell {
          packages = [
            quickshell
            qtdeclarative # qmlls, qmllint, qmlformat
            pkgs.matugen
            pkgs.jq
            pkgs.alejandra
          ];
          # For qmlls (editor completion) and qmllint. `qs.*` imports won't
          # resolve outside Quickshell itself; nix/qmllint.sh works around
          # that for `nix flake check`.
          QML_IMPORT_PATH = "${qmlImportPath}:${qtdeclarative}/lib/qt-6/qml";
          shellHook = ''
            echo "qs -p shell      run the shell from this checkout (hot reloads)"
          '';
        };

        # Fails on what would stop the shell loading (syntax, misspelled
        # types or modules); see nix/qmllint.sh.
        checks.qmllint = pkgs.runCommand "qmllint" {nativeBuildInputs = [qtdeclarative];} ''
          bash ${./nix/qmllint.sh} ${shell} ${qmlImportPath} ${qtdeclarative}/lib/qt-6/qml > $out
        '';

        formatter = pkgs.alejandra;
      };
    };
}
