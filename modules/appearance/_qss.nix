# Qt widget rules the palette can't express: selected text in Modus's grey
# region (selected items use the palette's dark blue), and menus in the dim
# shade with Modus's teal-grey hover. Qt menus stay square; only their items round. Used by appearance/qt (through
# qt5ct/qt6ct) and OBS, which replaces the app style sheet with its own theme.
# Ignored by import-tree (leading _).
let
  m = import ./_modus.nix;
in ''
  QLineEdit, QTextEdit, QPlainTextEdit, QAbstractSpinBox, QComboBox {
    selection-background-color: ${m.bg-region};
    selection-color: ${m.fg-main};
  }
  QMenu {
    background-color: ${m.bg-dim};
    color: ${m.fg-main};
    border: 1px solid ${m.bg-inactive};
    padding: 4px;
  }
  QMenu::item {
    background-color: transparent;
    padding: 4px 24px 4px 12px;
    border-radius: 4px;
  }
  QMenu::item:selected {
    background-color: ${m.hover};
    color: ${m.fg-main};
  }
  QMenu::item:disabled {
    color: ${m.fg-dim};
  }
  QMenu::separator {
    height: 1px;
    background-color: ${m.bg-inactive};
    margin: 4px 6px;
  }
  QTabWidget::pane {
    border: 1px solid ${m.bg-inactive};
  }
  QGroupBox {
    border: 1px solid ${m.bg-inactive};
    border-radius: 4px;
    margin-top: 10px;
    padding-top: 8px;
  }
  QGroupBox::title {
    subcontrol-origin: margin;
    left: 8px;
    padding: 0 4px;
    color: ${m.fg-alt};
  }
  QHeaderView::section {
    background-color: ${m.bg-dim};
    color: ${m.fg-main};
    border: none;
    border-bottom: 1px solid ${m.bg-inactive};
    border-right: 1px solid ${m.bg-inactive};
    padding: 4px 8px;
  }
''
