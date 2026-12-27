{config, ...}: {
  modules.nixos.base.home-manager.sharedModules = [config.modules.homeManager.base];
}
