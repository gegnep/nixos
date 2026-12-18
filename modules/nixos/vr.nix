{
  config,
  lib,
  pkgs,
  ...
}:
lib.mkIf config.mySystem.features.vr {
  networking.networkmanager.wifi.powersave = false;

  hardware.wirelessRegulatoryDatabase = true;
  boot.extraModprobeConfig = ''
    options cfg80211 ieee80211_regdom=US
  '';

  environment.systemPackages = [ pkgs.iw ];
}
