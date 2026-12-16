{
  flake.modules.nixos."user-workstation" = {config, ...}: let
    user = config.workstation.username;
    avatar = ../../../assets/avatar.jpg;
  in {
    users.users.${user} = {
      isNormalUser = true;
      description = user;
      # ddcutil uses active-seat uaccess ACLs from hardware.i2c / openrgb udev
      # rules rather than persistent i2c group membership.
      extraGroups = [
        "networkmanager"
        "wheel"
        "video"
        "audio"
        "render"
        "bluetooth"
      ];
    };

    # Account avatar for the greeter and Noctalia.
    systemd.tmpfiles.rules = [
      "d /var/lib/AccountsService/icons 0755 root root -"
      "d /var/lib/AccountsService/users 0755 root root -"
      "C+ /var/lib/AccountsService/icons/${user} 0644 root root - ${avatar}"
      "f+ /var/lib/AccountsService/users/${user} 0644 root root - [User]\\nIcon=/var/lib/AccountsService/icons/${user}\\nSession=\\nXSession=\\n"
    ];
  };
}
