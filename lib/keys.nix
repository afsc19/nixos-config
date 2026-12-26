# public SSH host keys
# no real arguments so anyone (secrets.nix) can import it outside the flake
_: {
  keys.hosts = {
    zen = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILUwEjCUp8iCU+pCvunxxP3Q1MqjuOulbOOQhxrBQqjM root@zen";
    sylva = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIHjAuNluvxTdMzJUC99gT4VDFfwdrqzUa9sL5YlfBXl root@sylva";
    favilla = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMLulyCMndsV54zdOmA4TjJ53kkkoW4n0UuL9DgL1VHC afsc@favilla";
    desolo = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMfzrKBBQF12dRtS22juJVg5KbXDeSH0lh1sBWJh3yG/ root@desolo";
  };
}
