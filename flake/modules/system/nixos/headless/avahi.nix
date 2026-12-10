_:
{
  # Enable Avahi for .local hostname resolution
  services.avahi = {
    enable = true;
    nssmdns4 = true;

    # Opens UDP port 5353 for mDNS service discovery (required for printer detection)
    openFirewall = true;

    # Publish local services so other devices can discover this machine
    settings.publish = {
      disable-publishing = false;
      disable-user-service-publishing = false;
      publish-addresses = true;
      publish-domain = true;
      publish-hinfo = true;
      publish-workstation = true;
    };
  };
}
