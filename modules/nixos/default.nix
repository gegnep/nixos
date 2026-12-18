{ ... }:

{
  imports = [
    ./boot.nix
    ./desktop.nix
    ./flatpak.nix
    ./hardware
    ./homelab.nix
    ./networking.nix
    ./nix.nix
    ./options.nix
    ./performance.nix
    ./pki.nix
    ./programs.nix
    ./restic.nix
    ./secrets.nix
    ./users.nix
    ./vr.nix

    ./wm/niri.nix
  ];
}
