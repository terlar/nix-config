{
  config,
  lib,
  ...
}:

let
  cfg = config.profiles.user.terje.programs.process-compose;

  # Colors stay concrete from the foot palette (fallbacks are that palette's
  # values). tview derives its global styles (modal buttons, list selection
  # defaults) from the body pair, and `default`/`default` makes popup focus
  # invisible. Concrete table colors also keep selection visible on stock
  # builds without the reverse video patch, via tview's color swap.
  foot = config.programs.foot.settings."colors-light" or { };
  hex = name: fallback: "#" + lib.attrByPath [ name ] fallback foot;

  bg = hex "background" "fbf7ef";
  fg = hex "foreground" "000011";
  red = hex "regular1" "d6000c";
in
{
  options.profiles.user.terje.programs.process-compose = {
    enable = lib.mkEnableOption "process-compose terminal theme";
  };

  config = lib.mkIf cfg.enable {
    # Replaces the built-in theme's dark background and saturated accents.
    # reverseSelection is ignored by stock builds; the concrete colors keep
    # selection visible via the color swap fallback until it ships upstream.
    # Most colors are left to the terminal; the body pair, dialog buttons,
    # keys, links and errors are explicit. Every key is overridden because
    # omitted ones keep the built-in values.
    xdg.configFile."process-compose/theme.yaml".text = ''
      style:
        reverseSelection: true
        body:
          fgColor: "${fg}"
          bgColor: "${bg}"
          secondaryTextColor: default
          tertiaryTextColor: default
          borderColor: default
        stat_table:
          keyFgColor: default
          valueFgColor: default
          bgColor: default
          logoColor: default
        proc_table:
          fgColor: "${fg}"
          fgWarning: "${fg}"
          fgPending: "${fg}"
          fgCompleted: "${fg}"
          fgError: "${red}"
          bgColor: "${bg}"
          headerFgColor: "${fg}"
        help:
          fgColor: "${fg}"
          keyColor: darkgray
          # Background of the shortcut descriptions in the bottom bar. Same as
          # the body, so the keys stand out on the button background instead.
          hlColor: "${bg}"
          categoryFgColor: default
          linkDonateColor: default
          linkAskColor: "${red}"
        dialog:
          fgColor: "${fg}"
          bgColor: "${bg}"
          # tview modals (e.g. the quit confirmation) use this, not bgColor.
          # Native background; button focus comes from the body pair above.
          contrastBgColor: default
          attentionBgColor: darkgray
          buttonFgColor: "${fg}"
          buttonBgColor: silver
          # Inverse pair for list selection in popups (command palette).
          buttonFocusFgColor: "${bg}"
          buttonFocusBgColor: "${fg}"
          labelFgColor: default
          fieldFgColor: "${fg}"
          fieldBgColor: silver
    '';

    # process-compose only loads theme.yaml when the "Custom Style" theme is
    # selected, and persists that selection in settings.yaml.
    xdg.configFile."process-compose/settings.yaml".text = ''
      theme: Custom Style
    '';
  };
}
