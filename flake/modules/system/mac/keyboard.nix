{ pkgs, ... }:
let
  capsLockToF19 = {
    HIDKeyboardModifierMappingSrc = 30064771129; # Caps Lock (0x700000039)
    HIDKeyboardModifierMappingDst = 30064771182; # F19 (0x70000006E)
  };
  rightOptionToF18 = {
    HIDKeyboardModifierMappingSrc = 30064771302; # Right Option (0x7000000E6)
    HIDKeyboardModifierMappingDst = 30064771181; # F18 (0x70000006D)
  };
  builtInKeyboard = {
    "Built-In" = true;
    PrimaryUsagePage = 1; # Generic Desktop
    PrimaryUsage = 6; # Keyboard
  };
  # Device-specific mappings replace the global list, so the built-in keyboard repeats Caps Lock.
  keyMappingScript = pkgs.writeShellScript "hyper-key-mapping" ''
    /usr/bin/hidutil property --set ${pkgs.lib.escapeShellArg (builtins.toJSON { UserKeyMapping = [ capsLockToF19 ]; })}
    /usr/bin/hidutil property --matching ${pkgs.lib.escapeShellArg (builtins.toJSON builtInKeyboard)} \
      --set ${pkgs.lib.escapeShellArg (builtins.toJSON { UserKeyMapping = [ capsLockToF19 rightOptionToF18 ]; })}
  '';
  monitorScript = pkgs.writeShellScript "qmk-keyboard-monitor" ''
    export PATH="${pkgs.coreutils}/bin:/run/current-system/sw/bin:/usr/sbin:$PATH"
    while true; do
      if ioreg -p IOUSB -l -w 0 2>/dev/null | ${pkgs.gnugrep}/bin/grep -q "Imprint"; then
        sleep 5
        qmk-keyboard-setup 0x01 || true
        sleep 30
      fi
      sleep 5
    done
  '';
in
{
  system.keyboard = {
    enableKeyMapping = true;
    userKeyMapping = [ capsLockToF19 ];
  };

  # nix-darwin applies this at activation only; one agent handles login and new keyboards.
  launchd.user.agents.hyper-key-mapping.serviceConfig = {
    ProgramArguments = [ "${keyMappingScript}" ];
    RunAtLoad = true;
    StartInterval = 5;
  };

  # Monitor USB devices and run qmk-keyboard-setup when Cyboard Imprint is connected
  # Note: macOS doesn't have direct udev equivalent, so we poll for the device
  launchd.user.agents.qmk-keyboard-monitor = {
    serviceConfig = {
      ProgramArguments = [ "${monitorScript}" ];
      RunAtLoad = true;
      KeepAlive = true;
      StandardOutPath = "/tmp/qmk-keyboard-monitor.log";
      StandardErrorPath = "/tmp/qmk-keyboard-monitor.err";
      Label = "org.nixos.qmk-keyboard-monitor";
    };
  };
}
