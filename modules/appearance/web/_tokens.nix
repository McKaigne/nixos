# Modus Vivendi Tinted CSS custom properties and base rules for web content.
# Imported by _mk-extension.nix (and Phase 2 Gecko userContent.css).
# Leading underscore prevents import-tree from auto-importing this as a module.
let
  m = import ../_modus.nix;
  style = import ../_style.nix;

  mkTokensCss = {
    bgCanvas,
    bgSurface,
    bgElevated,
  }: ''
    html:not([data-modus-paused]) {
      color-scheme: dark;
      --modus-bg-canvas: ${bgCanvas};
      --modus-bg-surface: ${bgSurface};
      --modus-bg-elevated: ${bgElevated};
      --modus-bg-hover: ${m.hover};
      --modus-bg-selected: ${m.selected};
      --modus-border: ${m.border};
      --modus-fg-main: ${m.fg-main};
      --modus-fg-dim: ${m.fg-dim};
      --modus-fg-alt: ${m.fg-alt};
      --modus-accent: ${m.accent};
      --modus-accent2: ${m.accent2};
      --modus-accent3: ${m.accent3};
      --modus-blue: ${m.blue};
      --modus-blue-warmer: ${m.blue-warmer};
      --modus-green: ${m.green};
      --modus-yellow: ${m.yellow};
      --modus-red: ${m.red};
      --modus-cyan: ${m.cyan};
      --modus-font-mono: "${style.font}", monospace;
    }

    html:not([data-modus-paused]) ::selection {
      background: var(--modus-bg-selected);
      color: var(--modus-fg-main);
    }

    html:not([data-modus-paused]) * {
      scrollbar-width: thin;
      scrollbar-color: var(--modus-border) var(--modus-bg-canvas);
    }

    html:not([data-modus-paused]) ::-webkit-scrollbar {
      width: 8px;
      height: 8px;
    }

    html:not([data-modus-paused]) ::-webkit-scrollbar-track {
      background: var(--modus-bg-canvas);
    }

    html:not([data-modus-paused]) ::-webkit-scrollbar-thumb {
      background: var(--modus-border);
      border-radius: 4px;
    }

    html:not([data-modus-paused]) ::-webkit-scrollbar-thumb:hover {
      background: var(--modus-fg-dim);
    }

    html:not([data-modus-paused]) code,
    html:not([data-modus-paused]) pre,
    html:not([data-modus-paused]) kbd,
    html:not([data-modus-paused]) samp,
    html:not([data-modus-paused]) tt,
    html:not([data-modus-paused]) .monospace {
      font-family: var(--modus-font-mono) !important;
    }
  '';
in {
  tokensHeliumCss = mkTokensCss {
    bgCanvas = m.bg-main;
    bgSurface = m.bg-dim;
    bgElevated = m.bg-inactive;
  };

  tokensLibrewolfCss = mkTokensCss {
    bgCanvas = "transparent";
    bgSurface = m.rgba m.bg-dim 0.58;
    bgElevated = m.rgba m.bg-inactive 0.88;
  };
}
