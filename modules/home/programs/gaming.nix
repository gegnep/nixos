{
  config,
  pkgs,
  lib,
  hostOptions,
  ...
}:

{
  home.packages =
    with pkgs;
    [
      # Prism with JDKs covering most modded MC versions
      # (8: <=1.16, 17: 1.17-1.20.4, 21: 1.20.5+), jemalloc for alloc perf
      (pkgs.symlinkJoin {
        name = "prismlauncher";
        paths = [
          (prismlauncher.override {
            additionalPrograms = [ ffmpeg ];
            jdks = [
              jdk21
              jdk17
              jdk8
            ];
          })
        ];
        buildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          wrapProgram $out/bin/prismlauncher \
            --set LD_PRELOAD "${pkgs.jemalloc}/lib/libjemalloc.so"
        '';
      })
      packwiz

      steam-run
      gamescope

      # Mod Managers
      gale # thunderstore
      grimoire-deadlock # gamebanana -> deadlock
      ckan # comprehensive kerbal archive network
      satisfactorymodmanager # ficsit.app
    ]
    ++ lib.optionals hostOptions.features.vr [
      # SteamVR's vrclient.so (both the OpenVR and OpenXR runtime) gets loaded
      # into wayvr's process and expects FHS libs. RUNPATH doesn't apply to
      # runtime-loaded libs, so put them on LD_LIBRARY_PATH.
      # Missing per `ldd vrclient.so`: libGL.so.1, libEGL.so.1, libuuid.so.1
      (pkgs.symlinkJoin {
        name = "wayvr";
        paths = [ pkgs.wayvr ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          wrapProgram $out/bin/wayvr \
            --prefix LD_LIBRARY_PATH : ${
              lib.makeLibraryPath [
                pkgs.libGL
                pkgs.libuuid
              ]
            }
        '';
      })
    ];

  # SteamVR's "set as OpenXR runtime" button opens a vrmonitor:// URL that
  # nothing handles on NixOS. Point the loader at SteamVR's manifest directly.
  # Out-of-store so it tracks SteamVR updates without a rebuild.
  xdg.configFile."openxr/1/active_runtime.json" = lib.mkIf hostOptions.features.vr {
    source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.local/share/Steam/steamapps/common/SteamVR/steamxr_linux64.json";
  };

  programs.mangohud = {
    enable = true;
    settings = {
      gpu_temp = true;
      cpu_temp = true;
      fps = true;
      frametime = true;
      vulkan_driver = true;
    };
  };
}
