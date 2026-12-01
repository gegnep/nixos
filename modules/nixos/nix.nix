{ lib, pkgs, ... }:

{
  nix = {
    package = pkgs.lixPackageSets.stable.lix;
    settings = {
      allowed-users = [ "@wheel" ];
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      substituters = [
        "https://nix-community.cachix.org"
        "https://noctalia.cachix.org"
        "https://cache.numtide.com"
      ];
      trusted-public-keys = [
        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
        "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
        "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
      ];
    };

    optimise = {
      automatic = true;
      dates = [ "daily" ];
    };
  };

  programs.nh = {
    enable = true;
    clean = {
      enable = true;
      extraArgs = "--keep-since 3d --keep 3";
    };
    flake = "/home/pengeg/nixos";
  };

  nixpkgs.config = {
    allowUnfree = true;
    allowInsecurePredicate =
      pkg:
      builtins.elem (lib.getName pkg) [
        "electron"
        "ventoy"
      ];
  };

  # TEMP overlays
  nixpkgs.overlays = [
    (final: prev: {
      # TEMP: cargo-setup-hook now forces AWS_LC_SYS_USE_SYSTEM=1; nixpkgs gale lacks aws-lc. Drop once fixed upstream.
      gale = prev.gale.overrideAttrs (old: {
        buildInputs = (old.buildInputs or [ ]) ++ [
          final.aws-lc
          final.sqlite
        ];
      });
    })
  ];
}
