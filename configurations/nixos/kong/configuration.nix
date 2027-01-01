{ pkgs, ... }:
let
  name = "Terje Larsen";
  username = "terje";

  # WirePlumber remembered the Jabra's renamed IEC958 sink in its state file;
  # point those entries at the analog sink before WirePlumber starts.
  jabraStateFix = pkgs.writeShellScript "wireplumber-jabra-state-fix" ''
    state="$HOME/.local/state/wireplumber/default-nodes"
    if [ -f "$state" ]; then
      ${pkgs.gnused}/bin/sed -i 's/\.iec958-stereo$/.analog-stereo/' "$state"
    fi
  '';
in
{
  system.stateVersion = "19.09";
  networking.hostName = "kong";

  profiles = {
    console.enable = true;
    iphone.enable = true;
    yubikey.enable = true;

    user.terje = {
      graphical = {
        enable = true;
        desktop = true;
      };
      laptop.enable = true;
    };
  };

  boot = {
    initrd = {
      supportedFilesystems = [ "ext4" ];
      checkJournalingFS = true;
    };

    loader = {
      systemd-boot = {
        # Use the systemd-boot EFI boot loader.
        enable = true;
        # Prevent small EFI partition filling up.
        configurationLimit = 3;
      };
      efi.canTouchEfiVariables = true;
    };

    kernelModules = [ "fuse" ];
    kernelPackages = pkgs.linuxPackages_latest;

    kernelParams = [
      "nowatchdog"
      "nmi_watchdog=0"
    ];
  };

  hardware.nvidia.nvidiaSettings = false;

  services = {
    # Update support for firmware.
    fwupd.enable = true;

    # Fingerprint reader
    fprintd.enable = false;

    # Printing
    printing = {
      enable = true;
      drivers = [
        pkgs.gutenprint
      ];
    };

    # Enable network name resolution.
    resolved = {
      enable = true;
      settings.Resolve.DNS = "1.1.1.1";
    };

    # The Jabra's IEC958 profile does not drive its hardware volume and leaves
    # playback at -48 dB after hotplug; prefer the analog profile, and keep
    # the headset the default sink/source when it is connected so desktop
    # volume controls (DMS) target it instead of the built-in audio.
    pipewire.wireplumber.extraConfig."50-jabra-evolve2-40" = {
      "device.profile.priority.rules" = [
        {
          matches = [
            { "device.name" = "~alsa_card.usb-GN_Audio_A_S_Jabra_Evolve2_40.*"; }
          ];
          actions = {
            "update-props" = {
              priorities = [
                "output:analog-stereo+input:mono-fallback"
                "output:analog-stereo"
              ];
            };
          };
        }
      ];

      "monitor.alsa.rules" = [
        {
          matches = [
            { "device.name" = "~alsa_card.usb-GN_Audio_A_S_Jabra_Evolve2_40.*"; }
          ];
          actions = {
            "update-props" = {
              "device.profile" = "output:analog-stereo+input:mono-fallback";
            };
          };
        }
        {
          matches = [
            { "node.name" = "~alsa_output.usb-GN_Audio_A_S_Jabra_Evolve2_40.*"; }
          ];
          actions = {
            "update-props" = {
              "priority.session" = 10000;
            };
          };
        }
        {
          matches = [
            { "node.name" = "~alsa_input.usb-GN_Audio_A_S_Jabra_Evolve2_40.*"; }
          ];
          actions = {
            "update-props" = {
              "priority.session" = 10000;
            };
          };
        }
      ];

      # Zoom pins its stream target at creation and does not follow the
      # default sink on reconnect; target the headset explicitly instead
      # of restoring the last (possibly built-in) target.
      "stream.rules" = [
        {
          matches = [
            {
              "application.name" = "ZOOM VoiceEngine";
              "media.class" = "Stream/Output/Audio";
            }
          ];
          actions = {
            "update-props" = {
              "state.restore-target" = false;
              "target.object" = "alsa_output.usb-GN_Audio_A_S_Jabra_Evolve2_40_A000BBA3CD2D0E-00.analog-stereo";
            };
          };
        }
        {
          matches = [
            {
              "application.name" = "ZOOM VoiceEngine";
              "media.class" = "Stream/Input/Audio";
            }
          ];
          actions = {
            "update-props" = {
              "state.restore-target" = false;
              "target.object" = "alsa_input.usb-GN_Audio_A_S_Jabra_Evolve2_40_A000BBA3CD2D0E-00.mono-fallback";
            };
          };
        }
      ];
    };
  };

  systemd.user.services.wireplumber.serviceConfig.ExecStartPre = "${jabraStateFix}";

  # System user.
  users.users.${username} = {
    description = name;
    isNormalUser = true;
    group = "users";
    extraGroups = [
      "networkmanager"
      "wheel"
    ];
    createHome = true;
    home = "/home/${username}";
  };

  # Managed home.
  home-manager.users.${username} = {
    home.stateVersion = "26.11";

    profiles.user.terje = {
      desktop = {
        enable = true;
        enableCommunicationPackages = true;
        enableMediaPackages = true;
      };
      keyboards.enable = true;
    };
  };

  # Hi-DPI
  console.earlySetup = true;
  environment.sessionVariables.GDK_SCALE = "1";
}
