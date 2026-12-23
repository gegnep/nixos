{
  config,
  lib,
  pkgs,
  inputs,
  osConfig,
  ...
}:

let
  opencodeKeys = map (n: osConfig.sops.secrets.${n}.path) [
    "opencode-go-key"
    "openrouter-key"
    "github-mcp-pat"
  ];

  # numtide/llm-agents.nix: daily-updated, prebuilt on cache.numtide.com.
  # Its README still advertises overlays.default; the flake only exports
  # overlays.shared-nixpkgs now, so index packages directly.
  llm = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};

  # Authored harness config lives in ~/dev/harness
  # links are out-of-store so edits land in the repo without a rebuild.
  harness = "${config.home.homeDirectory}/dev/harness";
  link = path: config.lib.file.mkOutOfStoreSymlink "${harness}/${path}";

  # Two Claude Code profiles: personal (Max plan) and work (Team seat).
  # CLAUDE_CONFIG_DIR selects the profile; the shared hooks read its basename.
  mkClaude =
    name: dir: extraArgs:
    pkgs.writeShellScriptBin name ''
      export CLAUDE_CONFIG_DIR="$HOME/${dir}"
      export DISABLE_AUTOUPDATER=1
      export EDITOR=nvim VISUAL=nvim
      # Subcommands reject root options placed before them (`mcp add --scope`),
      # so extraArgs apply to sessions only.
      case "$1" in
        mcp | plugin | auth | doctor | update | install | setup-token | migrate-installer)
          exec ${llm.claude-code}/bin/claude "$@"
          ;;
      esac
      exec ${llm.claude-code}/bin/claude ${extraArgs} "$@"
    '';

  # Claude Desktop: one FHS env, one launcher per profile, same pattern as mkClaude.
  # numtide's own FHS env lacks what Cowork looks for at fixed paths:
  # qemu-system-x86_64 on PATH, /usr/share/OVMF/OVMF_{CODE,VARS}{,_4M}.fd,
  # and /usr/bin/virtiofsd.
  ovmfCompat = pkgs.runCommand "ovmf-compat" { } ''
    mkdir -p $out/share/OVMF
    for n in CODE VARS; do
      test -e ${pkgs.OVMF.fd}/FV/OVMF_$n.fd
      ln -s ${pkgs.OVMF.fd}/FV/OVMF_$n.fd $out/share/OVMF/OVMF_$n.fd
      ln -s ${pkgs.OVMF.fd}/FV/OVMF_$n.fd $out/share/OVMF/OVMF_''${n}_4M.fd
    done
  '';

  claude-desktop-fhs = pkgs.buildFHSEnv {
    name = "claude-desktop-fhs";
    targetPkgs = p: [
      llm.claude-desktop.unwrapped
      p.gcc-unwrapped.lib
      p.libglvnd
      p.mesa
      p.libgbm
      p.vulkan-loader
      p.qemu_kvm
      p.virtiofsd
      p.bubblewrap
      p.socat
      ovmfCompat
    ];
    runScript = "claude-desktop";
  };

  # Each profile gets its own Electron user-data dir (login, VM image,
  # single-instance lock) and its own CLAUDE_CONFIG_DIR.
  mkClaudeDesktop =
    name: dir: extraArgs:
    pkgs.writeShellScriptBin name ''
      export CLAUDE_CONFIG_DIR="$HOME/${dir}"
      exec ${claude-desktop-fhs}/bin/claude-desktop-fhs ${extraArgs} "$@"
    '';

  # Icons, plus upstream's claude-desktop.desktop (Exec=claude-desktop, claude:// handler).
  claude-desktop-share = pkgs.runCommand "claude-desktop-share" { } ''
    mkdir -p $out
    ln -s ${llm.claude-desktop.unwrapped}/share $out/share
  '';

  # Repos every delegate may write to. A write outside these lands in the
  # sandbox tmpfs and vanishes.
  agentMounts = [
    "$HOME/dev"
    "$HOME/documents"
    "$HOME/nixos"
  ];

  opencode-sandboxed = pkgs.mkBwrapper {
    imports = [
      pkgs.bwrapperPresets.devshell
      ./agent-sandbox.nix
    ];
    app = {
      package = llm.opencode2;
      runScript = "opencode2";
      bwrapPath = "opencode";
      id = "dev.pengeg.opencode";
      addPkgs = [ llm.tuicr ];
    };
    fhsenv.extraInstallCmds = ''
      ln -s opencode2 $out/bin/opencode
    '';
    mounts.readWrite = [
      {
        from = "$HOME/.local/share/opencode";
        to = "$HOME/.local/share/opencode";
      }
      {
        from = "$HOME/.local/state/opencode";
        to = "$HOME/.local/state/opencode";
      }
      {
        from = "$HOME/.cache/opencode";
        to = "$HOME/.cache/opencode";
      }
      {
        from = "$HOME/.config/opencode";
        to = "$HOME/.config/opencode";
      }
      {
        from = "$HOME/.local/share/tuicr";
        to = "$HOME/.local/share/tuicr";
      }
    ]
    ++ agentMounts;
    mounts.read = opencodeKeys ++ [
      {
        from = "$HOME/.config/tuicr";
        to = "$HOME/.config/tuicr";
      }
    ];
  };

  # kiro-cli: work-profile delegate (gpt-5.6-luna at 0.1x credits, sol on request).
  kiro-cli = pkgs.kiro-cli-unwrapped.overrideAttrs { pname = "kiro-cli"; };
  kiro-sandboxed = pkgs.mkBwrapper {
    imports = [
      pkgs.bwrapperPresets.devshell
      ./agent-sandbox.nix
    ];
    app = {
      package = kiro-cli;
      runScript = "kiro-cli";
      bwrapPath = "kiro";
      id = "dev.pengeg.kiro";
    };
    mounts.sandbox = [
      {
        name = "kiro";
        path = "$HOME/.kiro";
      }
      {
        name = "kiro-cli";
        path = "$HOME/.local/share/kiro-cli";
      }
      {
        name = "mcp-auth";
        path = "$HOME/.mcp-auth";
      }
      {
        name = "npm-cache";
        path = "$HOME/.npm";
      }
    ];
    mounts.readWrite = [
      {
        from = "$HOME/.local/share/tuicr";
        to = "$HOME/.local/share/tuicr";
      }
    ]
    ++ agentMounts;
    mounts.read = [
      {
        from = "$HOME/dev/harness/claude-work/kiro-agents";
        to = "$HOME/.kiro/agents";
      }
    ];
  };
