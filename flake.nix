{
  description = "shaonishos";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/2b3e32f383b898dd2d63f0133062d3f176925674";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Noctalia's file manager (keeps its own tested nixpkgs)
    luciole.url = "github:noctalia-dev/luciole/cachix";
    # screen zoom (Alt + scroll)

    nixvim.url = "git+https://github.com/nix-community/nixvim?ref=nixos-26.11&shallow=1";
    nix-index-database = {
      url = "git+https://github.com/nix-community/nix-index-database?ref=main&shallow=1";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    rsakura = {
      url = "github:preprocessor/rsakura";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    pixprint = {
      url = "github:preprocessor/pixprint";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixtopsy.url = "github:amaanq/nixtopsy";
    yaziline = {
      url = "github:onelocked/yaziline.yazi/1affbc840537f9d290f8ebadae81618024fd57b5";
      flake = false;
    };
    wrappers = {
      url = "github:nix-community/nix-wrapper-modules";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    milli-nvim = {
      url = "github:Amansingh-afk/milli.nvim";
      flake = false;
    };
    mango-zoom = {
      url = "github:mangowm/mango/0.18.2";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{ nixpkgs, home-manager, ... }:
    {
      nixosConfigurations.shaonishos = nixpkgs.lib.nixosSystem {
        specialArgs = { inherit inputs; };
        modules = [
          ./configuration.nix
          home-manager.nixosModules.home-manager
        ];
      };
    };
}
