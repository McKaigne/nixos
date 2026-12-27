{config, ...}: {
  modules.nixos."gtk" = {pkgs, ...}: {
    home-manager.sharedModules = [config.modules.homeManager."gtk"];
    programs.dconf.enable = true;
    environment.systemPackages = [pkgs.gnome-themes-extra];
  };
  modules.homeManager."gtk" = {
    lib,
    pkgs,
    ...
  }: let
    style = import ../_style.nix;
    m = import ../_modus.nix;
    # Backgrounds take the shared glass opacity; text, icons and selections
    # stay solid.
    glass = color: m.rgba color style.opacity;
    # Single color attrset rendered as both GTK3 `@define-color` and libadwaita
    # 1.6+ `:root` CSS variables.
    palette = {
      accent_color = m.accent;
      accent_bg_color = m.accent;
      accent_fg_color = m.on-accent;
      destructive_color = m.red;
      destructive_bg_color = m.red;
      destructive_fg_color = m.on-accent;
      error_color = m.red;
      error_bg_color = m.red;
      error_fg_color = m.on-accent;
      warning_color = m.yellow-warmer;
      warning_bg_color = m.yellow-warmer;
      warning_fg_color = m.on-accent;
      success_color = m.green;
      success_bg_color = m.green;
      success_fg_color = m.on-accent;

      window_bg_color = glass m.bg-main;
      window_fg_color = m.fg-main;
      view_bg_color = glass m.bg-main;
      view_fg_color = m.fg-main;
      headerbar_bg_color = glass m.bg-dim;
      headerbar_fg_color = m.fg-main;
      headerbar_backdrop_color = glass m.bg-main;
      sidebar_bg_color = glass m.bg-dim;
      sidebar_fg_color = m.fg-main;
      sidebar_backdrop_color = glass m.bg-main;
      sidebar_border_color = m.bg-inactive;
      secondary_sidebar_bg_color = glass m.bg-main;
      secondary_sidebar_fg_color = m.fg-main;
      dialog_bg_color = glass m.bg-main;
      dialog_fg_color = m.fg-main;
      popover_bg_color = m.bg-dim;
      popover_fg_color = m.fg-main;
      card_bg_color = m.bg-dim;
      card_fg_color = m.fg-main;
      overview_bg_color = m.bg-dim;
      overview_fg_color = m.fg-main;
    };
    gtk3NamedExtra = {
      borders = m.bg-inactive;
      theme_bg_color = glass m.bg-main;
      theme_fg_color = m.fg-main;
      theme_base_color = glass m.bg-main;
      theme_text_color = m.fg-main;
      theme_selected_bg_color = m.selected;
      theme_selected_fg_color = m.on-selected;
      theme_unfocused_fg_color = "@window_fg_color";
      theme_unfocused_text_color = "@view_fg_color";
      theme_unfocused_bg_color = "@window_bg_color";
      theme_unfocused_base_color = "@window_bg_color";
      theme_unfocused_selected_bg_color = m.selected;
      theme_unfocused_selected_fg_color = m.on-selected;
    };
    colors =
      lib.concatStringsSep "\n" (
        lib.mapAttrsToList (k: v: "@define-color ${k} ${v};") (palette // gtk3NamedExtra)
      )
      + "\n";
    # libadwaita 1.6+ reads CSS variables rather than the named colors.
    variables =
      ":root {\n"
      + lib.concatStringsSep "\n" (
        lib.mapAttrsToList (k: v: "  --${lib.replaceStrings ["_"] ["-"] k}: ${v};") palette
      )
      + "\n}\n";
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
