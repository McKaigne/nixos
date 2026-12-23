{config, ...}: let
  flakeConfig = config;
in {
  flake.modules.nixos.pcmanfm = {pkgs, ...}: {
    home-manager.sharedModules = [flakeConfig.flake.modules.homeManager.pcmanfm];

    # File dialogs come from the GTK portal. Umbriel's own portals.conf names
    # a chooser too, so the umbriel-portals.conf NixOS writes repeats gtk.
    xdg.portal.config = {
      common."org.freedesktop.impl.portal.FileChooser" = ["gtk"];
      umbriel."org.freedesktop.impl.portal.FileChooser" = ["gtk"];
    };

    environment.systemPackages = with pkgs; [
      # Archives open in xarchiver, which shells out to these for each format.
      xarchiver
      zip
      unzip
      p7zip
      unrar
      gnutar
      xz
      zstd
      gzip
      bzip2
      lz4
      lzip
      lzop
      cpio
      cliphist
      satty
      wl-mirror
      libfm
      lxmenu-data
      shared-mime-info
    ];

    # WebP images as thumbnails and in GTK image views.
    programs.gdk-pixbuf.modulePackages = [pkgs.webp-pixbuf-loader];
  };

  flake.modules.homeManager.pcmanfm = {
    config,
    lib,
    pkgs,
    ...
  }: let
    archives = [
      "application/zip"
      "application/x-7z-compressed"
      "application/vnd.rar"
      "application/x-rar"
      "application/x-tar"
      "application/x-compressed-tar"
      "application/x-bzip-compressed-tar"
      "application/x-xz-compressed-tar"
      "application/x-zstd-compressed-tar"
      "application/gzip"
      "application/x-bzip"
      "application/x-xz"
      "application/zstd"
      "application/x-lz4"
      "application/x-lzip"
      "application/x-lzop"
      "application/x-cpio"
      "application/x-lz4-compressed-tar"
      "application/x-lzip-compressed-tar"
    ];
    images = map (t: "image/${t}") [
      "png"
      "jpeg"
      "webp"
      "gif"
      "svg+xml"
      "bmp"
      "tiff"
      "x-icon"
      "vnd.microsoft.icon"
      "avif"
      "heif"
      "heic"
      "jxl"
      "x-portable-pixmap"
      "x-portable-graymap"
      "x-portable-bitmap"
      "x-tga"
    ];
    videos = map (t: "video/${t}") [
      "mp4"
      "x-matroska"
      "matroska"
      "webm"
      "quicktime"
      "x-msvideo"
      "vnd.avi"
      "x-flv"
      "mpeg"
      "ogg"
      "3gpp"
      "x-ms-wmv"
      "mp2t"
      "x-ogm+ogg"
      "x-theora+ogg"
    ];
    audio = map (t: "audio/${t}") [
      "mpeg"
      "mp3"
      "flac"
      "x-flac"
      "ogg"
      "x-vorbis+ogg"
      "opus"
      "x-opus+ogg"
      "wav"
      "x-wav"
      "aac"
      "x-aac"
      "mp4"
      "x-m4a"
      "m4a"
      "webm"
      "x-ape"
      "x-wavpack"
      "x-matroska"
    ];
    # zathura's plugins: PDF, EPUB and XPS (MuPDF), DjVu, PostScript, comics.
    documents = [
      "application/pdf"
      "application/epub+zip"
      "application/oxps"
      "application/vnd.ms-xpsdocument"
      "image/vnd.djvu"
      "image/vnd.djvu+multipage"
      "application/postscript"
      "application/vnd.comicbook+zip"
      "application/vnd.comicbook-rar"
      "application/x-cbz"
      "application/x-cbr"
    ];
    officeWriter = [
      "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
      "application/msword"
      "application/vnd.oasis.opendocument.text"
      "application/rtf"
    ];
    officeCalc = [
      "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
      "application/vnd.ms-excel"
      "application/vnd.oasis.opendocument.spreadsheet"
    ];
    officeImpress = [
      "application/vnd.openxmlformats-officedocument.presentationml.presentation"
      "application/vnd.ms-powerpoint"
      "application/vnd.oasis.opendocument.presentation"
    ];
    openWith = app: types:
      builtins.listToAttrs (map (t: {
          name = t;
          value = app;
        })
        types);
    pcmanfm = "pcmanfm.desktop";
    style = import ../../appearance/_style.nix;
    m = import ../../appearance/_modus.nix;
    glass = m.rgba m.bg-main style.opacity;
    # Single-layer glass + uniform grey selection matching foot and Emacs: loaded
    # via a tiny GTK3 module at priority USER+1 so it outranks ~/.config/gtk-3.0/gtk.css
    # (which otherwise adds double glass on panes/toolbars and blue selection on
    # focused views), then clears GTK3_MODULES so apps PCManFM opens skip it.
    pcmanfmCss = pkgs.writeText "pcmanfm-modus.css" ''
      /* Exclude .popup so right-click menus keep adw-gtk3's transparent popup
         window instead of painting a square glass box behind rounded corners. */
      window.background:not(.popup),
      window.background:not(.popup):backdrop {
        background-color: ${glass};
        color: ${m.fg-main};
      }
      menubar, menubar:backdrop,
      toolbar, toolbar:backdrop, .toolbar, .primary-toolbar, statusbar,
      paned, scrolledwindow, viewport, notebook, notebook > header, notebook > stack,
      .sidebar,
      .view, .view:backdrop, .view text,
      iconview, iconview:backdrop, iconview text,
      treeview.view, treeview.view:backdrop, treeview.view header button {
        background-color: transparent;
        background-image: none;
        box-shadow: none;
        border-color: transparent;
      }
      scrolledwindow, notebook, notebook > header, frame > border {
        border: none;
      }
      paned > separator, paned > separator.wide,
      paned > separator:backdrop, paned > separator.wide:backdrop {
        background-color: transparent;
        background-image: image(${m.bg-inactive});
        background-size: 1px 1px;
        background-repeat: repeat-y;
        background-position: center;
      }
      toolbar entry, .toolbar entry {
        background-color: ${m.bg-dim};
        color: ${m.fg-main};
        border: none;
        box-shadow: none;
        border-radius: 6px;
      }
      toolbar entry selection, .toolbar entry selection {
        background-color: ${m.bg-region};
        color: ${m.fg-main};
      }
      treeview.view:selected, treeview.view:selected:focus, treeview.view:selected:backdrop,
      .view:selected, .view:selected:focus, .view:selected:backdrop,
      iconview:selected, iconview:selected:focus, iconview:selected:backdrop,
      .view text:selected, iconview text:selected,
      .view text selection, iconview text selection {
        background-color: ${m.bg-active};
        color: ${m.fg-main};
      }
    '';
    pcmanfmModule = pkgs.runCommandCC "pcmanfm-modus-module" {
      nativeBuildInputs = [pkgs.pkg-config];
      buildInputs = [pkgs.gtk3];
    } ''
      cat > module.c <<'EOF'
      #include <gtk/gtk.h>
      G_MODULE_EXPORT void gtk_module_init(gint *argc, gchar ***argv) {
        g_unsetenv("GTK3_MODULES");
        GtkCssProvider *css = gtk_css_provider_new();
        gtk_css_provider_load_from_path(css, "${pcmanfmCss}", NULL);
        gtk_style_context_add_provider_for_screen(gdk_screen_get_default(),
          GTK_STYLE_PROVIDER(css), GTK_STYLE_PROVIDER_PRIORITY_USER + 1);
      }
      EOF
      mkdir -p $out/lib
      $CC -shared -fPIC module.c -o $out/lib/libpcmanfm-modus.so \
        $(pkg-config --cflags --libs gtk+-3.0)
    '';
    wrapped = pkgs.symlinkJoin {
      name = "pcmanfm-modus";
      paths = [pkgs.pcmanfm];
      nativeBuildInputs = [pkgs.makeWrapper];
      postBuild = ''
        wrapProgram $out/bin/pcmanfm \
          --set GTK3_MODULES ${pcmanfmModule}/lib/libpcmanfm-modus.so
      '';
    };
    # libfm's thumbnailer for PDFs: the first page, through pdftoppm (which
    # adds .png to the name it's given), sandboxed via bubblewrap so untrusted
    # PDFs only see /nix/store, /etc/fonts, the single input file, and a temp out dir.
    pdfThumbnail = pkgs.writeShellScript "pdf-thumbnail" ''
      set -euo pipefail
      size="$1"
      src="$(${pkgs.coreutils}/bin/realpath -e -- "$2")"
      dst="$3"
      work="$(${pkgs.coreutils}/bin/mktemp -d)"
      trap '${pkgs.coreutils}/bin/rm -rf -- "$work"' EXIT
      ${pkgs.bubblewrap}/bin/bwrap \
        --unshare-all \
        --new-session \
        --die-with-parent \
        --cap-drop ALL \
        --clearenv \
        --ro-bind /nix/store /nix/store \
        --ro-bind-try /etc/fonts /etc/fonts \
        --dev /dev \
        --proc /proc \
        --tmpfs /tmp \
        --ro-bind "$src" /tmp/input.pdf \
        --bind "$work" /tmp/out \
        ${pkgs.poppler-utils}/bin/pdftoppm -png -singlefile -f 1 -l 1 -scale-to "$size" /tmp/input.pdf /tmp/out/page
      ${pkgs.coreutils}/bin/mv -- "$work/page.png" "$dst"
    '';
  in {
    home.packages = [wrapped];

    # The terminal for Tools > Open Current Folder in Terminal (F4) and the
    # archiver for Compress/Extract in the context menu. libfm.conf stays
    # PCManFM's own, so only add these when it has none.
    home.activation.libfmTools = lib.hm.dag.entryAfter ["writeBoundary"] ''
      conf=${lib.escapeShellArg "${config.xdg.configHome}/libfm/libfm.conf"}
      if [ -z "''${DRY_RUN_CMD:-}" ]; then
        ${pkgs.coreutils}/bin/mkdir -p "$(${pkgs.coreutils}/bin/dirname "$conf")"
        [ -e "$conf" ] || printf '[config]\n' > "$conf"
        ${pkgs.gnugrep}/bin/grep -q '^\[config\]' "$conf" || printf '\n[config]\n' >> "$conf"
        for setting in terminal=foot archiver=xarchiver; do
          ${pkgs.gnugrep}/bin/grep -q "^''${setting%%=*}=" "$conf" \
            || ${pkgs.gnused}/bin/sed -i "/^\[config\]/a $setting" "$conf"
        done
      fi
    '';

    # Thumbnails for videos (a frame), audio (its cover) and PDFs (page one).
    xdg.dataFile = {
      "thumbnailers/ffmpegthumbnailer.thumbnailer".source = "${pkgs.ffmpegthumbnailer}/share/thumbnailers/ffmpegthumbnailer.thumbnailer";
      "thumbnailers/ffmpegthumbnailer-audio.thumbnailer".source = "${pkgs.ffmpegthumbnailer}/share/thumbnailers/ffmpegthumbnailer-audio.thumbnailer";
      "thumbnailers/pdf.thumbnailer".text = ''
        [Thumbnailer Entry]
        TryExec=${pkgs.poppler-utils}/bin/pdftoppm
        Exec=${pdfThumbnail} %s %i %o
        MimeType=application/pdf;
      '';
      "file-manager/actions/open-terminal-here.desktop".text = ''
        [Desktop Entry]
        Type=Action
        Name=Open Terminal Here
        Icon=utilities-terminal
        Profiles=folder;

        [X-Action-Profile folder]
        MimeTypes=inode/directory;
        SelectionCount=1
        Exec=foot --working-directory=%f
      '';
    };

    # As PCManFM was set up before Thunar: places sidebar, icon view (1.4
    # has no "detailed" mode, so it falls back to icons), hidden files shown,
    # no status bar and no tab bar for a single tab.
    # libfm.conf is left to PCManFM's own preferences.
    xdg.configFile."pcmanfm/default/pcmanfm.conf" = {
      force = true;
      text = ''
        [config]
        bm_open_method=0
        terminal=foot

        [volume]
        mount_on_removable=1
        mount_removable=1
        # Never auto-execute programs/autorun scripts on removable media.
        autorun=0

        [ui]
        always_show_tabs=0
        max_tab_chars=32
        win_width=900
        win_height=600
        splitter_pos=180
        side_pane_mode=places
        view_mode=detailed
        show_hidden=1
        show_statusbar=0
        sort_type=0
        sort_by=0
      '';
    };

    xdg.dataFile."file-manager/actions/open-in-emacs.desktop".text = ''
      [Desktop Entry]
      Type=Action
      Name=Open in Emacs
      Icon=emacs
      Profiles=files;

      [X-Action-Profile files]
      MimeTypes=all/allfiles;
      Exec=emacs %F
    '';

    xdg.mimeApps = {
      enable = true;
      defaultApplications =
        {
          "inode/directory" = pcmanfm;
          "application/x-directory" = pcmanfm;
          "inode/mount-point" = pcmanfm;
          "x-scheme-handler/file" = pcmanfm;
          "x-scheme-handler/trash" = pcmanfm;

          "text/html" = "librewolf.desktop";
          "x-scheme-handler/http" = "librewolf.desktop";
          "x-scheme-handler/https" = "librewolf.desktop";
        }
        // openWith "org.pwmt.zathura.desktop" documents
        // openWith "imv.desktop" images
        // openWith "mpv.desktop" (videos ++ audio)
        // openWith "writer.desktop" officeWriter
        // openWith "calc.desktop" officeCalc
        // openWith "impress.desktop" officeImpress
        // openWith "xarchiver.desktop" archives;
    };
  };
}
