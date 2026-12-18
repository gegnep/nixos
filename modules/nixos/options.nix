{ lib, ... }:

{
  options.mySystem = {
    desktop = {
      wms = lib.mkOption {
        type = lib.types.listOf (
          lib.types.enum [
            "niri"
          ]
        );
        default = [ "niri" ];
        description = "Window managers/compositors to enable on this host";
      };

      monitors = lib.mkOption {
        type = lib.types.listOf (
          lib.types.submodule {
            options = {
              name = lib.mkOption {
                type = lib.types.str;
                description = "Output name (DP-3, HDMI-A-1, eDP-1, etc.)";
              };
              width = lib.mkOption { type = lib.types.int; };
              height = lib.mkOption { type = lib.types.int; };
              refresh = lib.mkOption {
                type = lib.types.float;
                default = 60.0;
              };
              x = lib.mkOption {
                type = lib.types.int;
                default = 0;
              };
              y = lib.mkOption {
                type = lib.types.int;
                default = 0;
              };
              scale = lib.mkOption {
                type = lib.types.float;
                default = 1.0;
              };
              vrr = lib.mkOption {
                type = lib.types.bool;
                default = false;
              };
              primary = lib.mkOption {
                type = lib.types.bool;
                default = false;
                description = "Designates primary monitor for games and notifications";
              };
            };
          }
        );
        default = [ ];
        description = "Monitor layout for this host";
      };
    };

    hardware = {
      gpu = lib.mkOption {
        type = lib.types.enum [
          "amd"
          "intel"
          "nvidia"
          "none"
        ];
        default = "none";
        description = "Which GPU stack to enable";
      };

      form = lib.mkOption {
        type = lib.types.enum [
          "desktop"
          "laptop"
        ];
        default = "desktop";
        description = "Physical form factor - gates kernel, swap, & power management";
      };

      swapfile = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Create a swapfile at /var/lib/swapfile";
        };
        sizeGB = lib.mkOption {
          type = lib.types.int;
          default = 16;
          description = "Swapfile size in GiB";
        };
      };
      peripherals.wooting = lib.mkEnableOption "Wooting keyboard udev rules";
    };

    features = {
      gaming = lib.mkEnableOption "Steam, gamescope, Proton, etc.";
      vr = lib.mkEnableOption "Steam Frame / SteamVR streaming host";
      streaming = lib.mkEnableOption "OBS + v4l2loopback";
      audioProduction = lib.mkEnableOption "Bitwig, yabridge, etc.";
    };

    homelab = {
      cache.enable = lib.mkEnableOption "homelab Harmonia binary cache";
      remoteBuilder.enable = lib.mkEnableOption "homelab as a distributed-build machine";
    };

    backup = {
      enable = lib.mkEnableOption "restic push to the homelab REST server";
      paths = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Paths to backup";
      };
      exclude = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "restic --exclude patterns";
      };
      onCalendar = lib.mkOption {
        type = lib.types.str;
        default = "23:00 UTC";
        description = ''
          UTC on purpose: homelab prunes repos at 02:00 UTC with an exclusive lock, client runs must be well clear of it
        '';
      };
    };
  };
}
