{
  # https://nixos-and-flakes.thiscute.world/nixos-with-flakes/nixos-with-flakes-enabled#switching-to-flake-nix-for-system-configuration
  # nix flake init -t templates#full

  description = "Adam DiCarlo's NixOS Configuration";

  nixConfig = {
    extra-substituters = [
      "https://cache.nixos.org"
      "https://fufexan.cachix.org"
      "https://nix-community.cachix.org"
    ];
    extra-trusted-public-keys = [
      "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
      "fufexan.cachix.org-1:LwCDjCJNJQf5XD2BV+yamQIMZfcKWR9ISIFy5curUsY="
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
    ];
  };

  # Inputs
  # https://nixos.org/manual/nix/unstable/command-ref/new-cli/nix3-flake.html#flake-inputs
  inputs = {
    agenix = {
      url = "github:ryantm/agenix";
      inputs = {
        nixpkgs.follows = "nixpkgs";
      };
    };
    claude-desktop = {
      url = "github:tomsch/claude-desktop-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    compass = {
      url = "github:tuna-os/compass";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.crane.inputs.nixpkgs.follows = "nixpkgs";
    };
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    firefox-addons = {
      url = "gitlab:rycee/nur-expressions?dir=pkgs/firefox-addons";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # nina = {
    # v3.1.3
    # https://kepr.uk/nina?panel=archives
    # https://discourse.nixos.org/t/nina-a-helper-that-makes-nixos-a-cozier-place-to-live-search-install-generations-services-flakes-multi-machine-management-etc/78070
    #   url = "https://kepr.uk/nina/archive/b4b144ca74c1.tar.gz";
    #   inputs.nixpkgs.follows = "nixpkgs";
    # };
    camera-webhook = {
      url = "git+https://git.sr.ht/~adamdicarlo/camera-webhook";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixgl = {
      url = "github:nix-community/nixGL";
      inputs.flake-utils.follows = "flake-utils";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpkgs-lib.url = "github:nix-community/nixpkgs.lib";
    nixos-hardware.url = "github:NixOS/nixos-hardware";

    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    zen-browser = {
      url = "github:youwen5/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Common flake dependency
    lib-aggregate = {
      url = "github:nix-community/lib-aggregate";
      inputs.flake-utils.follows = "flake-utils";
      inputs.nixpkgs-lib.follows = "nixpkgs-lib";
    };

    nix-eval-jobs = {
      url = "github:nix-community/nix-eval-jobs";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    drata = {
      url = "github:adamdicarlo0/drata.flake";
      inputs.flake-utils.follows = "flake-utils";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sentinelone = {
      url = "github:devusb/sentinelone-nix";
      inputs.flake-parts.follows = "flake-parts";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # My NeoVim configuration
    # my-nvf = {
    #   url = "path:./nvf";
    #   inputs = {
    #     flake-parts.follows = "flake-parts";
    #     flake-utils.follows = "flake-utils";
    #     nixpkgs.follows = "nixpkgs";
    #     nixpkgs-lib.follows = "nixpkgs-lib";
    #     rust-overlay.follows = "rust-overlay";
    #     systems.follows = "systems";
    #   };
    # };

    wayle = {
      url = "git+https://git.sr.ht/~adamdicarlo/wayle-sway";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-utils.follows = "flake-utils";
      inputs.rust-overlay.follows = "rust-overlay";
    };

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs-lib";
    };
    flake-utils = {
      url = "github:numtide/flake-utils";
      inputs.systems.follows = "systems";
    };
    systems.url = "github:nix-systems/x86_64-linux";
  };

  # `outputs` are all the build result of the flake.
  #
  # A flake can have many use cases and different types of outputs.
  #
  # parameters in function `outputs` are defined in `inputs` and
  # can be referenced by their names. However, `self` is an exception,
  # this special parameter points to the `outputs` itself(self-reference)
  #
  # The `@` syntax here is used to alias the attribute set of the
  # inputs's parameter, making it convenient to use inside the function.
  outputs = inputs @ {
    self,
    nixpkgs,
    home-manager,
    ...
  }: let
    inherit (self) outputs;
    system = "x86_64-linux";

    overlays = import ./overlays {
      inherit inputs outputs system;
      inherit (nixpkgs) lib;
    };

    pkgs = import nixpkgs {
      inherit overlays system;
    };

    commonUnfreePackages = [
      "joypixels"
      "uhk-agent"
      "uhk-udev-rules"
    ];
    naryUnfreePackages = [
      "1password"
      "1password-cli"
    ];

    nixpkgsConfigModule = extraUnfreePkgs: {lib, ...}: {
      nixpkgs = {
        hostPlatform = system;

        # See https://github.com/NixOS/nixpkgs/issues/191910
        # > [When] nixpkgs.pkgs is set, all other options in nixpkgs except for
        # > overlays are silently ignored.
        inherit overlays;
        config = {
          allowUnfreePredicate = pkg:
            builtins.elem (lib.getName pkg) (extraUnfreePkgs ++ commonUnfreePackages);
          joypixels.acceptLicense = true;
        };
      };
    };
  in {
    nixosConfigurations = {
      carbo = nixpkgs.lib.nixosSystem {
        specialArgs = {
          inherit inputs;
        };
        modules = [
          (nixpkgsConfigModule [])
          inputs.agenix.nixosModules.default
          inputs.disko.nixosModules.disko
          ./machines/carbo/default.nix
        ];
      };

      echo = nixpkgs.lib.nixosSystem {
        specialArgs = {
          inherit inputs;
        };
        modules = [
          (nixpkgsConfigModule [
            "steam"
            "steam-original"
            "steam-unwrapped"
            "steam-run"
          ])
          inputs.agenix.nixosModules.default
          inputs.compass.nixosModules.default
          inputs.disko.nixosModules.disko
          ./machines/echo/default.nix
        ];
      };

      oddsy = nixpkgs.lib.nixosSystem {
        specialArgs = {
          inherit inputs;
        };
        modules = [
          (nixpkgsConfigModule [])
          inputs.agenix.nixosModules.default
          inputs.disko.nixosModules.disko
          ./machines/oddsy/default.nix
        ];
      };

      opti = nixpkgs.lib.nixosSystem {
        specialArgs = {
          inherit inputs;
        };
        modules = [
          (nixpkgsConfigModule ["unrar"])
          inputs.agenix.nixosModules.default
          ./machines/opti/default.nix
        ];
      };

      nary = nixpkgs.lib.nixosSystem {
        specialArgs = {
          inherit inputs;
        };
        modules = [
          (nixpkgsConfigModule naryUnfreePackages)
          inputs.agenix.nixosModules.default
          inputs.compass.nixosModules.default
          ./machines/nary/default.nix
        ];
      };
    };

    homeConfigurations = let
      extraSpecialArgs = {
        inherit inputs outputs system;
      };
      inherit pkgs;

      mkHome = username: hostname: extras: let
        modules =
          [
            ./home-manager/home.nix
          ]
          ++ extras;
      in {
        "${username}@${hostname}" = home-manager.lib.homeManagerConfiguration {
          extraSpecialArgs = extraSpecialArgs // {inherit hostname username;};
          inherit modules pkgs;
          lib = nixpkgs.lib;
        };
        "root@${hostname}" = home-manager.lib.homeManagerConfiguration {
          extraSpecialArgs =
            extraSpecialArgs
            // {
              inherit hostname;
              username = "root";
            };
          inherit modules pkgs;
          lib = nixpkgs.lib;
        };
      };
    in
      {}
      // mkHome "adam" "oddsy" []
      // mkHome "adam" "opti" []
      // mkHome "adam" "nary" [./home-manager/gui.nix ./home-manager/modules/meetings]
      // mkHome "adam" "carbo" [./home-manager/gui.nix]
      // mkHome "adam" "echo" [./home-manager/gui.nix];
  };
}
