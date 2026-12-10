{
  inputs,
  outputs,
  vars,
  ...
}:
{
  imports = [
    inputs.home-manager.darwinModules.home-manager
    inputs.stylix.darwinModules.stylix

    ./hardware-configuration.nix

    ../../../../modules/system/mac/default.nix
    ../../../../modules/system/mac/optional/local-music.nix
    ../../../../modules/system/mac/optional/spotify.nix
    ../../../../modules/system/mac/optional/bambu-studio.nix
    ../../../../modules/system/mac/optional/beeper.nix
    ../../../../modules/system/mac/optional/discord.nix
    ../../../../modules/system/mac/optional/docker-desktop.nix
    ../../../../modules/system/mac/optional/dolphin-emu.nix
    ../../../../modules/system/mac/optional/eternal-terminal-server.nix
    ../../../../modules/system/mac/optional/moonlight.nix
    ../../../../modules/system/mac/optional/ssh-server.nix
    ../../../../modules/system/mac/optional/zoom.nix
  ];
  homebrew.casks = [ "telegram" ];

  # needed with nix determinate package
  nix.enable = false;
  home-manager = {
    extraSpecialArgs = {
      inherit inputs outputs vars;
    };
    useGlobalPkgs = true;
    useUserPackages = true;
    users = {
      ${vars.userName} = {
        imports = [
          ../../../../modules/home-manager/mac
          ../../../../modules/home-manager/mac/rex-dev-forwards.nix
          ../../../../modules/home-manager/shared/graphical/optional/gaming-emulators.nix
          ../../../../modules/home-manager/shared/graphical/optional/ntfy.nix
          ../../../../modules/home-manager/nixos/headless/optional/playwright.nix
        ];

        custom.aiAgents.pi.mcp.servers = [ "superlogical" ];
        custom.devForwarding.rex = {
          server = "https://rex-um790.tail98765.ts.net";
          remoteHostname = "um790";
        };
      };
    };
  };

}
