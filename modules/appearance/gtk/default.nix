{config, ...}: {
  flake.modules.nixos."gtk" = {pkgs, ...}: {
    home-manager.sharedModules = [config.flake.modules.homeManager."gtk"];
    programs.dconf.enable = true;
    environment.systemPackages = [pkgs.gnome-themes-extra];
  };
  flake.modules.homeManager."gtk" = {pkgs, ...}: let
    style = import ../_style.nix;
    m = import ../_modus.nix;
    # Backgrounds take the shared glass opacity; text, icons and selections
    # stay solid.
    glass = color: m.rgba color style.opacity;
    # adw-gtk3 (GTK3) and libadwaita (GTK4) read the same named colors.
    colors = ''
      @define-color accent_color ${m.accent};
      @define-color accent_bg_color ${m.accent};
      @define-color accent_fg_color ${m.on-accent};
      @define-color destructive_color ${m.red};
      @define-color destructive_bg_color ${m.red};
      @define-color destructive_fg_color ${m.on-accent};
      @define-color error_color ${m.red};
      @define-color error_bg_color ${m.red};
      @define-color error_fg_color ${m.on-accent};
      @define-color warning_color ${m.yellow-warmer};
      @define-color warning_bg_color ${m.yellow-warmer};
      @define-color warning_fg_color ${m.on-accent};
      @define-color success_color ${m.green};
      @define-color success_bg_color ${m.green};
      @define-color success_fg_color ${m.on-accent};

      @define-color window_bg_color ${glass m.bg-main};
      @define-color window_fg_color ${m.fg-main};
      @define-color view_bg_color ${glass m.bg-main};
      @define-color view_fg_color ${m.fg-main};
      @define-color headerbar_bg_color ${glass m.bg-dim};
      @define-color headerbar_fg_color ${m.fg-main};
      @define-color headerbar_backdrop_color @window_bg_color;
      @define-color sidebar_bg_color ${glass m.bg-dim};
      @define-color sidebar_fg_color ${m.fg-main};
      @define-color sidebar_backdrop_color @window_bg_color;
      @define-color sidebar_border_color ${m.bg-inactive};
      @define-color secondary_sidebar_bg_color ${glass m.bg-main};
      @define-color secondary_sidebar_fg_color ${m.fg-main};
      @define-color dialog_bg_color ${glass m.bg-main};
      @define-color dialog_fg_color ${m.fg-main};
      @define-color popover_bg_color ${m.bg-dim};
      @define-color popover_fg_color ${m.fg-main};
      @define-color card_bg_color ${m.bg-dim};
      @define-color card_fg_color ${m.fg-main};
      @define-color overview_bg_color ${m.bg-dim};
      @define-color overview_fg_color ${m.fg-main};
      @define-color borders ${m.bg-inactive};

      @define-color theme_bg_color ${glass m.bg-main};
      @define-color theme_fg_color ${m.fg-main};
      @define-color theme_base_color ${glass m.bg-main};
      @define-color theme_text_color ${m.fg-main};
      @define-color theme_selected_bg_color ${m.selected};
      @define-color theme_selected_fg_color ${m.on-selected};
      @define-color theme_unfocused_fg_color @window_fg_color;
      @define-color theme_unfocused_text_color @view_fg_color;
      @define-color theme_unfocused_bg_color @window_bg_color;
      @define-color theme_unfocused_base_color @window_bg_color;
      @define-color theme_unfocused_selected_bg_color ${m.selected};
      @define-color theme_unfocused_selected_fg_color ${m.on-selected};
    '';
    # libadwaita 1.6+ reads CSS variables rather than the named colors.
    variables = ''
      :root {
        --accent-color: ${m.accent};
        --accent-bg-color: ${m.accent};
        --accent-fg-color: ${m.on-accent};
        --destructive-color: ${m.red};
        --destructive-bg-color: ${m.red};
        --destructive-fg-color: ${m.on-accent};
        --error-color: ${m.red};
        --error-bg-color: ${m.red};
        --error-fg-color: ${m.on-accent};
        --warning-color: ${m.yellow-warmer};
        --warning-bg-color: ${m.yellow-warmer};
        --warning-fg-color: ${m.on-accent};
        --success-color: ${m.green};
        --success-bg-color: ${m.green};
        --success-fg-color: ${m.on-accent};
        --window-bg-color: ${glass m.bg-main};
        --window-fg-color: ${m.fg-main};
        --view-bg-color: ${glass m.bg-main};
        --view-fg-color: ${m.fg-main};
        --headerbar-bg-color: ${glass m.bg-dim};
        --headerbar-fg-color: ${m.fg-main};
        --headerbar-backdrop-color: ${glass m.bg-main};
        --sidebar-bg-color: ${glass m.bg-dim};
        --sidebar-fg-color: ${m.fg-main};
        --sidebar-backdrop-color: ${glass m.bg-main};
        --sidebar-border-color: ${m.bg-inactive};
        --secondary-sidebar-bg-color: ${glass m.bg-main};
        --secondary-sidebar-fg-color: ${m.fg-main};
        --dialog-bg-color: ${glass m.bg-main};
        --dialog-fg-color: ${m.fg-main};
        --popover-bg-color: ${m.bg-dim};
        --popover-fg-color: ${m.fg-main};
        --card-bg-color: ${m.bg-dim};
        --card-fg-color: ${m.fg-main};
        --overview-bg-color: ${m.bg-dim};
        --overview-fg-color: ${m.fg-main};
      }
    '';
    # As Modus draws them: selected items in dark blue, selected text in the
    # grey region, both behind normal text; menus in the dim shade with the
    # teal-grey hover and 6px corners.
    gtk3Rules = ''
      treeview.view:selected, .view:selected, iconview:selected,
      flowbox flowboxchild:selected, list row:selected, placessidebar row:selected {
        background-color: ${m.selected};
        color: ${m.on-selected};
      }
      selection, entry selection, label selection, textview text selection,
      .view text selection, iconview text selection {
        background-color: ${m.bg-region};
        color: ${m.fg-main};
      }
      /* Keep popup windows transparent and match standalone context menu
         decorations (.csd.popup decoration), not just menubar popups, so
         adw-gtk3's default 9px decoration outline doesn't show behind the
         12px rounded menu corners. */
      window.background.popup, .background.popup {
        background-color: transparent;
      }
      menu, .menu, .context-menu, .csd menu, .csd .menu, .csd .context-menu,
      .popup decoration, .csd.popup decoration,
      menubar .csd.popup decoration, .menubar .csd.popup decoration {
        border-radius: ${toString style.radius}px;
      }
      menu menuitem, .menu menuitem, .context-menu menuitem,
      .menubar > menuitem menu menuitem {
        border-radius: 6px;
      }
      menu menuitem:hover, .menu menuitem:hover, .context-menu menuitem:hover {
        background-color: ${m.hover};
        color: ${m.fg-main};
      }
    '';
    gtk4Rules = ''
      row:selected, gridview > child:selected, listview > row:selected,
      columnview > listview > row:selected {
        background-color: ${m.selected};
        color: ${m.on-selected};
      }
      text selection, label > selection, textview > text > selection {
        background-color: ${m.bg-region};
        color: ${m.fg-main};
      }
      popover.menu > contents {
        border-radius: ${toString style.radius}px;
      }
      popover.menu modelbutton {
        border-radius: 6px;
      }
      popover.menu modelbutton:hover, popover.menu modelbutton:selected {
        background-color: ${m.hover};
        color: ${m.fg-main};
      }
    '';
  in {
    gtk = {
      enable = true;
      theme = {
        name = "adw-gtk3-dark";
        package = pkgs.adw-gtk3;
      };
      font = {
        name = style.sansFont;
        size = style.uiFontSize;
      };
      # libadwaita has no theme setting; its colors come from gtk.css below.
      gtk4.theme = null;
      # adw-gtk3 has no GTK2 version; Adwaita-dark does, so the odd GTK2 app
      # is dark too.
      gtk2.theme = {
        name = "Adwaita-dark";
        package = pkgs.gnome-themes-extra;
      };
    };

    # Modus Vivendi for GTK3 and GTK4 apps.
    xdg.configFile = {
      "gtk-3.0/gtk.css" = {
        text = colors + gtk3Rules;
        force = true;
      };
      "gtk-4.0/gtk.css" = {
        text = colors + variables + gtk4Rules;
        force = true;
      };
    };

    dconf.settings."org/gnome/desktop/interface".color-scheme = "prefer-dark";

    home.packages = [pkgs.nwg-look];
  };
}
