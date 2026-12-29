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
          modernz
        ];
        config = {
          osd-duration = 500;
          osc = false;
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
          autofit = "x1355";
        };
        scriptOpts.modernz = {
          download_path = "${config.home.homeDirectory}/Videos/mpv";
          osc_on_start = "no";
          osc_on_seek = "no";
          showonpause = "no";
          osc_color = c.beige;
          window_title_color = c.black;
          window_controls_color = c.black;
          title_color = c.black;
          cache_info_color = c.dark;
          seekbar_cache_color = c.silver;
          seekbarfg_color = c.dark;
          seekbarbg_color = c.sand;
          seek_handle_color = c.black;
          seek_handle_border_color = c.dark;
          time_color = c.black;
          chapter_title_color = c.black;
          side_buttons_color = c.black;
          middle_buttons_color = c.black;
          playpause_color = c.black;
          held_element_color = c.grey;
          hover_effect_color = c.grey;
          thumbnail_box_color = c.white;
          nibble_color = c.grey;
          nibble_current_color = c.black;
          ab_loop_color = c.grey;
        };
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
      xdg.configFile."mpv/fonts".source = "${pkgs.mpvScripts.modernz}/share/fonts/truetype";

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
        kdePackages.dolphin
        atril
        xournalpp
        adwaita-icon-theme
        hunspell
        hunspellDicts.en_US
        pomodoro-gtk
        gnome-maps

        # chat and internet
        telegram-desktop
        mumble
        openvpn
        riseup-vpn
        tor-browser

        # art and video
        krita
        pinta
        inkscape
        libresprite
        kdePackages.kdenlive
        kdePackages.glaxnimate
        fontforge-gtk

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

        # heavy or needs a server: remove the # on what you want
        # chromium upscayl material-maker davinci-resolve
        # nextcloud-client gotify-desktop proton-vpn
      ];
    };

  shaonishosBigHome = { pkgs, ... }: {
    # ----- Sync folders between devices, no account -----
    services.syncthing.enable = true;

    # ----- Firefox with your bookmarks -----
    programs.firefox = {
      enable = true;
      policies.DisableFirefoxAccounts = true;
      profiles.default.bookmarks = {
        force = true;
        settings = [
          {
            name = "Bookmarks Toolbar";
            toolbar = true;
            bookmarks = [
              {
                name = "Jellyfin";
                url = "http://localhost:8096";
              }
              {
                name = "Netflix";
                url = "https://www.netflix.com";
              }
              {
                name = "Crave";
                url = "https://www.crave.ca";
              }
              {
                name = "Prime";
                url = "https://www.primevideo.com";
              }
              {
                name = "YouTube";
                url = "https://www.youtube.com";
              }
            ];
          }
        ];
      };
    };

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
      /*
        AFFINITY: off
        # built with affinity-nix's own nixpkgs, so it matches their cache
        (import inputs.affinity-nix.inputs.nixpkgs {
          inherit (pkgs.stdenv.hostPlatform) system;
          config.allowUnfree = true;
          overlays = [ inputs.affinity-nix.overlays.default ];
        }).affinity-v3
        #
      */

      pkgs.jdk
      pkgs.go-mtpfs
      pkgs.unzip
      pkgs.wget
      pkgs.ffmpeg
      pkgs.rustup
      pkgs.grim
      pkgs.slurp

      # Dolphin and its helpers
      pkgs.kdePackages.qtsvg
      pkgs.kdePackages.ffmpegthumbs
      pkgs.kdePackages.dolphin
      pkgs.kdePackages.kio
      pkgs.kdePackages.kio-extras
      pkgs.kdePackages.kio-fuse
      pkgs.kdePackages.kwallet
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
      # Qt apps (Dolphin, KeePassXC and others) copy the GTK theme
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
      programs.alacritty.enable = true;
      programs.bluetuith.enable = true;
      programs.bottom.enable = true;
      programs.btop.enable = true;
      programs.cava.enable = true;
      programs.discord.enable = true;
      programs.element-desktop.enable = true;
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
      programs.libreoffice.enable = true;
      programs.obsidian.enable = true;
      programs.ranger.enable = true;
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
    programs.thunderbird.enable = true;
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
    programs.organicmaps.enable = true;
    programs.stellarium.enable = true;
    programs.bottles.enable = true;
    programs.wine.enable = true;
    programs.winetricks.enable = true;
    programs.libimobiledevice.enable = true;
    programs.ifuse.enable = true;
    programs.apfs-fuse.enable = true;
    programs.vlc.enable = true;
    programs.gimp.enable = true;
    programs.darktable.enable = true;
    programs.handbrake.enable = true;
    programs.shotcut.enable = true;
    programs.audacity.enable = true;
    programs.musescore.enable = true;
    programs.lmms.enable = true;
    programs.spotify.enable = true;
    programs.freecad.enable = true;
    programs.scribus.enable = true;
    programs.drawio.enable = true;
    programs.calibre.enable = true;
    programs.anki.enable = true;
    programs.zathura.enable = true;
    programs.signal-desktop.enable = true;
    programs.karere.enable = true;
    programs.slack.enable = true;
    programs.teams-for-linux.enable = true;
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
    programs.qbittorrent.enable = true;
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
    programs.onefetch.enable = true;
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
    programs.picard.enable = true;
    programs.rhythmbox.enable = true;
    programs.sox.enable = true;
    programs.ytmdl.enable = true;
    programs.v4l-utils.enable = true;
    programs.amfora.enable = true;
    programs.zed-editor.enable = true;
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
          "googleearth-pro organicmaps stellarium bottles wine winetricks"
          "libimobiledevice ifuse apfs-fuse gimp darktable handbrake shotcut"
          "audacity musescore lmms spotify freecad scribus drawio calibre anki"
          "zathura signal-desktop karere slack teams-for-linux filezilla remmina"
          "reader tokei bc rename pandoc markdownlint-cli2 psmisc watchexec entr"
          "pv ansifilter qrencode babashka ueberzugpp unrar qbittorrent woomer"
          "easyeffects scrcpy android-tools loupe gnome-text-editor"
          "gnome-calculator tldr cmatrix cowsay lolcat nitch onefetch gum duf"
          "dysk gdu ncdu inxi lshw lm_sensors mesa-demos gping file-roller-app gedit"
          "eog socat popsicle pkg-config nwg-look picard rhythmbox sox ytmdl"
          "v4l-utils amfora fuzzel zed-editor"
          "cargo vis dmidecode rar qpwgraph ffmpegthumbnailer blender blockbench celestia"
          "wordcraft photocraft deckcraft gridcraft rom comfyui mixxx bluej"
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
          webapp-proton-mail = webapp "Proton Mail" "https://mail.proton.me";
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
      programs.blender.enable = true;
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
      qbittorrent
      woomer
      easyeffects
      scrcpy
      android-tools
      # heavy or special: remove the # on what you want
      # blender krita pinta obs-studio thunderbird mission-center
      # zed-editor opencode uv bun python3 jdk21 gdb ccache gnumake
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
    networking.firewall.allowedTCPPorts = [ 57621 ];
    networking.firewall.allowedUDPPorts = [ 5353 ];
  };

  # ===== Extra programs: Dolphin, tools, screenshots, Affinity =====
  shaonishosFriendPrograms = { pkgs, ... }: {
    # fixes Dolphin's "Open With" menu outside KDE
    environment.etc."xdg/menus/applications.menu".source =
      "${pkgs.kdePackages.plasma-workspace}/etc/xdg/menus/plasma-applications.menu";

    nixpkgs.overlays = [ inputs.affinity-nix.overlays.default ];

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
    shaonishosJar
    shaonishosBuddy
    shaonishosSpotify
    shaonishosFriendPrograms
    shaonishosYtdl
    shaonishosKeys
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
          # frosted glass behind every window
          {
            window-rule = {
              opacity = 0.8;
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
                { match._props.app-id = "^firefox"; }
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
