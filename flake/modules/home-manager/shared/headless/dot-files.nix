{
  lib,
  pkgs,
  config,
  inputs,
  ...
}:
let
  homeManager = import ../../../../utils/home-manager.nix { inherit lib config; };
  homeDir = config.home.homeDirectory;
  inherit (homeManager) sourceDirectory;

  # Import shared templates
  templates = import ./templates.nix {
    inherit
      lib
      pkgs
      config
      inputs
      ;
  };
  inherit (templates) builtTemplates templateData;

  pi = config.custom.aiAgents.pi;

  scriptReplacements = {
    keyring-unlock.python = pkgs.python3.withPackages (p: [ p.dbus-python ]);
    pi.modelScope = lib.escapeShellArg (
      lib.concatMapStringsSep "," (
        name: "${pi.profiles.${name}.model}:${pi.profiles.${name}.thinkingLevel}"
      ) pi.presets
    );
    rex-nvim.flock = lib.getExe' (if pkgs.stdenv.isDarwin then pkgs.flock else pkgs.util-linux) "flock";
    pi-delegate.delegateSpeed = pi.speed.delegate;
    tunnel-setup = {
      hostnamePorts = lib.concatMapStringsSep " " toString config.custom.devForwarding.hostnamePorts;
      localhostPorts = lib.concatMapStringsSep " " toString config.custom.devForwarding.localhostPorts;
    };
  };

  # Programmatically generate Scripts entries
  scriptFiles = builtins.readDir ../../dot-files/Scripts;
  linuxOnlyScripts = [
    "keyring-unlock"
    "open"
    "paste"
    "screen-record"
    "launch-app"
    "launch-terminal-app"
    "launch-ghostty"
  ];
  scriptsEntries =
    lib.mapAttrs'
      (
        name: _:
        let
          path = ../../dot-files/Scripts + "/${name}";
        in
        lib.nameValuePair "Scripts/${name}" (
          if scriptReplacements ? ${name} then
            {
              # replaceVars drops the executable bit.
              executable = true;
              source = pkgs.replaceVars path scriptReplacements.${name};
            }
          else
            { source = path; }
        )
      )
      (
        lib.filterAttrs (
          name: type:
          type == "regular"
          && !(lib.hasSuffix ".hbs" name)
          && name != "beeper-cli"
          && (pkgs.stdenv.isLinux || !(builtins.elem name linuxOnlyScripts))
        ) scriptFiles
      );