in
{
  home.packages = [
    (mkClaude "claude" ".claude-personal" "")
    # work: MCP servers are user scope in ~/.claude-work/.claude.json (shared with
    # claude-desktop-work); add them with `claude-work mcp add --scope user`.
    (mkClaude "claude-work" ".claude-work" "")
    (mkClaudeDesktop "claude-desktop" ".claude-personal" "")
    (mkClaudeDesktop "claude-desktop-work" ".claude-work" "--user-data-dir=$HOME/.config/Claude-work")
    claude-desktop-share
    opencode-sandboxed
    llm.opencode2-desktop
    pkgs.sqlite
    llm.antigravity-hub
    llm.antigravity-cli
    kiro-sandboxed
    pkgs.kiro

    llm.tuicr
    pkgs.ripwire
  ];

  home.file = {
    # personal profile
    ".claude-personal/CLAUDE.md".source = link "claude/CLAUDE.md";
    ".claude-personal/models.md".source = link "claude/models.md";
    ".claude-personal/agents".source = link "claude/agents";
    ".claude-personal/skills".source = link "claude/skills";
    # work profile: own steering and agents, shared skills and hooks
    ".claude-work/CLAUDE.md".source = link "claude-work/CLAUDE.md";
    ".claude-work/work.md".source = link "claude-work/work.md";
    ".claude-work/models.md".source = link "claude-work/models.md";
    ".claude-work/agents".source = link "claude-work/agents";
    ".claude-work/skills".source = link "claude/skills";
    # antigravity (shared by antigravity-hub and agy)
    ".gemini/config/AGENTS.md".source = link "antigravity/AGENTS.md";
    ".gemini/config/skills".source = link "claude/skills";
    ".gemini/config/plugins".source = link "antigravity/plugins";
  };

  xdg.configFile = {
    "opencode/opencode.jsonc".source = link "opencode/opencode.jsonc";
    "opencode/AGENTS.md".source = link "shared/AGENTS.md";
    "opencode/plugins".source = link "opencode/plugins";
  };

  xdg.desktopEntries.claude-desktop-work = {
    name = "Claude (work)";
    genericName = "AI Assistant";
    exec = "claude-desktop-work %U";
    icon = "claude-desktop";
    categories = [
      "Utility"
      "Development"
    ];
    startupNotify = true;
  };

  home.activation.claudeSettingsLinks = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    run mkdir -p $VERBOSE_ARG \
      "${config.home.homeDirectory}/.claude-personal" \
      "${config.home.homeDirectory}/.claude-work" \
      "${config.home.homeDirectory}/.gemini/config" \
      "${config.home.homeDirectory}/.gemini/antigravity-cli"
    run ln -sfn "${harness}/claude/settings.json" "${config.home.homeDirectory}/.claude-personal/settings.json"
    run ln -sfn "${harness}/claude-work/settings.json" "${config.home.homeDirectory}/.claude-work/settings.json"
    run ln -sfn "${harness}/antigravity/mcp_config.json" "${config.home.homeDirectory}/.gemini/config/mcp_config.json"
    run ln -sfn "${harness}/antigravity/hooks.json" "${config.home.homeDirectory}/.gemini/config/hooks.json"
    run ln -sfn "${harness}/antigravity/settings.json" "${config.home.homeDirectory}/.gemini/antigravity-cli/settings.json"
  '';

  xdg.configFile."tuicr/config.toml".text = ''
    theme = "catppuccin-mocha"
    diff_view = "side-by-side"
    mouse = true
    username = "pengeg"

    comment_types = [
      { id = "issue", color = "red", definition = "must fix before merge" },
      { id = "suggestion", color = "yellow", definition = "consider, or explain why not" },
      { id = "note", color = "blue", definition = "note or question; answer it" },
      { id = "praise", color = "green", definition = "no action" },
    ]
  '';
}
