{
  config,
  hostname,
  inputs,
  pkgs,
  lib,
  ...
}: let
  # q-zandronum = pkgs.callPackage (import ./modules/q-zandronum) {};
  c = import ../lib/dracula.nix {inherit lib;};

  fileManager = pkgs.nautilus;

  isWorkMachine = hostname == "nary";
  isPersonalMachine = !isWorkMachine;

  inherit (pkgs.stdenv.hostPlatform) system;

  compass = lib.getExe config.programs.compass.package;

  wallpaper =
    if isPersonalMachine
    then ./wallpaper/pexels-andy-vu-3484061.jpg
    else ./wallpaper/pexels-eberhard-grossgasteiger-1062249.jpg;
in {
  imports =
    [
      inputs.compass.homeManagerModules.default
      ./modules/kanshi.nix
      ./modules/bambu-studio.nix
    ]
    ++ lib.lists.optionals isWorkMachine [./nary.nix];

  bambuStudio.enable = isPersonalMachine;

  home.pointerCursor = {
    enable = true;
    gtk.enable = true;
    # x11.enable = true;
    package = pkgs.quintom-cursor-theme;
    name = "Quintom_Ink";
    size = 32;
  };

  dconf.settings = {
    "org/virt-manager/virt-manager/connections" = {
      autoconnect = ["qemu:///system"];
      uris = ["qemu:///system"];
    };
  };

  gtk = {
    enable = true;
    theme = {
      package = pkgs.dracula-theme;
      name = "Dracula";
    };
    gtk4.theme = config.gtk.theme;
    iconTheme = {
      package = pkgs.dracula-theme;
      name = "Dracula";
    };
    font = {
      name = "Sans";
      size = 11;
    };
  };

  home.file."Pictures/wallpaper" = {
    source = ./wallpaper;
    recursive = true;
  };

  # set cursor size and dpi
  xresources.properties = {
    "Xcursor.size" = 32;
    "Xft.dpi" = 96;
  };

  home.packages = with pkgs;
    [
      inputs.zen-browser.packages."${system}".default

      # Provides org.gnome.keyring.SystemPrompter
      gcr_4

      # development
      inputs.claude-desktop.packages.x86_64-linux.default
      kitty
      kitty-img
      kitty-themes

      # Wayland, GUI stuff
      bemenu
      chayang
      dragon-drop
      drm_info
      fuzzel
      grim
      gst_all_1.gst-plugins-bad
      hyprpicker
      imv
      libappindicator-gtk3
      libnotify
      lswt
      networkmanagerapplet
      nwg-displays
      playerctl
      slurp
      swappy
      swaybg
      swayidle
      swaylock
      swaynag-battery
      udiskie
      wbg
      wdisplays
      wev
      wf-recorder
      wl-clipboard
      wl-gammarelay-rs
      wlogout
      wlsunset
      wob
      wofi
      wofi-emoji
      wshowkeys
      wtype

      # productivity
      evince
      gimp3
      glow # markdown previewer in terminal
      gnome-disk-utility
      nautilus
      sushi
      meld
      switcheroo

      obsidian
      onlyoffice-desktopeditors
      opensnitch-ui
      discord
      slack
      zoom-us
    ]
    ++ (lib.lists.optionals isPersonalMachine [
      chromium

      lact

      chocolate-doom
      doomseeker
      doomretro
      gzdoom
      ironwail # quake source port
      zandronum

      umu-launcher
      lgogdownloader

      openscad-unstable
    ]);

  services.home-manager.autoUpgrade = {
    enable = true;
    useFlake = true;
    flakeDir = "/home/adam/nixos-config";
    frequency = "Mon,Wed,Fri 16:00";
    preSwitchCommands = [];
  };

  services.cliphist = {
    enable = true;
    extraOptions = [
      "-max-items"
      "5000"
    ];
  };

  services.darkman = {
    enable = true;
    settings = {
      lat = 45.6;
      lng = -122.7;
      # usegeoclue = true;
    };
  };

  services.network-manager-applet.enable = true;

  services.nextcloud-client = {
    enable = hostname == "echo";
    startInBackground = true;
  };

  services.polkit-gnome.enable = true;

  services.swayidle = {
    enable = true;
    timeouts = [
      {
        timeout = 900;
        command = "${lib.getExe pkgs.chayang} -d 10 && ${pkgs.sway}/bin/swaymsg output * power off";
        resumeCommand = "${pkgs.sway}/bin/swaymsg output * power on";
      }
      {
        timeout = 915;
        command = "${pkgs.systemd}/bin/systemctl suspend";
      }
    ];
    events = {
      before-sleep = "${lib.getExe pkgs.swaylock} -f";
    };
  };

  # Requires services.udisks2 in system config.
  services.udiskie = {
    enable = true;
    settings = {
      program_options.file_manager = fileManager;
      notifications.timeout = 3;
    };
  };

  programs.compass = {
    enable = true;
    package = inputs.compass.packages.${system}.default;
  };

  # The module's own unit is named compass.service, but xdg-desktop-portal
  # (>= 1.20) identifies unsandboxed apps by their systemd unit name
  # (app-[<launcher>-]<AppID>[@<RANDOM>].service, with a matching
  # <AppID>.desktop) and refuses GlobalShortcuts calls without an app id
  # ("An app id is required"). compass doesn't call
  # org.freedesktop.host.portal.Registry.Register itself, so run the same unit
  # under a name the portal can parse.
  systemd.user.services."app-org.tunaos.compass" = let
    target = config.wayland.systemd.target;
  in {
    Unit = {
      Description = "Compass launcher";
      Documentation = ["https://github.com/tuna-os/compass"];
      After = [target];
      Requires = ["dbus.socket"];
      PartOf = [target];
    };
    Service = {
      Type = "simple";
      ExecStart = "${compass} start --hidden";
      Restart = "on-failure";
      RestartSec = 5;
    };
    Install.WantedBy = [target];
  };

  programs.swaylock = {
    enable = true;
    settings = let
      transparent = "00000000";
    in {
      bs-hl-color = "${c.u.cyan}BB";
      caps-lock-bs-hl-color = "${c.u.brightYellow}BB";
      caps-lock-key-hl-color = "${c.u.brightYellow}BB";
      color = c.u.blue;
      font = "Inter";
      ignore-empty-password = true;
      image = "${wallpaper}";
      indicator-caps-lock = true;
      indicator-radius = "200";
      indicator-thickness = "28";

      inside-caps-lock-color = "${c.u.background}BB";
      inside-clear-color = "${c.u.background}BB";
      inside-color = "${c.u.background}BB";
      inside-ver-color = "${c.u.background}DD";
      inside-wrong-color = "${c.u.background}DD";

      key-hl-color = c.u.green;

      line-caps-lock-color = transparent;
      line-clear-color = transparent;
      line-color = transparent;
      line-ver-color = transparent;
      line-wrong-color = transparent;

      ring-caps-lock-color = "${c.u.brightYellow}BB";
      ring-clear-color = "${c.u.cyan}BB";
      ring-color = "${c.u.purple}BB";
      ring-ver-color = "${c.u.purple}BB";
      ring-wrong-color = "${c.u.red}BB";

      separator-color = transparent;
      show-failed-attempts = true;
      show-keyboard-layout = false;

      text-caps-lock-color = c.u.white;
      text-clear-color = c.u.white;
      text-color = c.u.white;
      text-ver-color = c.u.white;
      text-wrong-color = c.u.white;
    };
  };

  services.wayle = {
    enable = true;
    package = inputs.wayle.packages.${system}.default;
  };

  services.wlsunset = {
    enable = true;
    temperature = {
      day = 4000;
      night = 2800;
    };
    latitude = "45.6";
    longitude = "-122.7";
  };

  programs.kitty = {
    enable = true;
    themeFile = "Dracula";
    font = {
      package = pkgs.nerd-fonts.fira-code;
      name = "FiraCode/FiraCode Nerd Font Mono";
      size = 11;
    };
    settings = {
      enable_audio_bell = false;
      scrollback_lines = 30000;
      sync_to_monitor = false;
      visual_bell_duration = "0.2";
      window_padding_width = 4;
    };
  };

  programs.mpv = {
    enable = true;
  };

  xdg.configFile."swappy/config" = {
    text = ''
      [Default]
      save_dir=$HOME/Sync/Screenshots
      save_filename_format=%Y-%m-%d_%H-%M-%S.png
      show_panel=true
      line_size=3
      text_size=20
      text_font=sans-serif
      paint_mode=brush
      early_exit=false
      fill_shape=false
      auto_save=false
      custom_color=rgba(192,125,17,1)
      transparent=false
      transparency=50
    '';
  };

  xdg.configFile."wlogout/layout" = {
    text = ''
      {
        "label" : "lock",
        "action" : "swaylock",
        "text" : "Lock"
      } {
        "label" : "hibernate",
        "action" : "systemctl hibernate",
        "text" : "Hibernate"
      } {
        "label" : "logout",
        "action" : "swaymsg exit",
        "text" : "Log out"
      } {
        "label" : "shutdown",
        "action" : "systemctl poweroff",
        "text" : "Shutdown"
      } {
        "label" : "suspend",
        "action" : "systemctl suspend",
        "text" : "Suspend"
      } {
        "label" : "reboot",
        "action" : "systemctl reboot",
        "text" : "Reboot"
      }
    '';
  };

  # All this to pass a parameter to Signal.
  # https://discourse.nixos.org/t/how-to-add-flags-to-an-existing-program-desktop/79114
  xdg.dataFile."applications/signal.desktop" = {
    enable = true;
    text = ''
      [Desktop Entry]
      Categories=Network;InstantMessaging;Chat
      Comment=Private messaging from your desktop
      Exec=signal-desktop --password-store=gnome-libsecret %U
      Icon=signal-desktop
      MimeType=x-scheme-handler/sgnl;x-scheme-handler/signalcaptcha
      Name=Signal
      StartupWMClass=signal
      Terminal=false
      Type=Application
    '';
  };

  wayland.windowManager.sway = let
    # Mod1: Alt
    # Mod4: Super
    modifier = "Mod4";
  in {
    enable = true;
    package = null;
    systemd.enable = true;
    config = {
      bars = [];

      bindswitches = {
        "lid:on" = {
          reload = true;
          locked = true;
          action = "output eDP-1 disable";
        };
        "lid:off" = {
          reload = true;
          locked = true;
          action = "output eDP-1 enable";
        };
      };

      colors = {
        #
        # man 5 sway
        #
        # client.<class> <border> <background> <text> [<indicator> [<child_border>]]
        #
        # border: The border around the title bar.
        # background: The background of the title bar.
        # text: The text color of the title bar.
        # indicator: The color used to indicate where a new view will open. In a
        #   tiled container, this would paint the right border of the current
        #   view if a new view would be opened to the right.
        # child_border: The border around the view itself.
        #
        background = c.black;
        focused = {
          border = c.cyan;
          background = c.black;
          text = c.white;
          indicator = c.brightCyan;
          childBorder = c.cyan;
        };
        focusedInactive = {
          border = c.blue;
          background = c.black;
          text = c.dimWhite;
          indicator = c.blue;
          childBorder = c.blue;
        };
        unfocused = {
          border = c.blue;
          background = c.black;
          text = c.dimWhite;
          indicator = c.blue;
          childBorder = c.black;
        };
        urgent = {
          border = c.red;
          background = c.black;
          text = c.white;
          indicator = c.red;
          childBorder = c.red;
        };
      };

      defaultWorkspace = "1";

      floating = {
        border = 3;
        titlebar = true;
        criteria = [
          {
            app_id =
              "(?i)(?:"
              + (
                builtins.concatStringsSep "|"
                [
                  "annotate_toolbar" # Zoom pen icon
                  "com\.wayle\.settings"
                  "floating"
                  "pavucontrol"
                  "nm-connection-editor"
                  "gsimplecal"
                  "galculator"
                ]
              )
              + ")";
          }
          {
            app_id = "zen";
            title = "^Extension: ";
          }
          {
            class = "(?i)(?:1Password|zoom)";
          }
        ];
      };

      focus = {
        mouseWarping = true;
        newWindow = "smart";
        wrapping = "yes";
      };

      fonts = {
        names = ["FiraCode/FiraCode Nerd Font Mono" "FontAwesome6Free"];
        size = 11.0;
      };

      gaps = {
        inner = 6;
        outer = 0;
        smartBorders = "on";
        smartGaps = true;
      };

      input = {
        "type:keyboard" = {
          xkb_layout = "us";
          xkb_variant = "colemak";
          xkb_options = "altwin:swap_lalt_lwin";
          repeat_delay = "200";
          repeat_rate = "50";
        };
        "type:pointer" = {
          natural_scroll = "enabled";
        };

        "type:touchpad" = {
          tap = "disabled";
          tap_button_map = "lrm";
          drag = "enabled";
          drag_lock = "disabled";
          dwt = "enabled";
          natural_scroll = "enabled";
          middle_emulation = "enabled";
          scroll_method = "two_finger";
        };
      };

      # KEYS
      inherit modifier;
      left = "j";
      right = "l";
      up = "h";
      down = "k";

      keybindings = let
        wayle = lib.getExe' pkgs.wayle "wayle";
        brightnessctl = lib.getExe' pkgs.brightnessctl "brightnessctl";
      in
        lib.mkOptionDefault {
          "${modifier}+Shift+e" = "exec ${lib.getExe pkgs.wlogout} --protocol layer-shell";
          "${modifier}+s" = "exec ~/bin/grim-swappy.sh";
          "${modifier}+Shift+s" = "exec ~/bin/wf-record-area.sh";
          "${modifier}+Shift+f" = "exec ${lib.getExe fileManager}";
          "${modifier}+y" = "exec ${compass} cmd launch commands:clipboard-history";
          "${modifier}+m" = "exec ${compass} cmd launch commands:search-emojis";
          "${modifier}+d" = "focus mode_toggle";

          # "space" must be all lowercase here to prevent home-manager from
          # creating its default binding for mod+space (which would conflict).
          "${modifier}+space" = "exec ${compass} toggle";

          "--locked XF86AudioRaiseVolume" = "exec ${wayle} audio output-volume +5";
          "--locked XF86AudioLowerVolume" = "exec ${wayle} audio output-volume -5";
          "--locked XF86AudioMute" = "exec ${wayle} audio output-mute";
          "--locked XF86MonBrightnessUp" = "exec ${brightnessctl} set +5%";
          "--locked XF86MonBrightnessDown" = "exec ${brightnessctl} set -5%";
        };

      menu = null;

      output = {
        "*".bg = "${wallpaper} fill";
      };

      startup =
        [
          {
            # Always run this when Sway starts, so that GUI services like
            # portals and polkit agent don't break!
            command = "systemctl --user import-environment DISPLAY WAYLAND_DISPLAY SWAYSOCK";
            always = true;
          }
        ]
        ++ [{command = lib.getExe pkgs.opensnitch-ui;}]
        ++ (
          lib.optionals isWorkMachine [
            {command = "1password --silent";}
            {command = lib.getExe inputs.drata.packages.${system}.drata-agent;}
          ]
        );

      terminal = lib.getExe pkgs.kitty;

      window = {
        commands = [];
        border = 2;
        hideEdgeBorders = "smart";
        titlebar = false;
      };
    };
    extraConfig = ''
      popup_during_fullscreen smart
      titlebar_padding 12 8
      title_align center

      # XF86Display key on 'tiv' is Alt_L+; (well, Super_L+p before Colemak and swap_lalt_lwin)
      bindsym --no-repeat Mod1+semicolon exec wdisplays
      bindsym --no-repeat --locked Shift+Mod1+semicolon output * enable; output * dpms on
    '';

    swaynag = {
      enable = true;
      settings = {
        "<config>" = {
          edge = "bottom";
          font = "SauceCodePro/SauceCodePro Nerd Font 12";
        };

        green = {
          edge = "top";
          background = "00AA00";
          text = "FFFFFF";
          button-background = "00CC00";
          message-padding = 10;
        };
      };
    };
  };
}
