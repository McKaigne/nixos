# Sidebery's panel, settings page and popups in Modus greys, with the
# active and selected tabs in Modus's bg-active grey, quieter than the
# address bar's blue; the other extensions keep their own look.
# Extension pages live at a random moz-extension://<uuid>/, so each block
# matches on the page's path instead.
m: let
  page = paths: ''moz-extension://[^/]+/(${paths})\\.html.*'';
in ''
  /* Sidebery: the panel, its settings page and its popups in greys, with
     the active and selected tabs in Modus's bg-active grey. */
  @-moz-document regexp("${page "sidebar/sidebar|page\\\\.setup/setup|popup\\\\.[a-z-]+/[a-z-]+"}") {
    :root, body, #root, #root.root {
      --frame-fg: ${m.fg-main} !important;
      --toolbar-fg: ${m.fg-main} !important;
      --popup-bg: ${m.bg-dim} !important;
      --popup-fg: ${m.fg-main} !important;
      --border: ${m.border} !important;
      --accent: ${m.accent} !important;
      --active-el-bg: ${m.bg-active} !important;
      --active-el-fg: ${m.fg-main} !important;
      --frame-el-bg: transparent !important;
      --frame-el-fg: ${m.fg-main} !important;
      --frame-el-overlay-hover-bg: ${m.bg-inactive} !important;
      --frame-el-overlay-clicked-bg: ${m.rgba m.fg-main 0.1} !important;
      --frame-el-overlay-selected-bg: ${m.bg-active} !important;
      --frame-el-overlay-selected-border: ${m.border} !important;
      --toolbar-el-overlay-hover-bg: ${m.bg-inactive} !important;
      --toolbar-el-overlay-clicked-bg: ${m.rgba m.fg-main 0.1} !important;
      --toolbar-el-overlay-selected-bg: ${m.bg-active} !important;
      --toolbar-el-overlay-selected-border: ${m.border} !important;
      --toolbar-el-overlay-active-bg: ${m.bg-active} !important;
      --toolbar-el-overlay-active-border: ${m.border} !important;
    }
  }
  @-moz-document regexp("${page "page\\\\.setup/setup|popup\\\\.[a-z-]+/[a-z-]+"}") {
    :root, body, #root, #root.root {
      --frame-bg: ${m.bg-main} !important;
      --toolbar-bg: ${m.bg-dim} !important;
    }
  }
''
