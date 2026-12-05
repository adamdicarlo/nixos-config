{
  # The router (roddy) lives in its own flake so it can track NixOS *stable*
  # and update independently of the unstable desktops/servers in ../flake.nix.
  #
  # Build/deploy from the repo root (this must be a git+file flake, not path:,
  # so that ../secrets resolves and untracked files stay out of the store):
  #   nixos-rebuild switch --flake '.?dir=router#roddy' --target-host roddy --sudo
  description = "roddy: home router (PC Engines APU2)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs @ {nixpkgs, ...}: {
    nixosConfigurations.roddy = nixpkgs.lib.nixosSystem {
      specialArgs = {inherit inputs;};
      modules = [
        inputs.agenix.nixosModules.default
        inputs.disko.nixosModules.disko
        ./configuration.nix
      ];
    };
  };
}