in
{
  xdg.configFile."rex/init.lua".source = ../../dot-files/rex/init.lua;

  home.file =
    scriptsEntries
    // lib.genAttrs (map (name: ".pi/agent/extension-config/${name}") [
      "context-commands.jsonc"
      "parrot.jsonc"
      "skill-metadata-templates.jsonc"
      "task-context.jsonc"
      "tmux-bash.jsonc"
    ]) (path: {
      source = config.lib.file.mkOutOfStoreSymlink "${homeDir}/code/nix-private/out-of-store-config/ai-agents/pi/extension-config/${builtins.baseNameOf path}";
    })
    // {
      ".config/nvim".source =
        config.lib.file.mkOutOfStoreSymlink "${homeDir}/code/nix-private/out-of-store-config/nvim";
    }
    // sourceDirectory {
      target = "Scripts/lib";
      source = ../../dot-files/Scripts/lib;
    }
    // lib.optionalAttrs pkgs.stdenv.isLinux (sourceDirectory {
      target = "Scripts/nixos";
      source = ../../dot-files/Scripts/nixos;
    })
    // {
      # From built templates (in Nix store)
      # Note: .zshenv is managed by programs.zsh.envExtra in zsh.nix
      ".zprofile".source = "${builtTemplates}/zprofile/zprofile";
      ".config/ghostty/config".source = "${builtTemplates}/ghostty/config";
      ".config/ripgrep/.ripgreprc".source = "${builtTemplates}/ripgrep/ripgreprc";
      ".config/ripgrep/.rgignore".source = "${builtTemplates}/ripgrep/rgignore";
      ".config/shell/aliases.sh".source = "${builtTemplates}/shell/aliases.sh";
      ".config/shell/env.sh".source = "${builtTemplates}/shell/env.sh";
      ".config/shell/env-shell-loader.sh".source = ../../dot-files/shell/env-shell-loader.sh;
      # Note: .config/mise/config.toml is managed by mise.nix
      # Note: .zshrc is managed by programs.zsh in zsh.nix

      # Claude config (from built templates)
      ".claude/CLAUDE.md".source = "${builtTemplates}/ai-agents/claude/CLAUDE.md";
      ".claude/settings.json".source =
        config.lib.file.mkOutOfStoreSymlink "${homeDir}/code/nix-private/out-of-store-config/ai-agents/claude/settings.json";
      ".claude/commands".source = "${builtTemplates}/ai-agents/claude/commands";
      ".claude/skills".source = "${builtTemplates}/ai-agents/claude/skills";
      ".claude/agents".source = "${builtTemplates}/ai-agents/claude/agents";
      ".claude/rules".source = "${builtTemplates}/ai-agents/claude/rules";
      ".claude/statusline.sh" = {
        source = "${builtTemplates}/ai-agents/claude/statusline.sh";
        executable = true;
      };

      # OpenCode uses same CLAUDE.md template
      ".config/opencode/AGENTS.md".source = "${builtTemplates}/ai-agents/claude/CLAUDE.md";
      ".config/opencode/opencode.json".source = "${builtTemplates}/ai-agents/opencode/opencode.json";
      ".config/opencode/agent".source = "${builtTemplates}/ai-agents/opencode/agent";
      ".config/opencode/prompts".source = "${builtTemplates}/ai-agents/opencode/prompts";
      ".config/opencode/command".source = "${builtTemplates}/ai-agents/opencode/command";

      # Codex config (individual files so Codex can write to ~/.codex/)
      ".codex/config.toml".source =
        config.lib.file.mkOutOfStoreSymlink "${homeDir}/code/nix-private/out-of-store-config/ai-agents/codex/config.toml";
      ".codex/AGENTS.md".source = "${builtTemplates}/ai-agents/codex/AGENTS.md";
      ".codex/skills".source = "${builtTemplates}/ai-agents/codex/skills";
      ".codex/prompts".source = "${builtTemplates}/ai-agents/codex/prompts";

      # Pi config (~/.pi/agent/) (mutable)
      ".pi/agent/AGENTS.md".source = "${builtTemplates}/ai-agents/pi/AGENTS.md";
      ".pi/agent/settings.json".source =
        config.lib.file.mkOutOfStoreSymlink "${homeDir}/code/nix-private/out-of-store-config/ai-agents/pi/settings.json";
      ".pi/agent/keybindings.json".source =
        config.lib.file.mkOutOfStoreSymlink "${homeDir}/code/nix-private/out-of-store-config/ai-agents/pi/keybindings.json";
      ".pi/agent/skills".source = "${builtTemplates}/ai-agents/pi/skills";
      ".pi/agent/themes".source =
        config.lib.file.mkOutOfStoreSymlink "${homeDir}/code/nix-private/out-of-store-config/ai-agents/pi/themes";

      # Ampcode config (~/.config/amp/)
      ".config/amp/AGENTS.md".source = "${builtTemplates}/ai-agents/ampcode/AGENTS.md";
      ".config/amp/settings.json".source = "${builtTemplates}/ai-agents/ampcode/settings.json";
      ".config/amp/commands".source = "${builtTemplates}/ai-agents/ampcode/commands";


      # Static files (not templated)
      ".config/obs-studio".source =
        config.lib.file.mkOutOfStoreSymlink "${homeDir}/code/nix-private/out-of-store-config/obs-studio";
      ".config/git/config".source = ../../dot-files/git/config;
      ".config/git/ignore".source = ../../dot-files/git/ignore;
      ".config/delta/themes.gitconfig".source = ../../dot-files/git/delta-themes.gitconfig;
      ".config/git/templates/hooks/post-checkout".source = ../../dot-files/git/hooks/post-checkout;
      ".bash_profile".source = ../../dot-files/bash_profile;
      ".bashrc".source = ../../dot-files/bashrc;
      ".lesskey".source = ../../dot-files/lesskey;
      ".stignore".source = ../../dot-files/stignore;
      "code/.ignore".source = ../../dot-files/code/ignore;
      ".config/btop/btop.conf".source = ../../dot-files/btop/btop.conf;
      ".config/oh-my-posh".source = ../../dot-files/oh-my-posh;
      ".ssh/config".source = ../../dot-files/ssh/config;
      ".config/yazi".source =
        config.lib.file.mkOutOfStoreSymlink "${homeDir}/code/nix-private/flake/modules/home-manager/dot-files/yazi";

      ".config/ai-agent".text = templateData.defaultAiAgent;

      ".config/pipewire/pipewire.conf.d".source = ../../dot-files/pipewire/pipewire.conf.d;
      ".config/wireplumber/wireplumber.conf.d".source = ../../dot-files/wireplumber/wireplumber.conf.d;
    };
}
