{
  lib,
  config,
  pkgs,
  ...
}:

let
  cfg = config.profiles.user.terje.desktop.niri;

  zoomFloatRule = title: extra: {
    window-rule._children = [
      {
        match._props = {
          app-id = "[Zz]oom";
          inherit title;
        };
      }
      { open-floating = true; }
      { open-focused = false; }
    ]
    ++ extra;
  };
in
{
  options.profiles.user.terje.desktop.niri = {
    enable = lib.mkEnableOption "Niri profile for Terje";
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      (lib.mkIf config.profiles.user.terje.desktop.enableShell {
        wayland.windowManager.niri.settings = {
          binds = {
            "Mod+Shift+Return".spawn = [
              "dms"
              "ipc"
              "call"
              "spotlight"
              "open"
            ];
            "Super+Alt+L".spawn = [
              "dms"
              "ipc"
              "call"
              "lock"
              "lock"
            ];

            XF86MonBrightnessUp = {
              _props.allow-when-locked = true;
              spawn = [
                "dms"
                "ipc"
                "call"
                "brightness"
                "increment"
                "5"
                ""
              ];
            };
            XF86MonBrightnessDown = {
              _props.allow-when-locked = true;
              spawn = [
                "dms"
                "ipc"
                "call"
                "brightness"
                "decrement"
                "5"
                ""
              ];
            };

            XF86AudioRaiseVolume = {
              _props.allow-when-locked = true;
              spawn = [
                "dms"
                "ipc"
                "call"
                "audio"
                "increment"
                "5"
              ];
            };
            XF86AudioLowerVolume = {
              _props.allow-when-locked = true;
              spawn = [
                "dms"
                "ipc"
                "call"
                "audio"
                "decrement"
                "5"
              ];
            };
            XF86AudioMute = {
              _props.allow-when-locked = true;
              spawn = [
                "dms"
                "ipc"
                "call"
                "audio"
                "mute"
              ];
            };
            XF86AudioMicMute = {
              _props.allow-when-locked = true;
              spawn = [
                "dms"
                "ipc"
                "call"
                "audio"
                "micmute"
              ];
            };

            XF86AudioPlay = {
              _props.allow-when-locked = true;
              spawn = [
                "dms"
                "ipc"
                "call"
                "mpris"
                "playPause"
              ];
            };
            XF86AudioNext = {
              _props.allow-when-locked = true;
              spawn = [
                "dms"
                "ipc"
                "call"
                "mpris"
                "next"
              ];
            };
            XF86AudioPrev = {
              _props.allow-when-locked = true;
              spawn = [
                "dms"
                "ipc"
                "call"
                "mpris"
                "previous"
              ];
            };
          };
        };
      })

      (lib.mkIf (!config.profiles.user.terje.desktop.enableShell) {
        home.packages = [
          pkgs.overskride
          pkgs.swww
          pkgs.system-config-printer
        ];

        programs.fuzzel.enable = true;
        services.swayosd.enable = true;

        wayland.windowManager.niri.settings = {
          _children = [
            { "spawn-at-startup" = [ "swww-daemon" ]; }
          ];

          binds = {
            "Mod+Shift+Return".spawn = "fuzzel";
            "Super+Alt+L".spawn = "swaylock";

            XF86MonBrightnessUp = {
              _props.allow-when-locked = true;
              spawn = [
                "swayosd-client"
                "--brightness"
                "raise"
              ];
            };
            XF86MonBrightnessDown = {
              _props.allow-when-locked = true;
              spawn = [
                "swayosd-client"
                "--brightness"
                "lower"
              ];
            };

            XF86AudioRaiseVolume = {
              _props.allow-when-locked = true;
              spawn = [
                "swayosd-client"
                "--output-volume"
                "raise"
              ];
            };
            XF86AudioLowerVolume = {
              _props.allow-when-locked = true;
              spawn = [
                "swayosd-client"
                "--output-volume"
                "lower"
              ];
            };
            XF86AudioMute = {
              _props.allow-when-locked = true;
              spawn = [
                "swayosd-client"
                "--output-volume"
                "mute-toggle"
              ];
            };
            XF86AudioMicMute = {
              _props.allow-when-locked = true;
              spawn = [
                "swayosd-client"
                "--input-volume"
                "mute-toggle"
              ];
            };

            XF86AudioPlay = {
              _props.allow-when-locked = true;
              spawn = [
                "swayosd-client"
                "--playerctl"
                "play-pause"
              ];
            };
            XF86AudioNext = {
              _props.allow-when-locked = true;
              spawn = [
                "swayosd-client"
                "--playerctl"
                "next"
              ];
            };
            XF86AudioPrev = {
              _props.allow-when-locked = true;
              spawn = [
                "swayosd-client"
                "--playerctl"
                "prev"
              ];
            };
          };
        };
      })

      {
        profiles.user.terje.desktop = {
          enableShell = lib.mkDefault true;
          features = {
            bar = lib.mkDefault true;
            inputMethod = lib.mkDefault true;
            notification = lib.mkDefault true;
            screenLock = lib.mkDefault true;
          };
        };

        services.gpg-agent.pinentry.package = lib.mkDefault pkgs.pinentry-gnome3;

        wayland.windowManager.niri = {
          enable = true;

          settings = {
            _children = [
              {
                window-rule._children = [
                  { match._props.app-id = "foot"; }
                  { default-column-display = "tabbed"; }
                ];
              }
              {
                window-rule._children = [
                  { match._props.app-id = "brave-browser"; }
                  { default-column-display = "tabbed"; }
                ];
              }
              {
                window-rule._children = [
                  {
                    match._props = {
                      app-id = "krita";
                      title = "^Krita";
                    };
                  }
                  { open-fullscreen = true; }
                ];
              }
              {
                window-rule._children = [
                  { match._props.app-id = "krita"; }
                  { exclude._props.title = "^Krita"; }
                  { open-floating = true; }
                  { open-focused = true; }
                ];
              }
              {
                window-rule._children = [
                  { match._props.app-id = "[Zz]oom"; }
                  {
                    _children = [
                      { exclude._props.title = "^Zoom Workplace"; }
                      { exclude._props.title = "^Meeting"; }
                    ];
                  }
                  { open-floating = true; }
                  {
                    "default-floating-position"._props = {
                      x = 560;
                      y = 240;
                      "relative-to" = "top-left";
                    };
                  }
                  { border.off = [ ]; }
                  { focus-ring.off = [ ]; }
                ];
              }
              (zoomFloatRule "^zoom$" [
                { min-width = 1; }
                { max-width = 1; }
                { min-height = 1; }
                { max-height = 1; }
              ])
              (zoomFloatRule "^as_toolbar$" [
                {
                  "default-floating-position"._props = {
                    x = 526;
                    y = 2;
                    "relative-to" = "top-left";
                  };
                }
              ])
              (zoomFloatRule "^zoom_linux_float_video_window$" [
                {
                  "default-floating-position"._props = {
                    x = 20;
                    y = 2;
                    "relative-to" = "top-right";
                  };
                }
              ])
              {
                window-rule._children = [
                  {
                    match._props = {
                      app-id = "[Zz]oom";
                      title = "^Zoom Workplace$";
                    };
                  }
                  {
                    "default-floating-position"._props = {
                      x = 690;
                      y = 90;
                      "relative-to" = "top-left";
                    };
                  }
                ];
              }
            ];

            input = {
              workspace-auto-back-and-forth = [ ];

              keyboard = {
                xkb = {
                  layout = "us,se";
                  # man xkeyboard-config
                  options = "ctrl:nocaps,grp:win_space_toggle";
                };
                repeat-delay = 500;
                repeat-rate = 33;
              };
              touchpad = {
                tap = [ ];
                dwt = [ ];
                natural-scroll = [ ];
              };
            };

            layout = {
              gaps = 5;
              focus-ring.width = 2;
              always-center-single-column = [ ];
              tab-indicator = {
                position = "bottom";
                hide-when-single-tab = [ ];
              };
            };

            environment = {
              DISPLAY = ":0";
            };

            binds = {
              "Mod+Return".spawn = "foot";
              "Ctrl+Alt+Delete".quit = [ ];
              "Mod+Shift+P".power-off-monitors = [ ];

              "Mod+Shift+Slash".show-hotkey-overlay = [ ];

              "Print".screenshot = [ ];
              "Ctrl+Print".screenshot-screen = [ ];
              "Alt+Print".screenshot-window = [ ];

              "Mod+Q".close-window = [ ];

              "Mod+H".focus-column-left = [ ];
              "Mod+J".focus-window-down = [ ];
              "Mod+K".focus-window-up = [ ];
              "Mod+L".focus-column-right = [ ];
              "Mod+Ctrl+H".move-column-left = [ ];
              "Mod+Ctrl+J".move-window-down = [ ];
              "Mod+Ctrl+K".move-window-up = [ ];
              "Mod+Ctrl+L".move-column-right = [ ];

              "Mod+Home".focus-column-first = [ ];
              "Mod+End".focus-column-last = [ ];
              "Mod+Ctrl+Home".move-column-to-first = [ ];
              "Mod+Ctrl+End".move-column-to-last = [ ];

              "Mod+Shift+H".focus-monitor-left = [ ];
              "Mod+Shift+J".focus-monitor-down = [ ];
              "Mod+Shift+K".focus-monitor-up = [ ];
              "Mod+Shift+L".focus-monitor-right = [ ];
              "Mod+Shift+Ctrl+H".move-column-to-monitor-left = [ ];
              "Mod+Shift+Ctrl+J".move-column-to-monitor-down = [ ];
              "Mod+Shift+Ctrl+K".move-column-to-monitor-up = [ ];
              "Mod+Shift+Ctrl+L".move-column-to-monitor-right = [ ];

              "Mod+U".focus-workspace-down = [ ];
              "Mod+I".focus-workspace-up = [ ];
              "Mod+Ctrl+U".move-column-to-workspace-down = [ ];
              "Mod+Ctrl+I".move-column-to-workspace-up = [ ];
              "Mod+Shift+U".move-workspace-down = [ ];
              "Mod+Shift+I".move-workspace-up = [ ];
              "Mod+O".toggle-overview = [ ];

              "Mod+1".focus-workspace = [ 1 ];
              "Mod+2".focus-workspace = [ 2 ];
              "Mod+3".focus-workspace = [ 3 ];
              "Mod+4".focus-workspace = [ 4 ];
              "Mod+5".focus-workspace = [ 5 ];
              "Mod+6".focus-workspace = [ 6 ];
              "Mod+7".focus-workspace = [ 7 ];
              "Mod+8".focus-workspace = [ 8 ];
              "Mod+9".focus-workspace = [ 9 ];
              "Mod+Ctrl+1".move-column-to-workspace = [ 1 ];
              "Mod+Ctrl+2".move-column-to-workspace = [ 2 ];
              "Mod+Ctrl+3".move-column-to-workspace = [ 3 ];
              "Mod+Ctrl+4".move-column-to-workspace = [ 4 ];
              "Mod+Ctrl+5".move-column-to-workspace = [ 5 ];
              "Mod+Ctrl+6".move-column-to-workspace = [ 6 ];
              "Mod+Ctrl+7".move-column-to-workspace = [ 7 ];
              "Mod+Ctrl+8".move-column-to-workspace = [ 8 ];
              "Mod+Ctrl+9".move-column-to-workspace = [ 9 ];

              "Mod+BracketLeft".consume-or-expel-window-left = [ ];
              "Mod+BracketRight".consume-or-expel-window-right = [ ];
              "Mod+Comma".consume-window-into-column = [ ];
              "Mod+Period".expel-window-from-column = [ ];

              "Mod+R".switch-preset-column-width = [ ];
              "Mod+Shift+R".switch-preset-window-height = [ ];
              "Mod+Ctrl+R".reset-window-height = [ ];
              "Mod+F".maximize-column = [ ];
              "Mod+Shift+F".fullscreen-window = [ ];
              "Mod+Ctrl+Shift+F".toggle-windowed-fullscreen = [ ];
              "Mod+Ctrl+F".expand-column-to-available-width = [ ];
              "Mod+C".center-column = [ ];
              "Mod+Shift+C".center-visible-columns = [ ];

              "Mod+Minus".set-column-width = [ "-10%" ];
              "Mod+Equal".set-column-width = [ "+10%" ];
              "Mod+Shift+Minus".set-window-height = [ "-10%" ];
              "Mod+Shift+Equal".set-window-height = [ "+10%" ];

              "Mod+V".toggle-window-floating = [ ];
              "Mod+Shift+V".switch-focus-between-floating-and-tiling = [ ];
              "Mod+W".toggle-column-tabbed-display = [ ];
            };
          };

          extraConfig = ''
            output "eDP-1" {
              position x=0 y=1440
            }
            output "DP-1" {
              position x=0 y=0
            }
          '';
        };
      }
    ]
  );
}
