{
  lib,
  pkgs,
  inputs,
  ...
}:
let
  sbctlPath = "/var/lib/sbctl";
  INITIAL_INSTALL = builtins.getEnv "INITIAL_INSTALL" == "1";
  _ = builtins.trace "INITIAL_INSTALL environment variable: '${builtins.getEnv "INITIAL_INSTALL"}' -> ${builtins.toString INITIAL_INSTALL}" null;
in
{
  # See README.md for Secure Boot setup and manual TPM enrollment.

  imports = [
    inputs.lanzaboote.nixosModules.lanzaboote
  ];

  boot.loader.systemd-boot.enable = lib.mkForce INITIAL_INSTALL;

  # enable secure boot
  boot.lanzaboote = {
    enable = !INITIAL_INSTALL;
    pkiBundle = sbctlPath;
  };

  environment.systemPackages = [
    pkgs.sbctl
    pkgs.tpm2-tools
    pkgs.tpm2-tss
  ];

  # Might help according to Arch wiki but depends on which TPM we have (e.g., Microsoft Pluton)
  boot.initrd.availableKernelModules = [ "tpm_crb" ];
}
