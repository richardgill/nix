{
  lib,
  pkgs,
  vars,
  inputs,
  config,
  ...
}:
{
  imports = [
    inputs.impermanence.nixosModules.impermanence
  ];

  config =
    let
      rexStatePath = ".local/state/rex";
      rexStateDir = "${config.users.users.${vars.userName}.home}/${rexStatePath}";
      measuredBoot =
        (config.boot.lanzaboote.enable or false) && config.boot.lanzaboote.measuredBoot.enable;
      pcrlockDirectory = config.boot.lanzaboote.measuredBoot.pcrlockDirectory;

      wipeScript = ''
        mkdir /btrfs_tmp

        # Mount the btrfs root to /btrfs_tmp
        mount -t btrfs -o subvol=/ /dev/mapper/cryptroot /btrfs_tmp

        # Delete the root subvolume
        btrfs subvolume list -o /btrfs_tmp/root | cut -f9 -d' ' |
        while read subvolume; do
          echo "deleting /$subvolume subvolume..."
          btrfs subvolume delete "/btrfs_tmp/$subvolume"
        done &&
        echo "deleting /root subvolume..." &&
        btrfs subvolume delete /btrfs_tmp/root

        echo "restoring blank /root subvolume..."
        btrfs subvolume snapshot /btrfs_tmp/root-blank /btrfs_tmp/root

        # Unmount /btrfs_tmp and continue boot process
        umount /btrfs_tmp
      '';
    in
    {
      users.mutableUsers = lib.mkForce false;
      users.users.${vars.userName}.hashedPasswordFile = "/persistent/passwd_${vars.userName}";
      programs.fuse.userAllowOther = true;

      # During the first switch the user service can start before the bind mount.
      systemd.user.services.rex.serviceConfig.ExecStartPre =
        "${pkgs.util-linux}/bin/mountpoint -q ${lib.escapeShellArg rexStateDir}";

      environment.persistence."/persistent" = {
        enable = true;
        hideMounts = true;
        allowTrash = true;
        directories = [
          "/var/log"
          "/var/lib/bluetooth"
          "/var/lib/boltd"
          "/var/lib/nixos"
          "/var/lib/systemd"
          "/var/lib/fprint"
          "/var/lib/NetworkManager"
          "/var/lib/iwd"
          "/var/lib/tailscale"
          "/var/lib/libvirt"
          "/var/lib/docker"
          "/var/lib/sbctl"
          "/var/cache/libvirt"
          "/etc/NetworkManager/system-connections"
        ]
        ++ lib.optional measuredBoot pcrlockDirectory;
        files = [
          "/etc/machine-id"
          "/etc/ssh/ssh_host_ed25519_key.pub"
          "/etc/ssh/ssh_host_ed25519_key"
          "/etc/ssh/ssh_host_mldsa44_ed25519_key.pub"
          "/etc/ssh/ssh_host_mldsa44_ed25519_key"
          "/etc/ssh/ssh_host_rsa_key.pub"
          "/etc/ssh/ssh_host_rsa_key"
        ];
      };

      # More stable than home-manager home.persistence."/persistent/home/${vars.userName}"
      environment.persistence."/persistent".users.${vars.userName} = {
        directories = [
          "code"
          "Documents"
          "Downloads"
          "Games"
          "Backups"
          "Screenshots"
          "go"
          ".alchemy"
          ".aws"
          ".cargo"
          ".claude/file-history"
          ".claude/plugins"
          ".claude/projects"
          ".claude/shell-snapshots"
          ".claude/statsig"
          ".claude/todos"
          # Keep Codex databases and SQLite journals together, including desktop state.
          # Managed config and skill symlinks remain inside this directory.
          ".codex"
          ".codex-workspaces"
          ".pi/agent/sessions"
          ".pulumi"
          ".config/chromium"
          ".config/chromium-zoom"
          ".config/Codex"
          ".config/google-chrome"
          ".config/google-chrome-remote-debug"
          ".config/dconf" # GNOME application settings database
          ".config/gtk-3.0"
          ".config/discord"
          ".config/gh"
          ".config/github-copilot"
          ".config/Google"
          ".config/gws"
          ".config/.wrangler"
          ".config/pulse"
          ".config/syncthing"
          ".config/1Password"
          ".config/Slack"
          ".config/BambuStudio"
          ".config/BeeperTexts"
          ".config/blender"
          ".config/Todoist"
          ".config/todoist"
          ".config/sunshine"
          ".config/sops"
          ".config/secrets"
          ".config/op"
          ".zoom"
          ".local/share/gh/extensions"
          ".local/share/zoxide"
          ".local/state/mise"
          ".local/share/mise"
          ".local/share/nvim"
          ".local/share/bambu-studio"
          ".local/share/Google"
          ".local/share/keyrings"
          ".local/share/nautilus"
          ".local/share/gvfs-metadata" # Nautilus per-folder sorting and view preferences
          ".local/share/opencode"
          ".local/share/com.pais.handy"
          ".local/share/Steam"
          ".local/share/Rocket League"
          ".local/share/syncthing"
          ".steam"
          # Mise's npm installations link to packages in Aube's shared store.
          ".cache/aube"
          ".cache/codex-runtimes"
          ".cache/elephant"
          ".cache/huggingface/hub" # Handy's downloaded speech models
          ".cache/ms-playwright"
          ".cache/thumbnails"
          ".local/state/ai-cron"
          ".local/state/codex"
          ".local/state/nvim"
          # Rex snapshots can contain private workspace data.
          {
            directory = rexStatePath;
            mode = "0700";
          }
          ".local/state/tmux"
          ".local/state/yazi"
          ".local/state/wireplumber"
          ".local/share/libvirt"
          ".config/libvirt"
          ".ssh"
          ".mozilla"
          ".tmux/resurrect"
        ]
        ++ lib.optionals (config.networking.hostName == "um790") [
          {
            directory = ".local/share/pi-bot";
            mode = "0700";
          }
          {
            directory = ".local/state/pi-telegram";
            mode = "0700";
          }
        ];
        files = [
          ".config/monitors.xml"
          ".config/adventofcode.session"
          ".config/helm/repositories.yaml"
          ".tilt-dev/config"
          ".zsh_history"
          ".claude.json"
          ".claude/.credentials.json"
          ".claude/history.jsonl"
          ".expo/state.json"
          ".pi/agent/auth.json"
          ".pi/agent/mcp-auth.json"
          ".pi/agent/trust.json"
        ];
      };

      systemd.services = lib.mkMerge [
        {
          # Prevent file persistence services from restarting during switch.
          # Without this, running processes (like Claude Code) can write to the
          # file location between unmount and remount, causing "file already exists" errors.
          "persist-persistent-home-${vars.userName}-.claude.json".restartIfChanged = false;
        }
        # Write boot measurements only after the persistent directory is mounted.
        (lib.mkIf measuredBoot (
          lib.genAttrs
            [
              "systemd-pcrlock-firmware-code"
              "systemd-pcrlock-firmware-config"
              "systemd-pcrlock-secureboot-policy"
              "systemd-pcrlock-secureboot-authority"
            ]
            (_: {
              unitConfig.RequiresMountsFor = pcrlockDirectory;
            })
        ))
      ];

      fileSystems."/persistent".neededForBoot = true;
      fileSystems."/nix".neededForBoot = true;

      boot.initrd = {
        supportedFilesystems = [ "btrfs" ];

        systemd.services.rollback = {
          description = "Rollback btrfs root subvolume to pristine state";
          wantedBy = [ "initrd.target" ];
          after = [ "systemd-cryptsetup@cryptroot.service" ];
          before = [ "sysroot.mount" ];
          unitConfig.DefaultDependencies = "no";
          serviceConfig.Type = "oneshot";
          script = wipeScript;
        };
      };
    };
}
