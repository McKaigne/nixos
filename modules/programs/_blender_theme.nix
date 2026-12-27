# Sparse Modus Vivendi Tinted XML preset for Blender 5.2 LTS.
# Emits only the Modus-customized attributes over Blender's built-in Dark
# defaults, keeping neutral 3D viewport axis/gizmo colors intact.
# Ignored by import-tree (leading _).
m: let
  renderAttrs = attrs:
    builtins.concatStringsSep "\n        "
    (map (name: ''${name}="${attrs.${name}}"'') (builtins.attrNames attrs));

  elem = indent: tag: attrs: children: let
    pad = indent;
    open =
      if attrs == {}
      then "${pad}<${tag}>"
      else "${pad}<${tag}\n${pad}  ${renderAttrs attrs}>";
  in
    if children == ""
    then
      if attrs == {}
      then "${pad}<${tag}/>"
      else "${pad}<${tag}\n${pad}  ${renderAttrs attrs}/>"
    else "${open}\n${children}\n${pad}</${tag}>";

  # Shared <ThemeWidgetColors> block helper for user_interface widgets.
  widget = name: attrs:
    elem "        " name {} (
      elem "          " "ThemeWidgetColors" ({
        outline = "${m.bg-inactive}ff";
        outline_sel = "${m.bg-inactive}ff";
        inner = "${m.bg-active}ff";
        inner_sel = "${m.selected}ff";
        item = "${m.fg-main}ff";
        text = m.fg-main;
        text_sel = m.fg-main;
      } // attrs) ""
    );

  # Shared <space><ThemeSpaceGeneric .../></space> helper for editors.
  space = attrs:
    elem "        " "space" {} (
      elem "          " "ThemeSpaceGeneric" ({
        back = m.bg-dim;
        title = m.fg-main;
        text = m.fg-main;
        text_hi = m.fg-main;
        header = "${m.bg-dim}b3";
        header_text = m.fg-main;
        header_text_hi = m.fg-main;
      } // attrs) ""
    );

  editor = section: themeTag: attrs: spaceAttrs:
    elem "    " section {} (
      elem "      " themeTag attrs (space spaceAttrs)
    );

  joinLines = builtins.concatStringsSep "\n";
in ''
<bpy>
  <Theme>
    <user_interface>
      <ThemeUserInterface
        link="${m.blue-warmer}ff"
        editor_border="${m.bg-main}"
        editor_outline="${m.fg-main}15"
        editor_outline_active="${m.fg-main}2a"
        widget_text_cursor="${m.accent}"
        panel_header="${m.bg-inactive}ff"
        panel_title="${m.fg-main}"
        panel_text="${m.fg-main}"
        panel_back="${m.bg-inactive}ff"
        panel_outline="${m.fg-main}11"
        panel_active="${m.selected}ff">
${joinLines [
  (widget "wcol_regular" {item = "${m.bg-main}80";})
  (widget "wcol_tool" {})
  (widget "wcol_toolbar_item" {inner = "${m.bg-dim}ff"; item = "${m.fg-main}b3";})
  (widget "wcol_radio" {item = "${m.bg-dim}ff";})
  (widget "wcol_text" {inner = "${m.bg-main}ff"; inner_sel = "${m.bg-main}ff"; item = "${m.fg-main}33";})
  (widget "wcol_option" {})
  (widget "wcol_toggle" {item = "${m.bg-dim}ff";})
  (widget "wcol_num" {inner_sel = "${m.bg-dim}ff"; item = "${m.selected}ff";})
  (widget "wcol_numslider" {inner_sel = "${m.bg-dim}ff"; item = "${m.selected}ff";})
  (widget "wcol_box" {inner = "${m.bg-main}80"; inner_sel = "${m.bg-active}ff"; item = "${m.bg-main}ff";})
  (elem "        " "wcol_curve" {} (elem "          " "ThemeWidgetColors" {
    outline = "${m.border}ff";
    outline_sel = "${m.fg-dim}ff";
    inner = "${m.bg-active}ff";
    inner_sel = "${m.bg-main}ff";
  } ""))
  (widget "wcol_menu" {inner = "${m.bg-dim}ff"; inner_sel = "${m.selected}b3";})
  (widget "wcol_pulldown" {
    outline = "${m.bg-inactive}00";
    outline_sel = "${m.bg-inactive}00";
    inner = "${m.bg-dim}00";
    inner_sel = "${m.fg-main}1a";
    item = "${m.fg-main}8f";
  })
  (widget "wcol_menu_back" {
    outline = "${m.border}ff";
    outline_sel = "${m.border}ff";
    inner = "${m.bg-main}ff";
    text = m.fg-dim;
  })
  (widget "wcol_pie_menu" {
    outline = "${m.border}ff";
    outline_sel = "${m.border}ff";
    inner = "${m.bg-main}ff";
    item = "${m.bg-active}ff";
  })
  (widget "wcol_tooltip" {
    outline = "${m.border}ff";
    outline_sel = "${m.border}ff";
    inner = "${m.bg-main}ff";
  })
  (widget "wcol_menu_item" {
    outline = "${m.bg-inactive}00";
    outline_sel = "${m.bg-inactive}00";
    inner = "${m.bg-main}00";
    item = "${m.fg-main}8f";
  })
  (widget "wcol_scroll" {inner = "${m.bg-dim}00"; inner_sel = "${m.fg-dim}ff"; item = "${m.bg-active}ff";})
  (widget "wcol_progress" {inner = "${m.bg-dim}ff"; item = "${m.selected}ff";})
  (widget "wcol_list_item" {
    outline = "${m.bg-dim}00";
    outline_sel = "${m.bg-dim}ff";
    inner = "${m.fg-main}00";
    item = "${m.fg-main}33";
  })
  (elem "        " "wcol_state" {} (elem "          " "ThemeWidgetStateColors" {
    error = "${m.bg-red-intense}ff";
    info = "${m.bg-blue-intense}ff";
  } ""))
  (widget "wcol_tab" {
    outline = "${m.bg-main}ff";
    outline_sel = "${m.bg-main}ff";
    inner = "${m.bg-main}ff";
    inner_sel = "${m.bg-dim}ff";
    item = "${m.bg-main}ff";
    text = m.fg-dim;
  })
]}
      </ThemeUserInterface>
    </user_interface>
    <regions>
      <ThemeRegions>
        <asset_shelf>
          <ThemeRegionsAssetShelf back="${m.bg-dim}e6" header_back="${m.bg-main}ff"/>
        </asset_shelf>
        <channels>
          <ThemeRegionsChannels back="${m.bg-main}" text="${m.fg-alt}"/>
        </channels>
        <scrubbing>
          <ThemeRegionsScrubbing
            back="${m.bg-main}ff"
            text="${m.fg-dim}"
            time_marker="${m.fg-main}80"
            time_marker_selected="${m.fg-main}ff"/>
        </scrubbing>
        <sidebars>
          <ThemeRegionsSidebars back="${m.bg-dim}00" tab_back="${m.bg-main}00"/>
        </sidebars>
      </ThemeRegions>
    </regions>
    <common>
      <ThemeCommon>
        <anim>
          <ThemeCommonAnim playhead="${m.accent}" long_key="${m.fg-main}1f"/>
        </anim>
      </ThemeCommon>
    </common>
    <view_3d>
      <ThemeView3D grid="${m.bg-active}80" grid_major="${m.bg-active}ff" clipping_border_3d="${m.bg-inactive}ff">
        <space>
          <ThemeSpaceGradient
            title="${m.fg-main}"
            text="${m.fg-main}"
            text_hi="${m.fg-main}"
            header="${m.bg-dim}b3"
            header_text="${m.fg-main}"
            header_text_hi="${m.fg-main}">
            <gradients>
              <ThemeGradientColors high_gradient="${m.bg-inactive}" gradient="${m.bg-dim}"/>
            </gradients>
          </ThemeSpaceGradient>
        </space>
      </ThemeView3D>
    </view_3d>
${joinLines [
  (editor "graph_editor" "ThemeGraphEditor" {grid = m.bg-main;} {text = m.fg-dim;})
  (editor "file_browser" "ThemeFileBrowser" {selected_file = m.selected; row_alternate = "${m.fg-main}04";} {})
  (editor "nla_editor" "ThemeNLAEditor" {grid = m.bg-dim;} {text = m.fg-dim;})
  (editor "dopesheet_editor" "ThemeDopeSheet" {grid = m.bg-main;} {text = m.fg-dim;})
  (editor "image_editor" "ThemeImageEditor" {grid = "${m.bg-dim}ff";} {})
  (editor "sequence_editor" "ThemeSequenceEditor" {grid = m.bg-dim; row_alternate = "${m.fg-main}05"; text_strip_cursor = "${m.accent}ff";} {back = m.bg-main; text = m.fg-dim;})
  (editor "properties" "ThemeProperties" {match = m.selected;} {})
  (editor "text_editor" "ThemeTextEditor" {
    line_numbers = m.fg-dim;
    line_numbers_background = m.bg-main;
    selected_text = m.bg-region;
    cursor = m.accent;
    syntax_builtin = m.syntax.builtin;
    syntax_symbols = m.red-warmer;
    syntax_special = m.syntax.type;
    syntax_preprocessor = m.syntax.preprocessor;
    syntax_reserved = m.syntax.keyword;
    syntax_comment = m.syntax.comment;
    syntax_string = m.syntax.string;
    syntax_numbers = m.syntax.constant;
  } {})
  (editor "node_editor" "ThemeNodeEditor" {
    grid = m.bg-dim;
    node_outline = "${m.fg-main}26";
    wire = "${m.bg-main}ff";
    wire_inner = m.border;
    wire_select = "${m.fg-main}b3";
    node_backdrop = "${m.bg-dim}ff";
    group_socket_node = m.bg-main;
    frame_node = "${m.bg-main}cc";
  } {back = m.bg-main; header = "${m.bg-main}b3";})
  (editor "outliner" "ThemeOutliner" {
    match = m.bg-added;
    selected_highlight = m.bg-blue-subtle;
    active = m.selected;
    row_alternate = "${m.fg-main}04";
  } {text = m.fg-alt;})
  (editor "info" "ThemeInfo" {info_selected = m.selected;} {back = m.bg-main; text = m.fg-alt;})
  (editor "preferences" "ThemePreferences" {match = m.selected;} {})
  (editor "console" "ThemeConsole" {
    line_output = m.blue-warmer;
    line_input = m.fg-main;
    line_info = m.green;
    line_error = m.red;
    cursor = m.accent;
  } {back = m.bg-main;})
  (editor "clip_editor" "ThemeClipEditor" {grid = "${m.bg-main}ff";} {text = m.fg-dim;})
  (editor "topbar" "ThemeTopBar" {} {back = m.bg-main; header = "${m.bg-main}b3";})
  (editor "statusbar" "ThemeStatusBar" {} {text = m.fg-dim; header = "${m.bg-main}b3"; header_text = m.fg-dim;})
  (editor "spreadsheet" "ThemeSpreadsheet" {row_alternate = "${m.fg-main}04";} {text = m.fg-alt;})
]}
  </Theme>
</bpy>
''
