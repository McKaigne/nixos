# Tridactyl's command line, completions, hints and own pages in Modus
# Vivendi, loaded by `colourscheme modus` from ~/.config/tridactyl/themes.
m: let
  style = import ../../appearance/_style.nix;
in ''
  :root {
    --tridactyl-font-family: "${style.font}", monospace;
    --tridactyl-cmdl-font-family: "${style.font}", monospace;
    --tridactyl-cmplt-font-family: "${style.font}", monospace;
    --tridactyl-hintspan-font-family: "${style.font}", monospace;
    --tridactyl-status-font-family: "${style.font}", monospace;
    --tridactyl-border-radius: 4px;
    --tridactyl-status-border-radius: 4px;

    --tridactyl-bg: ${m.bg-main};
    --tridactyl-fg: ${m.fg-main};
    --tridactyl-scrollbar-color: ${m.bg-active} ${m.bg-main};

    --tridactyl-cmdl-bg: ${m.bg-dim};
    --tridactyl-cmdl-fg: ${m.fg-main};
    --tridactyl-cmplt-bg: ${m.bg-main};
    --tridactyl-cmplt-fg: ${m.fg-main};
    --tridactyl-cmplt-border-top: 1px solid ${m.border};
    --tridactyl-header-first-bg: ${m.bg-inactive};
    --tridactyl-header-second-bg: ${m.bg-dim};
    --tridactyl-header-third-bg: ${m.bg-main};
    --tridactyl-header-border-bottom: 1px solid ${m.border};
    --tridactyl-of-bg: ${m.selected};
    --tridactyl-of-fg: ${m.on-selected};
    --tridactyl-url-bg: transparent;
    --tridactyl-url-fg: ${m.accent};

    --tridactyl-hintspan-bg: ${m.bg-dim};
    --tridactyl-hintspan-fg: ${m.yellow-intense};
    --tridactyl-hintspan-border-color: ${m.border};
    --tridactyl-hintspan-border-width: 1px;
    --tridactyl-hintspan-border-style: solid;
    --tridactyl-hint-bg: ${m.rgba m.bg-completion 0.35};
    --tridactyl-hint-outline: 1px solid ${m.border};
    --tridactyl-hint-active-bg: ${m.rgba m.bg-completion 0.7};
    --tridactyl-hint-active-fg: ${m.fg-main};
    --tridactyl-hint-active-outline: 1px solid ${m.accent};

    --tridactyl-status-bg: ${m.bg-dim};
    --tridactyl-status-fg: ${m.fg-main};
    --tridactyl-status-border: 1px solid ${m.border};
    --tridactyl-highlight-box-bg: ${m.bg-dim};
    --tridactyl-highlight-box-fg: ${m.fg-main};
    --tridactyl-search-highlight-color: ${m.bg-region};
    --tridactyl-search-highlight-active-color: ${m.bg-completion};

    /* Its own pages: help, tutorial and the new tab. */
    --tridactyl-photon-colours-accent-1: ${m.accent};
    --tridactyl-photon-colours-accent-2: ${m.blue-intense};
    --tridactyl-photon-colours-accent-3: ${m.bg-completion};
    --tridactyl-photon-colours-in-content-page-background: ${m.bg-main};
    --tridactyl-photon-colours-in-content-page-color: ${m.fg-main};
    --tridactyl-photon-colours-in-content-text-color: ${m.fg-main};
    --tridactyl-photon-colours-in-content-box-background: ${m.bg-dim};
    --tridactyl-photon-colours-in-content-box-border-color: ${m.border};
    --tridactyl-photon-colours-in-content-link-color: ${m.accent};
  }

  :root.TridactylOwnNamespace {
    scrollbar-color: var(--tridactyl-scrollbar-color);
    scrollbar-width: thin;
  }

  :root.TridactylOwnNamespace a {
    color: ${m.accent};
  }
''
