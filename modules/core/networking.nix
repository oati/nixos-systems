{ lib, ... }:
{
  services.resolved = {
    enable = true;

    settings = {
      Resolve = {
        # "#name" is the hostname the TLS certificate is checked against
        DNS = [
          "9.9.9.9#dns.quad9.net"
          "149.112.112.112#dns.quad9.net"
          "2620:fe::fe#dns.quad9.net"
          "2620:fe::9#dns.quad9.net"
        ];
        # route all queries here instead of to DHCP-provided servers
        Domains = [ "~." ];
        # fail rather than fall back to plaintext
        DNSOverTLS = true;
        # any LAN host can answer LLMNR queries; easily spoofed
        LLMNR = false;
        # unauthenticated, and responder announces hostname to LAN
        MulticastDNS = lib.mkDefault false;
      };
    };
  };

  networking.networkmanager = {
    # required for `systemd-resolved = false` to take effect
    dns = lib.mkForce "none";
    # stop networkmanager from pushing DHCP DNS onto resolved
    settings.main.systemd-resolved = false;
  };
}
