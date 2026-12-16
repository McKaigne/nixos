{
  flake.modules.homeManager.development = {pkgs, ...}: {
    home.packages = with pkgs; [
      nodejs_22
      pnpm
      typescript
      vtsls
      vscode-langservers-extracted
      biome
    ];
  };
}
