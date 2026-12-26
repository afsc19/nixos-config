# Agenix secrets, heavily inspired on Diogotcorreia's dotfiles.
let
  zenKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHh9INLI4sUow/VZaBoZGwdlr3ZoYa8/j58ahzSK1LPE afsc@zen";
  thetis = "age1fido2-hmac1qqpgqkdh6zc0q6cw5zwm9neeke0wgpj5pz7xrj8ewrl6hkav86ht50sp43tlvlvtwnjzesmwp7uyrf4f03auc9sq3psghzxem3yjplld4mmn6mj3klccuyaduqrgwvekfakam89f5qwsgag2utsa3vf32exe0vv756t4l9ym3078e257gju9eev4s4g9av4q5x5tvrc5r6l97aggn94cqnh40kgyn72fcrwg0p535wrx7898084tau2tq8stxg3g9c9wsvrlzwd";
  backupKey1 = "age1d0knq3v9e6cmp70sxp49d4pmqn8sspfrdhyprrtm8psrah7w9u7qd6jw0q";

  hostKeys = (import ../lib/keys.nix { }).keys.hosts;
  zenSystem = hostKeys.zen;
  sylvaSystem = hostKeys.sylva;
  favillaSystem = hostKeys.favilla;
  desoloSystem = hostKeys.desolo;

  # Keys that can decrypt/encrypt everything
  universalKeys = [
    zenKey
    thetis
    backupKey1
  ];

  personalSystems = [
    zenSystem
  ];
  serverSystems = [
    sylvaSystem
    favillaSystem
    desoloSystem
  ];
  fleet = (import ../lib/wires.nix { lib = null; }).uptimewire.fleet;
  hubSystems = map (name: hostKeys.${name}) (
    builtins.filter (name: fleet.${name}.isHub) (builtins.attrNames fleet)
  );
  thirdPartySystems = [
    # ?
  ];
  allSystems = personalSystems ++ serverSystems ++ thirdPartySystems;

  mkSystem =
    dir: specificKeys: files:
    builtins.foldl' (
      acc: file:
      let
        filePrefix = if dir == null then "" else "${dir}/";
        # Concatenate and deduplicate
        publicKeys = builtins.foldl' (acc: x: if builtins.elem x acc then acc else acc ++ [ x ]) [ ] (
          specificKeys ++ universalKeys
        );
      in
      acc
      ++ [
        {
          name = "${filePrefix}${file}.age";
          value = { inherit publicKeys; };
        }
      ]
    ) [ ] files;

  flatten = list: builtins.foldl' (acc: system: acc ++ system) [ ] list;
  mkSecrets = systems: builtins.listToAttrs (flatten systems);
in
mkSecrets [

  # Add secrets on another distro using: nix-shell -E 'let pkgs = import <nixpkgs> {}; src = builtins.fetchTarball "https://github.com/ryantm/agenix/archive/main.tar.gz"; agenix = pkgs.callPackage "${src}/pkgs/agenix.nix" {}; in pkgs.mkShell { packages = [ agenix pkgs.age-plugin-fido2-hmac ]; }'

  (mkSystem null allSystems [
    "nebulaCA"
  ])

  (mkSystem "personal" personalSystems [
    "rclone"
    "tecnicoVpnPassword"
    "notesRestic"
  ])

  (mkSystem "server" serverSystems [
    "cloudflareDnsApiToken"
  ])

  (mkSystem "hubs" hubSystems [
    "blackboxPersonal"
  ])

  (mkSystem "zen"
    [ zenSystem ]
    [
      "nebulaCert"
      "nebulaKey"
      "uptimewireKey"
    ]
  )

  (mkSystem "sylva"
    [ sylvaSystem ]
    [
      "nebulaCert"
      "nebulaKey"
      "uptimewireKey"
      "grafanaDiscordWebhook"
      "grafanaAdminPassword"
      "grafanaSecretKey"
      "nginxVhosts"
      "cloudflaredCert"
      "cloudflaredTunnel_sylva-tunnel"
      "komodoAdminPass"
      "komodoPasskey"
      "ociSmtpPass"
      "stalwartAdminPass"
      "rclone"
      "traefikDashboardAuth"
      "chhotoUrlEnv"
      "pairdropEnv"
    ]
  )

  (mkSystem "favilla"
    [ favillaSystem zenSystem thetis ]
    [
      "nebulaCert"
      "nebulaKey"
      "uptimewireKey"
    ]
  )

  (mkSystem "desolo"
    [ desoloSystem ]
    [
      "nebulaCert"
      "nebulaKey"
      "uptimewireKey"
      "grafanaDiscordWebhook"
      "grafanaAdminPassword"
      "grafanaSecretKey"
      "cloudflaredTunnel_desolo-tunnel"
      "nginxVhosts"
      "traefikDashboardAuth"
    ]
  )

]
