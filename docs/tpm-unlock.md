# TPM disk unlock on `um790`

`um790` uses [Lanzaboote 1.2.0 measured boot](https://github.com/nix-community/lanzaboote/blob/v1.2.0/docs/how-to-guides/enable-measured-boot.md). The TPM checks measurements of firmware (PCR 0), the bootloader and approved NixOS boot images (PCR 4), and Secure Boot policy (PCR 7). The boot menu retains four generations. Rebuilding does not enroll the TPM.

## Before enrolling

- Keep a working LUKS passphrase and an offline LUKS header backup.
- Confirm Secure Boot is enabled with `bootctl status`. For initial setup, import [`secure-boot.nix`](../flake/modules/system/nixos/headless/optional/secure-boot.nix) and follow the [Lanzaboote Secure Boot guide](https://github.com/nix-community/lanzaboote/blob/v1.2.0/docs/getting-started/enable-secure-boot.md). The installer creates signing keys; if missing on a fresh install, run `sudo sbctl create-keys` before `just switch`. Check the signed boot files with `sudo sbctl verify`. On a Windows dual-boot machine, keep required vendor keys and back up the BitLocker recovery key before changing Secure Boot settings.
- Check that `sudo /run/current-system/systemd/lib/systemd/systemd-pcrlock is-supported` reports `yes`.

## Enroll and verify

1. Install a boot generation with `sudo nixos-rebuild boot --impure --flake path:./flake#um790` and reboot. Use the passphrase if prompted. On first setup, check that `findmnt /var/lib/pcrlock.d` shows a persistent bind mount, then repeat the install and reboot so the installer writes measurements to persistent storage.
2. Check policy coverage. This must report `[0,4,7]`; if anything is missing, don't enroll. The policy can drop measurements it cannot predict.

   ```bash
   jq_bin="$(nix path-info 'path:./flake#nixosConfigurations.um790.pkgs.jq^bin')/bin/jq"
   sudo "$jq_bin" -c '[.pcrValues[].pcr] | unique' /var/lib/systemd/pcrlock.json
   ```

3. Use `sudo cryptsetup status cryptroot` to confirm that the mapped device matches `readlink -f /dev/disk/by-partlabel/disk-main-luks`. Use the partition label because NVMe device numbers can change on reboot. Test the passphrase in slot 0, then enroll alongside the existing TPM token:

   ```bash
   device=/dev/disk/by-partlabel/disk-main-luks
   sudo cryptsetup open --test-passphrase --key-slot 0 "$device" &&
     sudo systemd-cryptenroll --tpm2-device=auto --tpm2-public-key= \
       --tpm2-pcrlock=/var/lib/systemd/pcrlock.json "$device"
   ```

4. Record the new token ID and associated keyslot with `sudo cryptsetup luksDump /dev/disk/by-partlabel/disk-main-luks`. Set `new_token_id` to the **token ID**, not the keyslot number. Test the new token specifically, since the old token might still work. On this NixOS configuration, put the systemd TPM plugin on the library search path so `cryptsetup` can load it:

   ```bash
   sudo env LD_LIBRARY_PATH=/run/current-system/systemd/lib/cryptsetup \
     /run/current-system/sw/bin/cryptsetup open --test-passphrase --token-only \
     --token-id "$new_token_id" /dev/disk/by-partlabel/disk-main-luks
   ```

5. With the passphrase available, verify unattended unlock on a cold boot, then after installing and booting a generation with a changed initrd. Select the previous working generation once from the boot menu without changing the default, and verify it also unlocks. On each boot, recheck PCR coverage and run the token-specific test above.
6. Only after those tests pass, remove the old TPM keyslot by number. Leave the passphrase slot intact. Repeat the unattended cold-boot test with the passphrase available.

## Updates and recovery

Recheck PCR coverage after updates. Reboot between bootloader updates and before the running generation falls out of the four newest entries. Older generations and firmware or Secure Boot key updates may require the passphrase.

Unattended unlock trusts approved boot images to handle the disk key. Use a PIN or passphrase if a stolen intact machine must not unlock itself.
