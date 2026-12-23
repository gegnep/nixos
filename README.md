# nixos

NixOS flake for my personal machines.

![desktop screenshot containing fastfetch](https://p.pengeg.com/AjQgdvXM.png)

## Hosts

| Host | Machine | Role |
|------|---------|------|
| **blackbox** | Ryzen 7 5800X3D, RX 9070 XT | Desktop — gaming, VR, audio production, streaming. CachyOS kernel, LACT. |
| **theseus** | Framework 13 Pro, X7 385H | Primary Laptop — gaming, LUKS2 (disko), fprintd, aggressive runtime PM. |
| **nixpad** | ThinkPad X1 Yoga Gen 6 | Laptop — LUKS2, fprintd, aggressive runtime PM. |

One `mkHost` call in `flake.nix` + `hosts/<name>/{default.nix, hardware-configuration.nix}` (`+ disko.nix` on `theseus`), driven by `mySystem.*`:

```nix
mySystem = {
  desktop  = { wms = [ "niri" ]; monitors = [ ... ]; };
  hardware = { form = "desktop|laptop"; gpu = "amd|intel|nvidia|none";
               swapfile = { ... }; peripherals.wooting = bool; };
  features = { gaming; vr; streaming; audioProduction; };      # bools
  homelab  = { cache.enable; remoteBuilder.enable; };
  backup   = { enable; paths; exclude; onCalendar; };          # restic → homelab
};
```

## Layout

<details>
<summary>Click to expand</summary>

```text
.
├── flake.nix / flake.lock
├── hosts/
│   ├── blackbox/                      # desktop
│   ├── theseus/                       # primary laptop (LUKS + disko)
│   └── nixpad/                        # laptop (LUKS)
├── secrets/                           # sops (age)
└── modules/
    ├── nixos/                         # system-level
    │   ├── options.nix                # mySystem.* definitions
    │   ├── boot.nix                   # systemd-boot, kernel (form-gated), swap
    │   ├── desktop.nix                # pipewire, ly, locale, scx-loader
    │   ├── flatpak.nix                # declarative flatpaks via nix-flatpak
    │   ├── homelab.nix                # Harmonia cache + remote builder
    │   ├── networking.nix             # resolved, tailscale, mullvad, NM (laptop/VR-gated)
    │   ├── nix.nix                    # lix, substituters, nh
    │   ├── performance.nix            # sysctl tweaks, gamemode
    │   ├── pki.nix                    # certifi CA override (security.pki blacklist)
    │   ├── programs.nix               # steam (millennium), regionlock, fonts, nix-ld, appimage
    │   ├── restic.nix                 # backups to homelab REST server
    │   ├── secrets.nix                # sops-nix
    │   ├── users.nix
    │   ├── vr.nix                     # Wi-Fi powersave off, regdom (VR-gated)
    │   ├── hardware/                  # gated: amd, intel, nvidia, laptop, wooting
    │   └── wm/niri.nix                # nixpkgs niri
    │
    └── home/                          # home-manager
        ├── packages.nix               # general CLI/GUI tools
        ├── desktop/
        │   ├── common/                # packages, services, theme, nautilus, noctalia, xdg
        │   └── wm/niri/               # config + binds
        ├── programs/
        │   ├── agent-sandbox.nix      # shared bwrapper preset for agent sandboxes
        │   ├── agents.nix             # claude, antigravity, kiro, tuicr, ripwire; opencode + kiro-cli (sandboxed)
        │   ├── audio.nix              # bitwig, yabridge (gated on audioProduction)
        │   ├── chat.nix               # chatterino, zoom; vesktop + slack (sandboxed)
        │   ├── chromium.nix           # secondary browser (testing, work, Claude in Chrome)
        │   ├── cli.nix
        │   ├── fastfetch/             # module + λ-styled logo
        │   ├── firefox.nix
        │   ├── gaming.nix             # steam extras, prism, mod managers, wayvr (gated)
        │   ├── git.nix
        │   ├── laptop.nix             # pen/tablet + misc laptop utils
        │   ├── neovim.nix             # via nvf + neovide (also imported by homelab flake)
        │   ├── obs.nix                # (gated on streaming)
        │   ├── rustypaste.nix         # homelab pastebin client
        │   ├── spotify.nix            # spicetify
        │   ├── terminals.nix          # ghostty + alacritty
        │   ├── thunderbird.nix
        │   └── zen.nix                # zen browser (default), catppuccin + betterfox
        └── shell/zsh.nix              # zsh + p10k (also imported by the homelab flake)
```

</details>

- **Gating**: system modules gate on `mySystem.*`; home modules use `lib.optional` imports.
- **Agents & sandboxing**: `opencode` and `kiro-cli` use `bwrapperPresets.devshell` + `agent-sandbox.nix`; `slack` and `vesktop` use `bwrapperPresets.desktop`. `claude`, `antigravity`, `opencode2-desktop`, and `kiro` run outside bwrapper, with configs symlinked out-of-store from `~/dev/harness`.

## Inputs

[home-manager](https://github.com/nix-community/home-manager) · [nvf](https://github.com/notashelf/nvf) · [noctalia](https://github.com/noctalia-dev/noctalia) · [Chaotic-Nyx](https://github.com/chaotic-cx/nyx) (CachyOS kernel + cache) · [nix-bwrapper](https://github.com/Naxdy/nix-bwrapper) · [sops-nix](https://github.com/Mic92/sops-nix) · [nixos-hardware](https://github.com/NixOS/nixos-hardware) · [disko](https://github.com/nix-community/disko) · [catppuccin/nix](https://github.com/catppuccin/nix) · [zen-browser](https://github.com/0xc000022070/zen-browser-flake) · [spicetify-nix](https://github.com/Gerg-L/spicetify-nix) · [nix-flatpak](https://github.com/gmodena/nix-flatpak) · [nix-index-database](https://github.com/nix-community/nix-index-database) · [NUR](https://github.com/nix-community/NUR) · [llm-agents](https://github.com/numtide/llm-agents.nix) · [regionlock](https://github.com/gegnep/regionlock)

## Automation

Driven by [gegnep/nixos-prod](https://github.com/gegnep/nixos-prod):
- Nightly `flake-builder` owns `flake.lock`: bumps inputs, builds `blackbox`, `nixpad`, and `theseus`, and pushes only if all succeed.
- Harmonia serves closures; a nightly Claude scan triages build failures and files deprecation issues here.

## Theming

Catppuccin Mocha + Lavender via `catppuccin.autoEnable = true`. Exceptions: Zen (flake preset), Firefox (Stylus), GTK4 (symlinks), Vesktop (Vencord toggle), cursors (`phinger-cursors-light`).

## Building

```sh
nh os switch                                        # on the host
sudo nixos-rebuild switch --flake .#<hostname>      # anywhere
```

---
*portions of this configuration were developed in collaboration with a myriad of AI agents; AI suggestions should never replace your own understanding of your system*
