{
  pkgs,
  lib,
  inputs,
  ...
}:

let
  # Luciole: Noctalia's file manager and file picker
  luciole = inputs.luciole.packages.${pkgs.stdenv.hostPlatform.system}.default;

  portalChoice = {
    default = [
      "gnome"
      "gtk"
    ];
    "org.freedesktop.impl.portal.Access" = "gtk";
    "org.freedesktop.impl.portal.Notification" = "gtk";
    "org.freedesktop.impl.portal.Secret" = "gnome-keyring";
    "org.freedesktop.impl.portal.FileChooser" = lib.mkForce [
      "luciole"
      "gtk"
    ];
  };

  # My light theme: white, beige, silver, grey, black
  c = {
    bg = "#f7f4ed"; # warm white
    white = "#ffffff";
    beige = "#ebe5d8";
    sand = "#d6cbb5";
    silver = "#c0c0c0";
    grey = "#666666";
    dark = "#333333";
    black = "#1c1c1c";
  };

  ansi = {
    inherit (c) black;
    red = "#4a4a4a";
    green = "#555555";
    yellow = "#6b6251";
    blue = "#3d3d3d";
    magenta = "#5c5c5c";
    cyan = "#505050";
    white = "#77736a";
  };

  lightMode = {
    primary = c.dark;
    on_primary = c.white;
    secondary = "#6b6251";
    on_secondary = c.white;
    tertiary = c.grey;
    on_tertiary = c.white;
    error = "#000000";
    on_error = c.white;
    surface = c.bg;
    on_surface = c.black;
    surface_container = c.beige;
    on_surface_variant = c.dark;
    outline_variant = c.silver;
    shadow = c.silver;
    hover = c.sand;
    on_hover = c.black;
    terminal = {
      normal = ansi;
      bright = ansi;
      foreground = c.black;
      background = c.bg;
      cursor = c.black;
      cursor_text = c.white;
      selection_fg = c.black;
      selection_bg = c.sand;
    };
  };

  # My helix contour wallpaper, rendered from SVG at my monitor's size
  wallpaper = pkgs.runCommand "helix-wallpaper" { nativeBuildInputs = [ pkgs.librsvg ]; } ''
    mkdir -p $out
    rsvg-convert --width=1280 --height=1024 --output=$out/wallpaper.png ${./wallpaper.svg}
  '';

  gtkColors = ''
    @define-color window_bg_color ${c.bg};
    @define-color window_fg_color ${c.black};
    @define-color view_bg_color ${c.white};
    @define-color view_fg_color ${c.black};
    @define-color headerbar_bg_color ${c.beige};
    @define-color headerbar_fg_color ${c.black};
    @define-color sidebar_bg_color ${c.beige};
    @define-color card_bg_color ${c.white};
    @define-color popover_bg_color ${c.white};
    @define-color accent_bg_color ${c.dark};
    @define-color accent_fg_color ${c.white};
    @define-color accent_color ${c.dark};
  '';
  # Extra color names for the new tools, taken from my colors above
  k = {
    base00 = c.bg;
    base01 = c.beige;
    base02 = c.silver;
    base03 = "#8a8375";
    base04 = c.grey;
    base05 = c.black;
    base07 = c.white;
    base08 = "#000000";
    base09 = "#554d3f";
    base0A = ansi.yellow;
    base0B = ansi.green;
    base0C = ansi.cyan;
    base0D = c.dark;
    base0E = ansi.magenta;
    base10 = c.beige;
    base11 = c.white;
    inherit (ansi)
      red
      green
      yellow
      blue
      magenta
      cyan
      ;
    brown = c.sand;
    bright-red = "#000000";
    bright-green = ansi.green;
    bright-yellow = c.dark;
    bright-blue = c.dark;
    bright-magenta = ansi.red;
    bright-cyan = ansi.cyan;
  };

  shaonishosSystem = { pkgs, lib, ... }: {
    boot.kernelPackages = lib.mkDefault pkgs.linuxPackages_latest;

    documentation.enable = true;
    documentation.man.enable = true;
    documentation.dev.enable = true; # manuals for programming libraries
    services.blueman.enable = true; # graphical Bluetooth manager

    # Monitor brightness over DDC (loads i2c-dev, sets udev rules and the i2c group)
    hardware.i2c.enable = true;
    environment.systemPackages = [
      pkgs.ddcutil
      pkgs.dix
      pkgs.xwayland-satellite # lets X11 apps run on Niri
    ];

    # USB drives (mounted under /run/media/shaonishos)
    services.udisks2.enable = true;
    services.fstrim.enable = true;
    boot.consoleLogLevel = 3; # hides the harmless SGX line at boot
    boot.initrd.kernelModules = [ "i915" ]; # loads Intel graphics early
    programs.localsend.enable = true; # file transfer, opens its firewall port
    programs.kdeconnect.enable = true; # phone link, opens its firewall ports
    hardware.graphics.extraPackages = [ pkgs.intel-media-driver ]; # video acceleration
    programs.gpu-screen-recorder = {
      enable = true;
      ui.enable = true;
    };
    boot.supportedFilesystems.ntfs = true; # Windows-formatted drives

    programs.nano.enable = lib.mkForce false;
    programs.seahorse.enable = true;

    services = {
      graphical-desktop.enable = true;
      speechd.enable = lib.mkForce false;
      dbus.implementation = "broker";
      gnome.gnome-keyring.enable = true;
    };

    hardware.bluetooth = {
      powerOnBoot = true;
      settings = {
        General = {
          Experimental = true; # battery level
          FastConnectable = true;
        };
        Policy.AutoEnable = true;
      };
    };

    # Icon glyphs (Iosevka has none)
    fonts.packages = [ pkgs.nerd-fonts.symbols-only ];
  };

  shaonishosHome =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    let
      system = pkgs.stdenv.hostPlatform.system;
      ic = h: builtins.fromJSON ''"\u${h}"''; # Nerd Font glyph by code
      key = on: run: desc: { inherit on run desc; };
      dir = name: text: fg: { inherit name text fg; };
      cond = i: text: fg: {
        "if" = i;
        inherit text fg;
      };

      yaziToggle = pkgs.writeShellScriptBin "yazi-toggle" ''
        id=$(niri msg --json windows | ${lib.getExe pkgs.jq} -r 'map(select(.app_id=="yazi-explorer"))[0].id // empty')
        if [ -n "$id" ]; then
          niri msg action close-window --id "$id"
        else
          exec kitty --class=yazi-explorer -e yazi "$HOME"
        fi
      '';

      mpvi = pkgs.writeShellScriptBin "mpvi" ''
        MPV_HOME="$HOME/.config/mpvi" exec ${lib.getExe pkgs.mpv} "$@"
      '';
      ddcutilNoctalia = pkgs.writeShellScriptBin "ddcutil" ''
        code=12
        args=()
        prev=""
        while [ "$#" -gt 0 ]; do
          case "$1" in
            --enable-dynamic-sleep) shift; continue ;;
            --sleep-multiplier) shift 2; continue ;;
          esac
          a="$1"
          if { [ "$prev" = getvcp ] || [ "$prev" = setvcp ]; } && [ "$a" = 10 ]; then
            a="$code"
          fi
          args+=("$a")
          prev="$1"
          shift
        done
        exec ${pkgs.ddcutil}/bin/ddcutil "''${args[@]}"
      '';
      floatRule = id: w: h: {
        window-rule = {
          match._props.app-id = "^${id}$";
          open-floating = true;
          opacity = 1.0;
          default-column-width.fixed = w;
          default-window-height.fixed = h;
        };
      };
    in
    {
      home.packages =
        (with pkgs; [
          trash-cli
          ente-auth
          ddcutilNoctalia
          chafa
          croc
          gdmap
          cbonsai
          pipes-rs
          drift
          pond
          neo
          (gnuplot.override { withQt = true; })
          libnotify
          just
          sd
          nix-output-monitor
          nixfmt-rs
          nurl
          lutgen-studio
          wpgtk
        ])
        ++ [
          inputs.pixprint.packages.${system}.default
          inputs.rsakura.packages.${system}.default
          inputs.nixtopsy.packages.${system}.nixtopsy
          mpvi
        ];

      # Auto-mount USB drives when plugged in
      services.udiskie = {
        enable = true;
        automount = true;
        notify = true;
        tray = "never";
      };

      programs.zsh.initContent = ''
        nrun() { local p="$1"; shift; nix run "nixpkgs#$p" -- "$@"; }
        nshell() { local p="$1"; shift; nix shell "nixpkgs#$p" "$@"; }
      '';

      # ----- Niri: Yazi toggle, brightness keys, floating TUI windows -----
      wayland.windowManager.niri.settings = {
        binds = {
          "Mod+Y".spawn = "${lib.getExe yaziToggle}";
          "XF86MonBrightnessUp".spawn-sh = "noctalia msg brightness-up";
          "XF86MonBrightnessDown".spawn-sh = "noctalia msg brightness-down";
          "Mod+Alt+Up".spawn-sh = "noctalia msg brightness-up";
          "Mod+Alt+Down".spawn-sh = "noctalia msg brightness-down";
        };
        _children = lib.mkAfter [
          (floatRule "yazi-explorer" 1700 1100)
          (floatRule "wiremix" 1000 600)
          (floatRule "bluetuith" 1200 600)
        ];
      };

      xdg.desktopEntries = {
        wiremix-tui = {
          name = "Wiremix";
          exec = "kitty --class=wiremix -e wiremix";
          terminal = false;
        };
        bluetuith-tui = {
          name = "Bluetuith";
          exec = "kitty --class=bluetuith -e bluetuith";
          terminal = false;
        };
        uuctl = {
          name = "uuctl";
          noDisplay = true;
        };
        yazi = {
          name = "Yazi";
          exec = "yazi %f";
          terminal = true;
          noDisplay = true;
        };
        umpv = {
          name = "umpv";
          exec = "umpv %U";
          noDisplay = true;
        };
        mpvi = {
          name = "MPV Image Viewer";
          exec = "mpvi %U";
          icon = "mpv";
          noDisplay = true;
          mimeType = [
            "image/png"
            "image/jpeg"
            "image/jpg"
            "image/webp"
            "image/gif"
          ];
        };
      };

      xdg.mimeApps.defaultApplications =
        lib.genAttrs [
          "audio/aac"
          "audio/mpeg"
          "audio/ogg"
          "audio/opus"
          "audio/wav"
          "audio/webm"
          "audio/x-matroska"
          "video/mp2t"
          "video/mp4"
          "video/mpeg"
          "video/ogg"
          "video/webm"
          "video/x-flv"
          "video/x-matroska"
          "video/x-msvideo"
        ] (_: "mpv.desktop")
        // lib.genAttrs [
          "image/bmp"
          "image/gif"
          "image/jpeg"
          "image/jpg"
          "image/png"
          "image/tiff"
          "image/vnd.microsoft.icon"
          "image/webp"
        ] (_: "mpvi.desktop");

      # ----- Starship -----
      programs.starship = {
        enable = true;
        enableZshIntegration = true;
        settings = {
          add_newline = false;
          format = "$directory$git_branch$character";
          right_format = "$nix_shell";
          nix_shell.format = "[ nix-shell](${k.cyan})";
          git_status.format = "[($all_status$ahead_behind)](bold ${c.dark})";
          character = {
            success_symbol = " [❯](${k.bright-green}) ";
            error_symbol = " [❯](bold ${k.bright-red}) ";
            vimcmd_symbol = " [󰏤](${k.bright-blue}) ";
            vimcmd_visual_symbol = " [󰈈](${k.yellow}) ";
          };
          directory = {
            style = "bold ${c.black}";
            format = "[$path]($style)";
            truncation_length = 3;
            truncation_symbol = "…/";
            home_symbol = "󰜥";
            substitutions."NixOS" = "${ic "f313"} ";
          };
          git_branch = {
            symbol = ic "e0a0";
            format = "[ $symbol $branch](bold ${c.dark})";
          };
        };
      };

      # ----- Eza -----
      programs.eza = {
        enable = true;
        enableZshIntegration = false; # keeps your own ls alias
        package = pkgs.eza.overrideAttrs (o: {
          doCheck = false;
          patches = (o.patches or [ ]) ++ [
            (pkgs.fetchpatch {
              name = "eza-custom-icons";
              url = "https://gist.githubusercontent.com/preprocessor/e118a8826eab364a16bb8727c03556a9/raw/e072dd188f464f86eb12610f3619fe273fce4bc2/eza-custom-icons.patch";
              hash = "sha256-UxzwkDL+V6vMJr0UnFTJbGBhocDVX30hInVyP+xZbA4=";
            })
          ];
        });
        theme = with k; {
          colourful = true;
          filekinds = {
            normal.foreground = base05;
            directory.foreground = base0A;
            symlink.foreground = base0D;
            pipe.foreground = base04;
            block_device.foreground = base08;
            char_device.foreground = base08;
            socket.foreground = base04;
            special.foreground = base0E;
            executable.foreground = bright-red;
            mount_point.foreground = base0C;
          };
          file_type = {
            image.foreground = base0A;
            video.foreground = base08;
            music.foreground = base0B;
            lossless.foreground = base0C;
            crypto.foreground = base03;
            document.foreground = base05;
            compressed.foreground = base0E;
            temp.foreground = base08;
            compiled.foreground = base0D;
            source.foreground = base0D;
          };
          perms = {
            user_read = {
              foreground = base08;
              is_bold = true;
            };
            user_write = {
              foreground = base0A;
              is_bold = true;
            };
            user_execute_file = {
              foreground = base0B;
              is_bold = true;
            };
            user_execute_other = {
              foreground = base0B;
              is_bold = true;
            };
            group_read.foreground = base08;
            group_write.foreground = base0A;
            group_execute.foreground = base0B;
            other_read.foreground = base08;
            other_write.foreground = base0A;
            other_execute.foreground = base0B;
            special_user_file.foreground = base0E;
            special_other.foreground = base03;
            attribute.foreground = base04;
          };
          size = {
            major.foreground = base05;
            minor.foreground = base0C;
            number_byte.foreground = base04;
            number_kilo.foreground = base05;
            number_mega.foreground = base0D;
            number_giga.foreground = base0E;
            number_huge.foreground = base0E;
            unit_byte.foreground = base05;
            unit_kilo.foreground = base0C;
            unit_mega.foreground = base0E;
            unit_giga.foreground = base0E;
            unit_huge.foreground = base0C;
          };
          users = {
            user_you.foreground = base05;
            user_root.foreground = base08;
            user_other.foreground = base08;
            group_yours.foreground = base05;
            group_other.foreground = base04;
            group_root.foreground = base08;
          };
          links = {
            normal.foreground = base0D;
            multi_link_file.foreground = base0D;
          };
          git = {
            new.foreground = base0B;
            modified.foreground = base0A;
            deleted.foreground = base08;
            renamed.foreground = base0C;
            typechange.foreground = base0E;
            ignored.foreground = base03;
            conflicted.foreground = base09;
          };
          git_repo = {
            branch_main.foreground = base05;
            branch_other.foreground = base0E;
            git_clean.foreground = base0B;
            git_dirty.foreground = base08;
          };
          security_context = {
            colon.foreground = base02;
            user.foreground = base03;
            role.foreground = base0E;
            typ.foreground = base02;
            range.foreground = base0E;
          };
          punctuation.foreground = base02;
          date.foreground = base0A;
          inode.foreground = base05;
          blocks.foreground = base02;
          header.foreground = base05;
          octal.foreground = base0C;
          flags.foreground = base0E;
          symlink_path.foreground = base0C;
          control_char.foreground = base0D;
          broken_symlink.foreground = base08;
          broken_path_overlay.foreground = base02;
        };
      };

      # ----- Yazi (type y to open and cd on exit) -----
      programs.yazi = {
        enable = true;
        enableZshIntegration = true;
        shellWrapperName = "y";
        extraPackages = with pkgs; [
          ffmpeg
          xxhash
          exiv2
        ];
        plugins.yaziline = inputs.yaziline.outPath;
        initLua = ''
          require("yaziline"):setup({
            separator_style = "empty",
            secondary_color = "${k.base02}",
            select_symbol = "${ic "f0c8"}",
            yank_symbol = "󰆐",
          })
        '';

        settings = {
          open.prepend_rules = [
            {
              mime = "image/*";
              use = [
                "open"
                "setwallpaper"
                "gimp"
              ];
            }
            {
              mime = "video/*";
              use = [
                "open"
                "setwallpaper"
              ];
            }
            {
              url = "*.cb{r,z}";
              use = [ "open" ];
            }
          ];
          opener = {
            setwallpaper = [
              {
                run = "noctalia msg wallpaper-set %s1";
                desc = "Set Wallpaper";
              }
            ];
            gimp = [
              {
                run = "${lib.getExe pkgs.gimp} %s";
                desc = "Image Editor";
              }
            ];
          };
          preview = {
            wrap = "no";
            tab_size = 2;
            image_filter = "triangle";
            cache_dir = "";
            image_delay = 0;
            max_width = 1926;
            max_height = 1366;
            image_quality = 90;
          };
          mgr.ratio = [
            1
            2
            4
          ];
        };

        keymap.mgr.prepend_keymap = [
          (key [ "g" "m" ] "cd /run/media/shaonishos/" "Go to Media")
          (key [ "g" "r" ] ''shell -- ya emit cd "$(git rev-parse --show-toplevel)"'' "Go to git root")
          (key [ "g" "n" ] "cd /etc/nixos" "Go to NixOS Configuration")
          (key [ "H" ] "back" "Go to previous directory")
          (key [ "L" ] "forward" "Go to next directory")
          (key [ "b" "y" ]
            ''shell -- for path in %s; do echo "file://$path"; done | wl-copy -t text/uri-list''
            "Copy to clipboard"
          )
        ];

        theme = with k; {
          mgr = {
            cwd.fg = base05;
            border_set.as = "plain";
            border_style.fg = base05;
            find_keyword = {
              fg = bright-red;
              bold = true;
              italic = true;
              underline = true;
            };
            find_position = {
              fg = bright-red;
              bold = true;
              italic = true;
            };
            marker_copied = {
              fg = magenta;
              bg = magenta;
            };
            marker_cut = {
              fg = magenta;
              bg = magenta;
            };
            marker_marked = {
              fg = bright-red;
              bg = bright-red;
            };
            marker_selected = {
              fg = bright-magenta;
              bg = bright-magenta;
            };
            count_copied = {
              fg = base07;
              bg = magenta;
            };
            count_cut = {
              fg = base07;
              bg = magenta;
            };
            count_selected = {
              fg = base11;
              bg = bright-magenta;
            };
          };
          indicator = {
            border_set.as = "plain";
            padding = {
              open = "▐";
              close = "▌";
            };
            parent = {
              fg = base11;
              bg = yellow;
            };
            current = {
              fg = base11;
              bg = bright-yellow;
            };
          };
          status = {
            overall = {
              bg = base10;
              fg = bright-blue;
            };
            sep_left = {
              open = "";
              close = "";
            };
            sep_right = {
              open = "";
              close = "";
            };
            progress_label.bold = true;
            progress_normal = {
              fg = bright-blue;
              bg = base00;
            };
            progress_error = {
              fg = bright-red;
              bg = base00;
            };
            perm_type.fg = bright-blue;
            perm_write.fg = bright-magenta;
            perm_exec.fg = bright-red;
            perm_read.fg = magenta;
            perm_sep.fg = bright-blue;
            border_set.as = "plain";
          };
          mode = {
            normal_main = {
              bg = bright-cyan;
              fg = base11;
              bold = true;
            };
            normal_alt = {
              bg = base02;
              fg = base05;
            };
            select_main = {
              bg = yellow;
              fg = base01;
              bold = true;
            };
            select_alt = {
              bg = base02;
              fg = base05;
            };
            unset_main = {
              bg = bright-magenta;
              fg = base10;
              bold = true;
            };
            unset_alt = {
              bg = base02;
              fg = base05;
            };
            border_set.as = "plain";
          };
          input = {
            border.fg = bright-blue;
            title = { };
            value.fg = base05;
            selected.reversed = true;
            border_set.as = "plain";
          };
          tabs = {
            border_set.as = "plain";
            active = {
              fg = base00;
              bold = true;
              bg = yellow;
            };
            inactive = {
              fg = yellow;
              bg = base00;
            };
            sep_inner = {
              open = "";
              close = "";
            };
            sep_outer = {
              open = "";
              close = "";
            };
          };
          cmp = {
            border = {
              fg = bright-blue;
              bg = base11;
            };
            border_set.as = "plain";
          };
          tasks = {
            border.fg = bright-blue;
            title = { };
            hovered = {
              fg = magenta;
              underline = true;
            };
            border_set.as = "plain";
          };
          confirm.border_set.as = "plain";
          app.border_set.as = "plain";
          pick.border_set.as = "plain";
          which = {
            cols = 3;
            mask.bg = base00;
            cand.fg = bright-blue;
            rest.fg = base04;
            desc.fg = base05;
            separator = " ▶ ";
            separator_style.fg = base05;
            border_set.as = "plain";
          };
          spot = {
            border.fg = bright-blue;
            title.fg = bright-blue;
            tbl_col.fg = base05;
            tbl_cell = {
              fg = base05;
              bg = base00;
            };
            border_set.as = "plain";
          };
          help = {
            on.fg = base05;
            run.fg = base05;
            hovered = {
              reversed = true;
              bold = true;
            };
            footer = {
              fg = base01;
              bg = bright-blue;
            };
            border_set.as = "plain";
          };
          notify = {
            title_info.fg = bright-magenta;
            title_warn.fg = bright-blue;
            title_error.fg = bright-red;
            border_set.as = "plain";
          };
          filetype.rules = [
            {
              mime = "image/*";
              fg = bright-cyan;
            }
            {
              mime = "{audio,video}/*";
              fg = yellow;
            }
            {
              mime = "application/{zip,rar,7z*,tar,gzip,xz,zstd,bzip*,lzma,compress,archive,cpio,arj,xar,ms-cab*}";
              fg = bright-magenta;
            }
            {
              mime = "application/{pdf,doc,rtf}";
              fg = green;
            }
            {
              mime = "*";
              is = "orphan";
              fg = red;
              bg = brown;
            }
            {
              mime = "application/*exec*";
              fg = bright-red;
            }
            {
              url = "*";
              fg = base05;
            }
            {
              url = "*/";
              fg = base05;
            }
          ];
          icon = {
            globs = [ ];
            dirs = [
              (dir ".config" (ic "e5fc") yellow)
              (dir ".git" (ic "e5fb") green)
              (dir ".github" (ic "e5fd") yellow)
              (dir ".npm" (ic "e5fa") yellow)
              (dir "Desktop" (ic "f108") base09)
              (dir "Projects" "󱀫" bright-green)
              (dir "Repos" "󰳐" bright-blue)
              (dir "Documents" (ic "f15c") cyan)
              (dir "Downloads" (ic "f019") base05)
              (dir "NixOS" (ic "f313") blue)
              (dir "Nix" (ic "f313") blue)
              (dir "Library" (ic "f02d") yellow)
              (dir "Movies" (ic "f008") yellow)
              (dir "Music" (ic "f001") magenta)
              (dir "Pictures" (ic "f03e") yellow)
              (dir "Public" (ic "f0c0") yellow)
              (dir "Videos" (ic "f03d") bright-red)
            ];
            conds = [
              (cond "orphan" (ic "f127") yellow)
              (cond "link" (ic "f0c1") base05)
              (cond "block" (ic "f013") yellow)
              (cond "char" (ic "f013") yellow)
              (cond "fifo" (ic "f013") yellow)
              (cond "sock" (ic "f013") yellow)
              (cond "sticky" (ic "f013") yellow)
              (cond "dummy" (ic "f013") yellow)
              (cond "dir" (ic "f07b") yellow)
              (cond "exec" (ic "f489") bright-red)
              (cond "!dir" (ic "f15b") base05)
            ];
            prepend_conds = [
              {
                "if" = "hidden & dir";
                text = "󱞞";
              }
            ];
          };
        };
      };

      # ----- mpv (video and audio) -----
      programs.mpv = {
        enable = true;
        scripts = with pkgs.mpvScripts; [
          mpris
          sponsorblock
        ];
        config = {
          osd-duration = 500;
          osc = true; # mpv's own controller

          # resume where you left off
          save-position-on-quit = true;
          resume-playback = true;
          video-sync = "display-resample";
          interpolation = true;
          volume = 100;
          ao = "pipewire";
          audio-buffer = 0.1;
          audio-file-auto = "fuzzy";
          sub-auto = "fuzzy";
          sub-font = "Iosevka";
          gpu-context = "auto";
          hwdec = "auto-copy";
          profile = "gpu-hq";
          vo = "gpu-next";
          gpu-api = "auto";
          deband = true;
          wayland-edge-pixels-pointer = 0;
          wayland-edge-pixels-touch = 0;
          screenshot-format = "webp";
          screenshot-webp-lossless = true;
          screenshot-directory = "${config.home.homeDirectory}/Pictures/Screenshots/mpv";
          screenshot-sw = true;
          input-default-bindings = true;
          ytdl-format = "bestvideo[height<=2160]+bestaudio/best[height<=2160]";
        };
        # no minimize / maximize / close buttons
        scriptOpts.osc.windowcontrols = "no";
        bindings = {
          MBTN_LEFT = "cycle pause";
          WHEEL_DOWN = "add volume -1";
          WHEEL_UP = "add volume 1";
          S = "screenshot video";
          h = "no-osd seek -5 exact";
          LEFT = "no-osd seek -5 exact";
          l = "no-osd seek 5 exact";
          RIGHT = "no-osd seek 5 exact";
          j = "seek -30";
          DOWN = "seek -30";
          k = "seek 30";
          UP = "seek 30";
          H = "no-osd seek -1 exact";
          "Shift+LEFT" = "no-osd seek -1 exact";
          L = "no-osd seek 1 exact";
          "Shift+RIGHT" = "no-osd seek 1 exact";
          J = "seek -300";
          "Shift+DOWN" = "seek -300";
          K = "seek 300";
          "Shift+UP" = "seek 300";
          "Ctrl+LEFT" = "no-osd sub-seek -1";
          "Ctrl+h" = "no-osd sub-seek -1";
          "Ctrl+RIGHT" = "no-osd sub-seek 1";
          "Ctrl+l" = "no-osd sub-seek 1";
          "Ctrl+DOWN" = "add chapter -1";
          "Ctrl+j" = "add chapter -1";
          "Ctrl+UP" = "add chapter 1";
          "Ctrl+k" = "add chapter 1";
          "Alt+LEFT" = "frame-back-step";
          "Alt+h" = "frame-back-step";
          "Alt+RIGHT" = "frame-step";
          "Alt+l" = "frame-step";
          PGUP = "add chapter 1";
          PGDWN = "add chapter -1";
          u = "revert-seek";
          "Ctrl++" = "add sub-scale 0.1";
          "Ctrl+-" = "add sub-scale -0.1";
          "Ctrl+0" = "set sub-scale 0";
          q = "quit";
          Q = "quit-watch-later";
          p = "cycle pause";
          SPACE = "cycle pause";
          f = "cycle fullscreen";
          n = "playlist-next";
          N = "playlist-prev";
          o = "show-progress";
          O = "script-binding stats/display-stats-toggle";
          s = "cycle sub";
          v = "cycle video";
          a = "cycle audio";
          c = "add panscan 0.1";
          PLAY = "cycle pause";
          PAUSE = "cycle pause";
          PLAYPAUSE = "cycle pause";
          PLAYONLY = "set pause no";
          PAUSEONLY = "set pause yes";
          STOP = "stop";
        };
        extraInput = "q {encode} quit 4";
      };
      # also save every 2 seconds and on pause, so a crash or power cut loses little
      xdg.configFile."mpv/scripts/autosave.lua".text = ''
        local path = nil
        local function save()
          if path and mp.get_property_number("duration", 0) > 0
            and not mp.get_property_bool("eof-reached") then
            mp.command("no-osd write-watch-later-config")
          end
        end
        mp.register_event("file-loaded", function() path = mp.get_property("path") end)
        mp.add_periodic_timer(2, save)
        mp.observe_property("pause", "bool", function(_, paused)
          if paused then save() end
        end)
        -- a finished video starts from the beginning next time
        mp.register_event("end-file", function(e)
          if e.reason == "eof" and path then
            mp.commandv("delete-watch-later-config", path)
          end
          path = nil
        end)
      '';

      # ----- mpvi (image viewer) -----
      xdg.configFile."mpvi/mpv.conf".text = ''
        image-display-duration=inf
        loop-file=inf
        autofit=x1200
        osd-level=0
        window-dragging=no
        osc=no
        gpu-context=auto
        hwdec=auto-copy
        profile=gpu-hq
        vo=gpu-next
        gpu-api=auto
      '';
      xdg.configFile."mpvi/input.conf".text = ''
        MBTN_LEFT script-binding positioning/drag-to-pan
        WHEEL_UP add video-zoom 0.1
        WHEEL_DOWN add video-zoom -0.1
        k add video-pan-y 0.01
        j add video-pan-y -0.01
        h add video-pan-x 0.01
        l add video-pan-x -0.01
        Ctrl+r set video-zoom 0 ; set video-pan-x 0 ; set video-pan-y 0
      '';
    };

  shaonishosBig =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    {
      # ----- Boot splash with your motherboard logo -----
      boot.plymouth = {
        enable = true;
        theme = "mylogo";
        extraConfig = "ShowDelay=0";
        themePackages = [
          (pkgs.runCommand "plymouth-mylogo"
            {
              nativeBuildInputs = [
                pkgs.imagemagick
                pkgs.librsvg
              ];
            }
            ''
                d=$out/share/plymouth/themes/mylogo
                spinner=${pkgs.plymouth}/share/plymouth/themes/spinner
                mkdir -p $d
                cp --no-preserve=mode $spinner/*.png $d/
                magick mogrify -channel RGB -negate $d/*.png
              rsvg-convert -w 1280 -h 1024 ${./wallpaper.svg} -o $d/watermark.png
                sed -e "s,^ImageDir=.*,ImageDir=$d," \
                    -e "s,^WatermarkVerticalAlignment=.*,WatermarkVerticalAlignment=.5," \
                    -e "s,^VerticalAlignment=.*,VerticalAlignment=.9," \
                    -e "s,^BackgroundStartColor=.*,BackgroundStartColor=0xf7f4ed," \
                    -e "s,^BackgroundEndColor=.*,BackgroundEndColor=0xf7f4ed," \
                    $spinner/spinner.plymouth > $d/mylogo.plymouth
            ''
          )
        ];
      };
      systemd.services.plymouth-quit.serviceConfig.ExecStart = [
        ""
        "-${config.boot.plymouth.package}/bin/plymouth quit --retain-splash"
      ];
      boot.consoleLogLevel = 3;
      boot.kernelParams = [
        "quiet"
        "plymouth.use-simpledrm"
        "vt.global_cursor_default=0"
        "rd.systemd.show_status=false"
        "rd.udev.log_level=3"
        "systemd.show_status=false"
        "udev.log_level=3"
      ];

      # ----- Fonts and Bluetooth -----
      fonts.packages = with pkgs; [
        noto-fonts-color-emoji
        nerd-fonts.symbols-only
      ];
      hardware.bluetooth.settings.General.Enable = "Source,Sink,Media,Socket";

      # ----- Intel graphics -----
      hardware.graphics.extraPackages = with pkgs; [
        intel-vaapi-driver
        libva-vdpau-driver
      ];

      # ----- VPN support and ad/tracker blocking -----
      networking.networkmanager.plugins = [ pkgs.networkmanager-openvpn ];
      boot.kernelModules = [ "tun" ];
      networking.stevenblack.enable = true;

      # ----- Japanese input -----
      i18n.inputMethod = {
        enable = true;
        type = "fcitx5";
        fcitx5.waylandFrontend = true;
        fcitx5.addons = with pkgs; [
          fcitx5-mozc
          fcitx5-gtk
        ];
      };

      # ----- Show pressed keys on screen -----
      programs.wshowkeys.enable = true;

      # ----- Libraries for downloaded programs -----
      programs.nix-ld.libraries = with pkgs; [
        util-linux
        stdenv.cc.cc
        zlib
        libusb1
        fuse3
        icu
        nss
        openssl
        curl
        expat
        libx11
        vulkan-headers
        vulkan-loader
        vulkan-tools
      ];

      environment.systemPackages = with pkgs; [
        # files, office, reading
        shared-mime-info
        atril
        xournalpp
        adwaita-icon-theme
        hunspell
        hunspellDicts.en_US
        pomodoro-gtk
        gnome-maps

        # chat and internet
        mumble
        openvpn
        riseup-vpn

        # terminal and coding
        gnumake
        nodejs
        (python3.withPackages (ps: with ps; [ requests ]))
        zip
        ntfs3g
        openssl
        bluez-tools

        # screen and Wayland tools
        dmenu
        keepmenu
        brightnessctl
        awww
        grim
        slurp
        grimblast
        flameshot
        screenkey
        gromit-mpx
        woomer
        pamixer

        # hardware
        heimdall-gui
        mesa
        vulkan-tools
        spice-vdagent

      ];
    };

  shaonishosBigHome = { pkgs, ... }: {
    # ----- Sync folders between devices, no account -----
    services.syncthing.enable = true;

    # ----- Neovim extras, keeping your light colors -----
    programs.nixvim = { pkgs, config, ... }: {
      plugins.treesitter.grammarPackages = with config.plugins.treesitter.package.builtGrammars; [
        python
        lua
      ];
      plugins.lualine.enable = true;
      plugins.todo-comments.enable = true;
      plugins.luasnip.enable = true;
      plugins.web-devicons.enable = true;
      extraPlugins = [
        (pkgs.vimUtils.buildVimPlugin {
          pname = "milli-nvim";
          version = "git";
          src = inputs.milli-nvim;
          doCheck = false;
        })
      ];
      extraConfigLua = ''
        require("milli").vimenter({ splash = "fire", loop = true })
      '';
    };
  };

  shaonishosMore = { pkgs, ... }: {
    # ----- Bangla typing (Avro phonetic) -----
    fonts.packages = [
      pkgs.noto-fonts # draws Bangla letters
    ];
    i18n.inputMethod.fcitx5.addons = [
      (pkgs.openbangla-keyboard.override {
        withFcitx5Support = true;
        withIbusSupport = false;
      })
    ];
    i18n.inputMethod.fcitx5.settings.inputMethod = {
      "Groups/0" = {
        Name = "Default";
        "Default Layout" = "us";
        DefaultIM = "openbangla";
      };
      "Groups/0/Items/0".Name = "keyboard-us";
      "Groups/0/Items/1".Name = "openbangla";
      "Groups/0/Items/2".Name = "mozc";
      GroupOrder."0" = "Default";
    };
    # same language in every window
    i18n.inputMethod.fcitx5.settings.globalOptions.Behavior.ShareInputState = "All";

    # ----- Programs -----
    programs.bat.enable = true;
    programs.git.enable = true;
    programs.htop.enable = true;
    programs.less.enable = true;
    programs.lazygit.enable = true;
    programs.nh.enable = true;
    nix.optimise.automatic = true;
    programs.gnome-disks.enable = true;
    programs.iotop.enable = true;
    programs.weylus.enable = true;
    programs.xwayland.enable = true;

    # apps with no programs.* switch are installed as packages
    environment.systemPackages = [
      pkgs.jdk
      pkgs.go-mtpfs
      pkgs.unzip
      pkgs.wget
      pkgs.ffmpeg
      pkgs.rustup
      pkgs.grim
      pkgs.slurp
    ];
    # ----- Extra services -----
    services.fwupd.enable = true;
    services.smartd.enable = true; # watches drive health
    services.tumbler.enable = true; # thumbnails for files
    nix.settings.download-buffer-size = 250000000;
    nix.settings.extra-substituters = [ "https://cache.forall.systems" ];
    nix.settings.extra-trusted-public-keys = [
      "cache.forall.systems:5PmD7QO4MSF8YgyRZtkSGXRDo96H3bybIf2SsQh8ScI="
    ];

    # ----- Flatpak app store -----
    services.flatpak.enable = true;
    systemd.services.flatpak-repo = {
      wantedBy = [ "multi-user.target" ];
      path = [ pkgs.flatpak ];
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      script = ''
        flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
      '';
    };

    # ----- OBS extras -----
    programs.obs-studio.plugins = with pkgs.obs-studio-plugins; [
      wlrobs
      obs-pipewire-audio-capture
      obs-source-clone
    ];
  };

  shaonishosMoreHome =
    { pkgs, ... }:
    let
      langSwitch = pkgs.writeShellScriptBin "lang-switch" ''
        im="$1"
        if [ "$im" = next ]; then
          case "$(fcitx5-remote -n)" in
            keyboard-us) im=openbangla ;;
            openbangla) im=mozc ;;
            *) im=keyboard-us ;;
          esac
        fi
        case "$im" in
          openbangla) name="বাংলা (OpenBangla)" ;;
          mozc) name="日本語 (Japanese)" ;;
          *) name="English (US)" ;;
        esac
        fcitx5-remote -s "$im"
        ${pkgs.libnotify}/bin/notify-send -t 1500 -h string:x-canonical-private-synchronous:lang "Keyboard" "$name"
      '';
      run = im: { spawn-sh = "${langSwitch}/bin/lang-switch ${im}"; };
    in
    {

      # ----- Make apps follow my light colors -----
      # Qt apps/copy the GTK theme
      qt = {
        enable = true;
        platformTheme.name = "gtk3";
      };

      # GTK3 apps (Inkscape and others)
      gtk.gtk3.extraCss = ''
        window, dialog, .background {
          background-color: ${c.bg};
          color: ${c.black};
        }
        headerbar, menubar, toolbar, actionbar, statusbar, notebook header, .sidebar {
          background-image: none;
          background-color: ${c.beige};
          color: ${c.black};
        }
        entry, spinbutton, textview text, treeview.view, list, iconview {
          background-image: none;
          background-color: ${c.white};
          color: ${c.black};
        }
        button {
          background-image: none;
          background-color: ${c.beige};
          border-color: ${c.silver};
          color: ${c.black};
        }
        button:hover, button:checked, menuitem:hover {
          background-image: none;
          background-color: ${c.sand};
          color: ${c.black};
        }
        menu, popover {
          background-color: ${c.white};
          color: ${c.black};
        }
        selection, *:selected {
          background-color: ${c.sand};
          color: ${c.black};
        }
        separator {
          background-color: ${c.silver};
        }
        tooltip {
          background-color: ${c.dark};
          color: ${c.white};
        }
        *:disabled {
          color: ${c.grey};
        }
      '';

      # ----- Language keys -----
      wayland.windowManager.niri.settings.binds = {
        "Mod+Alt+Space" = run "next";
        "Mod+Alt+E" = run "keyboard-us";
        "Mod+Alt+B" = run "openbangla";
        "Mod+Alt+J" = run "mozc";
      };

      # ----- Programs -----
      programs.bluetuith.enable = true;
      programs.bottom.enable = true;
      programs.btop.enable = true;
      programs.cava.enable = true;
      programs.discord.enable = true;
      programs.fastfetch.enable = true;
      programs.fd.enable = true;
      programs.feh.enable = true;
      programs.foliate.enable = true;
      programs.gcc.enable = true;
      programs.imv.enable = true;
      programs.jjui.enable = true;
      programs.jq.enable = true;
      programs.jujutsu.enable = true;
      programs.keepassxc.enable = true;
      programs.lf.enable = true;
      programs.ripgrep.enable = true;
      programs.swappy.enable = true;
      programs.wiremix.enable = true;
      programs.yt-dlp.enable = true;
      programs.mpv.scripts = [ pkgs.mpvScripts.mpv-discord ];

      programs.zsh.oh-my-zsh = {
        enable = true;
        plugins = [
          "git"
          "sudo"
        ];
      };

      programs.ssh = {
        enable = true;
        enableDefaultConfig = false;
        includes = [ "~/.ssh/hosts/*" ];
        settings."*" = {
          Compression = true;
          HashKnownHosts = false;
        };
      };

      programs.git = {
        enable = true;
        settings = {
          user.name = "shaonishos";
          user.email = "000000@example.com"; # put yours here
          push.autoSetupRemote = true;
          credential.helper = "cache";
          alias = {
            st = "status -s";
            sta = "status";
            ci = "commit";
            co = "checkout";
            br = "branch";
            bra = "branch -a";
            aa = "add -A";
            pr = "pull --rebase";
            amend = "commit -a --amend --no-edit";
          };
        };
      };
      programs.gh.enable = true; # GitHub from the terminal

      programs.bat.config = {
        theme = "GitHub";
        style = "full";
        pager = "less -FR";
      };
      programs.bat.extraPackages = with pkgs.bat-extras; [
        batman
        batpipe
      ];

      programs.bottom.settings = {
        styles.theme = "default-light";
        flags.group_processes = true;
      };

      programs.btop.settings = {
        color_theme = "whiteout";
        theme_background = false;
        vim_keys = true;
        proc_tree = true;
      };

      programs.swappy.settings.Default = {
        save_dir = "$HOME/Pictures/Screenshots";
        show_panel = false;
        early_exit = true;
      };

      # typing "cd" now also jumps to folders you use often
      programs.zoxide.options = [ "--cmd cd" ];
    };

  shaonishosApps = { pkgs, ... }: {
    # Google Earth is flagged insecure; update this number if it changes
    nixpkgs.config.permittedInsecurePackages = [
      "googleearth-pro-7.3.7.1155"
    ];

    # ----- Programs -----
    programs.obs-studio.enable = true;
    programs.wireshark.enable = true;
    programs.wireshark.package = pkgs.wireshark;
    programs.virt-manager.enable = true;
    virtualisation.libvirtd.enable = true;
    programs.droidcam.enable = true; # phone as webcam
    programs.evince.enable = true;
    programs.partition-manager.enable = true;
    programs.tmux.enable = true;
    programs.mtr.enable = true;
    programs.iotop.enable = true;
    programs.appimage.enable = true;
    programs.appimage.binfmt = true;

    # ----- Android and iPhone -----
    virtualisation.waydroid.enable = true;
    services.usbmuxd.enable = true;

    programs.googleearth-pro.enable = true;
    programs.stellarium.enable = true;
    programs.bottles.enable = true;
    programs.wine.enable = true;
    programs.winetricks.enable = true;
    programs.libimobiledevice.enable = true;
    programs.ifuse.enable = true;
    programs.apfs-fuse.enable = true;
    programs.lmms.enable = true;
    programs.spotify.enable = true;
    programs.freecad.enable = true;
    programs.scribus.enable = true;
    programs.drawio.enable = true;
    programs.calibre.enable = true;
    programs.anki.enable = true;
    programs.zathura.enable = true;
    programs.karere.enable = true;
    programs.filezilla.enable = true;
    programs.remmina.enable = true;
    programs.reader.enable = true;
    programs.tokei.enable = true;
    programs.bc.enable = true;
    programs.rename.enable = true;
    programs.pandoc.enable = true;
    programs.markdownlint-cli2.enable = true;
    programs.psmisc.enable = true;
    programs.watchexec.enable = true;
    programs.entr.enable = true;
    programs.pv.enable = true;
    programs.ansifilter.enable = true;
    programs.qrencode.enable = true;
    programs.babashka.enable = true;
    programs.ueberzugpp.enable = true;
    programs.unrar.enable = true;
    programs.woomer.enable = true;
    programs.easyeffects.enable = true;
    programs.scrcpy.enable = true;
    programs.android-tools.enable = true;
    programs.loupe.enable = true;
    programs.gnome-text-editor.enable = true;
    programs.gnome-calculator.enable = true;
    programs.tldr.enable = true;
    programs.cmatrix.enable = true;
    programs.cowsay.enable = true;
    programs.lolcat.enable = true;
    programs.nitch.enable = true;
    programs.gum.enable = true;
    programs.duf.enable = true;
    programs.dysk.enable = true;
    programs.gdu.enable = true;
    programs.ncdu.enable = true;
    programs.inxi.enable = true;
    programs.lshw.enable = true;
    programs.lm_sensors.enable = true;
    programs.mesa-demos.enable = true;
    programs.gping.enable = true;
    programs.file-roller-app.enable = true;
    programs.gedit.enable = true;
    programs.eog.enable = true;
    programs.socat.enable = true;
    programs.popsicle.enable = true;
    programs.pkg-config.enable = true;
    programs.nwg-look.enable = true;
    programs.ytmdl.enable = true;
    programs.v4l-utils.enable = true;
    programs.amfora.enable = true;
  };

  shaonishosMoreStuff = { pkgs, ... }: {
    programs.ladybird.enable = true; # open source
    programs._1password-gui.enable = true;
    programs._1password-gui.polkitPolicyOwners = [ "shaonishos" ];
    programs.winbox.enable = true; # MikroTik routers

    # Mac and Windows favourites
    programs.todoist-electron.enable = true;
    programs.ticktick.enable = true;
    programs.morgen.enable = true; # calendar
    programs.xmind.enable = true; # mind maps
    programs.typora.enable = true;
    programs.masterpdfeditor.enable = true;

    programs.reaper.enable = true;
    programs.postman.enable = true;
  };

  # Creates programs.<name>.enable for apps that have no switch of their own
  shaonishosSwitches =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    let
      names = lib.splitString " " (
        lib.concatStringsSep " " [
          "googleearth-pro stellarium bottles wine winetricks"
          "libimobiledevice ifuse apfs-fuse handbrake"
          "lmms spotify freecad scribus drawio calibre anki"
          "zathura karere filezilla remmina"
          "reader tokei bc rename pandoc markdownlint-cli2 psmisc watchexec entr"
          "pv ansifilter qrencode babashka ueberzugpp unrar woomer"
          "easyeffects scrcpy android-tools loupe gnome-text-editor"
          "gnome-calculator tldr cmatrix cowsay lolcat nitch gum duf"
          "dysk gdu ncdu inxi lshw lm_sensors mesa-demos gping file-roller-app gedit"
          "eog socat popsicle pkg-config nwg-look ytmdl"
          "v4l-utils amfora fuzzel"
          "cargo vis dmidecode rar qpwgraph ffmpegthumbnailer blockbench celestia"
          "wordcraft photocraft deckcraft gridcraft rom comfyui mixxx bluej"
          "reaper typora masterpdfeditor postman"
          "todoist-electron ticktick xmind morgen"
        ]
      );
      special = {
        wine = pkgs.wineWow64Packages.stable;
        file-roller-app = pkgs.file-roller;
      };
    in
    {
      options.programs = lib.genAttrs names (name: {
        enable = lib.mkEnableOption name;
      });
      config.users.users.shaonishos.packages = map (name: special.${name} or pkgs.${name}) (
        lib.filter (name: config.programs.${name}.enable) names
      );
    };

  shaonishosScripts =
    { pkgs, ... }:
    {
      xdg.desktopEntries =
        let
          webapp = name: url: {
            inherit name;
            exec = "google-chrome-stable --app=${url}";
            icon = "web-browser";
            categories = [ "Network" ];
          };
        in
        {
          webapp-youtube = webapp "YouTube" "https://www.youtube.com";
          webapp-youtube-music = webapp "YouTube Music" "https://music.youtube.com";
          webapp-apple-music = webapp "Apple Music" "https://music.apple.com";
          webapp-gmail = webapp "Gmail" "https://mail.google.com";
          webapp-icloud = webapp "iCloud" "https://www.icloud.com";
          webapp-pages = webapp "Pages" "https://www.icloud.com/pages";
          webapp-keynote = webapp "Keynote" "https://www.icloud.com/keynote";
          webapp-numbers = webapp "Numbers" "https://www.icloud.com/numbers";
          webapp-apple-tv = webapp "Apple TV" "https://tv.apple.com";
          webapp-microsoft-365 = webapp "Microsoft 365" "https://www.office.com";
          webapp-outlook = webapp "Outlook" "https://outlook.live.com";
          webapp-onedrive = webapp "OneDrive" "https://onedrive.live.com";
        };
      home.packages = [
        (pkgs.writeShellScriptBin "web-search" ''

          choice=$(printf '%s\n' Search "NixOS Packages" YouTube "Arch Wiki" | noctalia dmenu --prompt "Where?") || exit 0

          case "$choice" in
            Search) url="https://search.brave.com/search?q=" ;;
            "NixOS Packages") url="https://search.nixos.org/packages?channel=26.11&query=" ;;
            YouTube) url="https://www.youtube.com/results?search_query=" ;;
            "Arch Wiki") url="https://wiki.archlinux.org/index.php?search=" ;;
            *) exit 0 ;;
          esac
                    query=$(noctalia dmenu --prompt "Search:" </dev/null) || exit 0
          [ -n "$query" ] || exit 0
          xdg-open "$url$(${pkgs.jq}/bin/jq -rn --arg q "$query" '$q|@uri')"
        '')

        (pkgs.writeShellScriptBin "webapp-install" ''
          name=$(${pkgs.gum}/bin/gum input --prompt "Name> ")
          url=$(${pkgs.gum}/bin/gum input --prompt "URL> " --placeholder "https://example.com")
          icon=$(${pkgs.gum}/bin/gum input --prompt "PNG icon link (optional)> ")
          if [ -z "$name" ] || [ -z "$url" ] || [[ "$name" == */* ]]; then
            echo "Need a name (without /) and a URL."; exit 1
          fi
          id=$(echo "$name" | tr 'A-Z ' 'a-z-')
          apps="$HOME/.local/share/applications"
          icons="$HOME/.local/share/icons/hicolor/256x256/apps"
          mkdir -p "$apps" "$icons"
          image=web-browser
          if [ -n "$icon" ] && ${pkgs.curl}/bin/curl -fsSL -o "$icons/$id.png" "$icon"; then
            image="$icons/$id.png"
          fi
          printf '%s\n' "[Desktop Entry]" "Type=Application" "Name=$name" \
            "Exec=google-chrome-stable --app=\"$url\"" "Icon=$image" \
            "Categories=Network;X-WebApp;" > "$apps/$name.desktop"
          echo "Done. Find $name in your app launcher."
        '')

        (pkgs.writeShellScriptBin "webapp-remove" ''
          apps="$HOME/.local/share/applications"
          name=$(grep -l X-WebApp "$apps"/*.desktop 2>/dev/null \
            | while read -r f; do basename "$f" .desktop; done \
            | ${pkgs.gum}/bin/gum choose --header "Remove which web app?")
          [ -n "$name" ] || exit 0
          rm -v "$apps/$name.desktop"
          rm -fv "$HOME/.local/share/icons/hicolor/256x256/apps/$(echo "$name" | tr 'A-Z ' 'a-z-').png"
        '')

        (pkgs.writeShellScriptBin "hm-find" ''
          mapfile -t files < <(find "$HOME/.config" "$HOME/.local/share" -name '*.backup' 2>/dev/null)
          if [ ''${#files[@]} -eq 0 ]; then echo "No .backup files found."; exit 0; fi
          printf '%s\n' "''${files[@]}"
          read -r -p "Delete these? (y/N) " answer
          if [ "$answer" = y ]; then rm -rv -- "''${files[@]}"; else echo "Nothing removed."; fi
        '')
      ];

      wayland.windowManager.niri.settings.binds."Mod+Alt+W".spawn = "web-search";
    };

  shaonishosJar =
    { pkgs, ... }:
    {
      # ----- Tools, art and 3D -----
      programs.vis.enable = true;
      programs.dmidecode.enable = true;
      programs.rar.enable = true;
      programs.qpwgraph.enable = true;
      programs.ffmpegthumbnailer.enable = true;
      programs.blockbench.enable = true;

      # ----- Never go to sleep -----
      services.logind.settings.Login = {
        HandleSuspendKey = "ignore";
        HandleHibernateKey = "ignore";
        IdleAction = "ignore";
      };
      systemd.targets = {
        sleep.enable = false;
        suspend.enable = false;
        hibernate.enable = false;
        hybrid-sleep.enable = false;
      };

      # ----- Virtual machine extras -----
      virtualisation.libvirtd.qemu.swtpm.enable = true;
      virtualisation.libvirtd.qemu.vhostUserPackages = [ pkgs.virtiofsd ];
      virtualisation.spiceUSBRedirection.enable = true;

      # ----- Faster networking -----
      boot.kernelModules = [ "tcp_bbr" ];
      boot.kernel.sysctl = {
        "net.ipv4.tcp_congestion_control" = "bbr";
        "net.core.default_qdisc" = "cake";
      };

      # ----- Light theme for Flatpak apps -----
      system.activationScripts.flatpakTheme = ''
        mkdir -p /var/lib/flatpak/overrides
        printf '%s\n' "[Environment]" "GTK_THEME=Adwaita:light" > /var/lib/flatpak/overrides/global
      '';
    };

  shaonishosBuddy = _: {
    programs.wordcraft.enable = true;
    programs.photocraft.enable = true;
    programs.deckcraft.enable = true;
    programs.gridcraft.enable = true;
    programs.rom.enable = true;
    programs.comfyui.enable = true;
    programs.mixxx.enable = true;
    programs.bluej.enable = true;

    # memory test in the boot menu
    boot.loader.systemd-boot.memtest86.enable = true;

    nix.settings.experimental-features = [
      "ca-derivations"
      "dynamic-derivations"
    ];

    # SSH server: keys only, no passwords, closed in the firewall
    services.openssh = {
      enable = true;
      openFirewall = false;
      settings.PasswordAuthentication = false;
      settings.KbdInteractiveAuthentication = false;
    };

    programs.ssh.knownHosts."github.com".publicKey =
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl";
  };

  shaonishosFluff = _: {
    # ===================== Shortcuts =====================
    home.shellAliases = {
      # ----- NixOS -----
      nrs = "sudo nixos-rebuild switch --flake /etc/nixos#shaonishos";
      nrt = "sudo nixos-rebuild test --flake /etc/nixos#shaonishos";
      nrb = "sudo nixos-rebuild boot --flake /etc/nixos#shaonishos";
      nrollback = "sudo nixos-rebuild switch --rollback";
      ngens = "nixos-rebuild list-generations";
      ndiff = "nvd diff /run/booted-system /run/current-system";
      cfg = "nvim /etc/nixos/configuration.nix";
      cfgflake = "nvim /etc/nixos/flake.nix";

      # ----- Safer file work -----
      cpv = "cp -iv";
      mvv = "mv -iv";
      rmi = "rm -I";
      mkd = "mkdir -pv";

      # ----- System information -----
      dfh = "df -h";
      duh = "du -h --max-depth=1";
      freeh = "free -h";
      usb = "lsusb";
      blks = "lsblk -f";
      temps = "sensors";
      mem = "ps aux --sort=-%mem | head -n 15";
      cpu = "ps aux --sort=-%cpu | head -n 15";
      psg = "ps aux | grep -i";

      # ----- Network -----
      ports = "sudo ss -tulpn";
      myip = "curl -s https://ifconfig.me";
      pinglocal = "ping -c 4 192.168.0.1";

      # ----- Logs and services -----
      jerr = "journalctl -b -p err --no-pager";
      jboot = "journalctl -b --no-pager";
      sfail = "systemctl --failed";
      ufail = "systemctl --user --failed";

      # ----- Git -----
      gs = "git status -sb";
      gd = "git diff";
      gdc = "git diff --cached";
      gl = "git log --oneline --graph -n 20";
      ga = "git add";
      gcm = "git commit -m";
      gp = "git push";
      gpl = "git pull --rebase";

      # ----- Little things -----
      now = "date '+%H:%M:%S'";
      today = "date '+%A, %d %B %Y'";
      week = "date '+Week %V'";
      weather = "curl -s 'https://wttr.in/?0'";
      cls = "clear";
      reload = "exec zsh";
      cheat = "bat ~/Cheatsheets/*.md";
    };

    # ===================== Shell helpers =====================
    programs.zsh.initContent = ''
      # make a folder and go into it
      mkcd() {
        mkdir -p "$1" && cd "$1"
      }

      # make a dated copy of a file
      bak() {
        cp -iv "$1" "$1.$(date +%Y-%m-%d_%H-%M)"
      }

      # unpack almost any archive
      extract() {
        case "$1" in
          *.tar.gz|*.tgz)   tar xzf "$1" ;;
          *.tar.bz2|*.tbz2) tar xjf "$1" ;;
          *.tar.xz|*.txz)   tar xJf "$1" ;;
          *.tar)            tar xf "$1" ;;
          *.zip)            unzip "$1" ;;
          *.rar)            unrar x "$1" ;;
          *.gz)             gunzip "$1" ;;
          *.xz)             unxz "$1" ;;
          *)                echo "I do not know how to unpack $1" ;;
        esac
      }

      # go up several folders: up 3
      up() {
        local count="1"
        if [ -n "$1" ]; then count="$1"; fi
        for i in $(seq "$count"); do cd ..; done
      }

      # save the config in git: nsave "what changed"
      nsave() {
        git -C /etc/nixos commit -am "$1"
      }
    '';

    # ===================== Cheat sheets =====================
    home.file."Cheatsheets/nixos.md".text = ''
      # NixOS

      ## Everyday
      - nrs        rebuild and switch now
      - nrt        try a change without adding a boot entry
      - nrb        build for the next boot only
      - nrollback  go back to the previous system
      - ngens      list the system versions

      ## Finding things
      - search.nixos.org/packages   find a package
      - search.nixos.org/options    find an option
      - nix search nixpkgs NAME     search from the terminal
      - nix shell nixpkgs#NAME      try a program without installing

      ## When a build fails
      1. Read the first line that says error
      2. Note the file and line number
      3. Check for a missing ; or }
      4. Check the block is inside its closing };
      5. Your running system is unchanged after a failed build

      ## Safety
      - keep wallpaper.svg and boot-logo.png in /etc/nixos
      - after git init, run git add on every new file
      - copy your config to a USB stick now and then
      - never change system.stateVersion
    '';

    home.file."Cheatsheets/desktop.md".text = ''
      # My desktop keys

      ## Apps and tools
      - Mod+Space       launcher
      - Mod+Comma       settings
      - Mod+Shift+4     screenshot
      - Mod+Alt+W       web search menu
      - Mod+Shift+T     see-through on or off for one window

      ## Typing languages
      - Ctrl+Space      switch typing on or off
      - Mod+Alt+Space   next language
      - Mod+Alt+E       English
      - Mod+Alt+B       Bangla
      - Mod+Alt+J       Japanese

      ## Sound wave in the bar
      - left click      media panel
      - right click     play or pause
      - scroll          next or previous track

      ## Web apps
      - webapp-install  make a new one
      - webapp-remove   remove one you made
    '';

    home.file."Cheatsheets/neovim.md".text = ''
      # Neovim

      ## Modes
      - i        type before the cursor
      - a        type after the cursor
      - o        new line below
      - O        new line above
      - Esc      back to normal mode

      ## Saving and leaving
      - :w       save
      - :q       quit
      - :wq      save and quit
      - :q!      quit without saving

      ## Moving
      - :120     go to line 120
      - gg       top of the file
      - G        bottom of the file
      - w        next word
      - b        previous word
      - 0        start of the line
      - $        end of the line

      ## Editing
      - dd       cut a line
      - 8dd      cut eight lines
      - yy       copy a line
      - p        paste below
      - P        paste above
      - u        undo
      - Ctrl+r   redo

      ## Searching
      - /word    search forward
      - n        next match
      - N        previous match

      ## Pasting big blocks
      - :set paste     keeps the indentation
      - :set nopaste   back to normal
    '';

    home.file."Cheatsheets/git.md".text = ''
      # Git for my config

      ## Look
      - gs     what changed
      - gd     show the changed lines
      - gl     history

      ## Save
      - nsave "message"   commit changes to tracked files
      - git add FILE      start tracking a new file

      ## Undo
      - git restore FILE      throw away unsaved edits
      - git log --oneline     find an older version
      - git show ID           see what that version changed
    '';

    home.file."Cheatsheets/terminal.md".text = ''
      # Terminal

      ## My helpers
      - mkcd NAME      make a folder and enter it
      - bak FILE       dated copy of a file
      - extract FILE   unpack an archive
      - up 3           go up three folders

      ## Keys
      - Ctrl+r   search history
      - Ctrl+c   stop a command
      - Ctrl+l   clear the screen
      - Ctrl+a   start of the line
      - Ctrl+e   end of the line
      - Ctrl+w   delete a word
      - Tab      complete a name
    '';
  };

  shaonishosToolsSystem = _: {
    # find any file instantly with: locate NAME
    services.locate.enable = true;

    # stop one greedy app from freezing the whole PC
    services.earlyoom = {
      enable = true;
      freeMemThreshold = 5;
      freeSwapThreshold = 10;
    };

    # empty /tmp at every boot
    boot.tmp.cleanOnBoot = true;

    # nicer behaviour while building
    nix.settings = {
      connect-timeout = 10;
      log-lines = 40;
      min-free = 2147483648;
      max-free = 8589934592;
    };
  };

  shaonishosTools =
    { pkgs, ... }:
    {
      # ===================== Folders =====================
      xdg.userDirs = {
        enable = true;
        createDirectories = true;
        setSessionVariables = true;
      };

      # ===================== Open files with =====================
      xdg.mimeApps.defaultApplications = {
        "application/pdf" = "atril.desktop";
        "application/epub+zip" = "com.github.johnfactotum.Foliate.desktop";
        "application/vnd.oasis.opendocument.text" = "writer.desktop";
        "application/vnd.oasis.opendocument.spreadsheet" = "calc.desktop";
        "application/vnd.oasis.opendocument.presentation" = "impress.desktop";
        "application/msword" = "writer.desktop";
        "application/vnd.openxmlformats-officedocument.wordprocessingml.document" = "writer.desktop";
        "application/vnd.ms-excel" = "calc.desktop";
        "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet" = "calc.desktop";
        "application/vnd.ms-powerpoint" = "impress.desktop";
        "application/vnd.openxmlformats-officedocument.presentationml.presentation" = "impress.desktop";
      };

      # ===================== Shell history =====================
      programs.zsh.history = {
        ignoreSpace = true;
        expireDuplicatesFirst = true;
        extended = true;
        share = true;
        saveNoDups = true;
        findNoDups = true;
      };

      programs.zsh.setOptions = [
        "AUTO_PUSHD"
        "PUSHD_IGNORE_DUPS"
        "PUSHD_SILENT"
        "INTERACTIVE_COMMENTS"
        "NO_BEEP"
      ];

      # ===================== Typing in other shells =====================
      programs.readline = {
        enable = true;
        variables = {
          completion-ignore-case = true;
          show-all-if-ambiguous = true;
          mark-symlinked-directories = true;
          colored-stats = true;
          bell-style = "none";
        };
        bindings = {
          "\\e[A" = "history-search-backward";
          "\\e[B" = "history-search-forward";
        };
      };

      # ===================== Git =====================
      programs.git.settings = {
        init.defaultBranch = "main";
        pull.rebase = true;
        fetch.prune = true;
        merge.conflictstyle = "zdiff3";
        diff.algorithm = "histogram";
        diff.colorMoved = "default";
        rerere.enabled = true;
        rebase.autoStash = true;
        branch.sort = "-committerdate";
        tag.sort = "version:refname";
        log.date = "iso";
        column.ui = "auto";
        help.autocorrect = "prompt";
        alias = {
          lg = "log --oneline --graph --decorate --all";
          last = "log -1 --stat";
          unstage = "restore --staged";
          undo = "reset --soft HEAD~1";
          who = "shortlog -sn";
          changed = "diff --name-only";
        };
      };

      # easier to read git diffs
      programs.delta = {
        enable = true;
        enableGitIntegration = true;
        options = {
          light = true;
          line-numbers = true;
          navigate = true;
          side-by-side = false;
        };
      };

      # ===================== Tmux =====================
      programs.tmux = {
        enable = true;
        mouse = true;
        baseIndex = 1;
        historyLimit = 20000;
        keyMode = "vi";
        escapeTime = 10;
        prefix = "C-a";
        terminal = "tmux-256color";
        clock24 = false;
        customPaneNavigationAndResize = true;
        aggressiveResize = true;
        plugins = with pkgs.tmuxPlugins; [
          sensible
          yank
          resurrect
        ];
        extraConfig = ''
          # split with keys that look like the split
          bind | split-window -h -c "#{pane_current_path}"
          bind - split-window -v -c "#{pane_current_path}"
          bind c new-window -c "#{pane_current_path}"
          bind r source-file ~/.config/tmux/tmux.conf \; display "Reloaded"
          set -g renumber-windows on
          set -g status-style "bg=#ebe5d8,fg=#1c1c1c"
          set -g window-status-current-style "bg=#d6cbb5,fg=#1c1c1c,bold"
          set -g pane-border-style "fg=#c0c0c0"
          set -g pane-active-border-style "fg=#1c1c1c"
          set -g message-style "bg=#ffffff,fg=#1c1c1c"
        '';
      };

      # ===================== Neovim =====================
      programs.nixvim = _: {
        opts = {
          cursorline = true;
          scrolloff = 6;
          sidescrolloff = 8;
          wrap = false;
          linebreak = true;
          breakindent = true;
          smartindent = true;
          updatetime = 250;
          timeoutlen = 400;
          mouse = "a";
          showmode = false;
          confirm = true;
          inccommand = "split";
          list = true;
          listchars = "tab:» ,trail:·,nbsp:␣";
          swapfile = false;
        };

        plugins.telescope = {
          enable = true;
          keymaps = {
            "<leader>ff" = "find_files";
            "<leader>fg" = "live_grep";
            "<leader>fb" = "buffers";
            "<leader>fh" = "help_tags";
            "<leader>fr" = "oldfiles";
            "<leader>fd" = "diagnostics";
          };
        };
        plugins.gitsigns.enable = true;
        plugins.which-key.enable = true;
        plugins.comment.enable = true;
        plugins.nvim-autopairs.enable = true;
        plugins.indent-blankline.enable = true;
        plugins.nvim-surround.enable = true;

        keymaps = [
          {
            mode = "n";
            key = "<leader>w";
            action = "<cmd>write<cr>";
            options.desc = "Save";
          }
          {
            mode = "n";
            key = "<leader>q";
            action = "<cmd>quit<cr>";
            options.desc = "Quit";
          }
          {
            mode = "n";
            key = "<Esc>";
            action = "<cmd>nohlsearch<cr>";
            options.desc = "Clear search highlight";
          }
          {
            mode = "n";
            key = "<leader>sv";
            action = "<cmd>vsplit<cr>";
            options.desc = "Split side by side";
          }
          {
            mode = "n";
            key = "<leader>sh";
            action = "<cmd>split<cr>";
            options.desc = "Split top and bottom";
          }
          {
            mode = "n";
            key = "<S-l>";
            action = "<cmd>bnext<cr>";
            options.desc = "Next file";
          }
          {
            mode = "n";
            key = "<S-h>";
            action = "<cmd>bprevious<cr>";
            options.desc = "Previous file";
          }
          {
            mode = "n";
            key = "<leader>x";
            action = "<cmd>bdelete<cr>";
            options.desc = "Close file";
          }
          {
            mode = "v";
            key = "<";
            action = "<gv";
            options.desc = "Indent left and stay selected";
          }
          {
            mode = "v";
            key = ">";
            action = ">gv";
            options.desc = "Indent right and stay selected";
          }
          {
            mode = "v";
            key = "J";
            action = ":m '>+1<cr>gv=gv";
            options.desc = "Move lines down";
          }
          {
            mode = "v";
            key = "K";
            action = ":m '<-2<cr>gv=gv";
            options.desc = "Move lines up";
          }
        ];

        autoCmd = [
          {
            event = "TextYankPost";
            callback.__raw = "function() vim.hl.on_yank() end";
            desc = "Flash copied text";
          }
          {
            event = "BufReadPost";
            command = "silent! normal! g`\"";
            desc = "Return to the last position";
          }
        ];
      };

      # ===================== Daily config backup =====================
      systemd.user.services.config-backup = {
        Unit.Description = "Copy the NixOS config to ~/Backups";
        Service = {
          Type = "oneshot";
          ExecStart = "${pkgs.writeShellScript "config-backup" ''
            set -eu
            base="$HOME/Backups/nixos"
            today="$base/$(${pkgs.coreutils}/bin/date +%F)"
            ${pkgs.coreutils}/bin/mkdir -p "$today"
            ${pkgs.coreutils}/bin/cp -r /etc/nixos/. "$today/"
            ${pkgs.coreutils}/bin/ls -1d "$base"/* \
              | ${pkgs.coreutils}/bin/head -n -14 \
              | while read -r old; do ${pkgs.coreutils}/bin/rm -rf "$old"; done
          ''}";
        };
      };
      systemd.user.timers.config-backup = {
        Unit.Description = "Daily NixOS config backup";
        Timer = {
          OnCalendar = "daily";
          Persistent = true;
        };
        Install.WantedBy = [ "timers.target" ];
      };
    };

  shaonishosExtras = { pkgs, ... }: {
    home.packages = with pkgs; [
      # command line
      bc
      rename
      pandoc
      markdownlint-cli2
      psmisc
      watchexec
      entr
      pv
      ansifilter
      qrencode
      babashka
      ueberzugpp
      unrar

      # apps
      woomer
      easyeffects
      scrcpy
      android-tools
      # ghidra jadx nmap mitmproxy android-tools
    ];

    services.kdeconnect.enable = true; # runs in the background
    programs.bat.enable = true;
    programs.fzf = {
      enable = true;
      enableZshIntegration = true;
      historyWidget.command = ""; # Atuin handles Ctrl+R
    };
    programs.atuin = {
      enable = true; # better Ctrl+R history search
      enableZshIntegration = true;
      flags = [ "--disable-up-arrow" ];
    };
  };

  # ===== Spotify: best audio + 32-bit + Spotify Connect =====
  shaonishosSpotify = _: {
    hardware.graphics.enable32Bit = true;
    services.pipewire = {
      alsa.support32Bit = true;
      wireplumber.enable = true;
      # follow the song's own sample rate, so there is less resampling
      extraConfig.pipewire."92-shaonishos-rates" = {
        "context.properties" = {
          "default.clock.rate" = 44100;
          "default.clock.allowed-rates" = [
            44100
            48000
            88200
            96000
          ];
        };
      };
      # better quality when resampling does happen
      extraConfig.pipewire-pulse."92-shaonishos-resample" = {
        "stream.properties"."resample.quality" = 10;
      };
      extraConfig.client."92-shaonishos-resample" = {
        "stream.properties"."resample.quality" = 10;
      };
    };
    # find phones and speakers on your Wi-Fi
    networking.firewall.allowedTCPPorts = [
      57621
      8765
    ];
    networking.firewall.allowedUDPPorts = [ 5353 ];
  };

  # ===== ytdl: download a video and re-encode it =====
  shaonishosYtdl = { pkgs, ... }: {
    environment.systemPackages = [
      (pkgs.writeShellApplication {
        name = "ytdl";
        runtimeInputs = [
          pkgs.yt-dlp
          pkgs.ffmpeg
        ];
        text = ''
          directory="$HOME/Videos/ytdl"
          mkdir -p "$directory"
          echo "(downloading to $directory)"
          cd "$directory"

          read -r -p "Video URL: " URL
          if [[ -z "$URL" ]]; then
            echo "no URL given"
            exit 1
          fi

          read -r -p "File name (without extension): " VIDNAME
          if [[ -z "$VIDNAME" ]]; then
            echo "no file name given"
            exit 1
          fi

          if ! yt-dlp -f "bv*+ba/b" --merge-output-format mkv -o "tmp_$VIDNAME.mkv" "$URL"; then
            echo "aborting because yt-dlp failed"
            exit 1
          fi

          ffmpeg -i "tmp_$VIDNAME.mkv" \
            -c:v libsvtav1 -preset 8 -crf 24 \
            -pix_fmt yuv420p \
            -c:a pcm_s16le \
            "$VIDNAME.mkv"

          rm "tmp_$VIDNAME.mkv"
        '';
      })
    ];
  };

  # ===== Keys: frosted keybinding cheat sheet (Mod+/) =====
  shaonishosKeys =
    { pkgs, ... }:
    let
      g = title: keys: { inherit title keys; };
      groups = [
        (g "Apps" [
          [
            "Super Space"
            "Launcher"
          ]
          [
            "Super Return"
            "Kitty"
          ]
          [
            "Super B"
            "Chrome"
          ]
          [
            "Super E"
            "Files (Luciole)"
          ]
          [
            "Super Y"
            "Yazi"
          ]
          [
            "Super Alt W"
            "Web search"
          ]
          [
            "Super /"
            "This cheat sheet"
          ]
        ])
        (g "Windows" [
          [
            "Super Q"
            "Close window"
          ]
          [
            "Super H / L"
            "Focus left / right"
          ]
          [
            "Super J / K"
            "Focus down / up, then workspace"
          ]
          [
            "Super Ctrl H J K L"
            "Move window"
          ]
          [
            "Super Shift H / L"
            "Move window left / right"
          ]
          [
            "Super Shift J / K"
            "Send window to workspace down / up"
          ]
          [
            "Alt Scroll"
            "Zoom screen (Alt middle click: off)"
          ]
          [
            "Super R"
            "Cycle widths"
          ]
          [
            "Super F"
            "Maximize column"
          ]
          [
            "Super M"
            "Maximize to edges"
          ]
          [
            "Super Shift F"
            "Fullscreen"
          ]
          [
            "Super C"
            "Center column"
          ]
          [
            "Super V"
            "Toggle floating"
          ]
          [
            "Super [ / ]"
            "Stack / unstack"
          ]
          [
            "Super W"
            "Tabbed column"
          ]
          [
            "Super - / ="
            "Narrower / wider"
          ]
          [
            "Super Shift T"
            "Solid / glass window"
          ]
        ])
        (g "Workspaces" [
          [
            "Super O"
            "Overview"
          ]
          [
            "Alt Tab"
            "Switch windows"
          ]
          [
            "Super 1-9"
            "Go to workspace"
          ]
          [
            "Super Ctrl 1-9"
            "Move column to workspace"
          ]
          [
            "Super U / I"
            "Workspace down / up"
          ]
        ])
        (g "System" [
          [
            "Super S"
            "Control center"
          ]
          [
            "Super ,"
            "Settings"
          ]
          [
            "Super Ctrl Q"
            "Lock"
          ]
          [
            "Super Shift E"
            "Quit Niri"
          ]
          [
            "Super Shift P"
            "Screens off"
          ]
          [
            "Super Shift 3"
            "Screenshot screen"
          ]
          [
            "Super Shift 4"
            "Screenshot area"
          ]
          [
            "Super Alt Up / Down"
            "Brightness"
          ]
          [
            "Volume keys"
            "Volume / mute"
          ]
        ])
        (g "Languages" [
          [
            "Super Alt Space"
            "Next language"
          ]
          [
            "Super Alt E"
            "English"
          ]
          [
            "Super Alt B"
            "Bangla"
          ]
          [
            "Super Alt J"
            "Japanese"
          ]
        ])
        (g "Neovim" [
          [
            "Space c a"
            "Code action"
          ]
          [
            "Space c f"
            "Fix and format"
          ]
          [
            "Space c x"
            "Remove unused code"
          ]
          [
            "Ctrl H J K L"
            "Move between splits"
          ]
          [
            "Tab"
            "Accept completion"
          ]
          [
            "i / Esc"
            "Insert / normal mode"
          ]
          [
            ":w / :q"
            "Save / quit"
          ]
          [
            "u / Ctrl R"
            "Undo / redo"
          ]
        ])
        (g "Yazi" [
          [
            "g m"
            "Go to media"
          ]
          [
            "g r"
            "Go to git root"
          ]
          [
            "g n"
            "Go to NixOS config"
          ]
          [
            "H / L"
            "Back / forward"
          ]
          [
            "b y"
            "Copy files to clipboard"
          ]
          [
            "y / x / p"
            "Copy / cut / paste"
          ]
          [
            "a / r / d"
            "Create / rename / trash"
          ]
          [
            "Space"
            "Select"
          ]
          [
            "."
            "Hidden files"
          ]
          [
            "q"
            "Quit"
          ]
        ])
        (g "Kitty" [
          [
            "Ctrl Shift C / V"
            "Copy / paste"
          ]
          [
            "Ctrl Shift T"
            "New tab"
          ]
          [
            "Ctrl Shift Enter"
            "New split"
          ]
          [
            "Ctrl Shift W"
            "Close split"
          ]
        ])
        (g "Tmux (Ctrl B first)" [
          [
            "c"
            "New window"
          ]
          [
            "%"
            "Split side by side"
          ]
          [
            "\""
            "Split top and bottom"
          ]
          [
            "d"
            "Detach"
          ]
        ])
      ];

      qml = pkgs.writeText "keycheat.qml" ''
        import QtQuick
        import Quickshell
        import Quickshell.Wayland

        ShellRoot {
          PanelWindow {
            id: win
            property var groups: ${builtins.toJSON groups}
            property var shown: {
              const q = search.text.toLowerCase()
              return groups.map(g => ({ title: g.title, keys: g.keys.filter(k =>
                (g.title + " " + k[0] + " " + k[1]).toLowerCase().includes(q)) }))
                .filter(g => g.keys.length > 0)
            }
            color: "transparent"
            implicitWidth: Math.min(1100, screen.width - 80)
            implicitHeight: screen.height - 120
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "keycheat"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            Rectangle {
              anchors.fill: parent
              radius: 26
              color: "#8cf7f4ed"
              border.color: "#d0ffffff"
              border.width: 1

              TextInput {
                id: search
                x: 32; y: 24; width: parent.width - 64
                focus: true
                font.pixelSize: 26
                color: "#1c1c1c"
                onTextChanged: list.contentY = 0
                Keys.onEscapePressed: Qt.quit()
                Keys.onDownPressed: list.contentY = Math.min(list.contentY + 80, Math.max(0, list.contentHeight - list.height))
                Keys.onUpPressed: list.contentY = Math.max(list.contentY - 80, 0)
                Text { visible: !search.text; text: "Search keys…"; font: search.font; color: "#80333333" }
              }

              Flickable {
                id: list
                anchors { fill: parent; topMargin: 76; margins: 24 }
                clip: true
                contentHeight: cols.height
                boundsBehavior: Flickable.StopAtBounds

                Row {
                  id: cols
                  spacing: 16
                  Repeater {
                    model: 2
                    Column {
                      id: col
                      required property int index
                      width: (list.width - 16) / 2
                      spacing: 16
                      Repeater {
                        model: win.shown.filter((g, i) => i % 2 === col.index)
                        Rectangle {
                          id: card
                          required property var modelData
                          width: col.width
                          height: body.height + 28
                          radius: 18
                          color: "#73ffffff"
                          border.color: "#a0ffffff"
                          Column {
                            id: body
                            x: 16; y: 14
                            width: parent.width - 32
                            spacing: 8
                            Text { text: card.modelData.title; font.pixelSize: 18; font.bold: true; color: "#1c1c1c" }
                            Repeater {
                              model: card.modelData.keys
                              Item {
                                id: line
                                required property var modelData
                                width: body.width
                                height: Math.max(26, label.implicitHeight)
                                Text {
                                  id: label
                                  anchors.verticalCenter: parent.verticalCenter
                                  width: parent.width - cap.width - 10
                                  wrapMode: Text.WordWrap
                                  text: line.modelData[1]
                                  font.pixelSize: 14
                                  color: "#333333"
                                }
                                Rectangle {
                                  id: cap
                                  anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                  width: combo.implicitWidth + 18
                                  height: 24
                                  radius: 7
                                  color: "#d9ffffff"
                                  border.color: "#30000000"
                                  Text { id: combo; anchors.centerIn: parent; text: line.modelData[0]; font.pixelSize: 13; color: "#1c1c1c" }
                                }
                              }
                            }
                          }
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        }
      '';

      keys = pkgs.writeShellScriptBin "keys" ''
        ${pkgs.procps}/bin/pkill -f 'keycheat[.]qml' || exec ${pkgs.quickshell}/bin/quickshell -p ${qml}
      '';
    in
    {
      home-manager.users.shaonishos = {
        home.packages = [ keys ];
        wayland.windowManager.niri.settings = {
          binds."Mod+Slash".spawn = "${keys}/bin/keys";
          _children = [
            {
              layer-rule = {
                match._props.namespace = "^keycheat$";
                geometry-corner-radius = 26;
                background-effect = {
                  blur = true;
                  xray = false;
                };
              };
            }
          ];
        };
      };
    };

  # ===== Screen zoom: Alt + scroll (disabled) =====
  shaonishosZoom = _: {
    home-manager.users.shaonishos.wayland.windowManager.niri.settings.binds = {
      "Alt+WheelScrollUp" = {
        _props.cooldown-ms = 40;
        spawn-sh = "true";
      };
      "Alt+WheelScrollDown" = {
        _props.cooldown-ms = 40;
        spawn-sh = "true";
      };
      "Alt+MouseMiddle".spawn-sh = "true";
    };
  };

  # ===== MangoWC (uses Noctalia) =====
  shaonishosWMs =
    { pkgs, lib, ... }:
    let
      wmSession = pkgs.writeShellScriptBin "wm-session" ''
        dbus-update-activation-environment --systemd WAYLAND_DISPLAY DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE
        systemctl --user reset-failed
        systemctl --user stop wm-session.target
        systemctl --user start wm-session.target
        fcitx5 -d -r
        exec noctalia
      '';

      wmShot = pkgs.writeShellScriptBin "wm-shot" ''
        dir="$HOME/Pictures/Screenshots"
        mkdir -p "$dir"
        file="$dir/$(date '+%Y-%m-%d %H-%M-%S').png"
        if [ "$1" = area ]; then
          area=$(${lib.getExe pkgs.slurp}) || exit 0
          ${lib.getExe pkgs.grim} -g "$area" "$file"
        else
          ${lib.getExe pkgs.grim} "$file"
        fi
        ${pkgs.wl-clipboard}/bin/wl-copy --type image/png < "$file"
      '';

      wmLang = pkgs.writeShellScriptBin "wm-lang" ''
        im="$1"
        if [ "$im" = next ]; then
          case "$(fcitx5-remote -n)" in
            keyboard-us) im=openbangla ;;
            openbangla) im=mozc ;;
            *) im=keyboard-us ;;
          esac
        fi
        fcitx5-remote -s "$im"
        ${pkgs.libnotify}/bin/notify-send -t 1500 "Keyboard" "$im"
      '';

      wlrPortal = {
        default = [ "gtk" ];
        "org.freedesktop.impl.portal.ScreenCast" = [ "wlr" ];
        "org.freedesktop.impl.portal.Screenshot" = [ "wlr" ];
        "org.freedesktop.impl.portal.Secret" = [ "gnome-keyring" ];
        "org.freedesktop.impl.portal.FileChooser" = [
          "luciole"
          "gtk"
        ];
      };

      hex = color: "0x" + lib.removePrefix "#" color + "ff";

      # Mango rejects indented lines
      clean = text: lib.concatMapStringsSep "\n" lib.trim (lib.splitString "\n" text);

      mangoTags = lib.concatMapStrings (n: ''
        bind=SUPER,${toString n},view,${toString n},0
        bind=SUPER+CTRL,${toString n},tag,${toString n},0
        tag_rule=id:${toString n},layout_name:scroller
      '') (lib.range 1 9);

      mangoConfig = ''
        exec_once=wm-session

        # environment
        env=GDK_BACKEND,wayland,x11
        env=QT_QPA_PLATFORM,wayland;xcb
        env=SDL_VIDEODRIVER,wayland
        env=CLUTTER_BACKEND,wayland
        env=QT_QPA_PLATFORMTHEME,gtk3
        env=QT_WAYLAND_DISABLE_WINDOWDECORATION,1
        env=QT_AUTO_SCREEN_SCALE_FACTOR,1
        env=MOZ_ENABLE_WAYLAND,1
        env=MOZ_DBUS_REMOTE,1
        env=_JAVA_AWT_WM_NONREPARENTING,1
        env=XMODIFIERS,@im=fcitx

        # keyboard, trackpad, mouse
        repeat_rate=25
        repeat_delay=600
        numlock_on=0
        xkb_rules_layout=us
        disable_trackpad=0
        tap_to_click=1
        tap_and_drag=1
        drag_lock=1
        trackpad_natural_scrolling=1
        trackpad_disable_while_typing=1
        trackpad_left_handed=0
        trackpad_middle_button_emulation=0
        swipe_min_threshold=1
        mouse_natural_scrolling=0
        cursor_theme=WhiteSur-cursors
        cursor_size=24

        # overview and behaviour
        hotarea_size=10
        enable_hotarea=1
        hotarea_corner=0
        overview_gap_inner=5
        overview_gap_outer=30
        overcircle_center_ratio=0.5
        no_border_when_single=0
        axis_bind_apply_timeout=150
        focus_on_activate=1
        idle_inhibit_ignore_visible=0
        sloppy_focus=1
        warp_cursor=1
        focus_cross_monitor=1
        exchange_cross_monitor=1
        focus_direction_only_zone_overlap=0
        focus_cross_tag=0
        enable_floating_snap=0
        snap_distance=30
        drag_tile_to_tile=1

        # layouts
        scroller_structs=0
        scroller_default_proportion=1.0
        scroller_default_proportion_single=1.0
        scroller_proportion_preset=0.333,0.5,0.667,1.0
        scroller_focus_center=0
        scroller_prefer_center=0
        edge_scroller_pointer_focus=1
        edge_scroller_focus_allow_speed=0.0
        new_is_master=1
        default_master_factor=0.55
        default_master_count=1
        tag_num=9
        smart_gaps=0
        dwindle_smart_split=0
        dwindle_drop_simple_split=1
        dwindle_manual_split=0
        dwindle_horizontal_split=1
        dwindle_vertical_split=1
        dwindle_preserve_split=0
        circle_layout=scroller,tile,fair,deck,vertical_tile

        # sizes
        border_px=3
        border_radius=8
        no_radius_when_single=0
        gap_inner_horizontal=6
        gap_inner_vertical=6
        gap_outer_horizontal=6
        gap_outer_vertical=6
        scratchpad_width_ratio=0.8
        scratchpad_height_ratio=0.9

        # your colors
        root_color=${hex c.beige}
        border_color=0x8a8a8aff
        focus_color=${hex c.black}
        maximized_screen_color=${hex c.black}
        urgent_color=${hex c.black}
        split_color=${hex c.dark}
        drop_color=0xd6cbb580
        scratchpad_color=${hex c.grey}
        global_color=${hex c.grey}
        overlay_color=${hex c.dark}

        # frosted glass (lower passes to 3 if it lags)
        focused_opacity=1.0
        unfocused_opacity=1.0
        shadows=0
        layer_shadows=0
        blur=1
        blur_layer=1
        blur_optimized=1
        blur_params_num_passes=5
        blur_params_radius=5
        blur_params_noise=0.03
        blur_params_saturation=2.0
        blur_params_brightness=1.0
        blur_params_contrast=1.0

        # animations
        animations=1
        layer_animations=1
        animation_type_open=zoom
        animation_type_close=zoom
        animation_fade_in=1
        animation_fade_out=1
        tag_animation_direction=0
        zoom_initial_ratio=0.5
        zoom_end_ratio=0.8
        fade_in_begin_opacity=1
        fade_out_begin_opacity=1
        animation_duration_move=600
        animation_duration_open=600
        animation_duration_tag=700
        animation_duration_close=500
        animation_duration_focus=700
        animation_curve_open=0.1,0.8,0.24,1
        animation_curve_move=0.1,0.8,0.24,1
        animation_curve_tag=0.1,0.8,0.24,1
        animation_curve_close=0.1,0.8,0.24,1
        animation_curve_focus=0.1,0.8,0.24,1
        animation_curve_opacity_fade_out=0.1,0.8,0.24,1
        animation_curve_opacity_fade_in=0.1,0.8,0.24,1

        # window and layer rules
        window_rule=is_floating:1,width:1700,height:1100,app_id:^yazi-explorer$
        window_rule=is_floating:1,width:1000,height:600,app_id:^wiremix$
        window_rule=is_floating:1,width:1200,height:600,app_id:^bluetuith$
        window_rule=is_floating:1,app_id:^dev\.noctalia\.Noctalia$
        layer_rule=layer_name:^selection$,no_animation:1,no_blur:1

        # apps
        bind=SUPER,space,spawn_shell,noctalia msg panel-toggle launcher
        bind=SUPER,Return,spawn,kitty
        bind=SUPER,t,spawn,kitty
        bind=SUPER,b,spawn,google-chrome-stable
        bind=SUPER,e,spawn,luciole
        bind=SUPER,y,spawn_shell,kitty --class=yazi-explorer -e yazi "$HOME"
        bind=SUPER+ALT,w,spawn,web-search
        bind=SUPER,slash,spawn,keys
        bind=SUPER+SHIFT,p,spawn,hyprpicker -a

        # noctalia
        bind=SUPER,s,spawn_shell,noctalia msg panel-toggle control-center
        bind=SUPER,p,spawn_shell,noctalia msg panel-toggle session
        bind=SUPER,w,spawn_shell,noctalia msg panel-toggle wallpaper
        bind=SUPER+ALT,c,spawn_shell,noctalia msg panel-toggle clipboard
        bind=SUPER,comma,spawn_shell,noctalia msg settings-toggle
        bind=SUPER+CTRL,q,spawn_shell,noctalia msg session lock
        bind=SUPER+ALT,l,spawn_shell,noctalia msg session lock

        # media keys
        bind=NONE,XF86AudioPlay,spawn,playerctl play-pause
        bind=NONE,XF86AudioStop,spawn,playerctl stop
        bind=NONE,XF86AudioPrev,spawn,playerctl previous
        bind=NONE,XF86AudioNext,spawn,playerctl next
        bind=NONE,XF86AudioRaiseVolume,spawn_shell,noctalia msg volume-up
        bind=NONE,XF86AudioLowerVolume,spawn_shell,noctalia msg volume-down
        bind=NONE,XF86AudioMute,spawn_shell,noctalia msg volume-mute
        bind=NONE,XF86AudioMicMute,spawn_shell,wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle
        bind=NONE,XF86MonBrightnessUp,spawn_shell,noctalia msg brightness-up
        bind=NONE,XF86MonBrightnessDown,spawn_shell,noctalia msg brightness-down
        bind=SUPER+ALT,Up,spawn_shell,noctalia msg brightness-up
        bind=SUPER+ALT,Down,spawn_shell,noctalia msg brightness-down

        # language
        bind=SUPER+ALT,space,spawn,wm-lang next
        bind=SUPER+ALT,e,spawn,wm-lang keyboard-us
        bind=SUPER+ALT,b,spawn,wm-lang openbangla
        bind=SUPER+ALT,j,spawn,wm-lang mozc

        # screenshots
        bind=SUPER+SHIFT,3,spawn,wm-shot screen
        bind=SUPER+SHIFT,4,spawn,wm-shot area
        bind=SUPER+SHIFT,s,spawn,wm-shot area
        bind=SUPER+CTRL+SHIFT,s,spawn,wm-shot screen
        bind=NONE,Print,spawn,wm-shot area
        bind=CTRL,Print,spawn,wm-shot screen

        # windows
        bind=SUPER,q,killclient
        bind=SUPER,o,toggleoverview
        bind=SUPER,Tab,switcher,all_next
        bind=ALT,Tab,switcher,all_next
        bind=SUPER+ALT,Tab,togglejump
        bind=SUPER,v,togglefloating
        bind=SUPER,f,set_proportion,1.0
        bind=SUPER+SHIFT,f,togglefullscreen
        bind=SUPER,m,togglemaximizescreen
        bind=SUPER+SHIFT,m,minimized
        bind=SUPER+SHIFT,i,restore_minimized
        bind=SUPER+SHIFT,z,toggle_scratchpad
        bind=SUPER+CTRL,g,toggleglobal
        bind=SUPER+SHIFT,period,tag_special_silent
        bind=SUPER+CTRL,period,toggle_special_tag
        bind=SUPER,c,centerwin

        # layouts and sizes
        bind=SUPER,n,switch_layout
        bind=SUPER+ALT,s,setlayout,scroller
        bind=SUPER+ALT,t,setlayout,tile
        bind=SUPER+ALT,f,setlayout,fair
        bind=SUPER+ALT,d,setlayout,deck
        bind=SUPER+ALT,v,setlayout,vertical_tile
        bind=SUPER,r,switch_proportion_preset
        bind=SUPER+CTRL,r,set_proportion,0.5
        bind=SUPER,minus,resizewin,-200,+0
        bind=SUPER,equal,resizewin,+200,+0
        bind=SUPER+SHIFT,minus,resizewin,+0,-200
        bind=SUPER+SHIFT,equal,resizewin,+0,+200
        bind=SUPER+CTRL+SHIFT,Up,resizewin,+0,-50
        bind=SUPER+CTRL+SHIFT,Down,resizewin,+0,+50
        bind=SUPER+CTRL+SHIFT,Left,resizewin,-50,+0
        bind=SUPER+CTRL+SHIFT,Right,resizewin,+50,+0
        bind=SUPER+CTRL,minus,incgaps,-1
        bind=SUPER+CTRL,equal,incgaps,1
        bind=SUPER+SHIFT,g,togglegaps
        bind=SUPER,bracketleft,scroller_stack,left
        bind=SUPER,bracketright,scroller_stack,right
        bind=SUPER,period,scroller_stack,right

        # focus
        bind=SUPER,h,focusdir,left
        bind=SUPER,l,focusdir,right
        bind=SUPER,j,focus_window_or_workspace,down
        bind=SUPER,k,focus_window_or_workspace,up
        bind=SUPER,Left,focusdir,left
        bind=SUPER,Right,focusdir,right
        bind=SUPER,Down,focus_window_or_workspace,down
        bind=SUPER,Up,focus_window_or_workspace,up
        axisbind=SUPER+CTRL,UP,focusstack,prev
        axisbind=SUPER+CTRL,DOWN,focusstack,next

        # move
        bind=SUPER+CTRL,h,exchange_client,left
        bind=SUPER+CTRL,l,exchange_client,right
        bind=SUPER+CTRL,j,exchange_client,down
        bind=SUPER+CTRL,k,exchange_client,up
        bind=SUPER+CTRL,Left,exchange_client,left
        bind=SUPER+CTRL,Right,exchange_client,right
        bind=SUPER+CTRL,Down,exchange_client,down
        bind=SUPER+CTRL,Up,exchange_client,up
        bind=SUPER+SHIFT,h,exchange_client,left
        bind=SUPER+SHIFT,l,exchange_client,right
        bind=SUPER+SHIFT,Left,exchange_client,left
        bind=SUPER+SHIFT,Right,exchange_client,right
        bind=SUPER+SHIFT,Up,exchange_client,up
        bind=SUPER+SHIFT,Down,exchange_client,down
        bind=SUPER+SHIFT,j,tagtoright,0
        bind=SUPER+SHIFT,k,tagtoleft,0
        bind=SUPER+ALT,Left,tagmon,left
        bind=SUPER+ALT,Right,tagmon,right

        # workspaces
        bind=SUPER,Page_Down,viewtoright,0
        bind=SUPER,Page_Up,viewtoleft,0
        bind=SUPER,u,viewtoright,0
        bind=SUPER,i,viewtoleft,0
        bind=SUPER+CTRL,u,tagtoright,0
        bind=SUPER+CTRL,i,tagtoleft,0
        axisbind=SUPER,DOWN,viewtoright
        axisbind=SUPER,UP,viewtoleft

        # mouse and touchpad
        mousebind=SUPER,btn_left,moveresize,curmove
        mousebind=SUPER,btn_right,moveresize,curresize
        gesturebind=none,left,3,focusdir,left
        gesturebind=none,right,3,focusdir,right
        gesturebind=none,up,3,focusdir,up
        gesturebind=none,down,3,focusdir,down
        gesturebind=none,left,4,viewtoleft
        gesturebind=none,right,4,viewtoright
        gesturebind=none,up,4,toggleoverview
        gesturebind=none,down,4,toggleoverview

        # session
        bind=SUPER+SHIFT,r,reload_config
        bind=SUPER+SHIFT,e,quit
        bind=CTRL+ALT,Delete,quit

        ${mangoTags}
      '';
    in
    {
      programs.mango.enable = true;

      environment.systemPackages = [
        wmSession
        wmShot
        wmLang
        pkgs.playerctl
        pkgs.hyprpicker
      ];

      xdg.portal = {
        wlr.enable = true;
        config.mango = lib.mkForce wlrPortal;
      };

      home-manager.users.shaonishos = {
        xdg.portal = {
          extraPortals = [ pkgs.xdg-desktop-portal-wlr ];
          config.mango = wlrPortal;
        };

        systemd.user.targets.wm-session.Unit = {
          Description = "Mango session";
          BindsTo = [ "graphical-session.target" ];
          Wants = [ "graphical-session-pre.target" ];
          After = [ "graphical-session-pre.target" ];
        };

        xdg.configFile."mango/config.conf".text = clean mangoConfig;
      };
    };
in
{
  imports = [
    ./hardware-configuration.nix
    inputs.nix-index-database.nixosModules.nix-index
    shaonishosSystem
    shaonishosBig
    shaonishosMore
    shaonishosApps
    shaonishosSwitches
    shaonishosToolsSystem
    shaonishosJar
    shaonishosBuddy
    shaonishosSpotify
    shaonishosYtdl
    shaonishosKeys
    shaonishosZoom
    shaonishosMoreStuff
    shaonishosWMs
  ];

  # ===== Nix =====
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];
  nixpkgs.hostPlatform = "x86_64-linux";
  nixpkgs.config.allowUnfree = true;

  # ===== Boot =====
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # ===== Hardware and firmware =====
  hardware.enableAllFirmware = true;
  hardware.cpu.intel.updateMicrocode = true;
  hardware.graphics.enable = true;
  hardware.bluetooth.enable = true;
  zramSwap.enable = true;

  # ===== Network =====
  networking.hostName = "shaonishos";
  networking.networkmanager.enable = true;

  # ===== Locale and time =====
  time.timeZone = "Asia/Dhaka";
  i18n.defaultLocale = "en_US.UTF-8";

  # ===== Fonts: Iosevka Medium everywhere =====
  fonts.packages = [ pkgs.iosevka-bin ];
  fonts.fontconfig.defaultFonts = {
    monospace = [ "Iosevka" ];
    sansSerif = [ "Iosevka" ];
    serif = [ "Iosevka" ];
  };
  # Hide the Regular weight, so normal text falls to Medium (bold stays bold)
  fonts.fontconfig.localConf = ''
    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
    <fontconfig>
      <selectfont>
        <rejectfont>
          <pattern>
            <patelt name="family"><string>Iosevka</string></patelt>
            <patelt name="weight"><const>regular</const></patelt>
          </pattern>
        </rejectfont>
      </selectfont>
    </fontconfig>
  '';

  # ===== TTY colors (the TTY cannot use Iosevka) =====
  console.colors = [
    "f7f4ed"
    "4a4a4a"
    "555555"
    "6b6251"
    "3d3d3d"
    "5c5c5c"
    "505050"
    "1c1c1c"
    "77736a"
    "333333"
    "444444"
    "554d3f"
    "2b2b2b"
    "4a4a4a"
    "3d3d3d"
    "000000"
  ];

  # ===== Chrome theme color =====
  programs.chromium = {
    enable = true; # only writes policies; Google Chrome reads them too
    extraOpts.BrowserThemeColor = "#d6cbb5";
  };

  # ===== Audio =====
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };

  # ===== Login manager (greetd + Noctalia Greeter) =====
  services.displayManager.noctalia-greeter = {
    enable = true;
    cursorTheme = {
      package = pkgs.whitesur-cursors;
      name = "WhiteSur-cursors";
    };
    settings = {
      keyboard.layout = "us";
      clock = {
        time_format = "{:%I:%M %p}"; # 12-hour
        date_format = "%A, %d %B %Y";
      };
      appearance = {
        scheme = "Synced";
        theme_mode = "light";
        font_family = "Iosevka";
        corner_radius_scale = 1.6;
        wallpaper = {
          path = "${wallpaper}/wallpaper.png";
          fill_mode = "crop";
          blur = 0.6;
          tint = 0.2;
        };
        palette = {
          primary = "#333333";
          on_primary = "#ffffff";
          secondary = "#6b6251";
          on_secondary = "#ffffff";
          tertiary = "#666666";
          on_tertiary = "#ffffff";
          error = "#000000";
          on_error = "#ffffff";
          surface = "#f7f4ed";
          on_surface = "#1c1c1c";
          surface_variant = "#ebe5d8";
          on_surface_variant = "#333333";
          outline = "#c0c0c0";
          shadow = "#c0c0c0";
          hover = "#d6cbb5";
          on_hover = "#1c1c1c";
        };
      };
    };
  };

  # ===== Niri =====
  programs.niri.enable = true;
  programs.niri.useNautilus = false;

  # Luciole as the Open / Save dialog for apps
  xdg.portal = {
    extraPortals = [
      luciole
      pkgs.xdg-desktop-portal-gtk
    ];
    config.niri = portalChoice;
  };
  environment.sessionVariables.GTK_USE_PORTAL = "1";
  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  # Trash, drives and network places in Files (the "Finder")
  services.gvfs.enable = true;

  # ===== Services used by Noctalia =====
  services.upower.enable = true;
  services.power-profiles-daemon.enable = true;

  # ===== Portals for Home Manager =====
  environment.pathsToLink = [
    "/share/applications"
    "/share/xdg-desktop-portal"
  ];

  # ===== Zsh as the default shell =====
  programs.zsh.enable = true;
  users.defaultUserShell = pkgs.zsh;
  users.users.shaonishos.shell = pkgs.zsh;

  # ===== Command-line tools: GNU + uutils (Rust) + extras =====
  # GNU stays the default; uutils coreutils are available as uutils-ls, uutils-cp, ...
  environment.systemPackages =
    (with pkgs; [
      coreutils-full
      util-linux
      findutils
      diffutils
      procps
      gnused
      gnutar
      gnugrep
      gawk
      gzip
      bzip2
      xz
      zstd
      zip
      unzip
      p7zip
      curl
      wget
      rsync
      openssh
      ripgrep
      fd
      eza
      fzf
      jq
      yq-go
      tree
      file
      which
      btop
      fastfetch
      lsof
      strace
      pciutils
      usbutils
      smartmontools
      nvme-cli
      parted
      ffmpeg
      wl-clipboard
      brightnessctl
      playerctl
      pavucontrol
      killall
      # disks and space usage
      gparted
      exfatprogs
      baobab
      dua

      # manual pages
      man-pages
      man-pages-posix
      sshfs
      dust
      tree-sitter
      imagemagick
      imv
      yt-dlp
      jujutsu
      jjui
      lf
      libqalculate
      nil
      nixd
      statix
      alejandra
      manix
      nix-inspect
      # nix-check-bin <package>: build it and open its bin/ folder in your editor
      (writeShellApplication {
        name = "nix-check-bin";
        text = ''
          $EDITOR "$(nix build "$1" --no-link --print-out-paths)/bin"
        '';
      })
    ])
    ++ [ luciole ]
    ++ map lib.lowPrio (
      with pkgs;
      [
        uutils-coreutils
        uutils-findutils
        uutils-diffutils
        uutils-acl
        uutils-hostname
        uutils-login
        uutils-procps
        uutils-sed
        uutils-tar
        uutils-util-linux
      ]
    );

  # ===== /etc/nixos belongs to your user =====
  # Security: any program running as you can now edit what root applies at the next rebuild
  systemd.tmpfiles.rules = [ "Z /etc/nixos - shaonishos users - -" ];

  # ===== Nix helpers =====
  programs.direnv = {
    enable = true; # loads a project's environment when you cd into it
    nix-direnv.enable = true;
  };

  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      dbus
      expat
      glib
      icu
      libsecret
      libusb1
      nspr
      nss
      fuse3
      libdrm
      libgbm
      libGL
      mesa
      vulkan-loader
      libxkbcommon
      wayland
      libx11
      libxcb
      libxcursor
      libxext
      libxi
      libxrandr
      gtk3
      cairo
      pango
      fontconfig
      freetype
      alsa-lib
      libpulseaudio
      pipewire
      SDL2
    ];
  };

  programs.nix-index-database.comma.enable = true; # ", cowsay hi" runs a tool without installing it

  # ===== User =====
  users.users.shaonishos = {
    isNormalUser = true;
    extraGroups = [
      "wheel" # sudo
      "networkmanager" # Wi-Fi and network
      "i2c" # ddcutil monitor brightness
      "video" # webcams, backlight
      "dialout" # USB serial boards (Arduino etc.)
      "lp" # USB printers
      "uucp" # legacy serial devices
    ];
  };

  # ===== Home Manager =====
  home-manager.useGlobalPkgs = true;
  home-manager.useUserPackages = true;
  home-manager.backupFileExtension = "backup";

  home-manager.users.shaonishos = {
    home.stateVersion = "26.11";
    imports = [
      inputs.nixvim.homeModules.nixvim
      shaonishosHome
      shaonishosExtras
      shaonishosBigHome
      shaonishosMoreHome
      shaonishosTools
      shaonishosFluff
      shaonishosScripts
    ];

    # ----- Niri: floating windows, rounded corners, frosted glass -----
    wayland.windowManager.niri = {
      enable = true;
      enableDefaultConfig = true; # keeps Niri's standard keybinds
      settings = {
        spawn-at-startup = "noctalia";
        debug.honor-xdg-activation-with-invalid-serial = { };
        prefer-no-csd = { }; # no title bars

        blur = {
          passes = 5; # strongest frost; lower to 3 if it lags
          offset = 5;
          noise = 0.03;
          saturation = 2.0;
        };

        cursor = {
          xcursor-theme = "WhiteSur-cursors";
          xcursor-size = 24;
        };

        layout = {
          gaps = 6;
          default-column-width.proportion = 1.0; # a window fills the screen
          background-color = c.beige;
          focus-ring.off = { };
          border = {
            on = { };
            width = 3;
            active-color = c.black;
            inactive-color = "#8a8a8a";
          };
          shadow.off = { };
        };

        overview.backdrop-color = c.silver;
        hotkey-overlay.skip-at-startup = { };
        screenshot-path = "~/Pictures/Screenshots/%Y-%m-%d %H-%M-%S.png";

        _children = [
          # slightly rounded corners
          {
            window-rule = {
              geometry-corner-radius = 8;
              clip-to-geometry = true;
              draw-border-with-background = false;
            };
          }
          # true colors everywhere; blur only shows behind apps that are
          # transparent themselves (kitty, Luciole)
          {
            window-rule = {
              opacity = 1.0;
              background-effect = {
                blur = true;
                xray = false;
              };
            };
          }

          # browsers, pictures and videos show true colors
          {
            window-rule = {
              _children = [
                { match._props.app-id = "^google-chrome"; }
                { match._props.app-id = "^mpv$"; }
                { match._props.app-id = "^imv$"; }
              ];
              opacity = 1.0;
            };
          }

          # Luciole sets its own transparency, niri blurs behind it
          {
            window-rule = {
              match._props.app-id = "^dev\\.noctalia\\.[Ll]uciole";
              opacity = 1.0;
            };
          }
          # Noctalia's settings window floats
          {
            window-rule = {
              match._props.app-id = "^dev\\.noctalia\\.Noctalia$";
              open-floating = true;
            };
          }
          # kitty sets its own transparency, so keep its text solid
          {
            window-rule = {
              match._props.app-id = "^kitty$";
              opacity = 1.0;
            };
          }
          # menu bar and panels blur the windows behind them
          {
            layer-rule = {
              match._props.namespace = "^noctalia-(bar|panel|attached-panel|notification|osd|window-switcher)";
              background-effect.xray = false;
            };
          }
        ];

        binds = {
          # app launcher
          "Mod+Space".spawn-sh = "noctalia msg panel-toggle launcher";
          # apps
          "Mod+Return".spawn = "kitty";
          "Mod+B".spawn = "google-chrome-stable";
          "Mod+E".spawn = "luciole";
          # windows (Mod+Tab switches, Mod+O is Mission Control, Mod+M maximizes)
          "Mod+Q".close-window = { };
          "Mod+Shift+T".toggle-window-rule-opacity = { }; # solid window for videos
          # H/L: side by side, then next monitor. J/K: stacked, then next workspace
          "Mod+H".focus-column-or-monitor-left = { };
          "Mod+L".focus-column-or-monitor-right = { };
          "Mod+J".focus-window-or-workspace-down = { };
          "Mod+K".focus-window-or-workspace-up = { };
          "Mod+Left".focus-column-or-monitor-left = { };
          "Mod+Right".focus-column-or-monitor-right = { };
          "Mod+Down".focus-window-or-workspace-down = { };
          "Mod+Up".focus-window-or-workspace-up = { };
          # Add Ctrl to move the window the same way
          "Mod+Ctrl+H".move-column-left-or-to-monitor-left = { };
          "Mod+Ctrl+L".move-column-right-or-to-monitor-right = { };
          "Mod+Ctrl+J".move-window-down-or-to-workspace-down = { };
          "Mod+Ctrl+K".move-window-up-or-to-workspace-up = { };
          "Mod+Ctrl+Left".move-column-left-or-to-monitor-left = { };
          "Mod+Ctrl+Right".move-column-right-or-to-monitor-right = { };
          "Mod+Ctrl+Down".move-window-down-or-to-workspace-down = { };
          "Mod+Ctrl+Up".move-window-up-or-to-workspace-up = { };
          # Add Shift to send the window left / right, or to the next workspace
          "Mod+Shift+H".move-column-left-or-to-monitor-left = { };
          "Mod+Shift+L".move-column-right-or-to-monitor-right = { };
          "Mod+Shift+J".move-window-to-workspace-down = { };
          "Mod+Shift+K".move-window-to-workspace-up = { };
          # Your windows open full width. Mod+R cycles widths, Mod+[ and Mod+] stack or unstack
          # system
          "Mod+S".spawn-sh = "noctalia msg panel-toggle control-center";
          "Mod+Comma".spawn-sh = "noctalia msg settings-toggle";
          "Mod+Ctrl+Q".spawn-sh = "noctalia msg session lock";
          "Mod+Shift+3".screenshot-screen = { };
          "Mod+Shift+4".screenshot = { };
          "XF86AudioRaiseVolume".spawn-sh = "noctalia msg volume-up";
          "XF86AudioLowerVolume".spawn-sh = "noctalia msg volume-down";
          "XF86AudioMute".spawn-sh = "noctalia msg volume-mute";
        };
      };
    };

    # ----- Luciole as default file manager and file picker -----
    xdg.portal = {
      extraPortals = [
        luciole
        pkgs.xdg-desktop-portal-gtk
      ];
      config.niri = portalChoice;
    };

    # ----- Luciole: light theme with frosted glass -----
    xdg.configFile."luciole/config.toml".source =
      (pkgs.formats.toml { }).generate "luciole-config.toml"
        {
          browser = {
            color_scheme = "light";
            background_opacity = 0.55;
            time_format = "12h";
          };
        };
    xdg.configFile."luciole/colors.toml".source =
      let
        colors = {
          primary = c.dark;
          on_primary = c.white;
          primary_container = c.sand;
          on_primary_container = c.black;
          secondary = "#6b6251";
          on_secondary = c.white;
          secondary_container = c.sand;
          on_secondary_container = c.black;
          tertiary = c.grey;
          on_tertiary = c.white;
          tertiary_container = c.silver;
          on_tertiary_container = c.black;
          error = "#000000";
          on_error = c.white;
          error_container = c.sand;
          on_error_container = c.black;
          surface = c.bg;
          surface_container_low = "#f2eee5";
          surface_container = c.beige;
          surface_container_high = "#e3dccd";
          surface_container_highest = c.sand;
          on_surface = c.black;
          on_surface_variant = c.dark;
          outline_variant = c.silver;
          hover = c.sand;
          on_hover = c.black;
          shadow = "#000000";
          scrim = "#000000";
        };
      in
      (pkgs.formats.toml { }).generate "luciole-colors.toml" {
        inherit colors;
        light = colors;
        dark = colors;
      };

    # ----- Noctalia shell -----
    programs.noctalia = {
      enable = true;
      customPalettes.void = {
        version = 2;
        dark = lightMode; # both modes are light on purpose
        light = lightMode;
      };
      settings = {
        theme = {
          mode = "light";
          source = "custom";
          custom_palette = "void";
        };
        accessibility.ui_scale = 1.05;
        shell = {
          font_family = "Iosevka";
          corner_radius_scale = 1.6;
          time_format = "{:%I:%M %p}"; # 12-hour
          polkit_agent = true; # password prompts for admin actions
          panel = {
            transparency_mode = "glass";
            launcher_placement = "floating";
            launcher_position = "center";
          };
          # Large app grid, like the macOS Apps view
          launcher = {
            layout = "full";
            width = 900;
            app_grid = true;
            default_view = "all";
          };
        };
        wallpaper = {
          enabled = true;
          default.path = "${wallpaper}/wallpaper.png";
        };
        lockscreen = {
          blurred_desktop = true;
          blur_intensity = 1.0;
          tint_intensity = 0.15;
        };
        notification.background_opacity = 0.35;
        osd.background_opacity = 0.35;
        location.address = "Dhaka, Bangladesh";
        brightness.enable_ddcutil = true;

        # Full macOS-style top bar
        bar.default = {
          position = "top";
          thickness = 34;
          background_opacity = 0.2;
          compositor_blur = true;
          shadow = false;
          radius = 0;
          margin_ends = 0;
          margin_edge = 0;
          padding = 10;
          font_weight = 500;
          widget_spacing = 14; # gap between items (default is 6)
          start = [
            "launcher"
            "workspaces"
            "active_window"
            "audio_visualizer"
            "clock"
          ];
          center = [ ];
          end = [
            "cpu"
            "temp"
            "ram"
            "disk"
            "net_rx"
            "net_tx"
            "tray"
            "clipboard"
            "screenshot"
            "notifications"
            "caffeine"
            "nightlight"
            "network"
            "bluetooth"
            "volume"
            "brightness"
            "battery"
            "wallpaper"
            "settings"
            "control-center"
            "session"
          ];
        };
        widget.clock.format = "{:%I:%M %p}";
        # plain icon + number, like volume and brightness
        widget.cpu.visualization = "none";
        widget.temp.visualization = "none";
        widget.ram.visualization = "none";
        # tray icons use the same gap as the rest of the bar
        widget.tray.match_adjacent_spacing = true;
        # window: app icon only
        widget.active_window.display = "icon_only";
        widget.active_window.min_length = 0; # no reserved empty space

        # Wi-Fi: icon only, without the network name
        widget.network.show_label = false;
        # how full my main drive is
        widget.disk = {
          type = "sysmon";
          stat = "disk_used_pct";
          path = "/";
          visualization = "none";
        };

        widget.audio_visualizer = {
          width = 210; # stretched into the old gap
          show_wave = false; # spikes instead of a smooth hill
          centered = true; # spikes grow up and down, like tendrils
          bands = 64; # many thin strands
          mirrored = true;
          show_when_idle = true; # stays clickable when paused
          color_1 = c.black;
          color_2 = c.black; # solid ink black
          actions = {
            left = "panel-toggle control-center media";
            right = "media toggle";
            back = "media previous";
            forward = "media next";
            scroll_up = "media next";
            scroll_down = "media previous";
          };
        };
      };
    };

    # ----- Zsh: completion, suggestions, colors -----
    programs.zsh = {
      enable = true;
      enableCompletion = true;
      autosuggestion = {
        enable = true;
        highlight = "fg=#8a8375";
      };
      syntaxHighlighting = {
        enable = true;
        styles = {
          command = "fg=#1c1c1c,bold";
          builtin = "fg=#1c1c1c,bold";
          alias = "fg=#1c1c1c,bold";
          function = "fg=#1c1c1c,bold";
          precommand = "fg=#6b6251,underline";
          reserved-word = "fg=#6b6251,bold";
          single-hyphen-option = "fg=#666666";
          double-hyphen-option = "fg=#666666";
          single-quoted-argument = "fg=#6b6251";
          double-quoted-argument = "fg=#6b6251";
          path = "fg=#333333,underline";
          globbing = "fg=#6b6251";
          comment = "fg=#8a8375";
          unknown-token = "fg=#000000,bg=#d6cbb5";
        };
      };
      history = {
        size = 50000;
        save = 50000;
        ignoreAllDups = true;
      };
      shellAliases = {
        ls = "ls -lah --color=auto --group-directories-first";
        grep = "grep --color=auto";
        rebuild = "sudo nixos-rebuild switch --flake /etc/nixos#shaonishos";
      };
      initContent = ''
        # Tab completion with a menu, ignoring upper/lower case
        zstyle ':completion:*' menu select
        zstyle ':completion:*' matcher-list 'm:{a-z}={A-Z}'
        export LS_COLORS='di=1;38;2;51;51;51:ln=38;2;107;98;81:ex=1;38;2;0;0;0:fi=38;2;28;28;28'
        zstyle ':completion:*' list-colors "''${(s.:.)LS_COLORS}"
      '';
    };

    programs.zoxide.enable = true; # "z folder" jumps to folders you use

    # ----- Terminal -----
    programs.kitty = {
      enable = true;
      font = {
        name = "Iosevka Medium";
        size = 12;
      };
      settings = {
        background = c.bg;
        foreground = c.black;
        cursor = c.black;
        cursor_text_color = c.white;
        background_opacity = "0.45"; # frosted glass
        shell = "${pkgs.zsh}/bin/zsh";
        hide_window_decorations = "yes";
        window_padding_width = 10;
        enable_audio_bell = "no"; # no beep
        cursor_trail = 3; # blazing trail when the cursor jumps (also inside Neovim)
        cursor_trail_decay = "0.1 0.5"; # second number: bigger = longer tail
        cursor_trail_start_threshold = 2;
        cursor_trail_color = c.grey;
        wayland_titlebar_color = c.beige;
        selection_background = c.sand;
        selection_foreground = c.black;
        color0 = ansi.black;
        color8 = ansi.black;
        color1 = ansi.red;
        color9 = ansi.red;
        color2 = ansi.green;
        color10 = ansi.green;
        color3 = ansi.yellow;
        color11 = ansi.yellow;
        color4 = ansi.blue;
        color12 = ansi.blue;
        color5 = ansi.magenta;
        color13 = ansi.magenta;
        color6 = ansi.cyan;
        color14 = ansi.cyan;
        color7 = ansi.white;
        color15 = ansi.white;
      };
    };

    # ----- Neovim (nixvim), language tooling for Nix -----
    programs.nixvim = { config, pkgs, ... }: {
      enable = true;
      defaultEditor = true;
      viAlias = true;
      vimAlias = true;
      withRuby = false;
      withPython3 = false;
      globals.mapleader = " ";

      opts = {
        number = true;
        relativenumber = true;
        expandtab = true;
        shiftwidth = 2;
        tabstop = 2;
        ignorecase = true;
        smartcase = true;
        signcolumn = "yes";
        splitright = true;
        splitbelow = true;
        undofile = true;
        termguicolors = true;
        background = "light";
      };
      clipboard = {
        register = "unnamedplus";
        providers.wl-copy.enable = true;
      };

      extraPackages = with pkgs; [
        nixd
        nixfmt
        statix
        deadnix
      ];

      # Syntax highlighting
      plugins.treesitter = {
        enable = true;
        highlight.enable = true;
        indent.enable = true;
        grammarPackages = [ config.plugins.treesitter.package.builtGrammars.nix ];
      };

      # Language server: errors, completion, code actions
      plugins.lspconfig.enable = true;
      lsp.servers.nixd = {
        enable = true;
        config.settings.nixd =
          let
            flake = ''(builtins.getFlake "/etc/nixos")'';
          in
          {
            nixpkgs.expr = "import ${flake}.inputs.nixpkgs { }";
            options = {
              nixos.expr = "${flake}.nixosConfigurations.shaonishos.options";
              home-manager.expr = "${flake}.nixosConfigurations.shaonishos.options.home-manager.users.type.getSubOptions []";
            };
          };
      };
      diagnostic.settings = {
        virtual_text = true;
        severity_sort = true;
      };

      # Completion menu, Nix files only
      plugins.blink-cmp = {
        enable = true;
        settings = {
          enabled.__raw = ''function() return vim.bo.filetype == "nix" end'';
          keymap.preset = "super-tab"; # Tab accepts
          completion.documentation.auto_show = true;
          sources.default = [
            "lsp"
            "path"
            "buffer"
          ];
        };
      };

      # Extra linters
      plugins.lint = {
        enable = true;
        lintersByFt.nix = [
          "statix"
          "deadnix"
        ];
        autoCmd.event = [
          "BufReadPost"
          "BufWritePost"
        ];
      };

      # On save: statix fixes, then nixfmt formats.
      # deadnix deletes code, so it runs only when you press Space c x
      plugins.conform-nvim = {
        enable = true;
        settings = {
          formatters_by_ft.nix = [
            "statix"
            "nixfmt"
          ];
          formatters = {
            statix = {
              command = "statix";
              args = [
                "fix"
                "--stdin"
              ];
              stdin = true;
            };
            deadnix = {
              command = "deadnix";
              args = [
                "--edit"
                "--no-lambda-arg"
                "--no-lambda-pattern-names"
                "$FILENAME"
              ];
              stdin = false;
            };
          };
          format_on_save = {
            timeout_ms = 3000;
            lsp_format = "never";
          };
        };
      };

      keymaps = [
        {
          mode = "n";
          key = "<C-h>";
          action = "<C-w>h";
          options.desc = "Split left";
        }
        {
          mode = "n";
          key = "<C-j>";
          action = "<C-w>j";
          options.desc = "Split down";
        }
        {
          mode = "n";
          key = "<C-k>";
          action = "<C-w>k";
          options.desc = "Split up";
        }
        {
          mode = "n";
          key = "<C-l>";
          action = "<C-w>l";
          options.desc = "Split right";
        }
        {
          mode = "n";
          key = "<leader>ca";
          action.__raw = "vim.lsp.buf.code_action";
          options.desc = "Code action";
        }
        {
          mode = "n";
          key = "<leader>cf";
          action.__raw = ''function() require("conform").format() end'';
          options.desc = "Fix and format";
        }
        {
          mode = "n";
          key = "<leader>cx";
          action.__raw = ''function() require("conform").format({ formatters = { "deadnix" }, timeout_ms = 3000 }) end'';
          options.desc = "Remove unused code";
        }
      ];

      # My light colours
      colorscheme = "quiet";
      highlightOverride =
        let
          muted = "#6b6251";
          faint = "#8a8375";
        in
        {
          Normal = {
            fg = c.black;
            inherit (c) bg;
          };
          NormalFloat = {
            fg = c.black;
            bg = c.white;
          };
          FloatBorder = {
            fg = c.silver;
            bg = c.white;
          };
          SignColumn = { inherit (c) bg; };
          LineNr = {
            fg = faint;
          };
          CursorLineNr = {
            fg = c.black;
            bold = true;
          };
          Visual = {
            bg = c.sand;
          };
          Search = {
            fg = c.black;
            bg = c.sand;
          };
          Pmenu = {
            fg = c.black;
            bg = c.beige;
          };
          PmenuSel = {
            fg = c.black;
            bg = c.sand;
            bold = true;
          };
          StatusLine = {
            fg = c.black;
            bg = c.beige;
          };
          StatusLineNC = {
            fg = c.grey;
            bg = c.beige;
          };
          WinSeparator = {
            fg = c.silver;
          };
          Comment = {
            fg = faint;
            italic = true;
          };
          String = {
            fg = muted;
          };
          Number = {
            fg = c.dark;
            bold = true;
          };
          Boolean = {
            fg = c.dark;
            bold = true;
          };
          Keyword = {
            fg = muted;
            bold = true;
          };
          Function = {
            fg = c.black;
            bold = true;
          };
          Identifier = {
            fg = c.black;
          };
          Operator = {
            fg = c.grey;
          };
          Delimiter = {
            fg = c.grey;
          };
          "@property" = {
            fg = c.dark;
          };
          "@variable" = {
            fg = c.black;
          };
          "@variable.member" = {
            fg = c.dark;
          };
          "@variable.builtin" = {
            fg = muted;
            italic = true;
          };
          "@function.builtin" = {
            fg = muted;
            bold = true;
          };
          DiagnosticError = {
            fg = "#000000";
            bold = true;
          };
          DiagnosticWarn = {
            fg = muted;
          };
          DiagnosticInfo = {
            fg = c.grey;
          };
          DiagnosticHint = {
            fg = c.grey;
          };
          DiagnosticUnderlineError = {
            undercurl = true;
            sp = "#000000";
          };
          DiagnosticUnderlineWarn = {
            undercurl = true;
            sp = muted;
          };
        };
    };
    home.sessionVariables.VISUAL = "nvim";

    # Open text files in Neovim inside kitty
    xdg.desktopEntries.nvim-kitty = {
      name = "Neovim (kitty)";
      exec = "kitty nvim %F";
      terminal = false;
      icon = "nvim";
      categories = [
        "Utility"
        "TextEditor"
      ];
      mimeType = [
        "text/plain"
        "text/x-nix"
      ];
    };

    # ----- Google Chrome -----
    programs.google-chrome.enable = true;

    xdg.mimeApps = {
      enable = true;
      defaultApplications = {
        "text/plain" = "nvim-kitty.desktop";
        "text/x-nix" = "nvim-kitty.desktop";
        "inode/directory" = "dev.noctalia.luciole.desktop";
        "text/html" = "google-chrome.desktop";
        "x-scheme-handler/http" = "google-chrome.desktop";
        "x-scheme-handler/https" = "google-chrome.desktop";
      };
    };

    # ----- Visual Studio Code (Microsoft build) -----
    programs.vscode = {
      enable = true;
      profiles.default = {
        mutableUserSettings = true; # settings.json stays writable
        userSettings = {
          "workbench.colorTheme" = "Light Modern";
          "window.autoDetectColorScheme" = false;
          "window.titleBarStyle" = "custom";
          "window.controlsStyle" = "hidden";
          "chat.disableAIFeatures" = true; # removes the chat panel and Copilot sign-in prompts
          "editor.fontFamily" = "Iosevka";
          "editor.fontWeight" = "500";
          "editor.bracketPairColorization.enabled" = false;
          "terminal.integrated.fontFamily" = "Iosevka";
          "terminal.integrated.fontWeight" = "500";
          "workbench.colorCustomizations" = {
            "editor.background" = c.bg;
            "sideBar.background" = c.beige;
            "activityBar.background" = c.beige;
            "titleBar.activeBackground" = c.beige;
            "statusBar.background" = c.sand;
            "statusBar.noFolderBackground" = c.sand;
            "terminal.background" = c.bg;
            # replace Light Modern's blue accents
            "focusBorder" = c.grey;
            "button.background" = c.dark;
            "button.foreground" = c.white;
            "button.hoverBackground" = c.black;
            "activityBarBadge.background" = c.dark;
            "activityBar.activeBorder" = c.dark;
            "tab.activeBorderTop" = c.dark;
            "panelTitle.activeBorder" = c.dark;
            "progressBar.background" = c.dark;
            "textLink.foreground" = c.dark;
            "textLink.activeForeground" = c.black;
            "editorLineNumber.activeForeground" = c.black;
          };
          # grey, beige-brown and black syntax colours
          "editor.tokenColorCustomizations" = {
            textMateRules = [
              {
                scope = [ "comment" ];
                settings = {
                  foreground = "#8a8375";
                  fontStyle = "italic";
                };
              }
              {
                scope = [
                  "string"
                  "string.quoted"
                  "punctuation.definition.string"
                ];
                settings.foreground = "#6b6251";
              }
              {
                scope = [
                  "keyword"
                  "storage"
                  "constant.language"
                ];
                settings = {
                  foreground = "#6b6251";
                  fontStyle = "bold";
                };
              }
              {
                scope = [ "constant.numeric" ];
                settings = {
                  foreground = c.dark;
                  fontStyle = "bold";
                };
              }
              {
                scope = [
                  "entity.name"
                  "support.function"
                ];
                settings = {
                  foreground = c.black;
                  fontStyle = "bold";
                };
              }
              {
                scope = [
                  "variable"
                  "support.type.property-name"
                  "support.type.property-name.json"
                  "entity.other.attribute-name"
                ];
                settings.foreground = c.dark;
              }
              {
                scope = [
                  "punctuation"
                  "keyword.operator"
                ];
                settings.foreground = c.grey;
              }
            ];
          };
        };
      };
    };

    # ----- Other proprietary apps -----

    # ----- Light mode, fonts and colors for apps -----
    dconf.settings."org/gnome/desktop/interface" = {
      color-scheme = "prefer-light";
      clock-format = "12h";
      font-name = "Iosevka Medium 11";
      document-font-name = "Iosevka Medium 11";
      monospace-font-name = "Iosevka Medium 11";
    };
    # no minimize, maximize or close buttons
    dconf.settings."org/gnome/desktop/wm/preferences".button-layout = ":";

    home.pointerCursor = {
      enable = true;
      package = pkgs.whitesur-cursors;
      name = "WhiteSur-cursors";
      size = 24;
      gtk.enable = true;
    };

    gtk = {
      enable = true;
      font = {
        name = "Iosevka Medium";
        size = 11;
      };
      theme = {
        name = "WhiteSur-Light";
        package = pkgs.whitesur-gtk-theme;
      };
      iconTheme = {
        name = "WhiteSur-light";
        package = pkgs.whitesur-icon-theme;
      };
      gtk4.theme = {
        name = "WhiteSur-Light";
        package = pkgs.whitesur-gtk-theme;
      };
      gtk3.extraConfig.gtk-decoration-layout = ":";
      gtk4.extraConfig.gtk-decoration-layout = ":";
      gtk3.extraCss = gtkColors;
      gtk4.extraCss = gtkColors;
    };
  };

  # ===== Release =====
  system.stateVersion = "26.11";
}
