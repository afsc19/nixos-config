{ inputs, ... }:
_final: prev: {
  # use upstream's flake so it follows their releases instead of nixpkgs
  # spotifast = inputs.spotifast.packages.${prev.stdenv.hostPlatform.system}.default;
}
