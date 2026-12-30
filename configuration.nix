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
        "x-scheme-handler/mailto" = "thunderbird.desktop";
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

      # ===================== Privacy in Firefox =====================
      programs.firefox.policies = {
        DisableTelemetry = true;
        DisableFirefoxStudies = true;
        DisablePocket = true;
        DontCheckDefaultBrowser = true;
        OfferToSaveLogins = false;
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
    shaonishosToolsSystem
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

# ============================================================================
#  MY SWITCH CATALOG  (NixOS and Home Manager 26.11)
# ============================================================================
#  Every line here is a comment, so it changes nothing until you use it.
#  To use one: copy the line INTO the right block and remove the leading "#".
#    system parts -> a system block, like shaonishosMore
#    user parts   -> a user block, like shaonishosMoreHome
#  Search this file in nvim:  /word   then press n for the next match.
#  Add one or two at a time, then rebuild.
#  Some services open network ports or change logins: read before enabling.

# ----------------------------------------------------------------------------
#  SYSTEM programs (163)
# ----------------------------------------------------------------------------
#
#  [ _ ]
# the 1Password CLI tool
# programs._1password.enable = true;
# the 1Password GUI application
# programs._1password-gui.enable = true;
#
#  [ A ]
# ALVR, the VR desktop streamer
# programs.alvr.enable = true;
# The AmneziaVPN client
# programs.amnezia-vpn.enable = true;
# Atop, a tool for monitoring system resources
# programs.atop.enable = true;
# AusweisApp
# programs.ausweisapp.enable = true;
# autoenv
# programs.autoenv.enable = true;
#
#  [ B ]
# Bash completion for all interactive bash shells
# programs.bash.enable = true;
# blesh, a full-featured line editor written in pure Bash
# programs.bash.blesh.enable = true;
# notifications when long-running terminal commands complete
# programs.bash.undistractMe.enable = true;
# Bazecor, the graphical configurator for Dygma Products
# programs.bazecor.enable = true;
# BenchExec
# programs.benchexec.enable = true;
# the Brave web browser
# programs.brave.enable = true;
# btrfs-heatmap + setcap wrapper
# programs.btrfs-heatmap.enable = true;
#
#  [ C ]
# GNOME calls: a phone dialer and call handler
# programs.calls.enable = true;
# captive browser, a dedicated Chrome instance to log into captive portals without messing w
# programs.captive-browser.enable = true;
# CCache, a compiler cache for fast recompilation of C/C++ code
# programs.ccache.enable = true;
# CFS Zen Tweaks
# programs.cfs-zen-tweaks.enable = true;
# Chrysalis
# programs.chrysalis.enable = true;
# Clash Verge
# programs.clash-verge.enable = true;
# a setcap wrapper for cnping
# programs.cnping.enable = true;
# comma
# programs.comma.enable = true;
# compsize + setcap wrapper
# programs.compsize.enable = true;
# CoolerControl GUI & its background services
# programs.coolercontrol.enable = true;
# CoreCtrl, a tool to overclock amd graphics cards and processors
# programs.corectrl.enable = true;
# the corefreq daemon and kernel module
# programs.corefreq.enable = true;
# CPU Energy Meter
# programs.cpu-energy-meter.enable = true;
#
#  [ D ]
# dconf
# programs.dconf.enable = true;
# devenv, fast, declarative, reproducible and composable developer environments
# programs.devenv.enable = true;
# dublin-traceroute (including setcap wrapper)
# programs.dublin-traceroute.enable = true;
# Dux Calendar, a standalone calendar application
# programs.dux-calendar.enable = true;
# Dux Files, a standalone file manager for Wayland
# programs.dux-files.enable = true;
# Dux Search, a fast filesystem search service with fuzzy matching
# programs.dux-search.enable = true;
# Dux Shell, a complete desktop shell for Wayland compositors
# programs.dux-shell.enable = true;
# Dwl is a compact, hackable compositor for Wayland based on wlroots
# programs.dwl.enable = true;
#
#  [ E ]
# Ente Auth
# programs.ente-auth.enable = true;
# extra-container, a tool for running declarative NixOS containers without host system rebui
# programs.extra-container.enable = true;
#
#  [ F ]
# FCast Receiver
# programs.fcast-receiver.enable = true;
# the feedbackd D-BUS service and udev rules
# programs.feedbackd.enable = true;
# firejail, a sandboxing tool for Linux
# programs.firejail.enable = true;
# configuring flashprog udev rules and installing flashprog as system package
# programs.flashprog.enable = true;
# FLEXOPTIX app + udev rules
# programs.flexoptix-app.enable = true;
# foot terminal emulator
# programs.foot.enable = true;
# framework-settings
# programs.framework-settings.enable = true;
# fuse
# programs.fuse.enable = true;
#
#  [ G ]
# GameMode to optimise system performance on demand
# programs.gamemode.enable = true;
# gamescope, the SteamOS session compositing window manager
# programs.gamescope.enable = true;
# Geary, a Mail client for GNOME
# programs.geary.enable = true;
# Ghidra, a software reverse engineering (SRE) suite of tools
# programs.ghidra.enable = true;
# git-worktree-switcher, switch between git worktrees with speed
# programs.git-worktree-switcher.enable = true;
# GNOME Terminal
# programs.gnome-terminal.enable = true;
# gtklock, a GTK-based lockscreen for Wayland
# programs.gtklock.enable = true;
#
#  [ H ]
# Hyprland, the dynamic tiling Wayland compositor that doesn't sacrifice on its looks
# programs.hyprland.enable = true;
# hyprlock, Hyprland's GPU-accelerated screen locking utility
# programs.hyprlock.enable = true;
#
#  [ I ]
# i3lock
# programs.i3lock.enable = true;
# iay, a minimalistic shell prompt
# programs.iay.enable = true;
# iDescriptor, a cross-platform iDevice management tool
# programs.idescriptor.enable = true;
# iftop and setcap wrapper for it
# programs.iftop.enable = true;
# iio-hyprland and iio-sensor-proxy
# programs.iio-hyprland.enable = true;
# immersed
# programs.immersed.enable = true;
# ioquake3, an enhanced, cross-platform, open source engine for id Software's Quake 3
# programs.ioquake3.enable = true;
# ironbar, a customizable gtk-layer-shell wlroots/sway bar written in Rust
# programs.ironbar.enable = true;
#
#  [ J ]
# jai, a sandbox for AI agents
# programs.jai-jail.enable = true;
# java
# programs.java.enable = true;
#
#  [ K ]
# K40-Whisperer
# programs.k40-whisperer.enable = true;
# kbdlight
# programs.kbdlight.enable = true;
# KClock
# programs.kclock.enable = true;
# KDE PIM base packages
# programs.kde-pim.enable = true;
# kubeswitch
# programs.kubeswitch.enable = true;
#
#  [ L ]
# labwc
# programs.labwc.enable = true;
# the Ladybird web browser
# programs.ladybird.enable = true;
# liboping
# programs.liboping.enable = true;
#
#  [ M ]
# Mango, a Wayland compositor based on dwl and scenefx
# programs.mango.enable = true;
# Mediated Device Management
# programs.mdevctl.enable = true;
# Mepo, a fast, simple and hackable OSM map viewer
# programs.mepo.enable = true;
# Mininet, an emulator for rapid prototyping of Software Defined Networks
# programs.mininet.enable = true;
# minipro
# programs.minipro.enable = true;
# Miriway, a Mir based Wayland compositor
# programs.miriway.enable = true;
# Moonlight Qt, a client for playing your PC games on almost any device
# programs.moonlight-qt.enable = true;
# mosh
# programs.mosh.enable = true;
# mouse-actions
# programs.mouse-actions.enable = true;
# msmtp - an SMTP client
# programs.msmtp.enable = true;
#
#  [ N ]
# nano, a small user-friendly console text editor
# programs.nano.enable = true;
# nautilus-open-any-terminal
# programs.nautilus-open-any-terminal.enable = true;
# Network Block Device (nbd) support
# programs.nbd.enable = true;
# Nexttrace to the global environment and configure a setcap wrapper for it
# programs.nexttrace.enable = true;
# nix-index, a file database for nixpkgs
# programs.nix-index.enable = true;
# Expose extra paths to the sandbox depending on derivations' requiredSystemFeatures
# programs.nix-required-mounts.enable = true;
# Nixbit configuration
# programs.nixbit.enable = true;
# nm-applet, a NetworkManager control applet for GNOME
# programs.nm-applet.enable = true;
# noisetorch (+ setcap wrapper), a virtual microphone device with noise suppression
# programs.noisetorch.enable = true;
# npm global config
# programs.npm.enable = true;
# ns-usbloader application with udev rules applied
# programs.ns-usbloader.enable = true;
# nushell
# programs.nushell.enable = true;
# nvrs
# programs.nvrs.enable = true;
#
#  [ O ]
# oddjob, a D-Bus service which runs odd jobs on behalf of client applications
# programs.oddjobd.enable = true;
# ONLYOFFICE Desktop Editors, an open-source office suite
# programs.onlyoffice.enable = true;
# opengamepadui
# programs.opengamepadui.enable = true;
# OpenLogi, a local-first companion for Logitech HID++ peripherals
# programs.openlogi.enable = true;
# the openvpn3 client
# programs.openvpn3.enable = true;
#
#  [ P ]
# passless
# programs.passless.enable = true;
# pay-respects, an app which corrects your previous console command
# programs.pay-respects.enable = true;
# pinnacle
# programs.pinnacle.enable = true;
# pmount, a tool that allows normal users to mount removable devices without requiring root
# programs.pmount.enable = true;
# projecteur, an application for the Logitech Spotlight device (and similar)
# programs.projecteur.enable = true;
# this proxy
# programs.proxychains.enable = true;
# pulseview, a sigrok GUI
# programs.pulseview.enable = true;
#
#  [ Q ]
# QDMR - a GUI application and command line tool for programming DMR radios
# programs.qdmr.enable = true;
# qgroundcontrol
# programs.qgroundcontrol.enable = true;
# quark-goldleaf with udev rules applied
# programs.quark-goldleaf.enable = true;
#
#  [ R ]
# RenderDoc a frame-capture based graphics debugger
# programs.renderdoc.enable = true;
# river-classic, a dynamic tiling Wayland compositor
# programs.river-classic.enable = true;
# the rog-control-center application
# programs.rog-control-center.enable = true;
# Restricted User Shell
# programs.rush.enable = true;
# rust-motd, a Message Of The Day (MOTD) generator
# programs.rust-motd.enable = true;
# ryzen_monitor_ng, a userspace application for setting and getting Ryzen SMU (System Manage
# programs.ryzen-monitor-ng.enable = true;
#
#  [ S ]
# schroot, a lightweight virtualisation tool
# programs.schroot.enable = true;
# screen, a basic terminal multiplexer
# programs.screen.enable = true;
# sedutil, to manage self encrypting drives that conform to the Trusted Computing Group OPAL
# programs.sedutil.enable = true;
# sharing, a CLI tool for sharing files
# programs.sharing.enable = true;
# singularity
# programs.singularity.enable = true;
# skim fuzzy finder
# programs.skim.enable = true;
# sniffnet, a network traffic monitor application
# programs.sniffnet.enable = true;
# Solaar, the open source driver for Logitech devices
# programs.solaar.enable = true;
# steam
# programs.steam.enable = true;
# StreamController
# programs.streamcontroller.enable = true;
# streamdeck-ui
# programs.streamdeck-ui.enable = true;
# Sway, the i3-compatible tiling Wayland compositor
# programs.sway.enable = true;
# sysdig, a tracing tool
# programs.sysdig.enable = true;
#
#  [ T ]
# tack, flake-like toml nix pins
# programs.tack.enable = true;
# Blazingly fast general purpose fuzzy finder TUI
# programs.television.enable = true;
# Throne, a GUI proxy configuration manager
# programs.throne.enable = true;
# Thunar, the Xfce file manager
# programs.thunar.enable = true;
# trippy, a network diagnostic tool
# programs.trippy.enable = true;
# IBM Storage Protect (Tivoli Storage Manager, TSM) client command line applications with a
# programs.tsmClient.enable = true;
# TuxClocker, a hardware control and monitoring program
# programs.tuxclocker.enable = true;
#
#  [ U ]
# udevil, to mount filesystems without password
# programs.udevil.enable = true;
# Umbriel, a Wayland compositor built on wlroots and SceneFX
# programs.umbriel.enable = true;
# usbtop and required kernel module, to show estimated USB bandwidth
# programs.usbtop.enable = true;
# uwsm, which wraps standalone Wayland compositors with a set of Systemd units on the fly
# programs.uwsm.enable = true;
#
#  [ V ]
# Vi IMproved, an advanced text editor
# programs.vim.enable = true;
#
#  [ W ]
# waybar, a highly customizable Wayland bar for Sway and Wlroots based compositors
# programs.waybar.enable = true;
# Wayfire, a wayland compositor based on wlroots
# programs.wayfire.enable = true;
# miracle-wm, a tiling Mir based Wayland compositor
# programs.wayland.miracle-wm.enable = true;
# wayvnc, VNC server for wlroots based Wayland compositors
# programs.wayvnc.enable = true;
# whois, an intelligent WHOIS client
# programs.whois.enable = true;
# MikroTik Winbox
# programs.winbox.enable = true;
#
#  [ X ]
# Xastir Graphical APRS client
# programs.xastir.enable = true;
# Xfconf, the Xfce configuration storage system
# programs.xfconf.enable = true;
# bash completions for xonsh
# programs.xonsh.enable = true;
# XPPen PenTablet application
# programs.xppen.enable = true;
# all of the xscreensaver programs
# programs.xscreensaver.enable = true;
# xscreensaver
# programs.xscreensaver.sonar.enable = true;
# xss-lock
# programs.xss-lock.enable = true;
# xtool, with usbmuxd for access to iOS devices
# programs.xtool.enable = true;
#
#  [ Y ]
# ydotoold system service and ydotool for members of programs.ydotool.group
# programs.ydotool.enable = true;
# yubikey-manager
# programs.yubikey-manager.enable = true;
# yubikey-touch-detector
# programs.yubikey-touch-detector.enable = true;
#
#  [ Z ]
# ZMap, a network scanner designed for Internet-wide network surveys
# programs.zmap.enable = true;
# zsh-autosuggestions
# programs.zsh.autosuggestions.enable = true;
# zsh-syntax-highlighting
# programs.zsh.syntaxHighlighting.enable = true;
# zsh-ai natural language shell command generator
# programs.zsh.zsh-ai.enable = true;
# zsh-autoenv
# programs.zsh.zsh-autoenv.enable = true;

# ----------------------------------------------------------------------------
#  SYSTEM services (1243)
# ----------------------------------------------------------------------------
#
#  [ _ ]
# 3proxy
# services._3proxy.enable = true;
#
#  [ A ]
# the a2boot daemon
# services.a2boot.enable = true;
# acme-dns
# services.acme-dns.enable = true;
# the ACPI daemon
# services.acpid.enable = true;
# actual, a privacy focused app for managing your finances
# services.actual.enable = true;
# AdGuard Home network-wide ad blocker
# services.adguardhome.enable = true;
# Adwaita Bluetooth daemon
# services.adw-bluetooth.enable = true;
# Aerospike server
# services.aerospike.enable = true;
# Intel's Architectural Enclave Service Manager (AESM) for Intel SGX
# services.aesmd.enable = true;
# Agate Server
# services.agate.enable = true;
# agorakit
# services.agorakit.enable = true;
# Airsonic, the Free and Open Source media streaming server (fork of Subsonic and Libresonic
# services.airsonic.enable = true;
# Akkoma
# services.akkoma.enable = true;
# alerta
# services.alerta.enable = true;
# Alice Looking Glass
# services.alice-lg.enable = true;
# Grafana Alloy
# services.alloy.enable = true;
# alps
# services.alps.enable = true;
# Amazon CloudWatch Agent
# services.amazon-cloudwatch-agent.enable = true;
# Amazon SSM agent
# services.amazon-ssm-agent.enable = true;
# aMule daemon
# services.amule.enable = true;
# Ananicy, an auto nice daemon
# services.ananicy.enable = true;
# this angrr policy
# services.angrr.enable = true;
# anki-sync-server
# services.anki-sync-server.enable = true;
# this instance of Anubis
# services.anubis.enable = true;
# Anuko Time Tracker
# services.anuko-time-tracker.enable = true;
# Apache Kafka event streaming broker
# services.apache-kafka.enable = true;
# Arbtt statistics capture service
# services.arbtt.enable = true;
# archisteamfarm
# services.archisteamfarm.enable = true;
# armagetronad
# services.armagetronad.enable = true;
# artalk, a comment system
# services.artalk.enable = true;
# the asusd service for ASUS ROG laptops
# services.asusd.enable = true;
# the AppleTalk daemon
# services.atalkd.enable = true;
# Go module datastore and proxy
# services.athens.enable = true;
# Atlantis service
# services.atlantis.enable = true;
# the atticd, the Nix Binary Cache server
# services.atticd.enable = true;
# Atuin server for shell history sync
# services.atuin.enable = true;
# Audiobookshelf, self-hosted audiobook and podcast server
# services.audiobookshelf.enable = true;
# Aurral, a self-hosted music discovery, library management, and streaming service
# services.aurral.enable = true;
# Authelia instance
# services.authelia.enable = true;
# auto-cpufreq daemon
# services.auto-cpufreq.enable = true;
# auto-epp for amd active pstate
# services.auto-epp.enable = true;
# Autobrr
# services.autobrr.enable = true;
# automx2
# services.automx2.enable = true;
# AutoMySQLBackup
# services.automysqlbackup.enable = true;
# handling of hotplug and sleep events by autorandr
# services.autorandr.enable = true;
# the autosuspend daemon
# services.autosuspend.enable = true;
# the autotier passthrough tiering filesystem
# services.autotierfs.enable = true;
# awstats web service
# services.awstats.enable = true;
# AX.25 axlisten daemon
# services.ax25.axlisten.enable = true;
# Enables the axport interface
# services.ax25.axports.enable = true;
# Ayatana Indicators, a continuation of Canonical's Application Indicators
# services.ayatana-indicators.enable = true;
#
#  [ B ]
# the babeld network routing daemon
# services.babeld.enable = true;
# baikal
# services.baikal.enable = true;
# bazarr, a subtitle manager for Sonarr and Radarr
# services.bazarr.enable = true;
# BigClown gateway
# services.bcg.enable = true;
# the Beanstalk work queue
# services.beanstalkd.enable = true;
# Ethereum Swarm Bee
# services.bee.enable = true;
# below' resource monitor
# services.below.enable = true;
# bentopdf Privacy First PDF Toolkit
# services.bentopdf.enable = true;
# bepasty, a binary pastebin server
# services.bepasty.enable = true;
# beszel agent
# services.beszel.agent.enable = true;
# beszel hub
# services.beszel.hub.enable = true;
# the Biboumi XMPP gateway to IRC
# services.biboumi.enable = true;
# Bifrost, a high-performance LLM gateway with native MCP support
# services.bifrost.enable = true;
# BIND domain name server
# services.bind.enable = true;
# BIRD Internet Routing Daemon
# services.bird.enable = true;
# Bird Looking Glass Frontend Webserver
# services.bird-lg.enable = true;
# Birdwatcher
# services.birdwatcher.enable = true;
# Bitbox bridge daemon, for use with Bitbox hardware wallets
# services.bitbox-bridge.enable = true;
# Bitmagnet service
# services.bitmagnet.enable = true;
# Bitwarden Directory Connector
# services.bitwarden-directory-connector-cli.enable = true;
# Blackfire profiler agent
# services.blackfire-agent.enable = true;
# Blendfarm, a render farm management software for Blender
# services.blendfarm.enable = true;
# blocky, a fast and lightweight DNS proxy as ad-blocker for local network with many feature
# services.blocky.enable = true;
# bluemap
# services.bluemap.enable = true;
# pds
# services.bluesky-pds.enable = true;
# bonsaid
# services.bonsaid.enable = true;
# BookOrbit
# services.bookorbit.enable = true;
# BookStack: A platform to create documentation/wiki content built with PHP & Laravel
# services.bookstack.enable = true;
# bootvine, a live dependency tree of systemd jobs on the boot console, similar to nix-outpu
# services.bootvine.enable = true;
# borgmatic
# services.borgmatic.enable = true;
# bpftune BPF driven auto-tuning
# services.bpftune.enable = true;
# Broadcast Box
# services.broadcast-box.enable = true;
# buffyboard framebuffer keyboard (on-screen keyboard)
# services.buffyboard.enable = true;
# Bulwark, a modern, self-hosted webmail client for Stalwart Mail Server
# services.bulwark.enable = true;
# the ByeDPI service
# services.byedpi.enable = true;
#
#  [ C ]
# c2fmzq-server
# services.c2fmzq-server.enable = true;
# Cachix Deploy Agent:
# services.cachix-agent.enable = true;
# Cachix Watch Store:
# services.cachix-watch-store.enable = true;
# Caddy web server
# services.caddy.enable = true;
# Cadvisor service
# services.cadvisor.enable = true;
# cage kiosk service
# services.cage.enable = true;
# calibre-server (e-book software)
# services.calibre-server.enable = true;
# Calibre-Web
# services.calibre-web.enable = true;
# Canaille
# services.canaille.enable = true;
# Cardwire eBPF-based GPU manager daemon
# services.cardwired.enable = true;
# Apache Cassandra – Scalable and highly available database
# services.cassandra.enable = true;
# castsponsorskip
# services.castsponsorskip.enable = true;
# cato-client service
# services.cato-client.enable = true;
# Centrifugo messaging server
# services.centrifugo.enable = true;
# Ceph global configuration
# services.ceph.enable = true;
# certmgr
# services.certmgr.enable = true;
# Cert Spotter, a Certificate Transparency log monitor
# services.certspotter.enable = true;
# Cloudflare Dynamic DNS Client
# services.cfdyndns.enable = true;
# the CFSSL CA api-server
# services.cfssl.enable = true;
# cgminer, an ASIC/FPGA/GPU miner for bitcoin and litecoin
# services.cgminer.enable = true;
# changedetection-io
# services.changedetection-io.enable = true;
# Chhoto URL
# services.chhoto-url.enable = true;
# Chisel Tunnel Server
# services.chisel-server.enable = true;
# ChromaDB, an open-source AI application database
# services.chromadb.enable = true;
# ClamAV clamd daemon
# services.clamav.enable = true;
# clatd
# services.clatd.enable = true;
# ClickHouse database server
# services.clickhouse.enable = true;
# clight
# services.clight.enable = true;
# Clipcat clipboard daemon
# services.clipcat.enable = true;
# clipmenu, the clipboard management daemon
# services.clipmenu.enable = true;
# CLIProxyAPI
# services.cliproxyapi.enable = true;
# Cloudflare Dynamic DNS service
# services.cloudflare-ddns.enable = true;
# Cloudflare Dynamic DNS Client
# services.cloudflare-dyndns.enable = true;
# Cloudflare Zero Trust client daemon
# services.cloudflare-warp.enable = true;
# Cloudflare Tunnel client daemon (formerly Argo Tunnel)
# services.cloudflared.enable = true;
# Cloudlog
# services.cloudlog.enable = true;
# cntlm, which starts a local proxy
# services.cntlm.enable = true;
# Cockpit
# services.cockpit.enable = true;
# CockroachDB Server
# services.cockroachdb.enable = true;
# cocoon
# services.cocoon.enable = true;
# code-server
# services.code-server.enable = true;
# Coder service
# services.coder.enable = true;
# collabora-online
# services.collabora-online.enable = true;
# collectd agent
# services.collectd.enable = true;
# colord, the color management daemon
# services.colord.enable = true;
# ComfyUI
# services.comfyui.enable = true;
# CommaFeed
# services.commafeed.enable = true;
# confd, a service to manage local application configuration files using templates and data
# services.confd.enable = true;
# Enable the conman Console manager
# services.conman.enable = true;
# consul-alerts
# services.consul.enable = true;
# Convos
# services.convos.enable = true;
# cook-cli
# services.cook-cli.enable = true;
# Coredns dns server
# services.coredns.enable = true;
# CoreRAD IPv6 NDP RA daemon
# services.corerad.enable = true;
# corosync
# services.corosync.enable = true;
# Corteza, a low-code platform
# services.corteza.enable = true;
# coturn TURN server
# services.coturn.enable = true;
# CouchDB Server
# services.couchdb.enable = true;
# Crab-hole Service
# services.crab-hole.enable = true;
# setting up wifi hotspots using create_ap
# services.create_ap.enable = true;
# croc relay
# services.croc.enable = true;
# cross-seed
# services.cross-seed.enable = true;
# CrossMacro, a cross-platform mouse and keyboard macro application
# services.crossmacro.enable = true;
# CrowdSec Security Engine
# services.crowdsec.enable = true;
# CrowdSec Firewall Bouncer
# services.crowdsec-firewall-bouncer.enable = true;
# cryptpad
# services.cryptpad.enable = true;
# Cyrus IMAP, an email, contacts and calendar server
# services.cyrus-imap.enable = true;
#
#  [ D ]
# dae, a Linux high-performance transparent proxy solution based on eBPF
# services.dae.enable = true;
# Dante SOCKS proxy
# services.dante.enable = true;
# DarkHTTPd web server
# services.darkhttpd.enable = true;
# Dashy, a highly customizable, easy to use, privacy-respecting dashboard app
# services.dashy.enable = true;
# Datadog-agent v7 monitoring service
# services.datadog-agent.enable = true;
# davfs2
# services.davfs2.enable = true;
# Davis is a caldav and carddav server
# services.davis.enable = true;
# davmail, an MS Exchange gateway
# services.davmail.enable = true;
# Dawarich, a self-hostable alternative to Google Location History
# services.dawarich.enable = true;
# db-rest service
# services.db-rest.enable = true;
# dbus in stage 1
# services.dbus.enable = true;
# ddccontrol for controlling displays
# services.ddccontrol.enable = true;
# Container to update DNS records periodically with WebUI for many DNS providers
# services.ddns-updater.enable = true;
# deCONZ, a Zigbee gateway for use with ConBee/RaspBee hardware (https://phoscon.de/)
# services.deconz.enable = true;
# Deluge daemon
# services.deluge.enable = true;
# matrix.org dendrite
# services.dendrite.enable = true;
# dependency-track
# services.dependency-track.enable = true;
# the Budgie desktop
# services.desktopManager.budgie.enable = true;
# COSMIC desktop environment
# services.desktopManager.cosmic.enable = true;
# essential services for GNOME3
# services.desktopManager.gnome.enable = true;
# the Lomiri graphical shell (formerly known as Unity8)
# services.desktopManager.lomiri.enable = true;
# contractor, a desktop-wide extension service used by Pantheon
# services.desktopManager.pantheon.enable = true;
# devmon, an automatic device mounting daemon
# services.devmon.enable = true;
# Devpi Server
# services.devpi-server.enable = true;
# the OpenID Connect and OAuth2 identity provider
# services.dex.enable = true;
# the deye-dummycloud service
# services.deye-dummycloud.enable = true;
# Dgraph native GraphQL database with a graph backend
# services.dgraph.enable = true;
# Discourse, an open source discussion platform
# services.discourse.enable = true;
# Disnix
# services.disnix.enable = true;
# shared display manager integration
# services.displayManager.enable = true;
# Airlock, a clean and modern Material Design 3 Quickshell greeter for greetd
# services.displayManager.airlock.enable = true;
# COSMIC greeter
# services.displayManager.cosmic-greeter.enable = true;
# Dux Greeter
# services.displayManager.dux-greeter.enable = true;
# GDM, the GNOME Display Manager
# services.displayManager.gdm.enable = true;
# generic display manager integration - deprecated
# services.displayManager.generic.enable = true;
# displayManager.lemurs
# services.displayManager.lemurs.enable = true;
# ly as the display manager
# services.displayManager.ly.enable = true;
# phrog, a touch-friendly greetd greeter built on Phosh
# services.displayManager.phrog.enable = true;
# Plasma Login Manager
# services.displayManager.plasma-login-manager.enable = true;
# experimental Wayland support
# services.displayManager.sddm.enable = true;
# distccd, a distributed C/C++ compiler
# services.distccd.enable = true;
# dnscrypt-proxy
# services.dnscrypt-proxy.enable = true;
# dnsdist domain name server
# services.dnsdist.enable = true;
# dnsproxy
# services.dnsproxy.enable = true;
# do-agent, the DigitalOcean droplet metrics agent
# services.do-agent.enable = true;
# Docker Registry
# services.dockerRegistry.enable = true;
# Docling Serve server
# services.docling-serve.enable = true;
# Documize Wiki
# services.documize.enable = true;
# DocuSeal, open source document signing
# services.docuseal.enable = true;
# docuum daemon
# services.docuum.enable = true;
# doh-proxy-rust
# services.doh-proxy-rust.enable = true;
# DNS-over-HTTPS server
# services.doh-server.enable = true;
# dolibarr
# services.dolibarr.enable = true;
# the dovecot 2.x POP3/IMAP server
# services.dovecot2.enable = true;
# DragonflyDB
# services.dragonflydb.enable = true;
# Drasl
# services.drasl.enable = true;
# Draupnir, a moderations bot for Matrix
# services.draupnir.enable = true;
# Drupal web application
# services.drupal.enable = true;
# dsnet, a centralised Wireguard VPN manager
# services.dsnet.enable = true;
# DuckDNS Dynamic DNS Client
# services.duckdns.enable = true;
# duckling
# services.duckling.enable = true;
# dufs file server
# services.dufs.enable = true;
# dump1090-fa
# services.dump1090-fa.enable = true;
# Dunst notification daemon
# services.dunst.enable = true;
# Duplicati
# services.duplicati.enable = true;
# backups with duplicity
# services.duplicity.enable = true;
# dwm-status user service
# services.dwm-status.enable = true;
#
#  [ E ]
# E-IMZO
# services.e-imzo.enable = true;
# EasyTier daemon
# services.easytier.enable = true;
# ebusd, a daemon for communication with eBUS heating systems
# services.ebusd.enable = true;
# echoip
# services.echoip.enable = true;
# Amazon ECS agent
# services.ecs-agent.enable = true;
# Quectel EG25 modem manager service
# services.eg25-manager.enable = true;
# elasticsearch curator
# services.elasticsearch-curator.enable = true;
# Elephant application launcher backend
# services.elephant.enable = true;
# Elk, a nimble Mastodon web client
# services.elk.enable = true;
# endlessh service
# services.endlessh.enable = true;
# endlessh-go service
# services.endlessh-go.enable = true;
# engelsystem, an online tool for coordinating volunteers and shifts on large events
# services.engelsystem.enable = true;
# Envfs filesystem
# services.envfs.enable = true;
# Envoy reverse proxy
# services.envoy.enable = true;
# Ergo service
# services.ergo.enable = true;
# Ergo IRC daemon
# services.ergochat.enable = true;
# Ethereum implementation on the efficiency frontier
# services.erigon.enable = true;
# ErsatzTV
# services.ersatztv.enable = true;
# ESDM service configuration
# services.esdm.enable = true;
# Espanso
# services.espanso.enable = true;
# ESPHome Device Builder, for making custom firmwares for ESP32/ESP8266
# services.esphome.enable = true;
# Eternal Terminal server
# services.eternal-terminal.enable = true;
# etesync-dav, end-to-end encrypted sync for contacts, calendars and tasks
# services.etesync-dav.enable = true;
# EVCC, the extensible EV Charge Controller and Home Energy Management System
# services.evcc.enable = true;
# evdevremapkeys, a daemon to remap events on linux input devices
# services.evdevremapkeys.enable = true;
# evremap, a keyboard input remapper for Linux/Wayland systems
# services.evremap.enable = true;
#
#  [ F ]
# the fakeroute service
# services.fakeroute.enable = true;
# Falco, a runtime security tool that detects unexpected behavior from kernel events
# services.falco.enable = true;
# fanout
# services.fanout.enable = true;
# the fastnetmon-advanced DDoS Protection daemon
# services.fastnetmon-advanced.enable = true;
# fediwall, a social media wall for the fediverse
# services.fediwall.enable = true;
# the web version of Feishin
# services.feishin.enable = true;
# the Apache Felix OSGi service
# services.felix.enable = true;
# FerretDB, an Open Source MongoDB alternative
# services.ferretdb.enable = true;
# the Fider server
# services.fider.enable = true;
# filebeat
# services.filebeat.enable = true;
# FileBrowser
# services.filebrowser.enable = true;
# FileSender
# services.filesender.enable = true;
# the Firebird super server
# services.firebird.enable = true;
# Firefly III: A free and open source personal finance manager
# services.firefly-iii.enable = true;
# Firefly III Data Importer
# services.firefly-iii-data-importer.enable = true;
# the Firefox Sync storage service
# services.firefox-syncserver.enable = true;
# FireQOS
# services.fireqos.enable = true;
# FirewallD
# services.firewalld.enable = true;
# the firezone gui client
# services.firezone.gui-client.enable = true;
# the firezone headless client
# services.firezone.headless-client.enable = true;
# the firezone relay server
# services.firezone.relay.enable = true;
# the Firezone server
# services.firezone.server.enable = true;
# Flame, a self-hosted startpage for your server
# services.flame.enable = true;
# flannel
# services.flannel.enable = true;
# FlapAlerted
# services.flap-alerted.enable = true;
# FlareSolverr, a proxy server to bypass Cloudflare protection
# services.flaresolverr.enable = true;
# Flarum discussion platform
# services.flarum.enable = true;
# FlexGet daemon
# services.flexget.enable = true;
# flood
# services.flood.enable = true;
# Fluent Bit
# services.fluent-bit.enable = true;
# fluentd, a data/log collector
# services.fluentd.enable = true;
# Fluidd, a Klipper web interface for managing your 3d printer
# services.fluidd.enable = true;
# Folding@home client
# services.foldingathome.enable = true;
# Forgejo, a software forge
# services.forgejo.enable = true;
# this Forgejo Runner instance
# services.forgejo-runner.enable = true;
# FoundationDB Server
# services.foundationdb.enable = true;
# fprintd daemon and PAM module for fingerprint readers handling
# services.fprintd.enable = true;
# Framework Control device hardware service
# services.framework-control.enable = true;
# freeciv
# services.freeciv.enable = true;
# the freeradius server
# services.freeradius.enable = true;
# FreeScout helpdesk application
# services.freescout.enable = true;
# FreeSWITCH
# services.freeswitch.enable = true;
# FreshRSS RSS aggregator and reader with php-fpm backend
# services.freshrss.enable = true;
# Frigate NVR
# services.frigate.enable = true;
# Gouvernment planer web app Govplan
# services.froide-govplan.enable = true;
# frp
# services.frp.enable = true;
# FRR
# services.frr.enable = true;
# Fusion Inventory Agent
# services.fusionInventory.enable = true;
#
#  [ G ]
# g3proxy, a generic purpose forward proxy
# services.g3proxy.enable = true;
# g810-led, a Linux LED controller for some Logitech G Keyboards
# services.g810-led.enable = true;
# Galene Service
# services.galene.enable = true;
# Galene Speech-to-Text bot
# services.galene-stt.enable = true;
# gammu-smsd daemon
# services.gammu-smsd.enable = true;
# Gancio, a shared agenda for local communities
# services.gancio.enable = true;
# Garage Object Storage (S3 compatible)
# services.garage.enable = true;
# GARM, a self-hosted runner manager for GitHub Actions and Gitea Actions
# services.garm.enable = true;
# Gatus
# services.gatus.enable = true;
# gemstash, a cache for rubygems.org and a private gem server
# services.gemstash.enable = true;
# periodic downloading of GeoIP databases using geoipupdate
# services.geoipupdate.enable = true;
# Geoserver service
# services.geoserver.enable = true;
# geph client daemon
# services.geph.enable = true;
# Gerrit service
# services.gerrit.enable = true;
# Ghostfolio
# services.ghostfolio.enable = true;
# Gitea Actions Runner instance
# services.gitea-actions-runner.enable = true;
# the GitLab Pages service
# services.gitlab.enable = true;
# Gitlab Runner
# services.gitlab-runner.enable = true;
# GitLab container registry
# services.gitlab.registry.enable = true;
# glance
# services.glance.enable = true;
# Glances
# services.glances.enable = true;
# GlitchTip
# services.glitchtip.enable = true;
# GLPI Agent
# services.glpiAgent.enable = true;
# GlusterFS Daemon
# services.glusterfs.enable = true;
# the gmediarender DLNA renderer
# services.gmediarender.enable = true;
# GNOME Settings Daemon
# services.gnome.gnome-settings-daemon.enable = true;
# GNS3 Server daemon
# services.gns3-server.enable = true;
# IMAP/SMTP autodiscover feature for mail clients
# services.go-autoconfig.enable = true;
# go-camo service
# services.go-camo.enable = true;
# go-csp-collector, a content security policy violation collector
# services.go-csp-collector.enable = true;
# go-httpbin
# services.go-httpbin.enable = true;
# go-shadowsocks2 server
# services.go-shadowsocks2.server.enable = true;
# go2rtc streaming server
# services.go2rtc.enable = true;
# goatcounter
# services.goatcounter.enable = true;
# GoBGP Routing Daemon
# services.gobgpd.enable = true;
# gocd-agent
# services.gocd-agent.enable = true;
# gocd-server
# services.gocd-server.enable = true;
# gocron, a task scheduler
# services.gocron.enable = true;
# GoDNS service
# services.godns.enable = true;
# goeland, an alternative to rss2email
# services.goeland.enable = true;
# Lightweight selfhosted Firefox Send alternative without public upload
# services.gokapi.enable = true;
# Gollum, a git-powered wiki service
# services.gollum.enable = true;
# Gonic music server
# services.gonic.enable = true;
# gophernicus, a modern gopher daemon
# services.gophernicus.enable = true;
# Goss daemon
# services.goss.enable = true;
# Gotenberg, a stateless API for PDF files
# services.gotenberg.enable = true;
# Gotify webserver
# services.gotify.enable = true;
# ActivityPub social network server
# services.gotosocial.enable = true;
# Goupile server
# services.goupile.enable = true;
# Govee2MQTT
# services.govee2mqtt.enable = true;
# Gradient, a Nix-CI for Teams
# services.gradient.enable = true;
# the Gradient worker
# services.gradient.worker.enable = true;
# grafana
# services.grafana.enable = true;
# grafana-image-renderer
# services.grafana-image-renderer.enable = true;
# grafana-to-ntfy, a Grafana/Alertmanager to ntfy.sh bridge
# services.grafana-to-ntfy.enable = true;
# grafana_reporter
# services.grafana_reporter.enable = true;
# grav
# services.grav.enable = true;
# Graylog, a log management solution
# services.graylog.enable = true;
# Greenclip, a clipboard manager
# services.greenclip.enable = true;
# Greenlight web interface for BigBlueButton
# services.greenlight.enable = true;
# greetd, a minimal and flexible login manager daemon
# services.greetd.enable = true;
# Whether to enable Grimmory Server
# services.grimmory.enable = true;
# Grist
# services.grist.enable = true;
# grocy
# services.grocy.enable = true;
# gs1200-exporter
# services.gs1200-exporter.enable = true;
# Apache Guacamole Client (Tomcat)
# services.guacamole-client.enable = true;
# Apache Guacamole Server (guacd)
# services.guacamole-server.enable = true;
# Guix build daemon service
# services.guix.enable = true;
# gvpe
# services.gvpe.enable = true;
#
#  [ H ]
# H2O web server
# services.h2o.enable = true;
# gateway role for deploying hadoop configs
# services.hadoop.enable = true;
# Handheld Daemon
# services.handheld-daemon.enable = true;
# HAProxy, the reliable, high performance TCP/HTTP load balancer
# services.haproxy.enable = true;
# the driver for Argon One Raspberry Pi case fan and power button
# services.hardware.argonone.enable = true;
# DeepCool Digital monitoring daemon
# services.hardware.deepcool-digital-linux.enable = true;
# One-shot service to disable dell bios fan control on startup
# services.hardware.dell-bios-fan-control.enable = true;
# OpenRGB server, for RGB lighting control
# services.hardware.openrgb.enable = true;
# Harmonia: Nix binary cache written in Rust
# services.harmonia.enable = true;
# Self-hosted and fully-automated ActivityPub bridge for static sites
# services.hatsu.enable = true;
# haveged entropy daemon, which refills /dev/random when low
# services.haveged.enable = true;
# haven
# services.haven.enable = true;
# HBase master in standalone mode with embedded regionserver and zookeper
# services.hbase-standalone.enable = true;
# Hard Drive Active Protection System Daemon, devices are detected and managed automatically
# services.hdapsd.enable = true;
# hddfancontrol daemon
# services.hddfancontrol.enable = true;
# Headplane
# services.headplane.enable = true;
# headscale, Open Source coordination server for Tailscale
# services.headscale.enable = true;
# healthchecks
# services.healthchecks.enable = true;
# Heapster monitoring
# services.heapster.enable = true;
# heartbeat, uptime monitoring
# services.heartbeat.enable = true;
# hebbot
# services.hebbot.enable = true;
# the HedgeDoc Markdown Editor
# services.hedgedoc.enable = true;
# the Matrix to IRC bridge
# services.heisenbridge.enable = true;
# hickory-dns
# services.hickory-dns.enable = true;
# Hister, a web history service with content-based search
# services.hister.enable = true;
# Hitch Server
# services.hitch.enable = true;
# hledger-web service
# services.hledger-web.enable = true;
# Hockeypuck OpenPGP Key Server
# services.hockeypuck.enable = true;
# home-assistant-matter-hub, a Matter bridge for Home Assistant
# services.home-assistant-matter-hub.enable = true;
# homebox
# services.homebox.enable = true;
# Homebridge: Homekit home automation
# services.homebridge.enable = true;
# systemd home area/user account manager
# services.homed.enable = true;
# Homepage Dashboard, a highly customizable application dashboard
# services.homepage-dashboard.enable = true;
# A dead simple static HOMepage for your servER to keep your services on hand, from a simple
# services.homer.enable = true;
# Haskell documentation server
# services.hoogle.enable = true;
# hostapd, a user space daemon for access point and authentication servers
# services.hostapd.enable = true;
# hound
# services.hound.enable = true;
# howdy
# services.howdy.enable = true;
# HQPlayer Embedded
# services.hqplayerd.enable = true;
# the Apache HTTP Server
# services.httpd.enable = true;
# https-dns-proxy daemon
# services.https-dns-proxy.enable = true;
# the WebSocket server streaming live build logs to the web interface
# services.hydra.enable = true;
# the Hydra build agent, which connects to the queue runner over gRPC and executes builds
# services.hydra-builder.enable = true;
# HylaFAX server
# services.hylafax.enable = true;
# Hyphanet daemon
# services.hyphanet.enable = true;
# hypridle, Hyprland's idle daemon
# services.hypridle.enable = true;
# hyprwhspr-rs
# services.hyprwhspr-rs.enable = true;
#
#  [ I ]
# I2P router
# services.i2p.enable = true;
# i2pd (I2P network router)
# services.i2pd.enable = true;
# Icecast server
# services.icecast.enable = true;
# Icecream Daemon
# services.icecream.daemon.enable = true;
# Icecream Scheduler
# services.icecream.scheduler.enable = true;
# the icingaweb2 web interface
# services.icingaweb2.enable = true;
# Improved file manager, a single-file web-based filemanager Lightweight and minimal, served
# services.ifm.enable = true;
# IIO-Niri
# services.iio-niri.enable = true;
# imaginary image processing microservice
# services.imaginary.enable = true;
# Immich
# services.immich.enable = true;
# Immich Kiosk slideshow service
# services.immich-kiosk.enable = true;
# Immich Public Proxy
# services.immich-public-proxy.enable = true;
# ImmichFrame
# services.immichframe.enable = true;
# synchronise your machine's IP address with a dynamic DNS provider using inadyn
# services.inadyn.enable = true;
# infinoted
# services.infinoted.enable = true;
# the influxdb server
# services.influxdb.enable = true;
# the influxdb2 server
# services.influxdb2.enable = true;
# the Infinite Noise TRNG driver
# services.infnoise.enable = true;
# input-remapper, an easy to use tool to change the mapping of your input device buttons
# services.input-remapper.enable = true;
# InputPlumber
# services.inputplumber.enable = true;
# InspIRCd
# services.inspircd.enable = true;
# Intel's low power mode daemon
# services.intel-lpmd.enable = true;
# Microsoft Intune
# services.intune.enable = true;
# inventree
# services.inventree.enable = true;
# Invidious
# services.invidious.enable = true;
# the invidious-router service
# services.invidious-router.enable = true;
# InvoicePlane web application
# services.invoiceplane.enable = true;
# iperf3 network throughput testing server
# services.iperf3.enable = true;
# Pinset orchestration for IPFS - requires ipfs daemon to be useful
# services.ipfs-cluster.enable = true;
# the userspace daemon for Intel Precise Touch & Stylus
# services.iptsd.enable = true;
# IRCD
# services.ircdHybrid.enable = true;
# irqbalance daemon
# services.irqbalance.enable = true;
# isso, a commenting server similar to Disqus
# services.isso.enable = true;
#
#  [ J ]
# JACK Audio Connection Kit
# services.jack.enable = true;
# Jackett, API support for your favorite torrent trackers
# services.jackett.enable = true;
# Jellyfin Media Server
# services.jellyfin.enable = true;
# Jellystat, a statistics app for Jellyfin
# services.jellystat.enable = true;
# Jenkins, a continuous integration server
# services.jenkins.enable = true;
# the Jenkins Job Builder (JJB) service
# services.jenkins.jobBuilder.enable = true;
# Jitsi BRoadcasting Infrastructure
# services.jibri.enable = true;
# Jitsi Conference Focus - component of Jitsi Meet
# services.jicofo.enable = true;
# Jitsi Gateway to SIP - component of Jitsi Meet
# services.jigasi.enable = true;
# Jirafeau file upload application
# services.jirafeau.enable = true;
# Jitsi Meet - Secure, Simple and Scalable Video Conferences
# services.jitsi-meet.enable = true;
# Jitsi Videobridge, a WebRTC compatible video router
# services.jitsi-videobridge.enable = true;
# jitterentropy-rngd service configuration
# services.jitterentropy-rngd.enable = true;
# jmusicbot, a Discord music bot that's easy to set up and run yourself
# services.jmusicbot.enable = true;
# Jottacloud Command-line Tool
# services.jotta-cli.enable = true;
# journalbeat
# services.journalbeat.enable = true;
# the HTTP gateway to the journal
# services.journald.gateway.enable = true;
# receiving systemd journals from the network
# services.journald.remote.enable = true;
# uploading the systemd journal to a remote server
# services.journald.upload.enable = true;
# support for Nintendo Pro Controllers and Joycons
# services.joycond.enable = true;
# Jupyter development server
# services.jupyter.enable = true;
# Jupyterhub development server
# services.jupyterhub.enable = true;
#
#  [ K ]
# kanata, a tool to improve keyboard comfort and usability with advanced customization
# services.kanata.enable = true;
# the Arsenik keymap, implemented with kanata
# services.kanata-config-aekeynox.enable = true;
# Kanboard
# services.kanboard.enable = true;
# the Kanidm server
# services.kanidm.enable = true;
# kanshi, a Wayland daemon that automatically configures outputs
# services.kanshi.enable = true;
# kapacitor
# services.kapacitor.enable = true;
# Kapla storage and transport service
# services.kapla.enable = true;
# Enable the Karakeep service
# services.karakeep.enable = true;
# the Karma dashboard service
# services.karma.enable = true;
# kasmweb
# services.kasmweb.enable = true;
# Kavita reading server
# services.kavita.enable = true;
# Kea DHCP4 server
# services.kea.enable = true;
# Kener, this assumes a reverse proxy to be set
# services.kener.enable = true;
# the kerberos authentication server
# services.kerberos_server.enable = true;
# keter, a web app deployment manager
# services.keter.enable = true;
# keyd, a key remapping daemon
# services.keyd.enable = true;
# kismet
# services.kismet.enable = true;
# the kiwix-serve server
# services.kiwix-serve.enable = true;
# building of firmware for manual flashing
# services.klipper.enable = true;
# automatic generation of the defcfg block
# services.kmonad.enable = true;
# use kmscon instead of autovt
# services.kmscon.enable = true;
# Knot authoritative-only DNS server
# services.knot.enable = true;
# koito
# services.koito.enable = true;
# Komga, a free and open source comics/mangas media server
# services.komga.enable = true;
# Periphery, a multi-server Docker and Git deployment agent by Komodo
# services.komodo-periphery.enable = true;
# Krill, RPKI CA and Publication Server
# services.krill.enable = true;
# kthxbye alert acknowledgement management daemon
# services.kthxbye.enable = true;
# Kubernetes addon manager
# services.kubernetes.enable = true;
# kubernetes dns addon
# services.kubernetes.addons.dns.enable = true;
# the Interplanetary File System (WARNING: may cause severe network degradation)
# services.kubo.enable = true;
# the Kvrocks server
# services.kvrocks.enable = true;
#
#  [ L ]
# Labgrid Coordinator
# services.labgrid.coordinator.enable = true;
# the LanguageTool server, a multilingual spelling, style, and grammar checker that helps co
# services.languagetool.enable = true;
# LANraragi
# services.lanraragi.enable = true;
# SuiteNumérique Docs
# services.lasuite-docs.enable = true;
# SuiteNumérique Drive
# services.lasuite-drive.enable = true;
# SuiteNumérique Meet
# services.lasuite-meet.enable = true;
# Lauti community event calendar web app
# services.lauti.enable = true;
# Lavalink
# services.lavalink.enable = true;
# leaps, a pair programming service
# services.leaps.enable = true;
# legit git web frontend
# services.legit.enable = true;
# Lemmy, a federated alternative to Reddit
# services.lemmy.enable = true;
# LiberaForms
# services.liberaforms.enable = true;
# libinput
# services.libinput.enable = true;
# the LibreChat server
# services.librechat.enable = true;
# LibreNMS network monitoring system
# services.librenms.enable = true;
# LibreQoS, a traffic shaping and quality-of-experience management platform
# services.libreqos.enable = true;
# LibreSpeed server
# services.librespeed.enable = true;
# Libreswan IPsec service
# services.libreswan.enable = true;
# LibreTranslate service
# services.libretranslate.enable = true;
# LibVirt VM snapshots
# services.libvirtd.autoSnapshot.enable = true;
# Lidarr, a Usenet/BitTorrent music downloader
# services.lidarr.enable = true;
# lifecycled, a daemon for responding to AWS AutoScaling Lifecycle Hooks
# services.lifecycled.enable = true;
# Lightouse Beacon node
# services.lighthouse.enable = true;
# collectd subservice accessible at http://yourserver/collectd
# services.lighttpd.collectd.enable = true;
# Limesurvey web application
# services.limesurvey.enable = true;
# linkding, a self-hosted bookmark manager
# services.linkding.enable = true;
# Linkwarden
# services.linkwarden.enable = true;
# linux-enable-ir-emitter
# services.linux-enable-ir-emitter.enable = true;
# linyaps, a cross-distribution package manager with sandboxed apps and shared runtime
# services.linyaps.enable = true;
# the LIRC daemon, to receive and send infrared signals
# services.lirc.enable = true;
# Listmonk, this module assumes a reverse proxy to be set
# services.listmonk.enable = true;
# LiteLLM server
# services.litellm.enable = true;
# litestream
# services.litestream.enable = true;
# the livekit server
# services.livekit.enable = true;
# the livekit ingress service
# services.livekit.ingress.enable = true;
# lk-jwt-service
# services.lk-jwt-service.enable = true;
# llama.cpp HTTP server
# services.llama-cpp.enable = true;
# the llama-swap service
# services.llama-swap.enable = true;
# lldap, a lightweight authentication server that provides an opinionated, simplified LDAP i
# services.lldap.enable = true;
# Link Layer Discovery Protocol Daemon
# services.lldpd.enable = true;
# Local-Content-Share
# services.local-content-share.enable = true;
# logcheck cron job, to mail anomalies in the system logfiles to the administrator
# services.logcheck.enable = true;
# LogiOps, a unofficial userspace driver for HID++ Logitech devices
# services.logiops.enable = true;
# logkeys, a keylogger service
# services.logkeys.enable = true;
# the logrotate systemd service
# services.logrotate.enable = true;
# Grafana Loki
# services.loki.enable = true;
# Lokinet daemon
# services.lokinet.enable = true;
# a Loops instance
# services.loops-server.enable = true;
# LubeLogger, a self-hosted, open-source, web-based vehicle maintenance and fuel milage trac
# services.lubelogger.enable = true;
# lvm2
# services.lvm.enable = true;
# lxd-image-server
# services.lxd-image-server.enable = true;
# Enable Reticulum Network Lightweight Extensible Message Format Daemon (lxmd)
# services.lxmd.enable = true;
#
#  [ M ]
# mackerel.io agent
# services.mackerel-agent.enable = true;
# Maddy, a free an open source mail server
# services.maddy.enable = true;
# Magic Wormhole Mailbox Server
# services.magic-wormhole-mailbox-server.enable = true;
# Magnetico, Bittorrent DHT crawler
# services.magnetico.enable = true;
# MailCatcher, an SMTP server and web interface to locally test outbound emails
# services.mailcatcher.enable = true;
# MailHog, web and API based SMTP testing
# services.mailhog.enable = true;
# LDAP auth
# services.mailman.enable = true;
# a modern and responsive user interface for Klipper
# services.mainsail.enable = true;
# Manticoresearch
# services.manticore.enable = true;
# MaryTTS
# services.marytts.enable = true;
# Mastodon, a federated social network server
# services.mastodon.enable = true;
# matrix-alertmanager
# services.matrix-alertmanager.enable = true;
# the Matrix/IRC bridge
# services.matrix-appservice-irc.enable = true;
# Matrix Authentication Service
# services.matrix-authentication-service.enable = true;
# matrix-conduit
# services.matrix-conduit.enable = true;
# continuwuity
# services.matrix-continuwuity.enable = true;
# matrix-hookshot, a bridge between Matrix and project management services
# services.matrix-hookshot.enable = true;
# matrix.org synapse, the reference homeserver
# services.matrix-synapse.enable = true;
# tuwunel
# services.matrix-tuwunel.enable = true;
# Matter-server
# services.matter-server.enable = true;
# Matterbridge chat platform bridge
# services.matterbridge.enable = true;
# matterjs-server, a Matter Controller WebSocket server based on Matter.js
# services.matterjs-server.enable = true;
# Mattermost chat server
# services.mattermost.enable = true;
# maubot
# services.maubot.enable = true;
# Mautrix-Discord, a Matrix-Discord puppeting/relay-bot bridge
# services.mautrix-discord.enable = true;
# Mautrix-Meta, a Matrix Facebook and Matrix Instagram hybrid puppeting/relaybot bridge
# services.mautrix-meta.enable = true;
# mautrix-signal, a Matrix-Signal puppeting bridge
# services.mautrix-signal.enable = true;
# Mautrix-Telegram, a Matrix-Telegram hybrid puppeting/relaybot bridge
# services.mautrix-telegram.enable = true;
# mautrix-whatsapp, a Matrix-WhatsApp puppeting bridge
# services.mautrix-whatsapp.enable = true;
# mbpfan, fan controller daemon for Apple Macs and MacBooks
# services.mbpfan.enable = true;
# MCHPRS, a Minecraft server
# services.mchprs.enable = true;
# Mealie, a recipe manager and meal planner
# services.mealie.enable = true;
# MediaMTX
# services.mediamtx.enable = true;
# MediaWiki
# services.mediawiki.enable = true;
# Meilisearch - a RESTful search API
# services.meilisearch.enable = true;
# Memcached
# services.memcached.enable = true;
# a web app for the meme bingo, rendered entirely on the web server and made interactive wit
# services.meme-bingo-web.enable = true;
# High-performance open-source in-memory graph database
# services.memgraph.enable = true;
# Memos note-taking
# services.memos.enable = true;
# Merecat HTTP server
# services.merecat.enable = true;
# a MeshLLM node
# services.mesh-llm.enable = true;
# MeshCentral computer management server
# services.meshcentral.enable = true;
# Meshtastic daemon
# services.meshtasticd.enable = true;
# Metabase service
# services.metabase.enable = true;
# metricbeat
# services.metricbeat.enable = true;
# MicroBin is a super tiny, feature rich, configurable paste bin web application
# services.microbin.enable = true;
# Tiny, portable SOCKS5 server with very moderate resource usage
# services.microsocks.enable = true;
# Mighttpd2 web server
# services.mighttpd2.enable = true;
# Mihomo, A rule-based proxy in Go
# services.mihomo.enable = true;
# mimir
# services.mimir.enable = true;
# MiniDLNA, a simple DLNA server
# services.minidlna.enable = true;
# miniflux
# services.miniflux.enable = true;
# MiniUPnP daemon
# services.miniupnpd.enable = true;
# MinusPod, self-hosted podcast ad-removal server
# services.minuspod.enable = true;
# the Mirakurun DVR Tuner Server
# services.mirakurun.enable = true;
# the Miredo IPv6 tunneling service
# services.miredo.enable = true;
# misskey
# services.misskey.enable = true;
# Mjolnir, a moderation tool for Matrix
# services.mjolnir.enable = true;
# mjpg-streamer webcam streamer
# services.mjpg-streamer.enable = true;
# Multimedia Messaging Service Daemon
# services.mmsd.enable = true;
# Mobilizon federated organization and mobilization platform
# services.mobilizon.enable = true;
# Molly-Brown Gemini server
# services.molly-brown.enable = true;
# MollySocket(https://github.com/mollyim/mollysocket) for getting Signal notifications via U
# services.mollysocket.enable = true;
# Monado user service
# services.monado.enable = true;
# Monero node daemon
# services.monero.enable = true;
# the MonetDB database server
# services.monetdb.enable = true;
# the MongoDB server
# services.mongodb.enable = true;
# monica
# services.monica.enable = true;
# Monit
# services.monit.enable = true;
# Moodle web application
# services.moodle.enable = true;
# Moonraker, an API web server for Klipper
# services.moonraker.enable = true;
# Moonshine, a headless game streaming server for Moonlight clients
# services.moonshine.enable = true;
# MooseFS client
# services.moosefs.enable = true;
# Mopidy, a music player daemon
# services.mopidy.enable = true;
# the MQTT Mosquitto broker
# services.mosquitto.enable = true;
# motionEye
# services.motioneye.enable = true;
# a Movim instance
# services.movim.enable = true;
# mpdscribble, an MPD client which submits info about tracks being played to Last.fm (former
# services.mpdscribble.enable = true;
# the Multipath TCP path management daemon
# services.mptcpd.enable = true;
# BigClown MQTT to InfluxDB bridge
# services.mqtt2influxdb.enable = true;
# mtprotoproxy
# services.mtprotoproxy.enable = true;
# a Prometheus exporter for MTR
# services.mtr-exporter.enable = true;
# the Mullvad VPN service
# services.mullvad-vpn.enable = true;
# the device mapper multipath (DM-MP) daemon
# services.multipath.enable = true;
# munge service
# services.munge.enable = true;
# Mumble server
# services.murmur.enable = true;
# Music Assistant
# services.music-assistant.enable = true;
# mycelium network
# services.mycelium.enable = true;
# MyMPD server
# services.mympd.enable = true;
# MySQL server
# services.mysql.enable = true;
# MySQL backups
# services.mysqlBackup.enable = true;
#
#  [ N ]
# n8n server
# services.n8n.enable = true;
# Nagios(https://www.nagios.org/) to monitor your system or network
# services.nagios.enable = true;
# namecoind, Namecoin client
# services.namecoind.enable = true;
# serving NAR file contents via HTTP
# services.nar-serve.enable = true;
# NATS messaging system
# services.nats.enable = true;
# Navidrome music server
# services.navidrome.enable = true;
# the Network Block Device (nbd) server
# services.nbd.enable = true;
# ncps: Nix binary cache proxy service implemented in Go
# services.ncps.enable = true;
# daemon that proxies NDP (Neighbor Discovery Protocol) messages between interfaces
# services.ndppd.enable = true;
# neard, an NFC daemon
# services.neard.enable = true;
# nebula-lighthouse-service
# services.nebula-lighthouse-service.enable = true;
# this policy
# services.neo4j.enable = true;
# the Netatalk AFP fileserver
# services.netatalk.enable = true;
# automated login for NetBird client
# services.netbird.enable = true;
# Netbird's Relay Service
# services.netbird.relay.enable = true;
# Netbird Server stack, comprising the dashboard, management API and signal service
# services.netbird.server.enable = true;
# a Coturn server for Netbird, will also open the firewall on the configured range
# services.netbird.server.coturn.enable = true;
# the static netbird dashboard frontend
# services.netbird.server.dashboard.enable = true;
# Netbird Management Service
# services.netbird.server.management.enable = true;
# Netbird's Signal Service
# services.netbird.server.signal.enable = true;
# nginx and configure a virtual host
# services.netbox.enable = true;
# Netclient Daemon
# services.netclient.enable = true;
# Netdata
# services.netdata.enable = true;
# Networkaudiod (NAA)
# services.networkaudiod.enable = true;
# Networkd-dispatcher service for systemd-networkd connection status change
# services.networkd-dispatcher.enable = true;
# Newt, user space tunnel client for Pangolin
# services.newt.enable = true;
# nextcloud
# services.nextcloud.enable = true;
# Spreed standalone signaling server
# services.nextcloud-spreed-signaling.enable = true;
# Nextcloud backend server for the Whiteboard app
# services.nextcloud-whiteboard-server.enable = true;
# Notify push
# services.nextcloud.notify_push.enable = true;
# Simple Ollama web UI service; an easy to use web frontend for a Ollama backend service
# services.nextjs-ollama-llm-ui.enable = true;
# Sonatype Nexus3 OSS service
# services.nexus.enable = true;
# Nezha Monitoring
# services.nezha.enable = true;
# Agent of Nezha Monitoring
# services.nezha-agent.enable = true;
# Nginx Web Server
# services.nginx.enable = true;
# nginx-sso service
# services.nginx.sso.enable = true;
# tailscale.nginx-auth, to authenticate nginx users via tailscale
# services.nginx.tailscaleAuth.enable = true;
# the ngircd IRC server
# services.ngircd.enable = true;
# Apache NiFi
# services.nifi.enable = true;
# global Neat IP Address Planner (NIPAP) configuration
# services.nipap.enable = true;
# Nitter, an alternative Twitter front-end
# services.nitter.enable = true;
# nix-serve, the standalone Nix binary cache server
# services.nix-serve.enable = true;
# nixseparatedebuginfod2, a debuginfod server providing source and debuginfo for nix package
# services.nixseparatedebuginfod2.enable = true;
# network trust management
# services.nmtrust.enable = true;
# NNTP-Proxy
# services.nntp-proxy.enable = true;
# the Node-RED service
# services.node-red.enable = true;
# nohang, a daemon that keeps system responsiveness when Linux is out of memory
# services.nohang.enable = true;
# Nomad, a distributed, highly available, datacenter-aware scheduler
# services.nomad.enable = true;
# Nominatim UI
# services.nominatim.enable = true;
# Enable NordVPN
# services.nordvpn.enable = true;
# nostr-rs-relay
# services.nostr-rs-relay.enable = true;
# Novacom service for connecting to WebOS devices
# services.novacomd.enable = true;
# NSD authoritative DNS server
# services.nsd.enable = true;
# ntfy-sh(https://ntfy.sh), a push notification service
# services.ntfy-sh.enable = true;
# Network Time Service (ntpd-rs)
# services.ntpd-rs.enable = true;
# the nullidentdmod identd daemon
# services.nullidentdmod.enable = true;
# nvme-rs, a monitoring service
# services.nvme-rs.enable = true;
# NZBGet, for downloading files from news servers
# services.nzbget.enable = true;
# NZBHydra2, Usenet meta search
# services.nzbhydra2.enable = true;
#
#  [ O ]
# oauth2-proxy
# services.oauth2-proxy.enable = true;
# ownCloud Infinite Scale
# services.ocis.enable = true;
# ocserv
# services.ocserv.enable = true;
# OCS Inventory Agent
# services.ocsinventory-agent.enable = true;
# OctoPrint, web interface for 3D printers
# services.octoprint.enable = true;
# odhcpd, the OpenWrt DHCP, DHCPv6 and router advertisement server
# services.odhcpd.enable = true;
# odoo, an open source ERP and CRM system
# services.odoo.enable = true;
# OfflineIMAP, a software to dispose your mailbox(es) as a local Maildir(s)
# services.offlineimap.enable = true;
# Ofono
# services.ofono.enable = true;
# Oink, a dynamic DNS client for Porkbun
# services.oink.enable = true;
# OliveTin
# services.olivetin.enable = true;
# ollama server for local large language models
# services.ollama.enable = true;
# ollaya server for local decision models
# services.ollaya.enable = true;
# Enable the Omada Software Controller service
# services.omada.enable = true;
# Ombi, a web application that automatically gives your shared Plex or Emby users the abilit
# services.ombi.enable = true;
# OmniRoute AI gateway
# services.omniroute.enable = true;
# Omnom, a webpage bookmarking and snapshotting service
# services.omnom.enable = true;
# Oncall web app
# services.oncall.enable = true;
# OneDrive service
# services.onedrive.enable = true;
# OnlyOffice DocumentServer
# services.onlyoffice.enable = true;
# oo7, a service providing the Secret Service D-Bus API
# services.oo7.enable = true;
# OpenWebCalendar service
# services.open-web-calendar.enable = true;
# Open-WebUI server
# services.open-webui.enable = true;
# the backup server role
# services.openafsServer.enable = true;
# OpenArena game server
# services.openarena.enable = true;
# OpenBao daemon
# services.openbao.enable = true;
# OpenCloud
# services.opencloud.enable = true;
# OpenDKIM sender authentication system
# services.opendkim.enable = true;
# the openiscsi iscsi daemon
# services.openiscsi.enable = true;
# OpenNTP time synchronization server
# services.openntpd.enable = true;
# OpenSearch
# services.opensearch.enable = true;
# OpenSearch Dashboards
# services.opensearch-dashboards.enable = true;
# Opensnitch application firewall
# services.opensnitch.enable = true;
# Opentelemetry Collector
# services.opentelemetry-collector.enable = true;
# the OpenThread Border Router
# services.openthread-border-router.enable = true;
# opentracker
# services.opentracker.enable = true;
# OpenTSDB
# services.opentsdb.enable = true;
# openvscode-server
# services.openvscode-server.enable = true;
# OpenWebRX Web interface for Software-Defined Radios on http://localhost:8073
# services.openwebrx.enable = true;
# OpenID Connect SSH authentication
# services.opkssh.enable = true;
# OrangeFS client daemon
# services.orangefs.client.enable = true;
# OrangeFS server
# services.orangefs.server.enable = true;
# Fleet Orbit agent
# services.orbit.enable = true;
# Orca screen reader
# services.orca.enable = true;
# Orthanc server
# services.orthanc.enable = true;
# osqueryd daemon
# services.osquery.enable = true;
# Ostinato agent-controller (Drone)
# services.ostinato.enable = true;
# outline
# services.outline.enable = true;
# OWAMP server
# services.owamp.enable = true;
# owncast, a video live streaming solution
# services.owncast.enable = true;
# the oxidized configuration backup service
# services.oxidized.enable = true;
#
#  [ P ]
# Monero P2Pool node daemon
# services.p2pool.enable = true;
# pacemaker
# services.pacemaker.enable = true;
# PackageKit, a cross-platform D-Bus abstraction layer for installing software
# services.packagekit.enable = true;
# pairdrop
# services.pairdrop.enable = true;
# Paisa personal finance manager
# services.paisa.enable = true;
# Pangolin reverse proxy server
# services.pangolin.enable = true;
# regular automatic document exports
# services.paperless.enable = true;
# Papra
# services.papra.enable = true;
# ParetoSecurity(https://paretosecurity.com) agent(https://github.com/ParetoSecurity/agent)
# services.paretosecurity.enable = true;
# parsedmarc, a DMARC report monitoring service
# services.parsedmarc.enable = true;
# PartDB
# services.part-db.enable = true;
# pass secret service
# services.passSecretService.enable = true;
# Patroni
# services.patroni.enable = true;
# PCSC-Lite daemon, to access smart cards using SCard API (PC/SC)
# services.pcscd.enable = true;
# PdfDing service
# services.pdfding.enable = true;
# PowerDNS Recursor, a recursive DNS server
# services.pdns-recursor.enable = true;
# pdnsd
# services.pdnsd.enable = true;
# PDUDaemon
# services.pdudaemon.enable = true;
# Peertube
# services.peertube.enable = true;
# peertube-runner
# services.peertube-runner.enable = true;
# Pelican Panel
# services.pelican-panel.enable = true;
# Pelican Wings daemon
# services.pelican-wings.enable = true;
# perses
# services.perses.enable = true;
# virtual input devices that persist even if the backing device is hotplugged
# services.persistent-evdev.enable = true;
# PostgreSQL Admin 4
# services.pgadmin.enable = true;
# pgBackRest
# services.pgbackrest.enable = true;
# PostgreSQL connection pooler
# services.pgbouncer.enable = true;
# PostgreSQL Administration for the web
# services.pgmanage.enable = true;
# pgpkeyserver-lite on a nginx vHost proxying to a gpg keyserver
# services.pgpkeyserver-lite.enable = true;
# pgSCV, a PostgreSQL ecosystem metrics collector
# services.pgscv.enable = true;
# PhotonVision
# services.photonvision.enable = true;
# Photoprism web server
# services.photoprism.enable = true;
# Photoview, a photo gallery for self-hosted personal servers
# services.photoview.enable = true;
# Phylactery server
# services.phylactery.enable = true;
# picosnitch daemon
# services.picosnitch.enable = true;
# pict-rs server
# services.pict-rs.enable = true;
# the PID fan controller, which controls the configured fans by running a closed-loop PID co
# services.pid-fan-controller.enable = true;
# Pi-hole FTL
# services.pihole-ftl.enable = true;
# Pi-hole dashboard
# services.pihole-web.enable = true;
# pinchflat
# services.pinchflat.enable = true;
# Pinnwand, a pastebin
# services.pinnwand.enable = true;
# a Pixelfed instance
# services.pixelfed.enable = true;
# Pixiecore
# services.pixiecore.enable = true;
# PlantUML server
# services.plantuml-server.enable = true;
# plausible
# services.plausible.enable = true;
# the playerctld daemon
# services.playerctld.enable = true;
# pleroma
# services.pleroma.enable = true;
# Plex Media Server
# services.plex.enable = true;
# plikd, a temporary file upload system
# services.plikd.enable = true;
# Pocket ID server
# services.pocket-id.enable = true;
# Polaris Music Server
# services.polaris.enable = true;
# an MSC4294 Policy Server
# services.policyserv.enable = true;
# policyserv setup bot
# services.policyserv-setup-bot.enable = true;
# the Pomerium authenticating reverse proxy
# services.pomerium.enable = true;
# Porn-Vault
# services.porn-vault.enable = true;
# Portmaster application firewall
# services.portmaster.enable = true;
# Portunus, a self-contained user/group management and authentication service for LDAP
# services.portunus.enable = true;
# Porxie, an ATProto blob proxy for secure content delivery
# services.porxie.enable = true;
# postfix-tlspol
# services.postfix-tlspol.enable = true;
# postgres-websockets
# services.postgres-websockets.enable = true;
# PostgreSQL Server
# services.postgresql.enable = true;
# PostgreSQL dumps
# services.postgresqlBackup.enable = true;
# PostgREST
# services.postgrest.enable = true;
# the postsrsd SRS server for Postfix
# services.postsrsd.enable = true;
# PowerDNS domain name server
# services.powerdns.enable = true;
# the PowerDNS web interface
# services.powerdns-admin.enable = true;
# PowerStation
# services.powerstation.enable = true;
# pppd
# services.pppd.enable = true;
# pptpd, the Point-to-Point Tunneling Protocol daemon
# services.pptpd.enable = true;
# pretalx
# services.pretalx.enable = true;
# Pretix, a ticket shop application for conferences, festivals, concerts, etc
# services.pretix.enable = true;
# Privatebin: A minimalist, open source online pastebin where the server has zero knowledge
# services.privatebin.enable = true;
# Privoxy, non-caching filtering proxy
# services.privoxy.enable = true;
# Prometheus monitoring daemon
# services.prometheus.enable = true;
# Prometheus Alertmanager
# services.prometheus.alertmanager.enable = true;
# alertmanager-ntfy
# services.prometheus.alertmanager-ntfy.enable = true;
# alertmagager-gotify
# services.prometheus.alertmanagerGotify.enable = true;
# Alertmanager IRC Relay
# services.prometheus.alertmanagerIrcRelay.enable = true;
# Alertmanager Webhook Logger
# services.prometheus.alertmanagerWebhookLogger.enable = true;
# the prometheus exporter
# services.prometheus.exporters.enable = true;
# collectd binary protocol receiver
# services.prometheus.exporters.collectd.enable = true;
# Prometheus Pushgateway
# services.prometheus.pushgateway.enable = true;
# Sachet, an SMS alerting tool for the Prometheus Alertmanager
# services.prometheus.sachet.enable = true;
# XMPP Web hook service for Alertmanager
# services.prometheus.xmpp-alerts.enable = true;
# protonmail bridge
# services.protonmail-bridge.enable = true;
# Prowlarr, an indexer manager/proxy for Torrent trackers and Usenet indexers
# services.prowlarr.enable = true;
# the public-inbox mail archiver
# services.public-inbox.enable = true;
# discovery of pulseaudio sinks in the local network
# services.pulseaudio.enable = true;
# Pumpkin, a Minecraft server written in Rust
# services.pumpkin.enable = true;
# Pyroscope
# services.pyroscope.enable = true;
#
#  [ Q ]
# qbit-manage
# services.qbit-manage.enable = true;
# qbittorrent, BitTorrent client
# services.qbittorrent.enable = true;
# Vector Search Engine for the next generation of AI applications
# services.qdrant.enable = true;
# Quake 3 dedicated server
# services.quake3-server.enable = true;
# the Quassel IRC client daemon
# services.quassel.enable = true;
# qui
# services.qui.enable = true;
# Quickwit
# services.quickwit.enable = true;
#
#  [ R ]
# r53-ddyns
# services.r53-ddns.enable = true;
# the management plugin
# services.rabbitmq.enable = true;
# Radarr, a UsetNet/BitTorrent movie downloader
# services.radarr.enable = true;
# Radicale CalDAV and CardDAV server
# services.radicale.enable = true;
# Radicle Seed Node
# services.radicle.enable = true;
# this radicle-native-ci instance
# services.radicle.ci.adapters.native.enable = true;
# radicle-ci-broker
# services.radicle.ci.broker.enable = true;
# ratbagd for configuring gaming mice
# services.ratbagd.enable = true;
# Rathole
# services.rathole.enable = true;
# RAUC A/B update service
# services.rauc.enable = true;
# enable reaction
# services.reaction.enable = true;
# Readarr, a Usenet/BitTorrent ebook downloader
# services.readarr.enable = true;
# Readeck
# services.readeck.enable = true;
# A simple, high performance relay server written in rust
# services.realm.enable = true;
# realmd service for managing system enrollment in Active Directory domains
# services.realmd.enable = true;
# rebuilderd service for independent verification of binary packages
# services.rebuilderd.enable = true;
# recyclarr service
# services.recyclarr.enable = true;
# Redis server
# services.redis.enable = true;
# Private front-end for Reddit
# services.redlib.enable = true;
# Redmine, a project management web application
# services.redmine.enable = true;
# DRM/KMS based remote desktop for Linux that supports Wayland/NVIDIA/headless/login…
# services.reframe.enable = true;
# Remark42 commenting server
# services.remark42.enable = true;
# renovate
# services.renovate.enable = true;
# Reposilite
# services.reposilite.enable = true;
# the Systemd DNS resolver daemon (systemd-resolved)
# services.resolved.enable = true;
# Restic REST Server
# services.restic.server.enable = true;
# RethinkDB server
# services.rethinkdb.enable = true;
# Riemann network monitoring daemon
# services.riemann.enable = true;
# rimgo
# services.rimgo.enable = true;
# X11 support for Ringboard
# services.ringboard.enable = true;
# the rkvm server daemon (input transmitter)
# services.rkvm.enable = true;
# rmfakecloud remarkable self-hosted cloud
# services.rmfakecloud.enable = true;
# Enable Reticulum Network Stack Daemon (rnsd)
# services.rnsd.enable = true;
# RobustIRC bridge
# services.robustirc-bridge.enable = true;
# RomM, a self-hosted ROM manager
# services.romm.enable = true;
# Roon Bridge
# services.roon-bridge.enable = true;
# Roon Server
# services.roon-server.enable = true;
# rosec, a secrets daemon implementing the freedesktop.org Secret Service API
# services.rosec.enable = true;
# Rosenpass
# services.rosenpass.enable = true;
# RouteDNS - DNS stub resolver, proxy and router
# services.routedns.enable = true;
# Routinator 3000
# services.routinator.enable = true;
# rqbit BitTorrent daemon
# services.rqbit.enable = true;
# user-space rshim driver for the BlueField SoC
# services.rshim.enable = true;
# rsnapshot backups
# services.rsnapshot.enable = true;
# rspamd, the Rapid spam filtering system
# services.rspamd.enable = true;
# Spam/ham trainer for rspamd
# services.rspamd-trainer.enable = true;
# rss-bridge
# services.rss-bridge.enable = true;
# RSSHub service
# services.rsshub.enable = true;
# RStudio server
# services.rstudio-server.enable = true;
# periodic directory syncing via rsync
# services.rsync.enable = true;
# the rsync daemon
# services.rsyncd.enable = true;
# rtorrent
# services.rtorrent.enable = true;
# rumno visual pop-up notification manager
# services.rumno.enable = true;
# Rundeck service
# services.rundeck.enable = true;
# rust-federation-tester
# services.rust-federation-tester.enable = true;
# RustDesk, a remote access and remote control software, allowing maintenance of computers a
# services.rustdesk-server.enable = true;
# RustFS Object Storage Server
# services.rustfs.enable = true;
# RustiCali CalDAV/CardDAV server
# services.rustical.enable = true;
# TUS protocol implementation in Rust
# services.rustus.enable = true;
# ruTorrent
# services.rutorrent.enable = true;
#
#  [ S ]
# the sabnzbd server
# services.sabnzbd.enable = true;
# the safeeyes OSGi service
# services.safeeyes.enable = true;
# Salt configuration management system master service
# services.salt.master.enable = true;
# Salt configuration management system minion service
# services.salt.minion.enable = true;
# Samba, the SMB/CIFS protocol
# services.samba.enable = true;
# Web Services Dynamic Discovery host daemon
# services.samba-wsdd.enable = true;
# Sanoid ZFS snapshotting service
# services.sanoid.enable = true;
# saslauthd, the Cyrus SASL authentication daemon
# services.saslauthd.enable = true;
# Saunafs client
# services.saunafs.enable = true;
# scanservjs
# services.scanservjs.enable = true;
# Schleuder secure remailer
# services.schleuder.enable = true;
# all of the scion components and services
# services.scion.enable = true;
# the scion-control service
# services.scion.scion-control.enable = true;
# the scion-daemon service
# services.scion.scion-daemon.enable = true;
# the scion-dispatcher service
# services.scion.scion-dispatcher.enable = true;
# the scion-ip-gateway service
# services.scion.scion-ip-gateway.enable = true;
# the scion-router service
# services.scion.scion-router.enable = true;
# screego screen-sharing server for developers
# services.screego.enable = true;
# Scrutiny, a web application for drive monitoring
# services.scrutiny.enable = true;
# SCX-Loader service, a daemon to run sched_ext schedulers, with a D-Bus interface to manage
# services.scx-loader.enable = true;
# seatd
# services.seatd.enable = true;
# Seerr, a requests manager for Jellyfin
# services.seerr.enable = true;
# self-deploy
# services.self-deploy.enable = true;
# selfoss
# services.selfoss.enable = true;
# Send, a file sharing web sevice for ffsend
# services.send.enable = true;
# Shelfmark, a self-hosted book and audiobook search and download interface
# services.shelfmark.enable = true;
# ShellHub Agent daemon
# services.shellhub-agent.enable = true;
# Shiori simple bookmarks manager
# services.shiori.enable = true;
# Shoko
# services.shoko.enable = true;
# sillytavern
# services.sillytavern.enable = true;
# Silverbullet, an open-source, self-hosted, offline-capable Personal Knowledge Management (
# services.silverbullet.enable = true;
# sing-box universal proxy platform
# services.sing-box.enable = true;
# Sitespeed.io
# services.sitespeed-io.enable = true;
# SKS (synchronizing key server for OpenPGP) and start the database server
# services.sks.enable = true;
# skydns service
# services.skydns.enable = true;
# slskd
# services.slskd.enable = true;
# SlurmDBD service
# services.slurm.enable = true;
# SmartDNS DNS server
# services.smartdns.enable = true;
# smokeping service
# services.smokeping.enable = true;
# SnapRAID
# services.snapraid.enable = true;
# snapserver
# services.snapserver.enable = true;
# snipe-it, a free open source IT asset/license management system
# services.snipe-it.enable = true;
# sniproxy server
# services.sniproxy.enable = true;
# snips.sh
# services.snips-sh.enable = true;
# snmpd
# services.snmpd.enable = true;
# snowflake-proxy, a system to defeat internet censorship
# services.snowflake-proxy.enable = true;
# soft-serve
# services.soft-serve.enable = true;
# SoftEther VPN services
# services.softether.enable = true;
# SOGo groupware
# services.sogo.enable = true;
# soju
# services.soju.enable = true;
# Solanum IRC daemon
# services.solanum.enable = true;
# Spotify Soloist, a headless Spotify Connect client
# services.soloist.enable = true;
# Sonarr
# services.sonarr.enable = true;
# Sonic Search Index
# services.sonic-server.enable = true;
# spacecookie
# services.spacecookie.enable = true;
# the SpamAssassin daemon
# services.spamassassin.enable = true;
# Spark master service
# services.spark.enable = true;
# speech-dispatcher speech synthesizer daemon
# services.speechd.enable = true;
# Speedtest Tracker: A self-hosted internet performance tracking application
# services.speedtest-tracker.enable = true;
# spice-autorandr service that will automatically resize display to match SPICE client windo
# services.spice-autorandr.enable = true;
# Spice guest vdagent daemon
# services.spice-vdagentd.enable = true;
# the spice guest webdav proxy daemon
# services.spice-webdavd.enable = true;
# SPIRE agent
# services.spire.agent.enable = true;
# SPIRE Server
# services.spire.server.enable = true;
# Spoolman, a filament spool inventory management system
# services.spoolman.enable = true;
# spotifyd, a Spotify playing daemon
# services.spotifyd.enable = true;
# Squeezelite, a software Squeezebox emulator
# services.squeezelite.enable = true;
# ssh-agent-switcher daemon
# services.ssh-agent-switcher.enable = true;
# Sshwifty
# services.sshwifty.enable = true;
# sslh, protocol demultiplexer
# services.sslh.enable = true;
# sslmate-agent, a daemon for managing SSL/TLS certificates on a server
# services.sslmate-agent.enable = true;
# the System Security Services Daemon
# services.sssd.enable = true;
# SSTorytime, a unified graph process for mapping knowledge
# services.sstorytime.enable = true;
# the all-in-one collaboration and mail server, Stalwart
# services.stalwart.enable = true;
# Stargazer Gemini server
# services.stargazer.enable = true;
# stash
# services.stash.enable = true;
# stash, a Wayland clipboard manager
# services.stash-clipboard.enable = true;
# Static Web Server
# services.static-web-server.enable = true;
# the smallstep certificate authority server
# services.step-ca.enable = true;
# the stirling-pdf service
# services.stirling-pdf.enable = true;
# Stratis Storage - Easy to use local storage management for Linux
# services.stratis.enable = true;
# strfry
# services.strfry.enable = true;
# strichliste, a web based tally sheet
# services.strichliste.enable = true;
# strongSwan
# services.strongswan.enable = true;
# strongswan-swanctl service
# services.strongswan-swanctl.enable = true;
# Stubby DNS resolver
# services.stubby.enable = true;
# Stump
# services.stump.enable = true;
# Subsonic daemon
# services.subsonic.enable = true;
# Sundtek driver
# services.sundtek.enable = true;
# Sunshine, a self-hosted game stream host for Moonlight
# services.sunshine.enable = true;
# the supergfxd service
# services.supergfxd.enable = true;
# Suricata
# services.suricata.enable = true;
# SurrealDB, a scalable, distributed, collaborative, document-graph database, for the realti
# services.surrealdb.enable = true;
# Suwayomi, a free and open source manga reader server that runs extensions built for Tachiy
# services.suwayomi-server.enable = true;
# Swapspace, a dynamic swap space manager
# services.swapspace.enable = true;
# switcheroo-control, a D-Bus service to check the availability of dual-GPU
# services.switcherooControl.enable = true;
# Sympa mailing list manager
# services.sympa.enable = true;
# synapse-auto-compressor
# services.synapse-auto-compressor.enable = true;
# Syncoid ZFS synchronization service
# services.syncoid.enable = true;
# Syncthing relay service
# services.syncthing.relay.enable = true;
# sar system activity collection
# services.sysstat.enable = true;
# system76-scheduler
# services.system76-scheduler.enable = true;
# System bus notification support WARNING: enabling this option (while convenient) should *n
# services.systembus-notify.enable = true;
# systemd-lock-handler
# services.systemd-lock-handler.enable = true;
# Szurubooru, an image board engine dedicated for small and medium communities
# services.szurubooru.enable = true;
#
#  [ T ]
# Self-hosted AI coding assistant using large language models
# services.tabby.enable = true;
# tabbyapi
# services.tabbyapi.enable = true;
# storage service
# services.tahoe.enable = true;
# Tailscale client daemon
# services.tailscale.enable = true;
# Tailscale Derper
# services.tailscale.derper.enable = true;
# Tailscale Serve configuration
# services.tailscale.serve.enable = true;
# tailscale.nginx-auth, to authenticate users via tailscale
# services.tailscaleAuth.enable = true;
# the GNU Taler system
# services.taler.enable = true;
# tang
# services.tang.enable = true;
# Tap, ATProtocol firehose sync utility
# services.tap.enable = true;
# the kernel's LIO iscsi target
# services.target.enable = true;
# TaskChampion Sync Server for Taskwarrior 3
# services.taskchampion-sync-server.enable = true;
# Tautulli Plex Monitor
# services.tautulli.enable = true;
# Tayga
# services.tayga.enable = true;
# Tdarr distributed transcoding system
# services.tdarr.enable = true;
# TeamViewer daemon & system package
# services.teamviewer.enable = true;
# Technitium DNS Server
# services.technitium-dns-server.enable = true;
# OP-TEE userspace supplicant
# services.tee-supplicant.enable = true;
# Teeworlds Server
# services.teeworlds.enable = true;
# telegraf server
# services.telegraf.enable = true;
# the Teleport service
# services.teleport.enable = true;
# Grafana Tempo
# services.tempo.enable = true;
# Temporal
# services.temporal.enable = true;
# tetrd
# services.tetrd.enable = true;
# the Thanos sidecar for Prometheus server
# services.thanos.enable = true;
# The Lounge web IRC client
# services.thelounge.enable = true;
# thermald, the temperature management daemon
# services.thermald.enable = true;
# fix for Intel CPU throttling
# services.throttled.enable = true;
# TiddlyWiki nodejs server
# services.tiddlywiki.enable = true;
# TigerBeetle server
# services.tigerbeetle.enable = true;
# Apache Tika server
# services.tika.enable = true;
# Timekpr-nExT, a screen time managing application that helps optimizing time spent at compu
# services.timekpr.enable = true;
# Tinyauth server
# services.tinyauth.enable = true;
# Tinyproxy daemon
# services.tinyproxy.enable = true;
# the power-profiles-daemon like DBus interface for TLP
# services.tlp.enable = true;
# TLS SNI router
# services.tlsrouter.enable = true;
# the TLSRPT services
# services.tlsrpt.enable = true;
# tmate ssh server
# services.tmate-ssh-server.enable = true;
# ToDesk daemon
# services.todesk.enable = true;
# Apache Tomcat
# services.tomcat.enable = true;
# ToothSpin Bluetooth audio input
# services.toothspin.enable = true;
# Tor daemon
# services.tor.enable = true;
# torque computing node
# services.torque.mom.enable = true;
# torque server
# services.torque.server.enable = true;
# TorrentStream daemon
# services.torrentstream.enable = true;
# touchegg, a multi-touch gesture recognizer
# services.touchegg.enable = true;
# Tox Node service
# services.tox-node.enable = true;
# auto toggle keyboard back-lighting on Thinkpads (and maybe other laptops) for Linux
# services.tp-auto-kbbl.enable = true;
# Traccar, an open source GPS tracking system
# services.traccar.enable = true;
# Traefik web server
# services.traefik.enable = true;
# Apache Traffic Server
# services.trafficserver.enable = true;
# tranquil-pds AT Protocol personal data server
# services.tranquil-pds.enable = true;
# Easy and fast file sharing from the command-line
# services.transfer-sh.enable = true;
# transmission
# services.transmission.enable = true;
# Tremor event- or stream-processing system
# services.tremor-rs.enable = true;
# trilium-server
# services.trilium-server.enable = true;
# tsidp server
# services.tsidp.enable = true;
# automatic backups with the IBM Storage Protect (Tivoli Storage Manager, TSM) client
# services.tsmBackup.enable = true;
# tt-rss
# services.tt-rss.enable = true;
# Coqui TTS server
# services.tts.enable = true;
# ttyd daemon
# services.ttyd.enable = true;
# Tuliprox IPTV playlist processor & proxy
# services.tuliprox.enable = true;
# TuneD
# services.tuned.enable = true;
# the total uptime service
# services.tuptime.enable = true;
# Turborepo Remote Cache
# services.turborepo-remote-cache.enable = true;
# turn-rs server
# services.turn-rs.enable = true;
# tus resumable upload protocol server
# services.tusd.enable = true;
# Twenty
# services.twenty.enable = true;
# Twingate Client daemon
# services.twingate.enable = true;
# typesense
# services.typesense.enable = true;
#
#  [ U ]
# udev, a device manager for the Linux kernel
# services.udev.enable = true;
# the udp514-journal systemd socket/service
# services.udp514-journal.enable = true;
# ulogd, a userspace logging daemon for netfilter/iptables related logging
# services.ulogd.enable = true;
# umami
# services.umami.enable = true;
# uMurmur Mumble server
# services.umurmur.enable = true;
# Unbound domain name server
# services.unbound.enable = true;
# Undervolting service for Intel CPUs
# services.undervolt.enable = true;
# UniFi controller service
# services.unifi.enable = true;
# Unpackerr
# services.unpackerr.enable = true;
# unpoller
# services.unpoller.enable = true;
# upki certificate infrastructure cache updates
# services.upki.enable = true;
# uptermd
# services.uptermd.enable = true;
# Uptime Kuma, this assumes a reverse proxy to be set
# services.uptime-kuma.enable = true;
# urserver
# services.urserver.enable = true;
# USBGuard daemon
# services.usbguard.enable = true;
# USB Relay MQTT daemon
# services.usbrelayd.enable = true;
# userborn
# services.userborn.enable = true;
# the systemd JSON user/group record lookup service
# services.userdbd.enable = true;
# µStreamer, a lightweight MJPEG-HTTP streamer
# services.ustreamer.enable = true;
#
#  [ V ]
# this v4l2-relayd instance
# services.v4l2-relayd.enable = true;
# Vault daemon
# services.vault.enable = true;
# vaultwarden
# services.vaultwarden.enable = true;
# vdirsyncer
# services.vdirsyncer.enable = true;
# VDR, a video disk recorder
# services.vdr.enable = true;
# Vector, a high-performance observability data pipeline
# services.vector.enable = true;
# Veilid Headless Node
# services.veilid.enable = true;
# vellum, a live screen annotation overlay for Wayland
# services.vellum.enable = true;
# VictoriaLogs is an open source user-friendly database for logs from VictoriaMetrics
# services.victorialogs.enable = true;
# VictoriaTraces is an open source distributed traces storage and query engine from Victoria
# services.victoriatraces.enable = true;
# vikunja service
# services.vikunja.enable = true;
# Vinyl Cache
# services.vinyl-cache.enable = true;
# update of network usage statistics via vnstatd
# services.vnstat.enable = true;
# vouch-proxy
# services.vouch-proxy.enable = true;
# vsftpd
# services.vsftpd.enable = true;
# Virtual smart card driver
# services.vsmartcard-vpcd.enable = true;
# mac80211_hwsim module
# services.vwifi.enable = true;
#
#  [ W ]
# Windows Azure Linux Agent
# services.waagent.enable = true;
# Wakapi
# services.wakapi.enable = true;
# wanderer, a self-hosted trail database
# services.wanderer.enable = true;
# Wastebin, a pastebin service
# services.wastebin.enable = true;
# watchdogd, an advanced system & process supervisor
# services.watchdogd.enable = true;
# automatic CPU speed & power optimizer for Linux
# services.watt.enable = true;
# Wealthfolio personal investment tracker
# services.wealthfolio.enable = true;
# WebDAV server
# services.webdav.enable = true;
# WebDAV server
# services.webdav-server-rs.enable = true;
# Webhook(https://github.com/adnanh/webhook), a server written in Go that allows you to crea
# services.webhook.enable = true;
# Weblate service
# services.weblate.enable = true;
# Websurfx, a metasearch engine
# services.websurfx.enable = true;
# weechat
# services.weechat.enable = true;
# Wireguard network manager
# services.wg-netmanager.enable = true;
# the wgautomesh daemon
# services.wgautomesh.enable = true;
# Whisparr
# services.whisparr.enable = true;
# whitebophir, an online collaborative whiteboard server (persistent state will be maintaine
# services.whitebophir.enable = true;
# whoami
# services.whoami.enable = true;
# Whoogle, a metasearch engine
# services.whoogle-search.enable = true;
# wiki-js
# services.wiki-js.enable = true;
# windmill service
# services.windmill.enable = true;
# WiVRn, an OpenXR streaming application
# services.wivrn.enable = true;
# wlock, a Wayland sessionlocker using the ext-session-lock-v1 protocol
# services.wlock.enable = true;
# this Woodpecker-Agent
# services.woodpecker-agents.enable = true;
# the Woodpecker-Server, a CI/CD application for automatic builds, deployments and tests
# services.woodpecker-server.enable = true;
# workout tracking web application for personal use (or family, friends), geared towards run
# services.workout-tracker.enable = true;
# Writefreely, build a digital writing community
# services.writefreely.enable = true;
# this wstunnel instance
# services.wstunnel.enable = true;
# Wyoming faster-whisper server
# services.wyoming.faster-whisper.enable = true;
# Wyoming protocol server for openWakeWord wake word detection system
# services.wyoming.openwakeword.enable = true;
# Wyoming Piper server
# services.wyoming.piper.enable = true;
# Wyoming Satellite
# services.wyoming.satellite.enable = true;
#
#  [ X ]
# x2goserver
# services.x2goserver.enable = true;
# Xandikos CalDAV and CardDAV server
# services.xandikos.enable = true;
# xbanish
# services.xbanish.enable = true;
# the XenServer guest utilities daemon
# services.xe-guest-utilities.enable = true;
# the xinetd super-server daemon
# services.xinetd.enable = true;
# xl2tpd, the Layer 2 Tunnelling Protocol Daemon
# services.xl2tpd.enable = true;
# XMRig Mining Software
# services.xmrig.enable = true;
# Xonotic dedicated server
# services.xonotic.enable = true;
# xrdp, the Remote Desktop Protocol server
# services.xrdp.enable = true;
# xscreensaver user service
# services.xscreensaver.enable = true;
# Cinnamon default applications
# services.xserver.desktopManager.cinnamon.enable = true;
# the LXQt desktop manager
# services.xserver.desktopManager.lxqt.enable = true;
# RetroArch
# services.xserver.desktopManager.retroarch.enable = true;
# surf-display as a kiosk browser session
# services.xserver.desktopManager.surf-display.enable = true;
# the digimend drivers for Huion/XP-Pen/etc
# services.xserver.digimend.enable = true;
# xserver.displayManager.sx
# services.xserver.displayManager.sx.enable = true;
# IMWheel service
# services.xserver.imwheel.enable = true;
# Awesome window manager
# services.xserver.windowManager.awesome.enable = true;
# berry
# services.xserver.windowManager.berry.enable = true;
# bspwm
# services.xserver.windowManager.bspwm.enable = true;
# clfswm
# services.xserver.windowManager.clfswm.enable = true;
# cwm
# services.xserver.windowManager.cwm.enable = true;
# dk
# services.xserver.windowManager.dk.enable = true;
# dwm
# services.xserver.windowManager.dwm.enable = true;
# e16
# services.xserver.windowManager.e16.enable = true;
# evilwm
# services.xserver.windowManager.evilwm.enable = true;
# exwm
# services.xserver.windowManager.exwm.enable = true;
# fluxbox
# services.xserver.windowManager.fluxbox.enable = true;
# Fvwm2 window manager
# services.xserver.windowManager.fvwm2.enable = true;
# Fvwm3 window manager
# services.xserver.windowManager.fvwm3.enable = true;
# hackedbox
# services.xserver.windowManager.hackedbox.enable = true;
# herbstluftwm
# services.xserver.windowManager.herbstluftwm.enable = true;
# hypr
# services.xserver.windowManager.hypr.enable = true;
# i3 window manager
# services.xserver.windowManager.i3.enable = true;
# icewm
# services.xserver.windowManager.icewm.enable = true;
# jwm
# services.xserver.windowManager.jwm.enable = true;
# katriawm
# services.xserver.windowManager.katriawm.enable = true;
# leftwm
# services.xserver.windowManager.leftwm.enable = true;
# lwm
# services.xserver.windowManager.lwm.enable = true;
# metacity
# services.xserver.windowManager.metacity.enable = true;
# Macintosh-like Virtual Window Manager
# services.xserver.windowManager.mlvwm.enable = true;
# mwm
# services.xserver.windowManager.mwm.enable = true;
# nimdow
# services.xserver.windowManager.nimdow.enable = true;
# notion
# services.xserver.windowManager.notion.enable = true;
# openbox
# services.xserver.windowManager.openbox.enable = true;
# oxwm
# services.xserver.windowManager.oxwm.enable = true;
# pekwm
# services.xserver.windowManager.pekwm.enable = true;
# qtile
# services.xserver.windowManager.qtile.enable = true;
# ratpoison
# services.xserver.windowManager.ratpoison.enable = true;
# smallwm
# services.xserver.windowManager.smallwm.enable = true;
# spectrwm
# services.xserver.windowManager.spectrwm.enable = true;
# stumpwm
# services.xserver.windowManager.stumpwm.enable = true;
# tinywm
# services.xserver.windowManager.tinywm.enable = true;
# twm
# services.xserver.windowManager.twm.enable = true;
# vxwm
# services.xserver.windowManager.vxwm.enable = true;
# windowlab
# services.xserver.windowManager.windowlab.enable = true;
# windowmaker
# services.xserver.windowManager.windowmaker.enable = true;
# wmderland
# services.xserver.windowManager.wmderland.enable = true;
# wmii
# services.xserver.windowManager.wmii.enable = true;
# xmonad
# services.xserver.windowManager.xmonad.enable = true;
# xautolock
# services.xserver.xautolock.enable = true;
#
#  [ Y ]
# Yet another rss reader
# services.yarr.enable = true;
# the yggdrasil system service
# services.yggdrasil.enable = true;
# the Yggdrasil Jumper system service
# services.yggdrasil-jumper.enable = true;
# ympd, the MPD Web GUI
# services.ympd.enable = true;
# Yopass, a secure way to share secrets and files
# services.yopass.enable = true;
# your_spotify
# services.your_spotify.enable = true;
# YouTrack service
# services.youtrack.enable = true;
# ytdl-sub instance
# services.ytdl-sub.enable = true;
#
#  [ Z ]
# the Zabbix Agent
# services.zabbixAgent.enable = true;
# the Zabbix Proxy
# services.zabbixProxy.enable = true;
# the Zabbix Server
# services.zabbixServer.enable = true;
# the Zabbix web interface
# services.zabbixWeb.enable = true;
# Zammad, a web-based, open source user support/ticketing solution
# services.zammad.enable = true;
# the Zapret DPI bypass service
# services.zapret.enable = true;
# automatic tracking of which hosts the DPI bypass is necessary for
# services.zapret2.enable = true;
# Zenoh daemon
# services.zenohd.enable = true;
# 0bin
# services.zerobin.enable = true;
# Zerobyte, backup automation for self-hosters built on top of restic
# services.zerobyte.enable = true;
# zeronet
# services.zeronet.enable = true;
# ZeroTierOne
# services.zerotierone.enable = true;
# Zeyple, an utility program to automatically encrypt outgoing emails with GPG
# services.zeyple.enable = true;
# ZFS snapshot replication
# services.zfs.autoReplication.enable = true;
# zigbee2mqtt service
# services.zigbee2mqtt.enable = true;
# Zipline
# services.zipline.enable = true;
# ZITADEL, a user and identity access management platform
# services.zitadel.enable = true;
# ZnapZend ZFS backup daemon
# services.znapzend.enable = true;
# ZNC
# services.znc.enable = true;
# ZoneMinder
# services.zoneminder.enable = true;
# Zookeeper
# services.zookeeper.enable = true;
# Systemd unit generator for zram devices
# services.zram-generator.enable = true;
# zrepl
# services.zrepl.enable = true;
# the zwave-js server on boot
# services.zwave-js.enable = true;
# zwave-js-ui
# services.zwave-js-ui.enable = true;

# ----------------------------------------------------------------------------
#  USER programs (357)
# ----------------------------------------------------------------------------
#
#  [ A ]
# abaddon
# programs.abaddon.enable = true;
# Abook
# programs.abook.enable = true;
# acd-cli
# programs.acd-cli.enable = true;
# aerc
# programs.aerc.enable = true;
# AeroSpace window manager
# programs.aerospace.enable = true;
# the afew initial tagging script for Notmuch
# programs.afew.enable = true;
# ahoviewer
# programs.ahoviewer.enable = true;
# aiac
# programs.aiac.enable = true;
# aichat, an All-in-one LLM CLI tool
# programs.aichat.enable = true;
# aider-chat
# programs.aider-chat.enable = true;
# airlift
# programs.airlift.enable = true;
# algia
# programs.algia.enable = true;
# aliae
# programs.aliae.enable = true;
# alistral
# programs.alistral.enable = true;
# am2rlauncher
# programs.am2rlauncher.enable = true;
# amber
# programs.amber.enable = true;
# amoco
# programs.amoco.enable = true;
# amp
# programs.amp.enable = true;
# andcli
# programs.andcli.enable = true;
# anime-downloader
# programs.anime-downloader.enable = true;
# Antigravity CLI
# programs.antigravity-cli.enable = true;
# anup
# programs.anup.enable = true;
# anvil-editor
# programs.anvil-editor.enable = true;
# anyrun
# programs.anyrun.enable = true;
# aperture
# programs.aperture.enable = true;
# aphorme
# programs.aphorme.enable = true;
# arf, a modern R console
# programs.arf.enable = true;
# aria2
# programs.aria2.enable = true;
# aria2p a terminal client for aria2c
# programs.aria2p.enable = true;
# Enable installing asciinema and writing configuration file
# programs.asciinema.enable = true;
# ashell, a ready to go wayland status bar for hyprland
# programs.ashell.enable = true;
# Astroid
# programs.astroid.enable = true;
# atool a commandline archive manager
# programs.atool.enable = true;
# the attic binary cache client
# programs.attic-client.enable = true;
# autojump
# programs.autojump.enable = true;
# Autorandr
# programs.autorandr.enable = true;
# AWS CLI tool
# programs.awscli.enable = true;
#
#  [ B ]
# b4, a tool for kernel-style patch/email review workflows
# programs.b4.enable = true;
# bacon, a background rust code checker
# programs.bacon.enable = true;
# GNU Bourne-Again SHell
# programs.bash.enable = true;
# bashmount
# programs.bashmount.enable = true;
# bemenu
# programs.bemenu.enable = true;
# Borgmatic
# programs.borgmatic.enable = true;
# boxxy: Boxes in badly behaving applications
# programs.boxxy.enable = true;
# Broot, a better way to navigate directories
# programs.broot.enable = true;
# the browserpass extension host application
# programs.browserpass.enable = true;
# Bun JavaScript runtime
# programs.bun.enable = true;
#
#  [ C ]
# carapace, a multi-shell multi-command argument completer
# programs.carapace.enable = true;
# management of cargo config
# programs.cargo.enable = true;
# Cava audio visualizer GUI
# programs.cavalier.enable = true;
# chawan, A TUI web browser
# programs.chawan.enable = true;
# clock-rs
# programs.clock-rs.enable = true;
# Enable cmus, the music player
# programs.cmus.enable = true;
# command-not-found hook for interactive shell
# programs.command-not-found.enable = true;
# Comodoro, a CLI to manage your time
# programs.comodoro.enable = true;
# Feature-rich TUI client for Discord
# programs.concord.enable = true;
# Crush, Charm's coding agent for the terminal
# programs.crush.enable = true;
# cudatext
# programs.cudatext.enable = true;
#
#  [ D ]
# darcs
# programs.darcs.enable = true;
# DBeaver, a universal database management tool
# programs.dbeaver.enable = true;
# managing the desktop picture/wallpaper on macOS using desktoppr
# programs.desktoppr.enable = true;
# devenv, Fast, Declarative, Reproducible and Composable Developer Environments using Nix
# programs.devenv.enable = true;
# diff-highlight
# programs.diff-highlight.enable = true;
# diff-so-fancy, a diff colorizer
# programs.diff-so-fancy.enable = true;
# difftastic, a structural diff tool
# programs.difftastic.enable = true;
# discocss, a tiny Discord CSS injector for Linux and MacOS
# programs.discocss.enable = true;
# distrobox
# programs.distrobox.enable = true;
# management of docker client config
# programs.docker-cli.enable = true;
# dprint: a code formatter for common filetypes like markdown, toml, yaml, and many more
# programs.dprint.enable = true;
#
#  [ E ]
# earthly
# programs.earthly.enable = true;
# ec, 3-way terminal native Git merge conflict resolver
# programs.ec.enable = true;
# Eclipse
# programs.eclipse.enable = true;
# eilmeldung, a TUI news feed reader
# programs.eilmeldung.enable = true;
# Emacs
# programs.emacs.enable = true;
# eww
# programs.eww.enable = true;
#
#  [ F ]
# Fabric AI
# programs.fabric-ai.enable = true;
# Feedr, a feature-rich terminal-based RSS/Atom feed reader written in Rust
# programs.feedr.enable = true;
# Progressive Web Apps for Firefox
# programs.firefoxpwa.enable = true;
# enable the bind
# programs.fish.enable = true;
# FlashSpace workspace manager for macOS
# programs.flashspace.enable = true;
# fnox, a flexible secret management tool
# programs.fnox.enable = true;
# Foot terminal
# programs.foot.enable = true;
# formiko
# programs.formiko.enable = true;
# FreeTube, a YT client for Windows, Mac, and Linux
# programs.freetube.enable = true;
# fresh-editor
# programs.fresh-editor.enable = true;
# fuzzel
# programs.fuzzel.enable = true;
#
#  [ G ]
# gallery-dl
# programs.gallery-dl.enable = true;
# GitHub CLI dashboard plugin
# programs.gh-dash.enable = true;
# Ghostty
# programs.ghostty.enable = true;
# git-cliff changelog generator
# programs.git-cliff.enable = true;
# git-credential-keepassxc
# programs.git-credential-keepassxc.enable = true;
# Git authentication handler for OAuth
# programs.git-credential-oauth.enable = true;
# git-worktree-switcher
# programs.git-worktree-switcher.enable = true;
# GitHub Copilot CLI
# programs.github-copilot-cli.enable = true;
# gitui, blazing fast terminal-ui for git written in rust
# programs.gitui.enable = true;
# GNOME Shell customization
# programs.gnome-shell.enable = true;
# Gnome Terminal
# programs.gnome-terminal.enable = true;
# Go
# programs.go.enable = true;
# Terminal netease cloud music client written in Go
# programs.go-musicfox.enable = true;
# goto
# programs.goto.enable = true;
# GnuPG
# programs.gpg.enable = true;
# Gradle Build Tool
# programs.gradle.enable = true;
# Gram
# programs.gram.enable = true;
# granted
# programs.granted.enable = true;
# grep
# programs.grep.enable = true;
# Grype
# programs.grype.enable = true;
# gtt, Google Translate TUI
# programs.gtt.enable = true;
# gurk-rs
# programs.gurk-rs.enable = true;
#
#  [ H ]
# halloy
# programs.halloy.enable = true;
# Havoc terminal
# programs.havoc.enable = true;
# helix text editor
# programs.helix.enable = true;
# Herdr
# programs.herdr.enable = true;
# Home Manager
# programs.home-manager.enable = true;
# Bash And Zsh shell history suggest box - easily view, navigate, search and manage your com
# programs.hstr.enable = true;
# hwatch, a modern alternative to the watch command
# programs.hwatch.enable = true;
# hyfetch
# programs.hyfetch.enable = true;
# hyprland-qt-support
# programs.hyprland-qt-support.enable = true;
# hyprlock
# programs.hyprlock.enable = true;
# HyprPanel
# programs.hyprpanel.enable = true;
# Hyprshot the Hyprland screenshot utility
# programs.hyprshot.enable = true;
# A GUI toolkit for developing applications that run natively on Wayland
# programs.hyprtoolkit.enable = true;
#
#  [ I ]
# i3bar-river
# programs.i3bar-river.enable = true;
# i3blocks i3 status command scheduler
# programs.i3blocks.enable = true;
# i3status
# programs.i3status.enable = true;
# a replacement for i3-status written in Rust
# programs.i3status-rust.enable = true;
# iamb
# programs.iamb.enable = true;
# impala, a TUI for iwd network
# programs.impala.enable = true;
# infat
# programs.infat.enable = true;
# GNU Info
# programs.info.enable = true;
# inori
# programs.inori.enable = true;
# intelli-shell
# programs.intelli-shell.enable = true;
# the Ion Shell
# programs.ion.enable = true;
# the Irssi chat client
# programs.irssi.enable = true;
#
#  [ J ]
# java
# programs.java.enable = true;
# JetBrains remote development system
# programs.jetbrains-remote.enable = true;
# joplin-desktop
# programs.joplin-desktop.enable = true;
# joshuto file manager
# programs.joshuto.enable = true;
# jqp, jq playground
# programs.jqp.enable = true;
# jrnl
# programs.jrnl.enable = true;
#
#  [ K ]
# k9s - Kubernetes CLI To Manage Your Clusters In Style
# programs.k9s.enable = true;
# the wrap lines highlighter
# programs.kakoune.enable = true;
# keychain
# programs.keychain.enable = true;
# khal, a CLI calendar application
# programs.khal.enable = true;
# Khard: an address book for the Unix console
# programs.khard.enable = true;
# kickoff
# programs.kickoff.enable = true;
# kiro-cli, the command-line interface for Kiro
# programs.kiro-cli.enable = true;
# Kodi
# programs.kodi.enable = true;
# kraftkit - CLI to build and use customized unikernel VMs
# programs.kraftkit.enable = true;
# kubecolor - Colorize your kubectl output
# programs.kubecolor.enable = true;
# the kubectx for operators
# programs.kubeswitch.enable = true;
#
#  [ L ]
# lapce
# programs.lapce.enable = true;
# lazydocker, a simple terminal UI for both docker and docker compose
# programs.lazydocker.enable = true;
# lazysql
# programs.lazysql.enable = true;
# lazyworktree
# programs.lazyworktree.enable = true;
# ledger, a double-entry accounting system
# programs.ledger.enable = true;
# lesspipe preprocessor for less
# programs.lesspipe.enable = true;
# lieer synchronization service
# programs.lieer.enable = true;
# looking-glass-client
# programs.looking-glass-client.enable = true;
# lsd
# programs.lsd.enable = true;
# lutris
# programs.lutris.enable = true;
#
#  [ M ]
# macchina system information fetcher
# programs.macchina.enable = true;
# macOS Terminal
# programs.macos-terminal.enable = true;
# man-db as the man page viewer
# programs.man.enable = true;
# Mangohud
# programs.mangohud.enable = true;
# matplotlib, a plotting library for python
# programs.matplotlib.enable = true;
# mblaze, unix utilities to deal with Maildir
# programs.mblaze.enable = true;
# mbsync IMAP4 and Maildir mailbox synchronizer
# programs.mbsync.enable = true;
# Midnight Commander
# programs.mc.enable = true;
# mcfly
# programs.mcfly.enable = true;
# mcp
# programs.mcp.enable = true;
# meli email client
# programs.meli.enable = true;
# Mercurial
# programs.mercurial.enable = true;
# mergiraf
# programs.mergiraf.enable = true;
# micro, a terminal-based text editor
# programs.micro.enable = true;
# mise
# programs.mise.enable = true;
# Mistral Vibe, Mistral's open-source CLI coding assistant
# programs.mistral-vibe.enable = true;
# mods
# programs.mods.enable = true;
# moor, a modern pager for humans
# programs.moor.enable = true;
# mpvpaper
# programs.mpvpaper.enable = true;
# mr, a tool to manage all your version control repositories
# programs.mr.enable = true;
# msmtp
# programs.msmtp.enable = true;
# mu, a maildir indexer and searcher
# programs.mu.enable = true;
# mujmap JMAP synchronization for notmuch
# programs.mujmap.enable = true;
# Mullvad VPN
# programs.mullvad-vpn.enable = true;
# mypy
# programs.mypy.enable = true;
#
#  [ N ]
# Navi
# programs.navi.enable = true;
# ncmpcpp - an ncurses Music Player Daemon (MPD) client
# programs.ncmpcpp.enable = true;
# ncspot
# programs.ncspot.enable = true;
# ne
# programs.ne.enable = true;
# sidebar support
# programs.neomutt.enable = true;
# Neovide, No Nonsense Neovim Client in Rust
# programs.neovide.enable = true;
# Neovim
# programs.neovim.enable = true;
# the Newsboat feed reader
# programs.newsboat.enable = true;
# Qt desktop client for Matrix
# programs.nheko.enable = true;
# Ninjabrain Bot
# programs.ninjabrain-bot.enable = true;
# nix-index, a file database for nixpkgs
# programs.nix-index.enable = true;
# nix-init
# programs.nix-init.enable = true;
# nix-search-tv
# programs.nix-search-tv.enable = true;
# nix-your-shell, a wrapper for nix develop or nix-shell to retain the same shell inside the
# programs.nix-your-shell.enable = true;
# nnn
# programs.nnn.enable = true;
# nom a terminal, rss feed reader
# programs.nom.enable = true;
# Noti
# programs.noti.enable = true;
# Notmuch mail indexer
# programs.notmuch.enable = true;
# npm user config
# programs.npm.enable = true;
# Numbat
# programs.numbat.enable = true;
# nushell
# programs.nushell.enable = true;
# nvchecker
# programs.nvchecker.enable = true;
# Nyxt
# programs.nyxt.enable = true;
#
#  [ O ]
# OfflineIMAP
# programs.offlineimap.enable = true;
# oh-my-posh, a prompt theme engine for any shell
# programs.oh-my-posh.enable = true;
# OmniWM window manager
# programs.omniwm.enable = true;
# onagre
# programs.onagre.enable = true;
# onedrive
# programs.onedrive.enable = true;
# onlyoffice
# programs.onlyoffice.enable = true;
# Opam
# programs.opam.enable = true;
# opencode
# programs.opencode.enable = true;
# OpenStack command-line client
# programs.openstackclient.enable = true;
# enable the OpenPubkey SSH client
# programs.opkssh.enable = true;
# modern terminal diff editor
# programs.oyui.enable = true;
#
#  [ P ]
# papis
# programs.papis.enable = true;
# GNU Parallel
# programs.parallel.enable = true;
# Password store
# programs.password-store.enable = true;
# patdiff
# programs.patdiff.enable = true;
# pay-respects
# programs.pay-respects.enable = true;
# pazi
# programs.pazi.enable = true;
# pet
# programs.pet.enable = true;
# pgcli
# programs.pgcli.enable = true;
# pi-coding-agent
# programs.pi-coding-agent.enable = true;
# Enable pianobar
# programs.pianobar.enable = true;
# Pidgin messaging client
# programs.pidgin.enable = true;
# pimsync
# programs.pimsync.enable = true;
# file previewer for terminal file managers
# programs.pistol.enable = true;
# piston-cli, code runner
# programs.piston-cli.enable = true;
# pls, a modern replacement for ls
# programs.pls.enable = true;
# pnpm user config
# programs.pnpm.enable = true;
# poetry
# programs.poetry.enable = true;
# pomo, a TUI Pomodoro timer with ASCII Art, progress bar, desktop notifications, and produc
# programs.pomo.enable = true;
# Posting
# programs.posting.enable = true;
# Powerline-go, a beautiful and useful low-latency prompt for your shell
# programs.powerline-go.enable = true;
# pqiv image viewer
# programs.pqiv.enable = true;
# Prism Launcher
# programs.prismlauncher.enable = true;
# ptyxis
# programs.ptyxis.enable = true;
# pubs
# programs.pubs.enable = true;
# pyenv
# programs.pyenv.enable = true;
# the pylint Python linter
# programs.pylint.enable = true;
# pyradio
# programs.pyradio.enable = true;
# pywal
# programs.pywal.enable = true;
#
#  [ Q ]
# Qalculate!, a multi-purpose desktop calculator
# programs.qalculate.enable = true;
# qcal, a CLI calendar application
# programs.qcal.enable = true;
# quickshell, a flexible QtQuick-based desktop shell toolkit
# programs.quickshell.enable = true;
# qutebrowser
# programs.qutebrowser.enable = true;
#
#  [ R ]
# radare2
# programs.radare2.enable = true;
# Radicle
# programs.radicle.enable = true;
# Enable installing radio-active and writing configuration file
# programs.radio-active.enable = true;
# radio-cli
# programs.radio-cli.enable = true;
# rbenv
# programs.rbenv.enable = true;
# rbw, a CLI Bitwarden client
# programs.rbw.enable = true;
# rclone
# programs.rclone.enable = true;
# Readest
# programs.readest.enable = true;
# Rectangle window manager
# programs.rectangle.enable = true;
# retext
# programs.retext.enable = true;
# RetroArch
# programs.retroarch.enable = true;
# riff
# programs.riff.enable = true;
# ripasso, a TUI for pass, built on Rust
# programs.ripasso.enable = true;
# ripgrep-all (rga)
# programs.ripgrep-all.enable = true;
# Rizin
# programs.rizin.enable = true;
# rmpc
# programs.rmpc.enable = true;
# Rofi: A window switcher, application launcher and dmenu replacement
# programs.rofi.enable = true;
# rTorrent
# programs.rtorrent.enable = true;
# ruff, an extremely fast Python linter and code formatter, written in Rust
# programs.ruff.enable = true;
#
#  [ S ]
# SageMath, a mathematics software system
# programs.sagemath.enable = true;
# Sapling
# programs.sapling.enable = true;
# Satty - Modern Screenshot Annotation
# programs.satty.enable = true;
# sbt
# programs.sbt.enable = true;
# scmpuff, a command line tool that allows you to work quicker with Git by substituting nume
# programs.scmpuff.enable = true;
# screen
# programs.screen.enable = true;
# script-directory
# programs.script-directory.enable = true;
# secretspec
# programs.secretspec.enable = true;
# senpai
# programs.senpai.enable = true;
# the sesh terminal session manager
# programs.sesh.enable = true;
# sftpman, an application that handles sshfs/sftp file systems mounting
# programs.sftpman.enable = true;
# sheldon
# programs.sheldon.enable = true;
# sherlock launcher
# programs.sherlock.enable = true;
# Sioyek, a PDF viewer designed for reading research papers and technical books
# programs.sioyek.enable = true;
# sketchybar
# programs.sketchybar.enable = true;
# skim - a command-line fuzzy finder
# programs.skim.enable = true;
# sm64ex
# programs.sm64ex.enable = true;
# Smug session manager
# programs.smug.enable = true;
# spotify-player
# programs.spotify-player.enable = true;
# sqls, a SQL language server written in Go
# programs.sqls.enable = true;
# streamlink
# programs.streamlink.enable = true;
# stylua, a formatter for lua
# programs.stylua.enable = true;
# superfile - Pretty fancy and modern terminal file manager
# programs.superfile.enable = true;
# sway-easyfocus
# programs.sway-easyfocus.enable = true;
# swayimg
# programs.swayimg.enable = true;
# the swayr service
# programs.swayr.enable = true;
#
#  [ T ]
# T3 Code, a minimal web GUI for coding agents
# programs.t3code.enable = true;
# Task Warrior
# programs.taskwarrior.enable = true;
# Tealdeer
# programs.tealdeer.enable = true;
# television
# programs.television.enable = true;
# terminator, a tiling terminal emulator
# programs.terminator.enable = true;
# Termite VTE-based terminal
# programs.termite.enable = true;
# tex-fmt
# programs.tex-fmt.enable = true;
# TeX Live
# programs.texlive.enable = true;
# timidity, a software MIDI renderer
# programs.timidity.enable = true;
# tint2, a simple, unobtrusive and light panel for Xorg
# programs.tint2.enable = true;
# tiny, a TUI IRC client written in Rust
# programs.tiny.enable = true;
# Tirith, a shell security monitor
# programs.tirith.enable = true;
# tmate
# programs.tmate.enable = true;
# todoman
# programs.todoman.enable = true;
# Tofi, a tiny dynamic menu for Wayland
# programs.tofi.enable = true;
# topgrade
# programs.topgrade.enable = true;
# translate-shell
# programs.translate-shell.enable = true;
# tray-tui
# programs.tray-tui.enable = true;
# trippy
# programs.trippy.enable = true;
# ttyper, a terminal-based typing test
# programs.ttyper.enable = true;
# tuicr, a tui for code review with vim keybindings
# programs.tuicr.enable = true;
# twitch-tui
# programs.twitch-tui.enable = true;
# ty
# programs.ty.enable = true;
#
#  [ U ]
# rxvt-unicode terminal emulator
# programs.urxvt.enable = true;
# uv
# programs.uv.enable = true;
#
#  [ V ]
# vdirsyncer
# programs.vdirsyncer.enable = true;
# vicinae launcher daemon
# programs.vicinae.enable = true;
# vifm, a Vim-like file manager
# programs.vifm.enable = true;
# Vim
# programs.vim.enable = true;
# the Vint linter for Vimscript
# programs.vim-vint.enable = true;
# Vinegar
# programs.vinegar.enable = true;
# Visidata
# programs.visidata.enable = true;
# vivid
# programs.vivid.enable = true;
# Haskell integration for Visual Studio Code
# programs.vscode.haskell.enable = true;
#
#  [ W ]
# the w3m terminal web browser
# programs.w3m.enable = true;
# Wallust color scheme generator
# programs.wallust.enable = true;
# Warp, the agentic development environment born out of the terminal
# programs.warp-terminal.enable = true;
# watson, a wonderful CLI to track your time
# programs.watson.enable = true;
# waveterm
# programs.waveterm.enable = true;
# Waybar
# programs.waybar.enable = true;
# wezterm
# programs.wezterm.enable = true;
# wleave
# programs.wleave.enable = true;
# wlogout
# programs.wlogout.enable = true;
# wlr-which-key, a keymap manager for wlroots-based compositors
# programs.wlr-which-key.enable = true;
# wofi: a launcher/menu program for wlroots based wayland compositors such as sway
# programs.wofi.enable = true;
# Workstyle
# programs.workstyle.enable = true;
# worktrunk
# programs.worktrunk.enable = true;
#
#  [ X ]
# Xmobar, a minimalistic status bar
# programs.xmobar.enable = true;
# xplr, terminal UI based file explorer
# programs.xplr.enable = true;
#
#  [ Y ]
# Yambar
# programs.yambar.enable = true;
# management of yarn config
# programs.yarn.enable = true;
# yofi
# programs.yofi.enable = true;
# Yopass, a tool for sharing secrets and files securely
# programs.yopass.enable = true;
#
#  [ Z ]
# z.lua
# programs.z-lua.enable = true;
# zapzap
# programs.zapzap.enable = true;
# Zellij
# programs.zellij.enable = true;
# zk
# programs.zk.enable = true;
# antidote - a zsh plugin manager
# programs.zsh.antidote.enable = true;
# prezto
# programs.zsh.prezto.enable = true;
# zplug - a zsh plugin manager
# programs.zsh.zplug.enable = true;
# zsh-abbr - zsh manager for auto-expanding abbreviations
# programs.zsh.zsh-abbr.enable = true;

# ----------------------------------------------------------------------------
#  USER services (167)
# ----------------------------------------------------------------------------
#
#  [ A ]
# ActivityWatch, an automated time tracker
# services.activitywatch.enable = true;
# amberol
# services.amberol.enable = true;
# arrpc
# services.arrpc.enable = true;
# autorandr
# services.autorandr.enable = true;
# enable autotiling service
# services.autotiling.enable = true;
# avizo, a simple notification daemon
# services.avizo.enable = true;
# awww, An Answer to your Wayland Wallpaper Woes
# services.awww.enable = true;
#
#  [ B ]
# Batsignal Battery Daemon
# services.batsignal.enable = true;
# betterlockscreen, a screen-locker module
# services.betterlockscreen.enable = true;
# blanket
# services.blanket.enable = true;
# blueman-applet
# services.blueman-applet.enable = true;
#
#  [ C ]
# Cachix Deploy Agent:
# services.cachix-agent.enable = true;
# Caffeine service
# services.caffeine.enable = true;
# cbatticon
# services.cbatticon.enable = true;
# clipcat
# services.clipcat.enable = true;
# cliphist, a clipboard history “manager” for wayland
# services.cliphist.enable = true;
# clipman, a simple clipboard manager for Wayland
# services.clipman.enable = true;
# clipmenu, the clipboard management daemon
# services.clipmenu.enable = true;
# Enable clipse clipboard manager
# services.clipse.enable = true;
# Colima, a container runtime
# services.colima.enable = true;
# Comodoro server
# services.comodoro.enable = true;
# Conky, a light-weight system monitor
# services.conky.enable = true;
# CopyQ, a clipboard manager with advanced features
# services.copyq.enable = true;
#
#  [ D ]
# darkman, a tool that automatically switches dark-mode on and off based on the time of the
# services.darkman.enable = true;
# DavMail, an MS Exchange gateway
# services.davmail.enable = true;
# Devilspie2, a window matching utility, allowing the user to perform scripted actions on wi
# services.devilspie2.enable = true;
# Dropbox daemon
# services.dropbox.enable = true;
# the dunst notification daemon
# services.dunst.enable = true;
# dwm-status user service
# services.dwm-status.enable = true;
#
#  [ E ]
# Easyeffects daemon
# services.easyeffects.enable = true;
# elephant
# services.elephant.enable = true;
# the Emacs daemon
# services.emacs.enable = true;
# Espanso: cross platform text expander in Rust
# services.espanso.enable = true;
# etesync-dav
# services.etesync-dav.enable = true;
# exo local AI cluster node
# services.exo.enable = true;
#
#  [ F ]
# Flameshot
# services.flameshot.enable = true;
# fluidsynth midi synthesizer
# services.fluidsynth.enable = true;
# fnott, a lightweight Wayland notification daemon for wlroots-based compositors
# services.fnott.enable = true;
# the fusuma systemd service to automatically enable touchpad gesture
# services.fusuma.enable = true;
#
#  [ G ]
# the getmail systemd service to automatically retrieve mail
# services.getmail.enable = true;
# git-sync services
# services.git-sync.enable = true;
# glance
# services.glance.enable = true;
# GNOME Keyring
# services.gnome-keyring.enable = true;
# GnuPG private key agent
# services.gpg-agent.enable = true;
# the grobi display setup daemon
# services.grobi.enable = true;
# Gromit-MPX annotation tool
# services.gromit-mpx.enable = true;
#
#  [ H ]
# the Home Manager expire service that periodically expire your old Home Manager generations
# services.home-manager.autoExpire.enable = true;
# the Home Manager upgrade service that periodically updates your Nix configuration by runni
# services.home-manager.autoUpgrade.enable = true;
# hound
# services.hound.enable = true;
# Hypridle, Hyprland's idle daemon
# services.hypridle.enable = true;
# hyprlauncher
# services.hyprlauncher.enable = true;
# Hyprpaper, Hyprland's wallpaper daemon
# services.hyprpaper.enable = true;
# Hyprland Policykit Agent
# services.hyprpolkitagent.enable = true;
# Hyprscratch, improved scratchpad functionality for Hyprland
# services.hyprscratch.enable = true;
# hyprshell
# services.hyprshell.enable = true;
# Hyprsunset, Hyprland's blue-light filter
# services.hyprsunset.enable = true;
#
#  [ I ]
# imapnotify
# services.imapnotify.enable = true;
#
#  [ J ]
# jankyborders
# services.jankyborders.enable = true;
# Jellyfin mpv shim
# services.jellyfin-mpv-shim.enable = true;
#
#  [ K ]
# kanshi, a Wayland daemon that automatically configures outputs
# services.kanshi.enable = true;
# Keybase File System
# services.kbfs.enable = true;
# Keybase
# services.keybase.enable = true;
# keynav
# services.keynav.enable = true;
#
#  [ L ]
# Librespot (Spotify Connect speaker daemon)
# services.librespot.enable = true;
# lieer Gmail synchronization service
# services.lieer.enable = true;
# linux-wallpaperengine, an implementation of Wallpaper Engine functionality
# services.linux-wallpaperengine.enable = true;
# listenbrainz-mpd
# services.listenbrainz-mpd.enable = true;
# LocalAI is the free, Open Source OpenAI alternative
# services.local-ai.enable = true;
# lorri build daemon
# services.lorri.enable = true;
# Ludusavi game backup tool
# services.ludusavi.enable = true;
# LXQT Policykit Agent
# services.lxqt-policykit-agent.enable = true;
#
#  [ M ]
# macOS key remapping service
# services.macos-remap-keys.enable = true;
# mako
# services.mako.enable = true;
# mbsync
# services.mbsync.enable = true;
# Megasync client
# services.megasync.enable = true;
# Mopidy music player daemon
# services.mopidy.enable = true;
# the mpd-discord-rpc service
# services.mpd-discord-rpc.enable = true;
# mpd-mpris: An implementation of the MPRIS protocol for MPD
# services.mpd-mpris.enable = true;
# mpDris2 the MPD to MPRIS2 bridge
# services.mpdris2.enable = true;
# mpdris2-rs, A lightweight implementation of MPD to D-Bus bridge
# services.mpdris2-rs.enable = true;
# mpdscribble, an MPD client which submits info about tracks being played to Last.fm (former
# services.mpdscribble.enable = true;
# a proxy forwarding Bluetooth MIDI controls via MPRIS2 to control media players
# services.mpris-proxy.enable = true;
#
#  [ N ]
# the Network Manager applet (nm-applet)
# services.network-manager-applet.enable = true;
# Nextcloud Client
# services.nextcloud-client.enable = true;
# notify-osd
# services.notify-osd.enable = true;
# nvibrant
# services.nvibrant.enable = true;
#
#  [ O ]
# ollama server for local large language models
# services.ollama.enable = true;
# OpenLinkHub
# services.openlinkhub.enable = true;
# Opensnitch client
# services.opensnitch-ui.enable = true;
# OSM Scout Server
# services.osmscout-server.enable = true;
# Owncloud Client
# services.owncloud-client.enable = true;
#
#  [ P ]
# Pantalaimon, an E2EE aware proxy daemon for matrix clients
# services.pantalaimon.enable = true;
# Parcellite
# services.parcellite.enable = true;
# Pass libsecret service
# services.pass-secret-service.enable = true;
# PulseAudio system tray
# services.pasystray.enable = true;
# pbgopy
# services.pbgopy.enable = true;
# Picom X11 compositor
# services.picom.enable = true;
# pimsync
# services.pimsync.enable = true;
# Pizauth, a commandline OAuth2 authentication daemon
# services.pizauth.enable = true;
# the Plan 9 file system access to host fonts
# services.plan9port.enable = true;
# playerctld daemon
# services.playerctld.enable = true;
# Plex mpv shim
# services.plex-mpv-shim.enable = true;
# Podman, a daemonless container engine
# services.podman.enable = true;
# GNOME Policykit Agent
# services.polkit-gnome.enable = true;
# Polybar status bar
# services.polybar.enable = true;
# the Upower-powered power alertd
# services.poweralertd.enable = true;
# Proton Pass as a SSH agent
# services.proton-pass-agent.enable = true;
# ProtonMail Bridge
# services.protonmail-bridge.enable = true;
# Profile-sync-daemon service
# services.psd.enable = true;
# Pueue, CLI process scheduler and manager
# services.pueue.enable = true;
# Pulseeffects daemon Note, it is necessary to add nix programs.dconf.enable = true; to your
# services.pulseeffects.enable = true;
#
#  [ R ]
# Radicle Node
# services.radicle.enable = true;
# random-background
# services.random-background.enable = true;
# Recoll file index service
# services.recoll.enable = true;
# Remmina
# services.remmina.enable = true;
# rescrobbled, a MPRIS music scrobbler daemon
# services.rescrobbled.enable = true;
# restic
# services.restic.enable = true;
# rsibreak
# services.rsibreak.enable = true;
#
#  [ S ]
# The Safe Eyes OSGI service
# services.safeeyes.enable = true;
# screen locker for X session
# services.screen-locker.enable = true;
# shikane, A dynamic output configuration tool that automatically detects and configures con
# services.shikane.enable = true;
# shpool
# services.shpool.enable = true;
# signaturepdf; signing, organizing, editing metadatas or compressing PDFs
# services.signaturepdf.enable = true;
# skhd
# services.skhd.enable = true;
# snixembed: proxy StatusNotifierItems as XEmbedded systemtray-spec icons
# services.snixembed.enable = true;
# SpotifyD connect
# services.spotifyd.enable = true;
# OpenSSH private key agent
# services.ssh-agent.enable = true;
# SSH agent for TPMs
# services.ssh-tpm-agent.enable = true;
# Stalonetray system tray
# services.stalonetray.enable = true;
# Status Notifier Watcher
# services.status-notifier-watcher.enable = true;
# idle manager for Wayland
# services.swayidle.enable = true;
# Swaync notification daemon
# services.swaync.enable = true;
# swayosd, a GTK based on screen display for keyboard shortcuts like caps-lock and volume
# services.swayosd.enable = true;
# simple X hotkey daemon
# services.sxhkd.enable = true;
# syshud
# services.syshud.enable = true;
# systembus-notify - system bus notification daemon
# services.systembus-notify.enable = true;
#
#  [ T ]
# Taffybar
# services.taffybar.enable = true;
# Tahoe-LAFS
# services.tahoe-lafs.enable = true;
# Official Tailscale systray application for Linux
# services.tailscale-systray.enable = true;
# Taskwarrior periodic sync
# services.taskwarrior-sync.enable = true;
# Automatic updates for the tldr CLI
# services.tldr-update.enable = true;
# Tomat Pomodoro server
# services.tomat.enable = true;
# trayer, the lightweight GTK2+ systray for UNIX desktops
# services.trayer.enable = true;
# An unofficial GUI wrapper around the Tailscale CLI client
# services.trayscale.enable = true;
# twmn, a tiling window manager notification daemon
# services.twmn.enable = true;
#
#  [ U ]
# unclutter
# services.unclutter.enable = true;
# Unison synchronisation
# services.unison.enable = true;
#
#  [ V ]
# vdirsyncer
# services.vdirsyncer.enable = true;
# Volnoti volume HUD daemon
# services.volnoti.enable = true;
# Voxtype speech-to-text daemon
# services.voxtype.enable = true;
#
#  [ W ]
# walker
# services.walker.enable = true;
# way-displays
# services.way-displays.enable = true;
# wayle shell
# services.wayle.enable = true;
# wayvnc VNC server
# services.wayvnc.enable = true;
# wbg, a super simple wallpaper application for Wayland compositors
# services.wbg.enable = true;
# wl-clip-persist, a Wayland clipboard persistence tool
# services.wl-clip-persist.enable = true;
# wlsunset
# services.wlsunset.enable = true;
# Enable wluma, a service for automatic brightness adjustment
# services.wluma.enable = true;
# wob
# services.wob.enable = true;
# wpaperd
# services.wpaperd.enable = true;
#
#  [ X ]
# xcape
# services.xcape.enable = true;
# XEmbed SNI Proxy
# services.xembed-sni-proxy.enable = true;
# xidlehook systemd service
# services.xidlehook.enable = true;
# XScreenSaver
# services.xscreensaver.enable = true;
# xsettingsd
# services.xsettingsd.enable = true;
# XSuspender
# services.xsuspender.enable = true;
#
#  [ Y ]
# Seamless ssh-agent for YubiKeys
# services.yubikey-agent.enable = true;

# ----------------------------------------------------------------------------
#  HARDWARE, VIRTUAL MACHINES, SECURITY, NETWORK (83)
# ----------------------------------------------------------------------------
# using amdgpu kernel driver instead of radeon for Southern Islands (Radeon HD 7000) series
# hardware.amdgpu.enable = true;
# support for the Touch Bar on some Apple laptops using tiny-dfr
# hardware.apple.touchBar.enable = true;
# brillo in userspace
# hardware.brillo.enable = true;
# the Corsair keyboard/mouse driver
# hardware.ckb-next.enable = true;
# Coral USB support
# hardware.coral.enable = true;
# ryzen_smu, a linux kernel driver that exposes access to the SMU (System Management Unit) f
# hardware.cpu.amd.ryzen-smu.enable = true;
# Intel NPU support
# hardware.cpu.intel.npu.enable = true;
# access to the Intel SGX provisioning device
# hardware.cpu.intel.sgx.enable = true;
# the msr (Model-Specific Registers) kernel module and configure udev rules for its devices
# hardware.cpu.x86.msr.enable = true;
# hardware support for the Blackmagic Design Decklink audio/video interfaces
# hardware.decklink.enable = true;
# the facetimehd kernel module
# hardware.facetimehd.enable = true;
# Enable the Graphics module
# hardware.facter.detected.graphics.enable = true;
# Enable the AMD Graphics module
# hardware.facter.detected.graphics.amd.enable = true;
# the Facter Intel 2200BG module
# hardware.facter.detected.networking.intel.enable = true;
# Enable the Facter Virtualisation Virtio SCSI module
# hardware.facter.detected.virtualisation.enable = true;
# software fan control (requires fancontrol.config)
# hardware.fancontrol.enable = true;
# udev rules and software for Flipper Zero devices
# hardware.flipperzero.enable = true;
# software to configure a Flirc USB device
# hardware.flirc.enable = true;
# the fw-fanctrl systemd service and install the needed packages
# hardware.fw-fanctrl.enable = true;
# udev rules for gnupg smart cards
# hardware.gpgSmartcards.enable = true;
# hid-fanatecff, a Linux kernel driver that aims to add support for Fanatec devices
# hardware.hid-fanatecff.enable = true;
# Infiniband support
# hardware.infiniband.enable = true;
# a setcap wrapper for intel-gpu-tools
# hardware.intel-gpu-tools.enable = true;
# support for Intel IPU6/MIPI cameras
# hardware.ipu6.enable = true;
# support for Intel IPU7/MIPI cameras
# hardware.ipu7.enable = true;
# non-root access to the firmware of QMK keyboards
# hardware.keyboard.qmk.enable = true;
# non-root access to the firmware of TECK keyboards
# hardware.keyboard.teck.enable = true;
# non-root access to the firmware of UHK keyboards
# hardware.keyboard.uhk.enable = true;
# udev rules for keyboards from ZSA like the ErgoDox EZ, Planck EZ and Moonlander Mark I
# hardware.keyboard.zsa.enable = true;
# Linux kernel Same-Page Merging
# hardware.ksm.enable = true;
# udev rules for Ledger devices
# hardware.ledger.enable = true;
# udev rules for devices supported by libftdi
# hardware.libftdi.enable = true;
# udev rules for devices supported by libjaylink
# hardware.libjaylink.enable = true;
# support for Logitech LCD Devices
# hardware.logitech.enable = true;
# the Magewell Pro Capture family kernel module
# hardware.mwProCapture.enable = true;
# PN5xx kernel module with udev rules, libnfc-nci userland, and optional ifdnfc-nci PC/SC dr
# hardware.nfc-nci.enable = true;
# Data Center drivers for NVIDIA cards on a NVLink topology
# hardware.nvidia.enable = true;
# OpenRazer drivers and userspace daemon
# hardware.openrazer.enable = true;
# RAS logging daemon
# hardware.rasdaemon.enable = true;
# udev rules for Saleae Logic devices
# hardware.saleae-logic.enable = true;
# Brothers brscan4 scan backend
# hardware.sane.brscan4.enable = true;
# the Brother brscan5 sane backend
# hardware.sane.brscan5.enable = true;
# SATA drive timeouts
# hardware.sata.timeout.enable = true;
# spacenavd to support 3DConnexion devices
# hardware.spacenavd.enable = true;
# Tenstorrent driver & utilities
# hardware.tenstorrent.enable = true;
# The tuxedo-drivers driver enables access to the following on TUXEDO notebooks: - Driver fo
# hardware.tuxedo-drivers.enable = true;
# Rust utilities for interacting with hardware from TUXEDO Computers
# hardware.tuxedo-rs.enable = true;
# Ubertooth software and its udev rules
# hardware.ubertooth.enable = true;
# uinput support
# hardware.uinput.enable = true;
# udev rules and software for Lian Li Uni Controllers
# hardware.uni-sync.enable = true;
# the xone driver for Xbox One and Xbox Series X|S accessories
# hardware.xone.enable = true;
# the Xpad driver from the Linux kernel with support for Xbox One controllers removed
# hardware.xpad-noone.enable = true;
# the xpadneo driver for Xbox One wireless controllers
# hardware.xpadneo.enable = true;
# networking using IfState
# networking.ifstate.enable = true;
# copying IP route configuration files
# networking.iproute2.enable = true;
# Whether to enable the netplan-configure service at boot
# networking.netplan.enable = true;
# RDMA over converged ethernet
# networking.rxe.enable = true;
# ucarp, userspace implementation of CARP
# networking.ucarp.enable = true;
# wpa_supplicant
# networking.wireless.enable = true;
# iwd
# networking.wireless.iwd.enable = true;
# the account-utils implementation of Unix user authentication and management
# security.account-utils.enable = true;
# the AppArmor Mandatory Access Control system
# security.apparmor.enable = true;
# the Linux Audit daemon
# security.auditd.enable = true;
# FreeIPA domain integration
# security.ipa.enable = true;
# Sandbox for securely executing untrusted programs
# security.isolate.enable = true;
# security.loginDefs
# security.loginDefs.enable = true;
# please, a Sudo clone which allows a users to execute a command or edit a file as another u
# security.please.enable = true;
# polkit
# security.polkit.enable = true;
# support for run0
# security.run0.enable = true;
# a memory-safe implementation of the sudo command, which allows non-root users to execute c
# security.sudo-rs.enable = true;
# Trusted Platform Module 2 support
# security.tpm2.enable = true;
# containerd container runtime
# virtualisation.containerd.enable = true;
# Container Runtime Interface for OCI (CRI-O)
# virtualisation.cri-o.enable = true;
# Hyper-V Guest Support
# virtualisation.hypervGuest.enable = true;
# incusd, a daemon that manages containers and virtual machines
# virtualisation.incus.enable = true;
# Incus agent
# virtualisation.incus.agent.enable = true;
# KVMGT (iGVT-g) VGPU support
# virtualisation.kvmgt.enable = true;
# this template
# virtualisation.lxc.enable = true;
# QEMU firmware descriptors in /etc/qemu/firmware
# virtualisation.qemu.firmware.enable = true;
# VirtualBox
# virtualisation.virtualbox.host.enable = true;
# VMWare Guest Support
# virtualisation.vmware.guest.enable = true;
# VMware
# virtualisation.vmware.host.enable = true;
# the Xen Project Hypervisor, a virtualisation technology defined as a *type-1 hypervisor*,
# virtualisation.xen.enable = true;

# ----------------------------------------------------------------------------
#  DESKTOP APPS (602)
#  To add one: put its name in the list inside shaonishosSwitches and write
#  programs.NAME.enable = true;  in a system block. Some are unfree or won't build.
# ----------------------------------------------------------------------------
#
#  [ _ ]
# Text and hex editor
#   web: https://www.sweetscape.com/010editor/
# _010editor
# PC port of Majora's Mask with modern controls, widescreen, high-resolution, and
#   web: https://github.com/2ship2harkinian/2ship2harkinian
# _2ship2harkinian
# Silly speed painting game
#   web: https://github.com/SimonLarsen/90-Second-Portraits
# _90secondportraits
#
#  [ A ]
# Short puzzle-platformer game made with Godot, running on GLES 2.0
#   web: https://geegaz.itch.io/out-of-controls
# a-keys-path
# Discord client reimplementation, written in C++
#   web: https://github.com/uowuo/abaddon
# abaddon
# Side-scroller action game that pits you against ruthless alien killers
#   web: http://abuse.zoy.org/
# abuse
# Solitaire games in X11
#   web: https://www.delorie.com/store/ace/
# ace-of-penguins
# Workspace with fully merged docs, whiteboards and databases
#   web: https://affine.pro/
# affine
# Workspace with fully merged docs, whiteboards and databases
#   web: https://affine.pro/
# affine-bin
# Android GPU Inspector
#   web: https://gpuinspector.dev
# agi
# AutoHotkey for X11
#   web: https://phil294.github.io/AHK_X11
# ahk_x11
# WiFi security auditing software mainly based on aircrack-ng tools suite
#   web: https://github.com/martin-olivier/airgorah
# airgorah
# JUCE Plugin Version of Airwindows Consolidated
#   web: https://github.com/baconpaul/airwin2rack
# airwin2rack
# Aleph One is the open source continuation of Bungie’s Marathon 2 game engine
#   web: https://alephone.lhowon.org/
# alephone
# Designed to simplify the use of the desktop version of alist/openlist
#   web: https://github.com/Xmarmalade/alisthelper
# alisthelper
# Advanced typing practice program
#   web: https://gitlab.com/franksh/amphetype
# amphetype
# AniLiberty (ex AniLibria) cross platform desktop client, an anime theater for an
#   web: https://github.com/anilibria/anilibria-winmaclinux
# anilibria-winmaclinux
# Modern, fast and productivity driven SQL client with a focus in UX
#   web: https://github.com/antares-sql/antares
# antares
# Desktop environment for managing multiple autonomous agents across independent p
#   web: https://antigravity.google
# antigravity-hub
# Idle incremental game with multiple prestige layers
#   web: https://github.com/IvarK/AntimatterDimensionsSourceCode
# antimatter-dimensions
# Computer-aided design (CAD) tool from a parallel universe
#   web: https://github.com/mkeeter/antimony
# antimony
# Graphical, multi-pane tiling editor inspired by Acme
#   web: https://anvil-editor.net
# anvil-editor
# Desktop sharing application, providing remote support and online meetings
#   web: https://www.anydesk.com
# anydesk
# Tool for filling forms for the Hungarian government
#   web: https://nav.gov.hu/nyomtatvanyok/letoltesek/nyomtatvanykitolto_programok/nyomtatvany_apeh/keretprogramok/javakitolto
# anyk
# P2P note-taking tool
#   web: https://anytype.io/
# anytype
# Modern desktop client for Navidrome/Subsonic servers
#   web: https://github.com/victoralvesf/aonsoku
# aonsoku
# Eclipse-based LDAP browser and directory client
#   web: https://directory.apache.org/studio/
# apache-directory-studio
# All-in-one API design, test, mock and documentation platform
#   web: https://apidog.com
# apidog
# Block stacking game
#   web: https://akouzoukos.com/apotris/
# apotris
# Open-source alternative to Notion
#   web: https://www.appflowy.io/
# appflowy
# Sideload Jellyfin and other apps onto Samsung Tizen TVs, projectors and smart mo
#   web: https://github.com/Apps2Samsung/Apps2Samsung
# apps2samsung
# PDF viewer with Vim-like behaviour
#   web: https://naihe2010.github.io/apvlv/
# apvlv
# Manager for Guild Wars 2 log files
#   web: https://gw2scratch.com/tools/manager
# arcdps-log-manager
# Modern web frontend making aria2 easier to use
#   web: http://ariang.mayswind.net/
# ariang
# Aria2 desktop frontend based on AriaNg with additional desktop features
#   web: https://github.com/mayswind/AriaNg-Native
# ariang-native
# Graphical cyber attack management tool for Metasploit
#   web: https://github.com/r00t0v3rr1d3/armitage
# armitage
# Game Narrative Design Tool
#   web: https://mhgolkar.github.io/Arrow/
# arrow
# Fast and fun first-person-shooter based on the Cube fps
#   web: https://assault.cubers.net
# assaultcube
# Archive command line helper
#   web: https://www.nongnu.org/atool
# atool
# Create privacy friendly and legal copies of your Ausweisdokument
#   web: https://github.com/Varbin/ausweiskopie
# ausweiskopie
# Validating XML parser written in a portable subset of C++
#   web: https://xerces.apache.org/xerces-c/
# autenticacao-gov-pt-bin
# .NET assembly browser and decompiler
#   web: https://github.com/icsharpcode/AvaloniaILSpy
# avalonia-ilspy
# Data management tool that enables working with SQL Server, Azure SQL DB and SQL
#   web: https://docs.microsoft.com/en-us/sql/azure-data-studio/download-azure-data-studio
# azuredatastudio
#
#  [ B ]
# Poker roguelike
#   web: https://store.steampowered.com/app/2379780/Balatro/
# balatro
# Classic cannon combat game
#   web: https://baller.tuxfamily.org/
# ballerburg
# PC Port of Banjo-Kazooie made using N64: Recompiled
#   web: https://github.com/BanjoRecomp/BanjoRecomp
# banjorecomp
# XML database and XPath/XQuery processor
#   web: https://basex.org/
# basex
# Launcher for the BeamMP mod for BeamNG.drive
#   web: https://github.com/BeamMP/BeamMP-Launcher
# beammp-launcher
# Healthy, bite-sized window manager
#   web: https://berrywm.org/
# berry
# Betaflight flight control system configuration tool
#   web: https://github.com/betaflight/betaflight/wiki
# betaflight-configurator
# Interactive decompiler, disassembler, debugger
#   web: https://binary.ninja/
# binaryninja-free
# Decentralized bitcoin exchange network (Bisq 1)
#   web: https://bisq.network
# bisq1
# Decentralized bitcoin exchange network
#   web: https://bisq.network
# bisq2
# Disassembler focused on comprehensive rust support
#   web: https://github.com/WINSDK/bite
# bite
# Sci-Fi game with industry and automation
#   web: https://www.blackvoxel.com
# blackvoxel
# Desktop client for SylkServer, a multiparty conferencing tool
#   web: https://sylkserver.com/
# blink-electron
# Cross platform email and calendar app, with AI features and a modern design
#   web: https://bluemail.me
# bluemail
# Alternative launcher for RuneScape
#   web: https://codeberg.org/Adamcake/Bolt
# bolt-launcher
# Free, multiplayer, arcade-style game for up to eight players that combines eleme
#   web: https://ballistica.net
# bombsquad
# Control your Moza gear settings
#   web: https://github.com/Lawstorant/boxflat
# boxflat
# Range of synthesiser, electric piano and organ emulations
#   web: https://bristol.sourceforge.net
# bristol
# Entity-relationship diagram tool for making conceptual and logical database mode
#   web: https://github.com/chcandido/brModelo
# brmodelo
# Community-lead fork of the minimalist roguelike game Brogue
#   web: https://github.com/tmewett/BrogueCE
# brogue-ce
# Only potato capable of handling 6 weapons at the same time
#   web: https://www.blobfishgames.com/
# brotato
# Open-source IDE For exploring and testing APIs
#   web: https://www.usebruno.com
# bruno
# Your Beat Saber Assistant
#   web: https://github.com/Zagrios/bs-manager
# bs-manager
# Integrated platform for performing security testing of web applications
#   web: https://portswigger.net/burp/
# burpsuite
# Simplified buttplug.io API for when JSON is infeasible
#   web: https://github.com/runtime-shady-backroom/buttplug-lite
# buttplug-lite
# Lightweight user-friendly Java/Android Bytecode Viewer, Decompiler & More
#   web: https://bytecodeviewer.com
# bytecode-viewer
#
#  [ C ]
# 2D drafting app for DXF and DWG drawings
#   web: https://github.com/storytold/cadcraft
# cadcraft
# GUI for Video4Linux adjustments of webcams
#   web: https://github.com/azeam/camset
# camset
# Integrated modeling solution for BPMN, DMN and Forms based on bpmn.io
#   web: https://github.com/camunda/camunda-modeler
# camunda-modeler
# Elegant Facebook Messenger desktop app
#   web: https://github.com/sindresorhus/caprine
# caprine
# Python wrapper for C.A.V.A. utility with a GUI
#   web: https://github.com/worron/cavalcade
# cavalcade
# Modular ComputerCraft emulator
#   web: https://github.com/CCEmuX/CCEmuX
# ccemux
# Celeste 64: Fragments of the Mountain
#   web: https://github.com/ExOK/Celeste64
# celeste64
# Ozon corporate messenger
#   web: https://apps.o3team.ru/
# chatzone-desktop
# Real-time AI assistant that provides contextual help during video calls, intervi
#   web: https://github.com/sohzm/cheating-daddy
# cheating-daddy
# Digital circuit drawing and simulation game
#   web: https://github.com/lets-all-be-stupid-forever/circuit-artist
# circuit-artist
# Mod manager for Kerbal Space Program
#   web: https://github.com/KSP-CKAN/CKAN
# ckan
# Lightweight, custom Minecraft Classic/ClassiCube client with optional additions
#   web: https://www.classicube.net/
# classicube
# Scan QR codes on screen and from camera, the result is in your clipboard
#   web: https://gitlab.com/imatt-foss/clipqr
# clipqr
# Clone of Guitar Hero and Rockband-style games
#   web: https://clonehero.net
# clonehero
# 3D point cloud and mesh processing software
#   web: https://cloudcompare.org
# cloudcompare
# Cross-platform mod manager for Hollow Knight: Silksong
#   web: https://github.com/Nix-main/Cogfly
# cogfly
# A mod Manager for Sonic Racing: CrossWorlds
#   web: https://github.com/nockcs/CrossPatch
# crosspatch
# 3D printing software
#   web: https://github.com/ultimaker/cura
# cura-appimage
# 3DS streaming client for Linux
#   web: https://gitlab.com/BoltsJ/cuteNTR
# cutentr
# Cyber Swiss Army Knife for encryption, encoding, compression and data analysis
#   web: https://gchq.github.io/CyberChef
# cyberchef
#
#  [ D ]
# Open source recreation of Daggerfall in the Unity engine
#   web: https://www.dfworkshop.net/
# daggerfall-unity
# Easy to use, cross-platform remote desktop assistance solution
#   web: https://retgal.github.io/Dayon/index.html
# dayon
# Universal database tool
#   web: https://www.dbvis.com/
# dbvisualizer
# Tabletop Yugioh Experience
#   web: https://dungeonduelmonsters.com
# ddm
# Mod manager for the Valve game Deadlock
#   web: https://github.com/deadlock-mod-manager/deadlock-mod-manager
# deadlock-mod-manager
# Audio sample player
#   web: https://www.decentsamples.com/product/decent-sampler-plugin/
# decent-sampler
# Tool to investigate the history of source code
#   web: https://www.syntevo.com/deepgit
# deepgit
# Doom 3 port to SDL
#   web: https://github.com/dhewm/dhewm3
# dhewm3
# Digital logic designer and circuit simulator
#   web: https://github.com/hneemann/Digital
# digital
# Brute force directories and files names on web/application servers
#   web: https://wiki.owasp.org/index.php/Category:OWASP_DirBuster_Project
# dirbuster
# Graphical directory tree diff and merge tool
#   web: https://www.samba.org/ftp/paulus/
# dirdiff
# Tool to export Discord chat logs to a file (GUI version)
#   web: https://github.com/Tyrrrz/DiscordChatExporter
# discordchatexporter-desktop
# Multi platform circuit layout and schematic drawing tool
#   web: https://bancika.github.io/diy-layout-creator
# diylc
# Game that is a bit like the board game Risk or RisiKo
#   web: https://domination.sourceforge.net/
# domination
# DOS emulator
#   web: http://www.dosbox.com/
# dosbox
# Cross-platform Bilibili downloader built with Avalonia
#   web: https://github.com/crazysmile-PhD/downkyicore
# downkyicore
# Online stored folders (daemon version)
#   web: https://www.dropbox.com/
# dropbox
# DualSense controller manager for Linux
#   web: https://git.yokai.digital/deadYokai/ds4u
# ds4u
# Duck-themed action puzzle video game
#   web: https://github.com/SimonLarsen/duckmarines
# duckmarines
#
#  [ E ]
# Zoomable User Interface
#   web: https://eaglemode.sourceforge.net
# eaglemode
# Audio library syncing and conversion utility
#   web: https://github.com/complexlogic/EasyAudioSync
# easyaudiosync
# GUI frontend for lpac, a C-based eUICC LPA
#   web: https://github.com/creamlike1024/EasyLPAC
# easylpac
# Fast and feature-rich Java heap analyzer
#   web: https://eclipse.dev/mat/
# eclipse-mat
# HUD modification manager for Elite Dangerous
#   web: https://github.com/BlueMystical/EDHM_UI
# edhm-ui
# Enhanced port of Duke Nukem 3D for various platforms
#   web: https://eduke32.com
# eduke32
# Easiest way to get started with Electron
#   web: https://www.electronjs.org/fiddle
# electron-fiddle
# Emuflight flight control system configuration tool
#   web: https://github.com/emuflight/EmuConfigurator
# emuflight-configurator
# End-to-end encrypted, cross platform and free app for storing your 2FA codes wit
#   web: https://ente.io/auth/
# ente-auth
# Epson Scan 2 scanner driver for many modern Epson scanners and multifunction pri
#   web: https://support.epson.net/linux/en/epsonscan2.php
# epsonscan2
# Modern app for programmable keyboards and input devices
#   web: https://github.com/ergohaven/entropy
# ergohaven-entropy
# Advanced cross-platform rhythm game focused on keyboard play
#   web: https://etternaonline.com
# etterna
# Precise CD audio grabber for creating perfect quality rips using CD and DVD driv
#   web: https://www.exactaudiocopy.de/
# exactaudiocopy
# Cross-platform build & configuration tool for ExpressLRS
#   web: https://github.com/ExpressLRS/ExpressLRS-Configurator
# expresslrs-configurator
#
#  [ F ]
# Game in which you build and maintain factories
#   web: https://www.factorio.com/
# factorio
# Quality control application for high throughput sequence data
#   web: https://www.bioinformatics.babraham.ac.uk/projects/fastqc/
# fastqc
# FCast Receiver, an open-source media streaming receiver
#   web: https://fcast.org/
# fcast-receiver
# Arbitrary-precision unit-aware calculator
#   web: https://github.com/printfn/fend
# fend
# Manage FIDO2.1 devices over USB or NFC, including Passkeys
#   web: https://github.com/token2/fido2-manage
# fido2-manage
# Unofficial Electron-based Figma desktop app for Linux
#   web: https://github.com/Figma-Linux/figma-linux
# figma-linux
# Batteries-included distribution of ImageJ2, bundling a lot of plugins which faci
#   web: https://imagej.net/software/fiji/
# fiji
# Filen Desktop Client
#   web: https://filen.io/products
# filen-desktop
# Open source Jellyfin music player
#   web: https://github.com/finamp-app/finamp
# finamp
# GUI client for the Firezone zero-trust access platform
#   web: https://github.com/firezone/firezone
# firezone-gui-client
# Puzzle game
#   web: https://fillets.sourceforge.net/
# fish-fillets-ng
# Cross-platform Jellyfin client built on top of Flutter
#   web: https://github.com/DonutWare/Fladder
# fladder
# GUI for reading and writing GB and GBA cartridges with the GBxCart RW
#   web: https://github.com/lesserkuma/FlashGBX
# flashgbx
# Updater and mod manager for Northstar
#   web: https://github.com/R2NorthstarTools/FlightCore
# flightcore
# Chat with your friends (matrix client)
#   web: https://fluffychat.im/
# fluffychat
# Send and receive files between Android, iOS, Linux, macOS, and Windows over ad h
#   web: https://github.com/spieglt/FlyingCarpet
# flying-carpet
# Lyrics Reimagine desktop app
#   web: https://folia-site.cielaniska.top/
# folia-major
# Magic: the Gathering card game with rules enforcement
#   web: https://card-forge.github.io/forge
# forge-mtg
# Visualization and observability platform for robotics
#   web: https://foxglove.dev/
# foxglove-studio
# Graphical User Interface for Frama-C
#   web: https://www.frama-c.com/html/ivette.html
# frama-c-gui
# Lightweight control surface for Framework laptops
#   web: https://github.com/ozturkkl/framework-control
# framework-control
# Software clone of the HP-42S calculator
#   web: https://thomasokken.com/free42/
# free42
# Clone of the classic game 'Paradroid' on Commodore 64
#   web: https://github.com/ReinhardPrix/FreedroidClassic
# freedroid
# Open Source File Synchronization & Backup Software
#   web: https://freefilesync.org
# freefilesync
# Clone of the original Duke Nukum 1 Jump'n Run game
#   web: https://salsa.debian.org/silwol/freenukum
# freenukum
# Mind-mapping software
#   web: https://freeplane.org/
# freeplane
# Advanced PCB auto-router
#   web: https://www.freerouting.org
# freerouting
# Action-adventure game, starring a certain quixotic frog
#   web: https://frogatto.com
# frogatto
# OpenGL and Vulkan Benchmark and Stress Test
#   web: https://www.geeks3d.com/furmark/v2/
# furmark
#
#  [ G ]
# Unofficial Galaxy Buds Manager
#   web: https://github.com/timschneeb/GalaxyBudsClient
# galaxy-buds-client
# Project scheduling and management
#   web: https://www.ganttproject.biz/
# ganttproject-bin
# Simple, yet powerful Minecraft custom launcher with a strong focus on the user e
#   web: https://gdlauncher.com/
# gdlauncher-carbon
# Game Boy/Game Boy Color/Super Game Boy emulator, debugger and embedded MCP serve
#   web: https://github.com/drhelius/Gearboy
# gearboy
# Dynamic mathematics software with graphics, algebra and spreadsheets
#   web: https://www.geogebra.org/
# geogebra
# Change proxy auto-config settings of operation system
#   web: https://github.com/getlantern/pac-cmd
# gephgui-wry
# Software reverse engineering (SRE) suite of tools developed by NSA's Research Di
#   web: https://github.com/NationalSecurityAgency/ghidra
# ghidra-bin
# Sleek and powerful Git GUI
#   web: https://git-cola.github.io/
# git-cola
# GUI for managing Git and GitHub
#   web: https://desktop.github.com
# github-desktop
# Simplifying Git for any OS
#   web: https://www.gitkraken.com/git-client
# gitkraken
# FOSS Git multiplatform client based on Compose and JGit
#   web: https://gitnuro.com/
# gitnuro
# GlamorousToolkit Development Environment
#   web: https://gtoolkit.com
# glamoroustoolkit
# Three-dimensional finite element mesh generator
#   web: https://gmsh.info/
# gmsh
# World class backgammon application
#   web: https://www.gnu.org/software/gnubg/
# gnubg
# Clone of the simple yet addictive game Xjump
#   web: https://jump.gnu.sinusoid.es/index.php?title=Main_Page
# gnujump
# Crossplatform music editor for creating Commodore 64 music. Uses reSID library b
#   web: https://cadaver.github.io/tools.html
# goattracker
# Performance software for cyclists, runners and triathletes. Built from source an
#   web: https://github.com/GoldenCheetah/GoldenCheetah
# golden-cheetah
# Highly configurable and privacy-focused Discord client
#   web: https://github.com/Milkshiift/GoofCord
# goofcord
# Electron-base client for Google Hangouts Chat
#   web: https://github.com/squalou/google-chat-linux
# google-chat-linux
# Desktop client for nostr, an open social media protocol
#   web: https://github.com/mikedilger/gossip
# gossip
# G.Projector transforms an input map image into any of about 200 global and regio
#   web: https://www.giss.nasa.gov/tools/gprojector/
# gprojector
# Application for viewing, editing and converting GPS coordinate data
#   web: https://activityworkshop.net/software/gpsprune/
# gpsprune
# Graphing calculator that can faithfully plot arbitrary mathematical relations
#   web: https://github.com/unageek/graphest
# graphest
# Artillery game in which you must hit your enemies using mathematical functions
#   web: https://www.graphwar.com/
# graphwar
# Cross-platform application to stream and download content from various sources
#   web: https://grayjay.app/desktop/
# grayjay
# Warehouse of amateur radio information
#   web: https://gridtracker.org/
# gridtracker2
# GRaphs for Object-Oriented VErification
#   web: https://groove.cs.utwente.nl/
# groove
# GrooveAuthor is an editor for authoring StepMania charts
#   web: https://github.com/PerryAsleep/GrooveAuthor
# grooveauthor
# Agile dynamic language for the Java Platform
#   web: http://groovy-lang.org/
# groovy
# GUI program developed by vue3
#   web: https://github.com/GUI-for-Cores/GUI.for.SingBox
# gui-for-singbox
# Advanced gyro-based video stabilization tool
#   web: https://gyroflow.xyz
# gyroflow
# Modder-friendly OpenGL and Vulkan source port based on the DOOM engine
#   web: https://github.com/ZDoom/gzdoom
# gzdoom
#
#  [ H ]
# IRC application
#   web: https://github.com/squidowl/halloy
# halloy
# Journey to the Center of Hawkthorne - Community Fan Game
#   web: https://projecthawkthorne.com
# hawkthorne-journey
# High Detail Old School Runescape Client
#   web: https://hdos.dev
# hdos
# Combines two or more raw images into an HDR
#   web: https://github.com/jcelaya/hdrmerge
# hdrmerge
# A lightweight client for managing MariaDB, MySQL, SQL Server, PostgreSQL, SQLite
#   web: https://www.heidisql.com/
# heidisql
# Desktop app for persistent terminals and coding agents
#   web: https://github.com/herdrdev/herdr-app
# herdr-desktop
# Minecraft Launcher which is multi-functional, cross-platform and popular
#   web: https://hmcl.huangyuhui.net
# hmcl
# Freedesktop notification daemon for Wayland, drawn with Rune
#   web: https://hokum.app
# hokum
# A game where you save the bees, Ludum Dare 38 Game Jam winner
#   web: https://github.com/dvdfu/ld38
# honey-home
# Simple RSVP speed-reading utility
#   web: https://git.sr.ht/~ehmry/hottext
# hottext
# Windows Hello™ style facial authentication for Linux
#   web: https://github.com/boltgolt/howdy
# howdy
# Time tracking software
#   web: https://hubstaff.com/
# hubstaff
# Danbooru-like image tagging and searching system for the desktop
#   web: https://hydrusnetwork.github.io/hydrus/
# hydrus
# Roguelike game set in hyperbolic geometry
#   web: https://www.roguetemple.com/z/hyper/
# hyperrogue
# Xprop replacement for Hyprland
#   web: https://github.com/hyprwm/contrib
# hyprprop
#
#  [ I ]
# Japanese input method from Google
#   web: https://github.com/google/mozc
# ibus-mozc
# Visual editor for open FPGA boards
#   web: https://github.com/FPGAwars/icestudio/
# icestudio
# Raise3D's 3D slicer software
#   web: https://www.raise3d.com/ideamaker/
# ideamaker
# Image processing and analysis in Java
#   web: https://imagej.nih.gov/ij/
# imagej
# Keyboard rhythm game built for fun, part of the YAVSRG project
#   web: https://www.yavsrg.net
# interlude
# Intiface Central (Buttplug Frontend) Application for Desktop
#   web: https://intiface.com/
# intiface-central
# Fast-paced 3D first-person shooter, a community effort to continue supporting/de
#   web: https://ioquake3.org/
# ioquake3
# Editor for drawing figures
#   web: http://ipe.otfried.org
# ipe
# Fork of the QuakeSpasm engine for iD software's Quake
#   web: https://github.com/andrei-drexler/ironwail
# ironwail
# Brazilian government application for reporting income tax
#   web: https://www.gov.br/receitafederal/pt-br
# irpf
# Generic proof assistant
#   web: https://isabelle.in.tum.de/
# isabelle
# Best way to play itch.io games
#   web: https://github.com/itchio/itch
# itch
# Graphical roguelike game
#   web: https://attnam.com/
# ivan
#
#  [ J ]
# Open source bibliography reference manager
#   web: https://www.jabref.org
# jabref
# Tool for database subsetting and relational data browsing
#   web: https://github.com/Wisser/Jailer
# jailer
# Free Runtime Environment for Java Applications
#   web: https://www.willuhn.de/products/jameica/
# jameica
# Audio effect processor for PipeWire clients
#   web: https://github.com/Audio4Linux/JDSP4Linux
# jamesdsp
# Java program for drawing Feynman diagrams
#   web: https://jaxodraw.sourceforge.io
# jaxodraw
# Chemical 2D structure editor application/applet based on the Chemistry Developme
#   web: https://jchempaint.github.io
# jchempaint
# Graphical utility to visualize disk usage
#   web: http://www.jgoodies.com/freeware/jdiskreport/
# jdiskreport
# Easy-to-use Jellyfin client for movies and shows
#   web: https://github.com/jellyflix-app/jellyflix
# jellyflix
# Desktop application for fast UML diagramming
#   web: https://www.jetuml.org/
# jetuml
# GUI tool for experimenting with formal languages topics
#   web: https://www.jflap.org/
# jflap
# Java 3D viewer for chemical structures
#   web: https://sourceforge.net/projects/jmol
# jmol
# Open Source GUI frontend for John the Ripper
#   web: https://openwall.info/wiki/john/johnny
# johnny
# Open source note taking and to-do application with synchronisation capabilities
#   web: https://joplinapp.org
# joplin-desktop
# Flash SWF decompiler and editor
#   web: https://github.com/jindrapetrik/jpexs-decompiler
# jpexs
# Java profiler for deep JVM analysis
#   web: https://www.ej-technologies.com/products/jprofiler/overview.html
# jprofiler
# Cross-platform PlayStation 1 audio and video converter
#   web: https://jpsxdec.blogspot.com/
# jpsxdec
# Real-time earthquake map of Japan
#   web: https://jquake.net
# jquake
# Java Ldap Browser
#   web: https://sourceforge.net/projects/jxplorer/
# jxplorer
#
#  [ K ]
# Cross-Platform Pie Menu
#   web: https://github.com/kando-menu/kando
# kando
# Fan-made modernization of the classic visual novel Katawa Shoujo
#   web: https://www.fhs.sh/projects
# katawa-shoujo-re-engineered
# Python app to convert comic/manga files or folders to EPUB, Panel View MOBI or E
#   web: https://kcc.iosphe.re
# kcc
# GUI password manager with strong cryptography
#   web: http://www.keepass.info/
# keepass
# Flutter LLM Chat Client
#   web: https://kelivo.psycheas.top/
# kelivo
# Application for ZSA keyboards
#   web: https://www.zsa.io/flash/
# keymapp
# Keys-per-second meter and counter for rhythm games
#   web: https://github.com/RoanH/KeysPerSecond
# keyspersecond
# Multi-platform launcher for Freespace 2 Open
#   web: https://fsnebula.org/knossos/
# knossosnet
# Easy-to-use AI text-generation software for GGML and GGUF models
#   web: https://github.com/LostRuins/koboldcpp
# koboldcpp
# Utility for viewing and/or exporting KOReader's highlights
#   web: https://github.com/noembryo/KoHighlights
# kohighlights
# Cross-platform backup tool with fast, incremental backups, client-side end-to-en
#   web: https://kopia.io
# kopia-ui
# Fast arcade game based on the fundamental law of body attraction
#   web: https://www.ucw.cz/~hubicka/koules/English/
# koules
# Unofficial, featureful, open source, community-driven, free Microsoft To-Do app
#   web: https://github.com/davidsmorais/kuro
# kuro
#
#  [ L ]
# Print labels with LabelManager PnP from Dymo
#   web: https://github.com/labelle-org/labelle
# labelle
# Modern, lightweight and efficient 2D level editor
#   web: https://ldtk.io/
# ldtk
# Free-to-play MMORPG
#   web: https://www.legendsofequestria.com
# legends-of-equestria
# Recreates Dwarf Fortress' Legends Mode from exported files
#   web: https://github.com/Kromtec/LegendsViewer-Next
# legendsviewer-next
# Powerful folding editor
#   web: https://leo-editor.github.io/leo-editor/
# leo-editor
# Bitcoin wallet leveraging on-chain timelocks for safety and recovery
#   web: https://wizardsardine.com/liana
# liana
# Layout, editing, and control software for your laser cutter
#   web: https://lightburnsoftware.com
# lightburn
# Harbour Masters port of Banjo Kazooie
#   web: https://github.com/HarbourMasters/Lighthouse
# lighthouse-bk64
# Cross-distribution package manager with sandboxed apps and shared runtime
#   web: https://linyaps.org.cn
# linyaps
# Educational tool for designing and simulating digital logic circuits
#   web: http://www.cburch.com/logisim/
# logisim
# Digital logic designer and simulator
#   web: https://github.com/logisim-evolution/logisim-evolution
# logisim-evolution
# Infinite canvas drawing/note-taking app
#   web: https://github.com/mbrlabs/Lorien
# lorien
# Lingvo dictionaries decompiler
#   web: https://rcebits.com/lsd2dsl/
# lsd2dsl
# SPICE simulator, schematic capture and waveform viewer
#   web: https://www.analog.com/en/resources/design-tools-and-calculators/ltspice-simulator.html
# ltspice
# A rufus clone written in py and designed to work with linux
#   web: https://github.com/Hogjects/Lufus
# lufus
# Script to manage and optimize Star Citizen on Linux
#   web: https://github.com/starcitizen-lug/lug-helper
# lug-helper
# Cross platform mod manager for Hollow Knight written in Avalonia
#   web: https://themulhima.github.io/Lumafly/
# lumafly
# All-in-one 3D slicer for resin and FDM printers
#   web: https://lychee.mango3d.io/
# lycheeslicer
# Simple and powerful voice changer for Linux, written in GTK 3
#   web: https://github.com/lyrebird-voice-changer/lyrebird
# lyrebird
#
#  [ M ]
# Cross-platform M8 tracker headless client
#   web: https://github.com/laamaa/m8c
# m8c
# Arcade-style game resembling Asteroids
# maelstrom
# MagicQ Lighting Console Software
#   web: https://chamsyslighting.com/product/magicq-software/
# magicq
# Open source intelligence and forensics application, enabling to easily gather in
#   web: https://www.maltego.com
# maltego
# Multi-purpose emulation framework
#   web: https://www.mamedev.org/
# mame
# Reading manga, novels, and watching animes
#   web: https://github.com/kodjodevf/mangayomi
# mangayomi
# Virtual Tabletop for playing roleplaying games with remote players or face to fa
#   web: https://www.rptools.net/toolbox/maptool/
# maptool
# Community-developed version of the original Marble Marcher - a fractal physics g
#   web: https://michaelmoroz.itch.io/mmce
# marble-marcher-ce
# Crossover between Super Mario Bros. and Portal
#   web: https://github.com/Stabyourself/mari0
# mari0
# Recompilation of MarioKart 64
#   web: https://github.com/sonicdcer/MarioKart64Recomp
# mariokart64recomp
# IDE for programming in MIPS assembly language intended for educational-level use
#   web: https://courses.missouristate.edu/KenVollmar/MARS/
# mars-mips
# 3D CAD viewer and converter based on Qt + OpenCascade
#   web: https://github.com/fougue/mayo
# mayo
# Tool to select chunks from Minecraft worlds for deletion or export
#   web: https://github.com/Querz/mcaselector
# mcaselector
# Tool to change the settings of MSI laptops running Linux
#   web: https://github.com/dmitry-s93/MControlCenter
# mcontrolcenter
# Automated installer for MelonLoader, the universal mod-loader for games built in
#   web: https://melonwiki.xyz
# melonloader-installer
# Native desktop app for Pleroma and Mastodon servers
#   web: https://git.pleroma.social/kaniini/michabo
# michabo
# Sandbox tower defense game
#   web: https://mindustrygame.github.io/
# mindustry
# Addon manager for World of Warcraft and The Elder Scrolls Online
#   web: https://minion.mmoui.com/
# minion
# IDE for MiniZinc, a medium-level constraint modelling language
#   web: https://www.minizinc.org/
# minizinc-ide
# ArduPilot ground station
#   web: https://ardupilot.org/planner/
# mission-planner
# Multi Lingual TERMinal emulator
#   web: https://mlterm.sourceforge.net/
# mlterm
# Private, secure, untraceable currency
#   web: https://getmonero.org/
# monero-gui
# Modern source port of the 1997 Windows 95 classic, Moon Child
#   web: https://github.com/MorsGames/MoonChildFE
# moon-child-fe
# Lightweight local alternative to Logitech Options+ for remapping HID++ mice
#   web: https://github.com/TomBadash/Mouser
# mouser
# All-round MQTT client that provides a structured topic overview
#   web: https://github.com/thomasnordquist/MQTT-Explorer
# mqtt-explorer
# MQTT traffic monitor
#   web: https://github.com/chkr1011/mqttMultimeter
# mqttmultimeter
# Arcade-style fire fighting game
#   web: https://github.com/SimonLarsen/mrrescue
# mrrescue
# Rich interactive log viewer for MSBuild logs
#   web: https://github.com/KirillOsenkov/MSBuildStructuredLog
# msbuild-structured-log-viewer
# MTK reverse engineering and flash tool
#   web: https://github.com/bkerler/mtkclient
# mtkclient
# Privacy-focused browser made in a collaboration between The Tor Project and Mull
#   web: https://mullvad.net/en/browser
# mullvad-browser
# Graphical user interface for Mullvad VPN
#   web: https://mullvad.net/
# mullvad-vpn
# Lightweight PDF, XPS, and E-book viewer and toolkit written in portable C
#   web: https://mupdf.com
# mupdf
# M17 digital voice gateway and module for voice and data modes
#   web: https://github.com/n7tae/mvoice
# mvoice
# Free, open-source interface for interacting with the blockchain
#   web: https://mycrypto.com
# mycrypto
#
#  [ N ]
# Digital signature client for Kazakhstan government portals
#   web: https://ncl.pki.gov.kz/eng/
# ncalayer
# Integrated development environment for Java, C, C++ and PHP
#   web: https://netbeans.apache.org/
# netbeans
# Atomatic 3d tetrahedral mesh generator
#   web: https://ngsolve.org
# netgen
# Rogue-like game
#   web: http://nethack.org/
# nethack
# Classic NetHack presented as an interactive 3D dungeon
#   web: https://github.com/JamesIV4/nethack-3d
# nethack-3d
# Multi-agent programmable modeling environment
#   web: https://ccl.northwestern.edu/netlogo/index.shtml
# netlogo
# Nextcloud Talk Desktop Client
#   web: https://github.com/nextcloud/talk-desktop
# nextcloud-talk-desktop
# Free fast-paced first-person shooter
#   web: http://www.alientrap.org/games/nexuiz
# nexuiz
# Stronghold calculator for Minecraft speedrunning
#   web: https://github.com/Ninjabrain1/Ninjabrain-Bot
# ninjabrain-bot
# Visual configuration interface for the niri Wayland compositor
#   web: https://github.com/srinivasr/nirimod
# nirimod
# 'the tour of nix' from nixcloud.io/tour as offline version
#   web: https://nixcloud.io/tour
# nix-tour
# Python library for interacting with NetworkManager CLI
#   web: https://github.com/s-adi-dev/nmgui
# nmgui
# OCR powered screen-capture tool to capture information instead of images
#   web: https://dynobo.github.io/normcap/
# normcap
# Simulator for Epsilon, a High-performance graphing calculator operating system
#   web: https://numworks.com/
# numworks-epsilon
# Task Manager for Linux for NVIDIA graphics cards
#   web: https://github.com/congard/nvidia-system-monitor-qt
# nvidia-system-monitor-qt
#
#  [ O ]
# Diagnose problems, reset the Check Engine Light, and monitor your car's performa
#   web: https://www.obdautodoctor.com/
# obdautodoctor
# Advanced OpenComputers emulator
#   web: https://ocelot.fomalhaut.me/desktop
# ocelot-desktop
# Client/server port for playing old-school Doom online
#   web: https://odamex.net
# odamex
# Odin 2 Synthesizer Plugin
#   web: https://thewavewarden.com/odin2
# odin2
# Interactive Git learning game
#   web: https://ohmygit.org/
# oh-my-git
# Color picker for Oklch
#   web: https://github.com/eero-lehtinen/oklch-color-picker
# oklch-color-picker
# Allows you to connect to your Omnissa Horizon virtual desktop
#   web: https://www.omnissa.com/products/horizon-8/
# omnissa-horizon-client
# Simple GUI for Linux OneDrive Client, with multi-account support
#   web: https://github.com/bpozdena/OneDriveGUI
# onedrivegui
# Setup and configure OnlyKey
#   web: https://github.com/trustcrypto/OnlyKey-App
# onlykey
# App for Claude Bernard University
#   web: https://onyx-lyon1.github.io/
# onyx
# OPC UA GUI Client
#   web: https://github.com/FreeOpcUa/opcua-client-gui
# opcua-client-gui
# Fast-paced 3D first-person shooter, similar to id Software Inc.'s Quake III Aren
#   web: http://openarena.ws/
# openarena
# Open-source engine for Star Wars Jedi Academy game
#   web: https://github.com/JACoders/OpenJK
# openjk
# Open-source internal ballistics simulator for rocket motor experimenters
#   web: https://github.com/reilleya/openMotor
# openmotor
# Open source, cross-platform, user-mode tablet driver
#   web: https://github.com/OpenTabletDriver/OpenTabletDriver
# opentabletdriver
# Openterface mini-KVM host application for linux
#   web: https://github.com/TechxArtisanStudio/Openterface_QT
# openterface-qt
# Head tracking software for MS Windows, Linux, and Apple OSX
#   web: https://github.com/opentrack/opentrack
# opentrack
# Open source singing synthesis platform and UTAU successor
#   web: http://www.openutau.com/
# openutau
# Recharge the robot
#   web: https://github.com/Stabyourself/orthorobot
# orthorobot
# Globally distributed community messaging and voice/video platform
#   web: https://osmium.chat/
# osmium
# Packet traffic generator and analyzer
#   web: https://ostinato.org/
# ostinato
# Rhythm is just a *click* away (no score submission or multiplayer, see osu-lazer
#   web: https://osu.ppy.sh
# osu-lazer
# Breathtaking 3D space game in the rings of Jupiter
#   web: https://yunicode.itch.io/outfly
# outfly
# Rhythm game engine forked from StepMania
#   web: https://projectoutfox.com
# outfox
# Scientific visualization and analysis software for atomistic and particle simula
#   web: https://ovito.org
# ovito
# Unofficial WhatsApp client with a GPUI desktop interface
#   web: https://github.com/oxidezap/client
# oxidezap
# Simple TUI to view & control docker containers
#   web: https://github.com/mrjackwills/oxker
# oxker
#
#  [ P ]
# Ansi/Ascii text and RIPscrip vector graphic art editor/viewer with multi-user ca
#   web: https://picoe.ca/products/pablodraw
# pablodraw
# USB 2.0 protocol analysis application for use with Cynthion
#   web: https://github.com/greatscottgadgets/packetry
# packetry
# Minecraft launcher that balances ease-of-use with powerful instance management f
#   web: https://github.com/Moulberry/PandoraLauncher
# pandora-launcher-unwrapped
# Experimental concurrent programming language
#   web: https://github.com/par-team/par-lang
# par-lang
# Uploader for Wikimedia Commons
#   web: https://commons.wikimedia.org/wiki/Commons:Pattypan
# pattypan
# One-button multi-player real-time strategy game
#   web: http://gangles.ca/games/pax-britannica/
# pax-britannica
# Multi-platform software designed to extract pages, split, merge, mix and rotate
#   web: https://github.com/torakiki/pdfsam
# pdfsam-basic
# Database modeling tool for PostgreSQL
#   web: https://pgmodeler.io/
# pgmodeler
# Rhythm game with custom charts and multiplayer
#   web: https://github.com/TeamFlos/phira
# phira-unwrapped
# Very small, very simple, yet very secure encryption tool, written in Go
#   web: https://github.com/Picocrypt/Picocrypt
# picocrypt
# Very small, very simple, yet very secure encryption tool
#   web: https://github.com/Picocrypt-NG/Picocrypt-NG
# picocrypt-ng
# Third-party Bilibili client developed in Flutter
#   web: https://github.com/bggRGjQaUbCoE/PiliPlus
# piliplus
# Reverse engineering tool for games (Linux alternative to Cheat Engine)
#   web: https://github.com/korcankaraokcu/PINCE
# pince
# GTK4/libadwaita audio control center for PipeWire
#   web: https://github.com/knightinfected/PipeWireController
# pipewire-control-center
# Easy-to-use sprite editor
#   web: https://github.com/piskelapp/piskel
# piskel
# Pixel™ phone flashing GUI utility with features
#   web: https://github.com/badabing2005/PixelFlasher
# pixelflasher
# Universal editor for all your 2D needs
#   web: https://pixieditor.net/
# pixieditor
# 3D-printer parts placer and plate generator
#   web: https://github.com/Rhoban/Plater
# plater
# Official SDK and development tools for the Playdate handheld console, including
#   web: https://play.date
# playdate-sdk
# Streaming media player for Plex
#   web: https://plex.tv/
# plex-desktop
# Modern cross-platform Emby, Plex & Jellyfin client built with Flutter
#   web: https://github.com/edde746/plezy
# plezy
# Software clone of the HP-42S calculator (enhanced version)
#   web: https://thomasokken.com/plus42/
# plus42
# Cross platform Pokémon RNG tool
#   web: https://github.com/Admiral-Fish/PokeFinder
# pokefinder
# Free-to-play MMORPG
#   web: https://pokemmo.com
# pokemmo
# Scriptable tracker for randomized games
#   web: https://github.com/black-sliver/PopTracker
# poptracker
# Simple tool to calculate the overall performance of an investment portfolio
#   web: https://www.portfolio-performance.info/
# portfolio
# Free and open-source application firewall
#   web: https://safing.io/portmaster/
# portmaster
# HLE Playstation Portable emulator, written in C++ (
#   web: https://www.ppsspp.org/
# ppsspp
# Probabilistic Symbolic Model Checker
#   web: https://www.prismmodelchecker.org
# prism-model-checker
# Free and open-source OWL 2 ontology editor
#   web: https://protege.stanford.edu/
# protege
# OWL2 ontology editor from Stanford, with third-party plugins included
#   web: https://protege.stanford.edu/
# protege-distribution
# Handy utility to make decrypted PS3 disc dumps
#   web: https://github.com/13xforever/ps3-disc-dumper
# ps3-disc-dumper
# Spotify client with native GUI written in Rust, without Electron
#   web: https://github.com/jpochyla/psst
# psst
# Free Telnet/SSH Client
#   web: https://www.chiark.greenend.org.uk/~sgtatham/putty/
# putty
# Python fitting assistant, cross-platform fitting tool for EVE Online
#   web: https://github.com/pyfa-org/Pyfa
# pyfa
# Python-enhanced molecular graphics tool
#   web: https://www.pymol.org/
# pymol
# Python-oriented spreadsheet application
#   web: https://pyspread.gitlab.io/
# pyspread
#
#  [ Q ]
# Fork of Q2PRO designed to be a drop-in replacement of the Kex Quake II re-releas
#   web: https://github.com/Paril/q2repro
# q2repro
# Small IEC104 client
#   web: https://github.com/MicroKoder/QIEC104
# qiec104
# Equalizer interface for pulseaudio's equalizer sinks
#   web: http://www.pulseaudio.org/
# qpaeq
# Tencent QQ Music
#   web: https://y.qq.com/
# qqmusic
# Nifty alarm clock written in QT
#   web: https://github.com/CountMurphy/QTalarm
# qtalarm
# Android real-time display control software
#   web: https://github.com/barry-ran/QtScrcpy
# qtscrcpy
# Download, install and play quake singleplayer maps from the quaddicted.com archi
#   web: https://github.com/hrehfeld/QuakeInjector
# quake-injector
# Improved Quake III Arena engine
#   web: https://github.com/ec-/Quake3e
# quake3e
# Engine for iD software's Quake
#   web: https://quakespasm.sourceforge.net/
# quakespasm
# GUI tool for transfering files between a computer and a Nintendo Switch running
#   web: https://github.com/XorTroll/Goldleaf#quark-and-remote-browsing
# quark-goldleaf
# Elegant virtual machine manager for the desktop
#   web: https://github.com/quickemu-project/quickgui
# quickgui
# ZDoom WAD Launcher
#   web: https://zdl.vectec.net
# qzdl
#
#  [ R ]
# All-in-one bookmark manager
#   web: https://raindrop.io
# raindrop
# Workspace Simplifier - a cross-platform application organizing web services into
#   web: https://rambox.app
# rambox
# Crafting macro solver for Final Fantasy XIV
#   web: https://github.com/KonaeAkira/raphael-rs
# raphael-xiv
# All-in-one offline/local management software for reMarkable e-paper tablets
#   web: http://www.davisr.me/projects/rcu/
# rcu
# Contacts app for Resonite, built with flutter
#   web: https://github.com/Nutcake/Recon
# recon
# Creator-focused screen recorder with auto-zoom, cursor effects, and backgrounds
#   web: https://recordly.dev
# recordly
# Source port of Keen Dreams, the Catacomb 3-D series, Wolfenstein 3D and BioMenac
#   web: https://github.com/ReflectionHLE/ReflectionHLE
# reflectionhle
# Visual Novel Engine
#   web: https://renpy.org/
# renpy
# Cross-platform vector graphics editor, that combines procedural tooling with tra
#   web: https://repath.studio
# repath-studio
# MPE-compatible physical modelling synthesizer based on coupled string waveguides
#   web: https://github.com/gabrielsoule/resonarium
# resonarium
# Live controller viewer for Nintendo consoles as well as many other retro console
#   web: https://retro-spy.com/
# retrospy
# Remote IDE for Dyalog APL
#   web: https://github.com/Dyalog/ride
# ride
# Open source mod manager for the video game RimWorld
#   web: https://github.com/RimSort/RimSort
# rimsort
# Kart racing video game based on Sonic Robo Blast 2 (SRB2), itself based on a mod
#   web: https://kartkrew.org
# ringracers
# Physically modeled synth
#   web: https://github.com/tiagolr/ripplerx
# ripplerx
# Query GUI for mongodb. Formerly called Robomongo
#   web: https://robomongo.org/
# robo3t
# Scrolling tile-based arcade style puzzle game
#   web: https://www.artsoft.org/rocksndiamonds/
# rocksndiamonds
# 3D room planning software
#   web: https://www.roomarranger.com/
# roomarranger
# Room Acoustics Software
#   web: https://www.roomeqwizard.com/
# roomeqwizard
# Open source Old School RuneScape client
#   web: https://runelite.net/
# runelite
# App to search, save and share lyrics like Spotify
#   web: https://github.com/shub39/Rush
# rush-lyrics
# Virtual / remote desktop infrastructure for everyone! Open source TeamViewer / C
#   web: https://rustdesk.com
# rustdesk
# Virtual / remote desktop infrastructure for everyone! Open source TeamViewer / C
#   web: https://rustdesk.com
# rustdesk-flutter
# A cross-platform runtime for Path of Building and Path of Building 2
#   web: https://github.com/meehl/rusty-path-of-building
# rusty-path-of-building
# Simple tool to grab updates for PS3 games, directly from Sony's servers using th
#   web: https://github.com/RainbowCookie32/rusty-psn/
# rusty-psn
# Launcher and package manager for RVGL
#   web: https://re-volt.gitlab.io/rvgl-launcher
# rvgl-launcher
# Clone of the well-known terminal emulator rxvt
#   web: http://software.schmorp.de/pkg/rxvt-unicode.html
# rxvt-unicode-unwrapped
#
#  [ S ]
# Software for Saleae logic analyzers
#   web: https://www.saleae.com/
# saleae-logic
# Software for Saleae logic analyzers
#   web: https://www.saleae.com/
# saleae-logic-2
# Custom sample mashing app
#   web: https://thentrythis.org/projects/samplebrain
# samplebrain
# Mod manager and modloader for Satisfactory
#   web: https://github.com/satisfactorymodding/SatisfactoryModManager
# satisfactorymodmanager
# GUI tool to configure your Satochip/Satodime/Seedkeeper card
#   web: https://github.com/Toporin/Satochip-Utils
# satochip-utils
# Screenshot annotation tool inspired by Swappy and Flameshot
#   web: https://github.com/Satty-org/Satty
# satty
# Free multiplayer & singleplayer first person shooter, the successor of the Cube
#   web: http://sauerbraten.org
# sauerbraten
# Hollow Knight mod installer and manager
#   web: https://github.com/fifty-six/Scarab
# scarab
# Visual, drag'n'drop, layout tool for designing JavaFX application user interface
#   web: https://gluonhq.com/products/scene-builder/
# scenebuilder
# JavaFx application to visualize and modify the scenegraph of running JavaFx appl
#   web: https://github.com/JonathanGiles/scenic-view/
# scenic-view
# Chess database with play and training functionality
#   web: https://scidvspc.sourceforge.net/
# scid-vs-pc
# Open-source port of Prince of Persia
#   web: https://github.com/NagyD/SDLPoP
# sdlpop
# Native Kubernetes desktop client
#   web: https://getseabird.github.io
# seabird
# J-Link Software and Documentation pack
#   web: https://www.segger.com/downloads/jlink/#J-LinkSoftwareAndDocumentationPack
# segger-jlink
# J-Link Debugger and Performance Analyzer
#   web: https://www.segger.com/products/development-tools/ozone-j-link-debugger
# segger-ozone
# Server status & toolbox
#   web: https://serverbox.lpkt.cn
# server-box
# Onion routing based messenger
#   web: https://github.com/session-foundation/libsession-util-nodejs
# session-desktop
# PC port of Ocarina of Time with modern controls, widescreen, high-resolution, an
#   web: https://github.com/HarbourMasters/Shipwright
# shipwright
# Shogi frontend supporting USI engines
#   web: https://sunfish-shogi.github.io/shogihome/
# shogihome
# Multi-platform GUI application to effortlessly visualize MIDI activity
#   web: https://github.com/gbevin/ShowMIDI
# show-midi
# Cross‑platform, non‑custodial wallet and atomic swap marketplace for the Liquid
#   web: https://sideswap.io/
# sideswap
# Fast-paced one button platformer
#   web: https://tangramgames.dk/games/sienna
# sienna
# Activate, edit, delete and add Sieve scripts with a convenient interface
#   web: https://github.com/thsmi/sieve
# sieve-editor-gui
# Silverfort multi-factor authentication client
#   web: https://www.silverfort.com/
# silverfort-client
# Simply Watch Live
#   web: https://github.com/xiaoyaocz/dart_simple_live
# simple-live-app
# The simplest way to keep notes
#   web: https://github.com/Automattic/simplenote-electron
# simplenote
# Privacy-first personal knowledge management system that supports complete offlin
#   web: https://b3log.org/siyuan/
# siyuan
# App for editing Skript files
#   web: https://github.com/SkEditorTeam/SkEditor
# skeditor
# Low level GameBoy, GameBoy Color, Game Boy Advance, and DS emulator
#   web: https://github.com/skylersaleh/SkyEmu
# skyemu
# Unofficial Slack desktop client for arm64 Linux
#   web: https://github.com/andirsun/Slacky
# slacky
# App for facilitating full-body tracking in virtual reality
#   web: https://slimevr.dev
# slimevr
# Multiplayer fork of the Super Mario 64 decompilation
#   web: https://sm64coopdx.com/
# sm64coopdx
# Git GUI client
#   web: https://www.smartgit.dev/
# smartgit
# File Manager, File/Directory Compare
#   web: https://www.syntevo.com/smartsynchronize/
# smartsynchronize
# Remake / Celebration of the original 'Super Mario Bros.' games
#   web: https://github.com/JHDev2006/Super-Mario-Bros.-Remastered-Public
# smb1r
# Socalabs Nintendo Gameboy PAPU Emulation Plugin
#   web: https://socalabs.com/synths/papu/
# socalabs-papu
# Digital waveguide piano physical model as a VST3, LV2 and CLAP plugin
#   web: https://socalabs.com/synths/piano/
# socalabs-piano
# Socalabs NES Ricoh 2A03 Emulation Plugin
#   web: https://socalabs.com/synths/rp2a03/
# socalabs-rp2a03
# Socalabs Commodore 64 SID Emulation Plugin
#   web: https://socalabs.com/synths/commodore-64-sid/
# socalabs-sid
# Socalabs Texas Instruments SN76489 Emulation Plugin
#   web: https://socalabs.com/synths/sn76489/
# socalabs-sn76489
# Socalabs Wacky Vocal Synthesizer Plugin
#   web: https://socalabs.com/synths/voc-vocal-synth/
# socalabs-voc
# Free live coding synth for everyone originally designed to support computing and
#   web: https://sonic-pi.net/
# sonic-pi
# High-quality network audio streaming
#   web: https://sonobus.net/
# sonobus
# Client recreating the functionality of the Sony Headphones app
#   web: https://github.com/Plutoberth/SonyHeadphonesClient
# sony-headphones-client
# Free & OpenSource GUI client for GIT users
#   web: https://github.com/sourcegit-scm/sourcegit
# sourcegit
# Mario Kart 64 PC Port
#   web: https://github.com/HarbourMasters/SpaghettiKart
# spaghettikart
# Another Mihomo GUI
#   web: https://github.com/xishang0128/sparkle
# sparkle
# Modern desktop Bitcoin wallet application supporting most hardware wallets and b
#   web: https://sparrowwallet.com
# sparrow
# Car racing game - TORCS fork with more experimental approach
#   web: https://www.speed-dreams.net/
# speed-dreams
# Desktop application for people who want to record and analyze their sporting act
#   web: https://www.saring.de/sportstracker
# sportstracker
# Get Spotify tracks in true FLAC from Tidal, Qobuz & Amazon Music — no account re
#   web: https://github.com/spotbye/SpotiFLAC/
# spotiflac
# Universal SQL Client
#   web: http://squirrel-sql.sourceforge.net/
# squirrel-sql
# Sonic Robo Blast 2 is a 3D Sonic the Hedgehog fangame based on a modified versio
#   web: https://www.srb2.org/
# srb2
# Classic styled kart racer
#   web: https://mb.srb2.org/threads/srb2kart.25868/
# srb2kart
# Launcher for Space Station 14, a multiplayer game about paranoia and disaster
#   web: https://spacestation14.com
# ss14-launcher
# Decentralized messaging and sharing app built on top of Secure Scuttlebutt (SSB)
#   web: https://www.scuttlebutt.nz/
# ssb-patchwork
# Static recompilation of Starfox 64 for PC (Windows/Linux)
#   web: https://github.com/sonicdcer/Starfox64Recomp
# starfox64recomp
# Open-world single-player space-combat, roleplaying, exploration, and economic ga
#   web: https://fractalsoftworks.com
# starsector
# SF64 PC Port
#   web: https://github.com/HarbourMasters/Starship
# starship-sf64
# Desktop client for the Status Network
# status-im
# Steganographic image analyzer, solver and data extractor for challenges
#   web: https://www.wechall.net/forum/show/thread/527/Stegsolve_1.3/
# stegsolve
# Cross-platform desktop proxy client
#   web: https://github.com/Kindness-Kismet/stelliberty
# stelliberty
# Stereo Tool is a software-based audio processor which offers outstanding audio q
#   web: https://www.thimeo.com/stereo-tool/
# stereotool
# Graphical tool for configuring STM32 microcontrollers and microprocessors
#   web: https://www.st.com/en/development-tools/stm32cubemx.html
# stm32cubemx
# Real-time strategy game made with LÖVE based on the original Stronghold by Firef
#   web: https://gitlab.com/stone-kingdoms/stone-kingdoms
# stone-kingdoms
# Elegant Linux app for the Elgato Stream Deck with support for plugins
#   web: https://streamcontroller.core447.com/
# streamcontroller
# Linux compatible UI for the Elgato Stream Deck
#   web: https://streamdeck-linux-gui.github.io/streamdeck-linux-gui/
# streamdeck-ui
# Break time reminder app
#   web: https://hovancik.net/stretchly
# stretchly
# Create Nassi-Shneiderman diagrams (NSD)
#   web: https://structorizer.fisch.lu
# structorizer
# Write is a word processor for handwriting
#   web: http://www.styluslabs.com/
# styluslabs-write-bin
# Small, fast and powerful modular synthesizer with pattern-based sequencer
#   web: https://www.warmplace.ru/soft/sunvox/
# sunvox
# PrusaSlicer fork with more features and faster development cycle
#   web: https://github.com/supermerill/SuperSlicer
# super-slicer
# Lightweight cross-platform desktop client for Subsonic music servers
#   web: https://github.com/dweymouth/supersonic
# supersonic
# SmoothVideo Project 4 (SVP4) converts any video to 60 fps (and even higher) and
#   web: https://www.svp-team.com/wiki/SVP:Linux
# svp
# Quickly create SH3F files and edit the properties of the 3D models it contain
#   web: https://www.sweethome3d.com/index.jsp
# sweethome3d-furniture-editor
# Easily create SH3T files and edit the properties of the texture images it contai
#   web: https://www.sweethome3d.com/index.jsp
# sweethome3d-textures-editor
# Java GUI for SANE scanner servers (saned)
#   web: https://sourceforge.net/projects/swingsane/
# swingsane
# Simple alternative to both xinit and startx for starting a Xorg server
#   web: https://github.com/earnestly/sx
# sx
# Fun way to learn how to play the piano
#   web: https://synthesiagame.com/
# synthesia
# Narrative meta-puzzle game in the style of The Fool's Errand
#   web: https://mdsteele.games/syzygy
# system-syzygy
#
#  [ T ]
# Cross-platform Tamagotchi P1 explorer
#   web: https://github.com/jcrona/tamatool
# tamatool
# Companion app for Cool Tech Zone Tangara
#   web: https://github.com/haileys/tangara-companion
# tangara-companion
# TeamSpeak voice communication tool (beta version)
#   web: https://teamspeak.com/
# teamspeak6-client
# Modern Tetris clone with many features
#   web: https://github.com/26F-Studio/Techmino/
# techmino
# Cross-platform Qt5/QML-based Matrix client
#   web: https://github.com/davidar/tensor
# tensor
# Cross-platform SSH client with cloud data sync and more
#   web: https://termius.com/
# termius
# Cross-platform terminal game where tetrominos fall and stack
#   web: https://github.com/Strophox/tetro-tui
# tetro-tui
# Free 2D physics sandbox game
#   web: https://powdertoy.co.uk/
# the-powder-toy
# Python IDE for beginners
#   web: https://www.thonny.org/
# thonny
# EPUB reader
#   web: https://www.edrlab.org/software/thorium-reader/
# thorium-reader
# Desktop client for Threema, a privacy-focused end-to-end encrypted mobile messen
#   web: https://threema.ch
# threema-desktop
# Qt based cross-platform GUI proxy configuration manager
#   web: https://github.com/throneproj/Throne
# throne
# Web version of Tidal running in Electron with Hi-Fi support thanks to Widevine
#   web: https://github.com/Mastermindzh/tidal-hifi
# tidal-hifi
# Simple development environment for programming in Python
#   web: https://www.tigerjython.ch
# tigerjython
# Display and navigate information on a timeline
#   web: https://thetimelineproj.sourceforge.net/
# timeline
# Modern, colorful, super lightweight Redis GUI client
#   web: https://github.com/tiny-craft/tiny-rdm
# tiny-rdm
# Media management tool
#   web: https://www.tinymediamanager.org/
# tinymediamanager
# Electronic medical record (ePA) by Techniker Krankenkasse (TK)
#   web: https://snapcraft.io/tk-safe
# tk-safe
# Graphical, hypertext manual page and Texinfo browser for UNIX
#   web: https://tkman.sourceforge.net/index.html
# tkman
# Tears of the Kingdom Mod Manager, a mod merger and manager for TotK
#   web: https://tkmm.org/
# tkmm
# IDE for the TLA+ tools
#   web: http://research.microsoft.com/en-us/um/people/lamport/tla/toolbox.html
# tlaplus-toolbox
# Terminal-based pomodoro timer written in pure C
#   web: https://github.com/gabrielzschmitz/Tomato.C
# tomato-c
# Dungeon crawler similar to Angband, based on the works of Tolkien
#   web: https://github.com/tome2/tome2
# tome2
# Tales of Maj'eyal (rogue-like game)
#   web: https://te4.org/
# tome4
# NAM and impulse-response loader integrated with TONE3000
#   web: https://github.com/tone-3000/tone3000-plugin
# tone3000
# GTK client for TIDAL written in Golang
#   web: https://codeberg.org/dergs/Tonearm
# tonearm
# Eclipse Trace Compass trace event analyzer
#   web: https://www.eclipse.org/tracecompass/
# tracecompass
# Open multi-site list manager for Unix-like systems (ex-wMAL)
#   web: https://github.com/z411/trackma
# trackma
# Fast-paced single-player racing game
#   web: http://trigger-rally.sourceforge.net/
# trigger
# Download and backup assets for your Tabletop Simulator mods
#   web: https://github.com/markomijic/TTS-Mod-Vault
# tts-mod-vault
# Refined Evernote desktop app
#   web: https://klaussinani.github.io/tusk/
# tusk
# Open-source tool for telling interactive, nonlinear stories
#   web: https://twinery.org
# twinejs
# Simple tool to convert, upload, and embed videos to Zipline
#   web: https://git.uku3lig.net/uku/tyrolienne
# tyrolienne
#
#  [ U ]
# Unity asset bundle and serialized file reader and writer
#   web: https://github.com/nesrak1/UABEA
# uabea
# Cross-platform G-Code sender for GRBL, Smoothieware, TinyG and G2core
#   web: https://github.com/winder/Universal-G-Code-Sender
# ugs
# New mod manager for The Legend of Zelda: Breath of the Wild
#   web: https://github.com/NiceneNerd/ukmm
# ukmm
# Fast application launcher for Linux, written in Python, using GTK
#   web: https://ulauncher.io/
# ulauncher
# Advanced Doom map editor based on Doom Builder 2 with Mono support
#   web: https://github.com/UltimateDoomBuilder/UltimateDoomBuilder
# ultimate-doom-builder
# Ultrastar karaoke song creation tool
#   web: https://github.com/UltraStar-Deluxe/UltraStar-Creator
# ultrastar-creator
# Open-source Android/Desktop remake of Civ V
#   web: https://github.com/yairm210/Unciv
# unciv
# Unigine Heaven GPU benchmarking tool
#   web: https://benchmark.unigine.com/heaven
# unigine-heaven
# Unigine Superposition GPU benchmarking tool
#   web: https://benchmark.unigine.com/superposition
# unigine-superposition
# Unigine Valley GPU benchmarking tool
#   web: https://unigine.com/products/benchmarks/valley/
# unigine-valley
# Bidirectional file synchronizer
#   web: https://www.cis.upenn.edu/~bcpierce/unison/
# unison
# Game based on K-Shoot MANIA and Sound Voltex
#   web: https://github.com/Drewol/unnamed-sdvx-clone
# unnamed-sdvx-clone
# Fast paced, first person strategy game
#   web: https://unvanquished.net/
# unvanquished
# Integrated tool environment for modeling, validation and verification of real-ti
#   web: https://uppaal.org/
# uppaal
# Multiplayer tactical FPS on top of Quake 3 engine
#   web: https://www.urbanterror.info
# urbanterror
# Universal Radio Hacker: investigate wireless protocols like a boss
#   web: https://github.com/jopohl/urh
# urh
# Unreal Tournament GOTY (1999) with the OldUnreal patch
# ut1999
# MSLA/DLP file analysis, calibration, repair and conversion tool
#   web: https://github.com/sn4k3/UVtools
# uvtools
#
#  [ V ]
# GUI client support Xray core and sing-box-core and others
#   web: https://github.com/2dust/v2rayN
# v2rayn
# Free, open-source boardgame engine
#   web: https://vassalengine.org/
# vassal
# VATSIM map and data explorer
#   web: https://vatprism.org/
# vatprism
# Open-source virtual modular synthesizer
#   web: https://vcvrack.com/
# vcv-rack
# VDU controls - a control panel for monitor brightness/contrast
#   web: https://github.com/digitaltrails/vdu_controls
# vdu_controls
# Command line and GUI industry supported PDF/A and PDF/UA Validation
#   web: https://github.com/veraPDF/veraPDF-apps
# verapdf
# 3D visualization program for structural models, volumetric data such as electron
#   web: https://jp-minerals.org/vesta/
# vesta-viewer
# In-development indie sandbox game about innovation and exploration
#   web: https://www.vintagestory.at/
# vintagestory
# All-in-one UML CASE tool for software development
#   web: https://www.visual-paradigm.com/
# visual-paradigm-ce
# Visual interface for viewing information about Java applications
#   web: https://visualvm.github.io
# visualvm
# Spectral warping wavetable synth
#   web: https://vital.audio/
# vital
# Vulkan Quake port based on QuakeSpasm
#   web: https://github.com/Novum/vkQuake
# vkquake
# Editor for the VOICEVOX speech synthesis software
#   web: https://github.com/VOICEVOX/voicevox
# voicevox
# Cache VRChat videos locally and fix YouTube videos that fail to load
#   web: https://github.com/EllyVR/VRCVideoCacher
# vrcvideocacher
# VTF file viewer/editor
#   web: https://nemstools.github.io/pages/VTFLib.html
# vtfedit
# Retro-styled platform game
#   web: https://thelettervsixtim.es
# vvvvvv
#
#  [ W ]
# Software for musicians to play together over the internet
#   web: https://github.com/wahjam/wahjam
# wahjam
# Wayland Elements - A compositor agnostic shell with extensive customization
#   web: https://github.com/wayle-rs/wayle/
# wayle
# Simple terminal emulator
#   web: https://github.com/91861/wayst
# wayst
# Multipurpose standalone and web-based DICOM viewer with a highly modular archite
#   web: https://weasis.org
# weasis
# Keep all your WeBeep files synced on your computer
#   web: https://github.com/toto04/webeep-sync
# webeep-sync
# Collection of machine learning algorithms for data mining tasks
#   web: https://www.cs.waikato.ac.nz/ml/weka/
# weka
# Electron wrapper around Whatsapp
#   web: https://github.com/dagmoller/whatsapp-electron
# whatsapp-electron
# Graphical configuration utility for RouterOS-based devices
#   web: https://mikrotik.com
# winbox3
# Quickly and securely sync clipboard, transfer files and directories between devi
#   web: https://github.com/doraemonkeys/WindSend
# windsend
# Quickly and securely sync clipboard, transfer files and directories between devi
#   web: https://github.com/doraemonkeys/WindSend
# windsend-rs
# Modern, secure messenger for everyone
#   web: https://wire.com/
# wire-desktop
# Fascinating electronics logic puzzles, game where you'll learn how to build cloc
#   web: https://gitlab.com/blinry/wireworld
# wireworld
# OpenXR streaming application to a standalone headset
#   web: https://github.com/WiVRn/WiVRn/
# wivrn
# Physics based puzzle game
#   web: https://worldofgoo.com
# worldofgoo
# Interactive map generator for Minecraft
#   web: https://www.worldpainter.net/
# worldpainter
# Cross-platform launcher that simply works
#   web: https://github.com/Wox-launcher/Wox
# wox
# Utility for performing maintenance on Wikipedia
#   web: https://wpcleaner.toolforge.org/
# wpcleaner
#
#  [ X ]
# Factory complex calculator for X3: Terran Conflict and X3: Albion Prelude
#   web: https://github.com/kayahr/xadrian
# xadrian
# Real-time interactive fractal zoomer
#   web: https://xaos-project.github.io/
# xaos
# Protect a computer network from getting infected
#   web: http://www.xbill.org/
# xbill
# Lightweight color picker for X11
#   web: https://github.com/Soft/xcolor
# xcolor
# Filesystem visualization utility
#   web: https://xcruiser.sourceforge.net/
# xcruiser
# Xbox 360 Emulator Research Project
#   web: https://github.com/xenia-canary/xenia-canary
# xenia-canary
# Interactive astronomy program for all UNIX platforms
#   web: https://xephem.github.io/XEphem/Site/xephem.html
# xephem
# Custom launcher for FFXIV
#   web: https://github.com/goatcorp/XIVLauncher.Core
# xivlauncher
# Fast, powerful and free cross-platform batch image converter
#   web: https://www.xnview.com/en/xnconvert
# xnconvert
# Efficient multimedia viewer, browser and converter
#   web: https://www.xnview.com/en/xnviewmp/
# xnviewmp
# Free fast-paced first-person shooter
#   web: https://www.xonotic.org/
# xonotic
# Cross-platform shell connection hub and remote file manager
# xpipe
# Strictly validating, near WYSIWYG, XML editor with DocBook support
#   web: https://www.xmlmind.com/xmleditor/
# xxe-pe
#
#  [ Y ]
# Free, open-source, plastic guitar game
#   web: https://yarg.in
# yarg
# Yet Another UPnP Portmapper
#   web: https://github.com/Holarse-Linuxgaming/yaup
# yaup
# Award winning, fully featured low overhead profiler for Java EE and Java SE plat
#   web: https://www.yourkit.com
# yourkit-java
# Yamagi Quake II client
#   web: https://www.yamagi.org/quake2/
# yquake2
# Desktop App for YouTube Music
#   web: https://ytmdesktop.app/
# ytmdesktop
#
#  [ Z ]
# Multiplayer oriented port, based off Skulltag, for Doom and Doom II by id Softwa
#   web: https://zandronum.com/
# zandronum
# Java application for web penetration testing
#   web: https://www.zaproxy.org/
# zap
# Static recompilation of Majora's Mask (and soon Ocarina of Time) for PC (Windows
#   web: https://github.com/Zelda64Recomp/Zelda64Recomp
# zelda64recomp
# Zepp OS Simulator
#   web: https://developer.zepp.com/os/home
# zepp-simulator
# Collect, organize, cite, and share your research sources
#   web: https://www.zotero.org
# zotero
# Super Nintendo Entertainment System Emulator
#   web: https://www.zsnes.com
# zsnes
# Crossplatform chiptunes player
#   web: https://zxtune.bitbucket.io/
# zxtune

# ============================================================================
#  SETTINGS FOR THE APPS I USE  (26.11)
#  All comments. To use one: copy the line into the matching block, remove "#",
#  and replace ... with a real value. Look up values at search.nixos.org/options
#  (system) or home-manager-options.extranix.com (user).
# ============================================================================

#  ################  USER settings (399)  ################

# ---------------- programs.alacritty ----------------
# Turn on: Alacritty
# programs.alacritty.enable = ...;
# Which package to use
# programs.alacritty.package = ...;
# Configuration written to $XDG_CONFIG_HOME/alacritty/alacritty.toml
# programs.alacritty.settings = ...;
# A theme from the alacritty-theme(https://github.com/alacritty/alacritty-theme) repositor
# programs.alacritty.theme = ...;
# Which package to use
# programs.alacritty.themePackage = ...;

# ---------------- programs.amfora ----------------
# Bookmarks file for amfora
# programs.amfora.bookmarks = ...;
# Turn on: amfora
# programs.amfora.enable = ...;
# Which package to use
# programs.amfora.package = ...;
# Configuration settings for amfora
# programs.amfora.settings = ...;

# ---------------- programs.anki ----------------
# List of Anki add-on packages to install
# programs.anki.addons = ...;
# Overrides for choosing what keyboard shortcut activates each answer button
# programs.anki.answerKeys = ...;
# Turn on: Anki
# programs.anki.enable = ...;
# Hide bottom bar during review
# programs.anki.hideBottomBar = ...;
# When to hide the bottom bar when hideBottomBar is enabled
# programs.anki.hideBottomBarMode = ...;
# Hide top bar during review
# programs.anki.hideTopBar = ...;
# When to hide the top bar when hideTopBar is enabled
# programs.anki.hideTopBarMode = ...;
# Display language
# programs.anki.language = ...;
# Use legacy (pre 2.1.55) import/export handling code
# programs.anki.legacyImportExport = ...;
# Minimalist user interface mode
# programs.anki.minimalistMode = ...;
# Which package to use
# programs.anki.package = ...;
# Anki profiles and their settings
# programs.anki.profiles = ...;
# Disable various animations and transitions of the user interface
# programs.anki.reduceMotion = ...;
# Spacebar (or enter) also answers card
# programs.anki.spacebarRatesCard = ...;
# Widgets style
# programs.anki.style = ...;
# Theme to use
# programs.anki.theme = ...;
# User interface scale
# programs.anki.uiScale = ...;
# Video driver to use
# programs.anki.videoDriver = ...;

# ---------------- programs.atuin ----------------
# Turn on: Atuin daemon
# programs.atuin.daemon.enable = ...;
# Verbosity of Atuin daemon logging
# programs.atuin.daemon.logLevel = ...;
# Turn on: atuin
# programs.atuin.enable = ...;
# Flags to append to the shell hook
# programs.atuin.flags = ...;
# When enabled, force overwriting of the Atuin configuration file ($XDG_CONFIG_HOME/atuin/
# programs.atuin.forceOverwriteSettings = ...;
# Which package to use
# programs.atuin.package = ...;
# Configuration written to $XDG_CONFIG_HOME/atuin/config.toml
# programs.atuin.settings = ...;
# Each theme is written to $XDG_CONFIG_HOME/atuin/themes/theme-name.toml where the name of
# programs.atuin.themes = ...;

# ---------------- programs.bat ----------------
# Bat configuration
# programs.bat.config = ...;
# Turn on: bat, a cat clone with wings
# programs.bat.enable = ...;
# Additional bat packages to install
# programs.bat.extraPackages = ...;
# Which package to use
# programs.bat.package = ...;
# Additional syntaxes to provide
# programs.bat.syntaxes = ...;
# Additional themes to provide
# programs.bat.themes = ...;

# ---------------- programs.bluetuith ----------------
# Turn on: Bluetuith
# programs.bluetuith.enable = ...;
# Which package to use
# programs.bluetuith.package = ...;
# Configuration written to $XDG_CONFIG_HOME/bluetuith/bluetuith.conf
# programs.bluetuith.settings = ...;

# ---------------- programs.bottom ----------------
# Turn on
# programs.bottom.enable = ...;
# Which package to use
# programs.bottom.package = ...;
# Configuration written to $XDG_CONFIG_HOME/bottom/bottom.toml
# programs.bottom.settings = ...;

# ---------------- programs.btop ----------------
# Turn on: btop
# programs.btop.enable = ...;
# Extra lines added to the btop.conf file
# programs.btop.extraConfig = ...;
# Which package to use
# programs.btop.package = ...;
# Options to add to btop.conf file
# programs.btop.settings = ...;
# Themes to be written to $XDG_CONFIG_HOME/btop/themes/''.theme
# programs.btop.themes = ...;

# ---------------- programs.calibre ----------------
# Turn on: calibre
# programs.calibre.enable = ...;
# Which package to use
# programs.calibre.package = ...;
# List of plugins to install for calibre
# programs.calibre.plugins = ...;

# ---------------- programs.cava ----------------
# Turn on: Cava audio visualizer
# programs.cava.enable = ...;
# Which package to use
# programs.cava.package = ...;
# Settings to be written to the Cava configuration file
# programs.cava.settings = ...;

# ---------------- programs.delta ----------------
# Turn on: delta, a syntax highlighter for git diffs
# programs.delta.enable = ...;
# Whether to enable git integration for delta
# programs.delta.enableGitIntegration = ...;
# Whether to enable jujutsu integration for delta
# programs.delta.enableJujutsuIntegration = ...;
# The delta package with configuration wrapper applied
# programs.delta.finalPackage = ...;
# Options to configure delta
# programs.delta.options = ...;
# Which package to use
# programs.delta.package = ...;

# ---------------- programs.direnv ----------------
# Configuration written to $XDG_CONFIG_HOME/direnv/direnv.toml
# programs.direnv.config = ...;
# Turn on: direnv, the environment switcher
# programs.direnv.enable = ...;
# Turn on: Git integration
# programs.direnv.enableGitIntegration = ...;
# Turn on
# programs.direnv.mise.enable = ...;
# Which package to use
# programs.direnv.mise.package = ...;
# Turn on
# programs.direnv.nix-direnv.enable = ...;
# Which package to use
# programs.direnv.nix-direnv.package = ...;
# Which package to use
# programs.direnv.package = ...;
# Turn on: silent mode, that is, disabling direnv logging
# programs.direnv.silent = ...;
# Custom stdlib written to $XDG_CONFIG_HOME/direnv/direnvrc
# programs.direnv.stdlib = ...;

# ---------------- programs.discord ----------------
# Name of the subdirectory where settings.json is linked under
# programs.discord.configName = ...;
# Turn on: Discord, the chat platform
# programs.discord.enable = ...;
# Which package to use
# programs.discord.package = ...;
# Configuration for Discord
# programs.discord.settings = ...;

# ---------------- programs.element-desktop ----------------
# Turn on: element-desktop
# programs.element-desktop.enable = ...;
# Which package to use
# programs.element-desktop.package = ...;
# Extra profiles for Element
# programs.element-desktop.profiles = ...;
# Configuration settings for Element's default profiles
# programs.element-desktop.settings = ...;

# ---------------- programs.eza ----------------
# Use terminal colors in output (--color argument)
# programs.eza.colors = ...;
# Turn on: eza, a modern replacement for ls
# programs.eza.enable = ...;
# Extra command line options passed to eza
# programs.eza.extraOptions = ...;
# List each file's Git status if tracked or ignored (--git argument)
# programs.eza.git = ...;
# Display icons next to file names (--icons argument)
# programs.eza.icons = ...;
# Which package to use
# programs.eza.package = ...;
# Written to $XDG_CONFIG_HOME/eza/theme.yml See
# programs.eza.theme = ...;

# ---------------- programs.fastfetch ----------------
# Turn on: Fastfetch
# programs.fastfetch.enable = ...;
# Which package to use
# programs.fastfetch.package = ...;
# Configuration written to $XDG_CONFIG_HOME/fastfetch/config.jsonc
# programs.fastfetch.settings = ...;

# ---------------- programs.fd ----------------
# Turn on: fd, a simple, fast and user-friendly alternative to find
# programs.fd.enable = ...;
# Extra command line options passed to fd
# programs.fd.extraOptions = ...;
# Search hidden files and directories (--hidden argument)
# programs.fd.hidden = ...;
# List of paths that should be globally ignored
# programs.fd.ignores = ...;
# Which package to use
# programs.fd.package = ...;

# ---------------- programs.feh ----------------
# Override feh's default mouse button mapping
# programs.feh.buttons = ...;
# Turn on: feh - a fast and light image viewer
# programs.feh.enable = ...;
# Override feh's default keybindings
# programs.feh.keybindings = ...;
# Which package to use
# programs.feh.package = ...;
# Define themes for feh
# programs.feh.themes = ...;

# ---------------- programs.foliate ----------------
# Turn on: Foliate
# programs.foliate.enable = ...;
# Which package to use
# programs.foliate.package = ...;
# Added to config.dconf.settings under com/github/johnfactotum/Foliate, the scheme is defi
# programs.foliate.settings = ...;
# Each theme is written to $XDG_CONFIG_HOME/com.github.johnfactotum.Foliate/themes/NAME.js
# programs.foliate.themes = ...;

# ---------------- programs.gcc ----------------
# Settings for GCC_COLORS
# programs.gcc.colors = ...;
# Turn on: gcc
# programs.gcc.enable = ...;
# Which package to use
# programs.gcc.package = ...;

# ---------------- programs.gh ----------------
# Turn on: GitHub CLI tool
# programs.gh.enable = ...;
# gh extensions, see
# programs.gh.extensions = ...;
# Turn on: the gh git credential helper
# programs.gh.gitCredentialHelper.enable = ...;
# GitHub hosts to enable the gh git credential helper for
# programs.gh.gitCredentialHelper.hosts = ...;
# Host-specific configuration written to $XDG_CONFIG_HOME/gh/hosts.yml
# programs.gh.hosts = ...;
# Which package to use
# programs.gh.package = ...;
# Configuration written to $XDG_CONFIG_HOME/gh/config.yml
# programs.gh.settings = ...;

# ---------------- programs.htop ----------------
# Turn on: htop
# programs.htop.enable = ...;
# Which package to use
# programs.htop.package = ...;
# Configuration options to add to $XDG_CONFIG_HOME/htop/htoprc
# programs.htop.settings = ...;

# ---------------- programs.imv ----------------
# Turn on: imv: a command line image viewer intended for use with tiling window managers
# programs.imv.enable = ...;
# Which package to use
# programs.imv.package = ...;
# Configuration options for imv
# programs.imv.settings = ...;

# ---------------- programs.jjui ----------------
# The directory to contain jjui configuration files
# programs.jjui.configDir = ...;
# The content of the (config.programs.jjui.configDir)/config.lua file, set either by speci
# programs.jjui.configLua = ...;
# Turn on: jjui - A terminal user interface for jujutsu
# programs.jjui.enable = ...;
# Which package to use
# programs.jjui.package = ...;
# Lua plugins, one per attribute
# programs.jjui.plugins = ...;
# Options to add to the (config.programs.jjui.configDir)/config.toml file
# programs.jjui.settings = ...;

# ---------------- programs.jq ----------------
# The colors used in colored JSON output, or null to use the defaults
# programs.jq.colors = ...;
# Turn on: the jq command-line JSON processor
# programs.jq.enable = ...;
# Which package to use
# programs.jq.package = ...;

# ---------------- programs.jujutsu ----------------
# Enable ediff as a merge tool
# programs.jujutsu.ediff = ...;
# Turn on: a Git-compatible DVCS that is both simple and powerful
# programs.jujutsu.enable = ...;
# Which package to use
# programs.jujutsu.package = ...;
# Options to add to the config.toml file
# programs.jujutsu.settings = ...;

# ---------------- programs.keepassxc ----------------
# Whether to start KeePassXC automatically on login through the XDG autostart mechanism
# programs.keepassxc.autostart = ...;
# Turn on: keepassxc
# programs.keepassxc.enable = ...;
# Which package to use
# programs.keepassxc.package = ...;
# Configuration written to $XDG_CONFIG_HOME/keepassxc/keepassxc.ini
# programs.keepassxc.settings = ...;

# ---------------- programs.kitty ----------------
# Define action aliases
# programs.kitty.actionAliases = ...;
# Configure Kitty automatic color themes
# programs.kitty.autoThemeFiles = ...;
# Command-line options to use when launched by Mac OS GUI
# programs.kitty.darwinLaunchOptions = ...;
# Additional configuration to add kitty's diff.conf
# programs.kitty.diffConfig.extraConfig = ...;
# Mapping of keybindings to use inside kitty's diff tool
# programs.kitty.diffConfig.keybindings = ...;
# Configuration written to $XDG_CONFIG_HOME/kitty/diff.conf
# programs.kitty.diffConfig.settings = ...;
# Turn on: Kitty terminal emulator
# programs.kitty.enable = ...;
# Turn on: git integration
# programs.kitty.enableGitIntegration = ...;
# Environment variables to set or override
# programs.kitty.environment = ...;
# Additional configuration to add to kitty.conf
# programs.kitty.extraConfig = ...;
# The font to use
# programs.kitty.font = ...;
# Mapping of keybindings to actions
# programs.kitty.keybindings = ...;
# Mapping of mouse bindings to actions
# programs.kitty.mouseBindings = ...;
# Which package to use
# programs.kitty.package = ...;
# Configuration written to $XDG_CONFIG_HOME/kitty/quick-access-terminal.conf
# programs.kitty.quickAccessTerminalConfig = ...;
# Configuration written to $XDG_CONFIG_HOME/kitty/kitty.conf
# programs.kitty.settings = ...;
# Set the mode of the shell integration
# programs.kitty.shellIntegration.mode = ...;
# Apply a Kitty color theme
# programs.kitty.themeFile = ...;

# ---------------- programs.lazygit ----------------
# Turn on: lazygit, a simple terminal UI for git commands
# programs.lazygit.enable = ...;
# Which package to use
# programs.lazygit.package = ...;
# Configuration written to $XDG_CONFIG_HOME/lazygit/config.yml on Linux or on Darwin if (#
# programs.lazygit.settings = ...;
# Name of the shell wrapper to be called
# programs.lazygit.shellWrapperName = ...;

# ---------------- programs.less ----------------
# Configuration for less, written to $XDG_CONFIG_HOME/lesskey
# programs.less.config = ...;
# Turn on: less, opposite of more
# programs.less.enable = ...;
# Options to be set via $LESS
# programs.less.options = ...;
# Which package to use
# programs.less.package = ...;

# ---------------- programs.lf ----------------
# Keys to bind to command line commands which can only be one of the builtin commands
# programs.lf.cmdKeybindings = ...;
# Commands to declare
# programs.lf.commands = ...;
# Turn on: lf
# programs.lf.enable = ...;
# Custom lfrc lines
# programs.lf.extraConfig = ...;
# Keys to bind
# programs.lf.keybindings = ...;
# Which package to use
# programs.lf.package = ...;
# Key to bind to the script at previewer.source and pipe through less
# programs.lf.previewer.keybinding = ...;
# Script or executable to use to preview files
# programs.lf.previewer.source = ...;
# An attribute set of lf settings
# programs.lf.settings = ...;

# ---------------- programs.libreoffice ----------------
# Turn on: LibreOffice, a comprehensive office suite
# programs.libreoffice.enable = ...;
# Which package to use
# programs.libreoffice.package = ...;
# Configuration written to $XDG_CONFIG_HOME/
# programs.libreoffice.settings = ...;

# ---------------- programs.mpv ----------------
# Input configuration written to $XDG_CONFIG_HOME/mpv/input.conf
# programs.mpv.bindings = ...;
# Configuration written to $XDG_CONFIG_HOME/mpv/mpv.conf
# programs.mpv.config = ...;
# Profiles to be applied by default
# programs.mpv.defaultProfiles = ...;
# Turn on: mpv
# programs.mpv.enable = ...;
# Additional lines that are appended to $XDG_CONFIG_HOME/mpv/input.conf
# programs.mpv.extraInput = ...;
# Extra arguments passed to makeWrapper when wrapping mpv, for example to extend the wrapp
# programs.mpv.extraMakeWrapperArgs = ...;
# Resulting mpv package
# programs.mpv.finalPackage = ...;
# List of configuration files to include at the end of mpv.conf
# programs.mpv.includes = ...;
# Which package to use
# programs.mpv.package = ...;
# Sub-configuration options for specific profiles written to $XDG_CONFIG_HOME/mpv/mpv.conf
# programs.mpv.profiles = ...;
# Script options added to $XDG_CONFIG_HOME/mpv/script-opts/
# programs.mpv.scriptOpts = ...;
# List of scripts to use with mpv
# programs.mpv.scripts = ...;

# ---------------- programs.nh ----------------
# How often cleanup is performed
# programs.nh.clean.dates = ...;
# Turn on
# programs.nh.clean.enable = ...;
# Options given to nh clean when the service is run automatically
# programs.nh.clean.extraArgs = ...;
# The string that will be used for the NH_DARWIN_FLAKE environment variable
# programs.nh.darwinFlake = ...;
# Turn on: nh, yet another Nix CLI helper
# programs.nh.enable = ...;
# The path that will be used for the FLAKE environment variable
# programs.nh.flake = ...;
# The string that will be used for the NH_HOME_FLAKE environment variable
# programs.nh.homeFlake = ...;
# The string that will be used for the NH_OS_FLAKE environment variable
# programs.nh.osFlake = ...;
# Which package to use
# programs.nh.package = ...;

# ---------------- programs.noctalia ----------------
# Validate the configuration file at build time
# programs.noctalia.checkConfig = ...;
# Custom color palettes, keyed by name
# programs.noctalia.customPalettes = ...;
# Turn on: noctalia, a lightweight Wayland shell and bar
# programs.noctalia.enable = ...;
# Which package to use
# programs.noctalia.package = ...;
# Default settings for noctalia, can be written as: - A Nix attrset (converted to TOML via
# programs.noctalia.settings = ...;
# Turn on: a systemd user service for noctalia
# programs.noctalia.systemd.enable = ...;

# ---------------- programs.obs-studio ----------------
# Turn on: obs-studio
# programs.obs-studio.enable = ...;
# Resulting customized OBS Studio package
# programs.obs-studio.finalPackage = ...;
# Which package to use
# programs.obs-studio.package = ...;
# Optional OBS plugins
# programs.obs-studio.plugins = ...;

# ---------------- programs.obsidian ----------------
# Whether to enable the Obsidian CLI in obsidian.json
# programs.obsidian.cli.enable = ...;
# Settings to write to app.json
# programs.obsidian.defaultSettings.app = ...;
# Settings to write to appearance.json
# programs.obsidian.defaultSettings.appearance = ...;
# Community plugins to install and activate
# programs.obsidian.defaultSettings.communityPlugins = ...;
# Core plugins to activate
# programs.obsidian.defaultSettings.corePlugins = ...;
# CSS snippets to install
# programs.obsidian.defaultSettings.cssSnippets = ...;
# Extra files to link to the vault directory
# programs.obsidian.defaultSettings.extraFiles = ...;
# Hotkeys to configure
# programs.obsidian.defaultSettings.hotkeys = ...;
# Themes to install
# programs.obsidian.defaultSettings.themes = ...;
# Turn on: obsidian
# programs.obsidian.enable = ...;
# Which package to use
# programs.obsidian.package = ...;
# List of vaults to create
# programs.obsidian.vaults = ...;

# ---------------- programs.pandoc ----------------
# List of .csl files to install
# programs.pandoc.citationStyles = ...;
# Options to set by default
# programs.pandoc.defaults = ...;
# Resulting defaults file
# programs.pandoc.defaultsFile = ...;
# Turn on: pandoc
# programs.pandoc.enable = ...;
# Resulting package
# programs.pandoc.finalPackage = ...;
# Which package to use
# programs.pandoc.package = ...;
# Custom templates
# programs.pandoc.templates = ...;

# ---------------- programs.ranger ----------------
# Aliases written to $XDG_CONFIG_HOME/ranger/rc.conf
# programs.ranger.aliases = ...;
# Turn on: ranger file manager
# programs.ranger.enable = ...;
# Extra configuration lines to add to $XDG_CONFIG_HOME/ranger/rc.conf
# programs.ranger.extraConfig = ...;
# Extra packages added to ranger
# programs.ranger.extraPackages = ...;
# Resulting ranger package
# programs.ranger.finalPackage = ...;
# Mappings written to $XDG_CONFIG_HOME/ranger/rc.conf
# programs.ranger.mappings = ...;
# Which package to use
# programs.ranger.package = ...;
# List of files to be added to $XDG_CONFIG_HOME/ranger/plugins/
# programs.ranger.plugins = ...;
# Settings written to $XDG_CONFIG_HOME/ranger/rifle.conf
# programs.ranger.rifle = ...;
# Settings written to $XDG_CONFIG_HOME/ranger/rc.conf
# programs.ranger.settings = ...;

# ---------------- programs.readline ----------------
# Readline bindings
# programs.readline.bindings = ...;
# Turn on: readline
# programs.readline.enable = ...;
# Configuration lines appended unchanged to the end of the ~/.inputrc file
# programs.readline.extraConfig = ...;
# Whether to include the system-wide configuration
# programs.readline.includeSystemConfig = ...;
# Readline customization variable assignments
# programs.readline.variables = ...;

# ---------------- programs.ripgrep ----------------
# List of arguments to pass to ripgrep
# programs.ripgrep.arguments = ...;
# Turn on: Ripgrep
# programs.ripgrep.enable = ...;
# Which package to use
# programs.ripgrep.package = ...;

# ---------------- programs.ssh ----------------
# Turn on: SSH client configuration
# programs.ssh.enable = ...;
# Whether to enable or not the old default config values
# programs.ssh.enableDefaultConfig = ...;
# Extra configuration
# programs.ssh.extraConfig = ...;
# Extra SSH configuration options that take precedence over any host specific configuratio
# programs.ssh.extraOptionOverrides = ...;
# File globs of ssh config files that should be included via the Include directive
# programs.ssh.includes = ...;
# Deprecated alias for programs.ssh.settings
# programs.ssh.matchBlocks = ...;
# Which package to use
# programs.ssh.package = ...;
# OpenSSH client configuration blocks written to ~/.ssh/config
# programs.ssh.settings = ...;

# ---------------- programs.starship ----------------
# Relative path to the user's home directory where the Starship config should be stored
# programs.starship.configPath = ...;
# Turn on: starship
# programs.starship.enable = ...;
# Only enable starship when the shell is interactive
# programs.starship.enableInteractive = ...;
# The TransientPrompt feature of Starship replaces previous prompts with a custom string
# programs.starship.enableTransience = ...;
# Extra packages available to starship
# programs.starship.extraPackages = ...;
# Which package to use
# programs.starship.package = ...;
# Preset files to be merged with settings in order
# programs.starship.presets = ...;
# Configuration written to $XDG_CONFIG_HOME/starship.toml
# programs.starship.settings = ...;
# Whether to validate the generated configuration files against the corresponding JSON sch
# programs.starship.validateFiles = ...;

# ---------------- programs.swappy ----------------
# Turn on: swappy
# programs.swappy.enable = ...;
# Which package to use
# programs.swappy.package = ...;
# Configuration settings for swappy
# programs.swappy.settings = ...;

# ---------------- programs.thunderbird ----------------
# Turn on: Thunderbird
# programs.thunderbird.enable = ...;
# Resulting Thunderbird package
# programs.thunderbird.finalPackage = ...;
# Thunderbird language packs to install and activate through enterprise policies
# programs.thunderbird.languagePacks = ...;
# Additional packages containing native messaging hosts that should be made available to T
# programs.thunderbird.nativeMessagingHosts = ...;
# Which package to use
# programs.thunderbird.package = ...;
# Thunderbird enterprise policies
# programs.thunderbird.policies = ...;
# profile version, set null for nix-darwin
# programs.thunderbird.profileVersion = ...;
# Attribute set of Thunderbird profiles
# programs.thunderbird.profiles = ...;
# Upstream release version used to fetch language packs from releases.mozilla.org
# programs.thunderbird.release = ...;
# Attribute set of Thunderbird preferences to be added to all profiles
# programs.thunderbird.settings = ...;

# ---------------- programs.tmux ----------------
# Resize the window to the size of the smallest session for which it is the current window
# programs.tmux.aggressiveResize = ...;
# Base index for windows and panes
# programs.tmux.baseIndex = ...;
# Use 24 hour clock
# programs.tmux.clock24 = ...;
# Override the hjkl and HJKL bindings for pane navigation and resizing in VI mode
# programs.tmux.customPaneNavigationAndResize = ...;
# Disable confirmation prompt before killing a pane or window
# programs.tmux.disableConfirmationPrompt = ...;
# Turn on: tmux
# programs.tmux.enable = ...;
# Time in milliseconds for which tmux waits after an escape is input
# programs.tmux.escapeTime = ...;
# Additional configuration to add to tmux.conf
# programs.tmux.extraConfig = ...;
# On supported terminals, request focus events and pass them through to applications runni
# programs.tmux.focusEvents = ...;
# Maximum number of lines held in window history
# programs.tmux.historyLimit = ...;
# VI or Emacs style shortcuts
# programs.tmux.keyMode = ...;
# Turn on: mouse support
# programs.tmux.mouse = ...;
# Automatically spawn a session if trying to attach and none are running
# programs.tmux.newSession = ...;
# Which package to use
# programs.tmux.package = ...;
# List of tmux plugins to be included at the end of your tmux configuration
# programs.tmux.plugins = ...;
# Set the prefix key
# programs.tmux.prefix = ...;
# Number of lines/columns when resizing
# programs.tmux.resizeAmount = ...;
# Reverse the window split shortcuts
# programs.tmux.reverseSplit = ...;
# Store tmux socket under /run, which is more secure than /tmp, but as a downside it doesn
# programs.tmux.secureSocket = ...;
# Run the sensible plugin at the top of the configuration
# programs.tmux.sensibleOnTop = ...;
# Set the default-shell tmux variable
# programs.tmux.shell = ...;
# CTRL following by this key is used as the main shortcut
# programs.tmux.shortcut = ...;
# Set the $TERM variable
# programs.tmux.terminal = ...;
# Turn on: tmuxinator
# programs.tmux.tmuxinator.enable = ...;
# Which package to use
# programs.tmux.tmuxinator.package = ...;
# Tmuxinator projects to write to $HOME/.config/tmuxinator
# programs.tmux.tmuxinator.projects = ...;
# Turn on: tmuxp
# programs.tmux.tmuxp.enable = ...;

# ---------------- programs.vscode ----------------
# Turn on: Haskell integration for Visual Studio Code
# programs.vscode.haskell.enable = ...;
# Whether to enable Haskell IDE engine integration
# programs.vscode.haskell.hie.enable = ...;
# The path to the Haskell IDE Engine executable
# programs.vscode.haskell.hie.executablePath = ...;

# ---------------- programs.wiremix ----------------
# Turn on: wiremix
# programs.wiremix.enable = ...;
# Which package to use
# programs.wiremix.package = ...;
# Configuration written to $XDG_CONFIG_HOME/wiremix/wiremix.toml See for more information
# programs.wiremix.settings = ...;

# ---------------- programs.yazi ----------------
# Turn on: yazi
# programs.yazi.enable = ...;
# Extra packages to make available to yazi
# programs.yazi.extraPackages = ...;
# The yazi package with extraPackages applied
# programs.yazi.finalPackage = ...;
# Pre-made themes
# programs.yazi.flavors = ...;
# The init.lua for Yazi itself
# programs.yazi.initLua = ...;
# Configuration written to $XDG_CONFIG_HOME/yazi/keymap.toml
# programs.yazi.keymap = ...;
# Which package to use
# programs.yazi.package = ...;
# Lua plugins
# programs.yazi.plugins = ...;
# Configuration written to $XDG_CONFIG_HOME/yazi/yazi.toml
# programs.yazi.settings = ...;
# Name of the shell wrapper to be called
# programs.yazi.shellWrapperName = ...;
# Configuration written to $XDG_CONFIG_HOME/yazi/theme.toml
# programs.yazi.theme = ...;
# Configuration written to $XDG_CONFIG_HOME/yazi/vfs.toml
# programs.yazi.vfs = ...;

# ---------------- programs.yt-dlp ----------------
# Turn on: yt-dlp
# programs.yt-dlp.enable = ...;
# Extra configuration to add to $XDG_CONFIG_HOME/yt-dlp/config
# programs.yt-dlp.extraConfig = ...;
# Which package to use
# programs.yt-dlp.package = ...;
# Configuration written to $XDG_CONFIG_HOME/yt-dlp/config
# programs.yt-dlp.settings = ...;

# ---------------- programs.zathura ----------------
# Turn on
# programs.zathura.enable = ...;
# Additional commands for zathura that will be added to the zathurarc file
# programs.zathura.extraConfig = ...;
# Add :map mappings to zathura and make them permanent
# programs.zathura.mappings = ...;
# Add :set command options to zathura and make them permanent
# programs.zathura.options = ...;
# Which package to use
# programs.zathura.package = ...;

# ---------------- programs.zed-editor ----------------
# Whether to set zeditor -w as the default editor using the EDITOR and VISUAL environment
# programs.zed-editor.defaultEditor = ...;
# Turn on: Zed, the high performance, multiplayer code editor from the creators of Atom and Tree-si
# programs.zed-editor.enable = ...;
# Whether to integrate the MCP server config from programs.mcp.servers into programs.zed-e
# programs.zed-editor.enableMcpIntegration = ...;
# A list of the extensions Zed should install on startup
# programs.zed-editor.extensions = ...;
# Extra packages available to Zed
# programs.zed-editor.extraPackages = ...;
# Whether to symlink the Zed's remote server binary to the expected location
# programs.zed-editor.installRemoteServer = ...;
# Whether user debug configurations (debug.json) can be updated by zed
# programs.zed-editor.mutableUserDebug = ...;
# Whether user keymaps (keymap.json) can be updated by zed
# programs.zed-editor.mutableUserKeymaps = ...;
# Whether user settings (settings.json) can be updated by zed
# programs.zed-editor.mutableUserSettings = ...;
# Whether user tasks (tasks.json) can be updated by zed
# programs.zed-editor.mutableUserTasks = ...;
# Which package to use
# programs.zed-editor.package = ...;
# Each theme is written to $XDG_CONFIG_HOME/zed/themes/theme-name.json where the name of e
# programs.zed-editor.themes = ...;
# Configuration written to Zed's debug.json
# programs.zed-editor.userDebug = ...;
# Configuration written to Zed's keymap.json
# programs.zed-editor.userKeymaps = ...;
# Configuration written to Zed's settings.json
# programs.zed-editor.userSettings = ...;
# Configuration written to Zed's tasks.json
# programs.zed-editor.userTasks = ...;

# ---------------- programs.zoxide ----------------
# Turn on: zoxide
# programs.zoxide.enable = ...;
# List of options to pass to zoxide init
# programs.zoxide.options = ...;
# Which package to use
# programs.zoxide.package = ...;

# ---------------- programs.zsh ----------------
# Turn on: antidote - a zsh plugin manager
# programs.zsh.antidote.enable = ...;
# Which package to use
# programs.zsh.antidote.package = ...;
# List of antidote plugins
# programs.zsh.antidote.plugins = ...;
# Turn on: friendly names
# programs.zsh.antidote.useFriendlyNames = ...;
# Options to configure oh-my-zsh
# programs.zsh.oh-my-zsh = ...;
# Options to configure prezto
# programs.zsh.prezto = ...;
# Turn on: zplug - a zsh plugin manager
# programs.zsh.zplug.enable = ...;
# Which package to use
# programs.zsh.zplug.package = ...;
# List of zplug plugins
# programs.zsh.zplug.plugins = ...;
# Path to zplug home directory
# programs.zsh.zplug.zplugHome = ...;
# Enable zprof in your zshrc
# programs.zsh.zprof.enable = ...;
# An attribute set that maps aliases (the top level attribute names in this option) to abb
# programs.zsh.zsh-abbr.abbreviations = ...;
# Turn on: zsh-abbr - zsh manager for auto-expanding abbreviations
# programs.zsh.zsh-abbr.enable = ...;
# Similar to (#opt-programs.zsh.zsh-abbr.abbreviations), but are expanded anywhere on a li
# programs.zsh.zsh-abbr.globalAbbreviations = ...;
# Which package to use
# programs.zsh.zsh-abbr.package = ...;

# ---------------- services.kdeconnect ----------------
# Turn on: KDE connect
# services.kdeconnect.enable = ...;
# Whether to enable kdeconnect-indicator service
# services.kdeconnect.indicator = ...;
# Which package to use
# services.kdeconnect.package = ...;

# ---------------- services.pipewire ----------------
# Set of configuration files for the PipeWire client library
# services.pipewire.clientConfigs = ...;
# List of packages that provide PipeWire configurations, in the form of share/pipewire/*/*
# services.pipewire.configPackages = ...;
# Set of configuration files for the PipeWire server
# services.pipewire.configs = ...;
# Turn on: PipeWire configurations
# services.pipewire.enable = ...;
# List of packages that provide LADSPA plugins, in the form of lib/ladspa/* files
# services.pipewire.extraLadspaPackages = ...;
# List of packages that provide LV2 plugins, in the form of lib/lv2/* files
# services.pipewire.extraLv2Packages = ...;
# Set of configuration files for the PipeWire JACK server and client library
# services.pipewire.jackConfigs = ...;
# Set of configuration files for the PipeWire PulseAudio server
# services.pipewire.pulseConfigs = ...;
# List of packages that provide WirePlumber configurations, in the form of share/wireplumb
# services.pipewire.wireplumber.configPackages = ...;
# Set of configuration files for the WirePlumber daemon
# services.pipewire.wireplumber.configs = ...;
# Turn on: WirePlumber configurations
# services.pipewire.wireplumber.enable = ...;
# List of packages that provide WirePlumber scripts, in the form of share/wireplumber/scri
# services.pipewire.wireplumber.scriptPackages = ...;
# Set of lua scripts to be used by WirePlumber configuration files
# services.pipewire.wireplumber.scripts = ...;

# ---------------- services.syncthing ----------------
# Overwrites the all_proxy environment variable for the Syncthing process to the given val
# services.syncthing.allProxy = ...;
# Path to the cert.pem file, which will be copied into Syncthing's config directory
# services.syncthing.cert = ...;
# Turn on
# services.syncthing.enable = ...;
# Extra command-line arguments to pass to syncthing
# services.syncthing.extraOptions = ...;
# The address to serve the web interface at
# services.syncthing.guiAddress = ...;
# Credentials to use for access to the Syncthing GUI
# services.syncthing.guiCredentials = ...;
# Path to the key.pem file, which will be copied into Syncthing's config directory
# services.syncthing.key = ...;
# Whether to delete the devices which are not configured via the devices(#opt-services.syn
# services.syncthing.overrideDevices = ...;
# Whether to delete the folders which are not configured via the folders(#opt-services.syn
# services.syncthing.overrideFolders = ...;
# Which package to use
# services.syncthing.package = ...;
# Extra configuration options for Syncthing
# services.syncthing.settings = ...;
# Syncthing tray command to use
# services.syncthing.tray.command = ...;
# Whether to enable a syncthing tray service
# services.syncthing.tray.enable = ...;
# Which package to use
# services.syncthing.tray.package = ...;

# ---------------- services.udiskie ----------------
# Whether to automatically mount new devices
# services.udiskie.automount = ...;
# Turn on:
# services.udiskie.enable = ...;
# Whether to show pop-up notifications
# services.udiskie.notify = ...;
# Which package to use
# services.udiskie.package = ...;
# Configuration written to $XDG_CONFIG_HOME/udiskie/config.yml
# services.udiskie.settings = ...;
# Whether to display tray icon
# services.udiskie.tray = ...;

#  ################  SYSTEM settings (500)  ################

# ---------------- programs.appimage ----------------
# Turn on: binfmt registration to run appimages via appimage-run seamlessly
# programs.appimage.binfmt = ...;
# Turn on: appimage-run wrapper script for executing appimages on NixOS
# programs.appimage.enable = ...;
# Which package to use
# programs.appimage.package = ...;

# ---------------- programs.atuin ----------------
# Turn on: the Atuin daemon
# programs.atuin.daemon.enable = ...;
# Log level for the Atuin daemon
# programs.atuin.daemon.logLevel = ...;
# Turn on: atuin
# programs.atuin.enable = ...;
# Turn on: Bash integration
# programs.atuin.enableBashIntegration = ...;
# Turn on: Fish integration
# programs.atuin.enableFishIntegration = ...;
# Turn on: Zsh integration
# programs.atuin.enableZshIntegration = ...;
# Flags to append to the shell hook
# programs.atuin.flags = ...;
# Which package to use
# programs.atuin.package = ...;
# Configuration written to /etc/atuin/config.toml
# programs.atuin.settings = ...;
# Each theme is written to /etc/atuin/themes/theme-name.toml where the name of each attrib
# programs.atuin.themes = ...;

# ---------------- programs.bat ----------------
# Turn on: bat, a cat(1) clone with wings
# programs.bat.enable = ...;
# Extra bat scripts to be added to the system configuration
# programs.bat.extraPackages = ...;
# Which package to use
# programs.bat.package = ...;
# Parameters to be written to the system-wide bat configuration file
# programs.bat.settings = ...;

# ---------------- programs.chromium ----------------
# Enable the default search provider
# programs.chromium.defaultSearchProviderEnabled = ...;
# Chromium default search provider url
# programs.chromium.defaultSearchProviderSearchURL = ...;
# Chromium default search provider url for suggestions
# programs.chromium.defaultSearchProviderSuggestURL = ...;
# Turn on: policies for chromium based browsers like Chromium, Google Chrome or Brave
# programs.chromium.enable = ...;
# Turn on: Native Messaging Host for Plasma Browser Integration
# programs.chromium.enablePlasmaBrowserIntegration = ...;
# List of chromium extensions to install
# programs.chromium.extensions = ...;
# Extra chromium policy options
# programs.chromium.extraOpts = ...;
# Extra chromium policy options in recommended
# programs.chromium.extraOptsRecommended = ...;
# Chromium default homepage
# programs.chromium.homepageLocation = ...;
# Initial preferences are used to configure the browser for the first run
# programs.chromium.initialPrefs = ...;
# Which package to use
# programs.chromium.plasmaBrowserIntegrationPackage = ...;

# ---------------- programs.direnv ----------------
# Whether to automatically use angrr before loading .envrc
# programs.direnv.angrr.autoUse = ...;
# Turn on: angrr direnv integration
# programs.direnv.angrr.enable = ...;
# Extra lines to append to the sourced direnvrc
# programs.direnv.direnvrcExtra = ...;
# Turn on
# programs.direnv.enable = ...;
# The nix-direnv package to use
# programs.direnv.nix-direnv.package = ...;
# Which package to use
# programs.direnv.package = ...;
# Direnv configuration
# programs.direnv.settings = ...;
# Turn on
# programs.direnv.silent = ...;

# ---------------- programs.droidcam ----------------
# Turn on: DroidCam client
# programs.droidcam.enable = ...;

# ---------------- programs.evince ----------------
# Turn on: Evince, the GNOME document viewer
# programs.evince.enable = ...;
# Which package to use
# programs.evince.package = ...;

# ---------------- programs.firefox ----------------
# AutoConfig files can be used to set and lock preferences that are not covered by the pol
# programs.firefox.autoConfig = ...;
# AutoConfig files can be used to set and lock preferences that are not covered by the pol
# programs.firefox.autoConfigFiles = ...;
# Turn on: the Firefox web browser
# programs.firefox.enable = ...;
# Resulting customized Firefox package
# programs.firefox.finalPackage = ...;
# The language packs to install
# programs.firefox.languagePacks = ...;
# Additional packages containing native messaging hosts that should be made available to F
# programs.firefox.nativeMessagingHosts.packages = ...;
# Firefox package to use
# programs.firefox.package = ...;
# Group policies to install
# programs.firefox.policies = ...;
# Preferences to set from about:config
# programs.firefox.preferences = ...;
# The status of firefox.preferences
# programs.firefox.preferencesStatus = ...;
# Arguments to pass to Firefox wrapper
# programs.firefox.wrapperConfig = ...;

# ---------------- programs.fzf ----------------
# Turn on: fuzzy completion with fzf
# programs.fzf.fuzzyCompletion = ...;
# Turn on: fzf keybindings
# programs.fzf.keybindings = ...;

# ---------------- programs.git ----------------
# Assign git attributes to files (one pattern per line): PATTERN1 ATTR1 ATTR2
# programs.git.attributes = ...;
# Configuration to write to /etc/gitconfig
# programs.git.config = ...;
# Turn on: git, a distributed version control system
# programs.git.enable = ...;
# Turn on: git-lfs (Large File Storage)
# programs.git.lfs.enable = ...;
# Turn on: Enable pure SSH transfer in server side by adding git-lfs-transfer to environment.system
# programs.git.lfs.enablePureSSHTransfer = ...;
# Which package to use
# programs.git.lfs.package = ...;
# Which package to use
# programs.git.package = ...;
# Turn on: automatically sourcing git-prompt.sh
# programs.git.prompt.enable = ...;

# ---------------- programs.gnome-disks ----------------
# Whether to enable GNOME Disks daemon, a program designed to be a UDisks2 graphical front
# programs.gnome-disks.enable = ...;

# ---------------- programs.google-chrome ----------------
# Extra command line arguments passed to Google Chrome
# programs.google-chrome.commandLineArgs = ...;
# Turn on: Google Chrome browser
# programs.google-chrome.enable = ...;
# List of Chrome extension IDs to force install
# programs.google-chrome.extensions = ...;
# Which package to use
# programs.google-chrome.package = ...;
# Chrome enterprise policies written to managed policies JSON
# programs.google-chrome.policies = ...;

# ---------------- programs.gpu-screen-recorder ----------------
# Turn on: gpu-screen-recorder and setcap wrappers for promptless recording
# programs.gpu-screen-recorder.enable = ...;
# Turn on: the GPU Screen Recorder GTK frontend
# programs.gpu-screen-recorder.gtk.enable = ...;
# Which package to use
# programs.gpu-screen-recorder.gtk.package = ...;
# Which package to use
# programs.gpu-screen-recorder.package = ...;
# Turn on: the GPU Screen Recorder overlay UI
# programs.gpu-screen-recorder.ui.enable = ...;
# Which package to use
# programs.gpu-screen-recorder.ui.notifPackage = ...;
# Which package to use
# programs.gpu-screen-recorder.ui.package = ...;

# ---------------- programs.htop ----------------
# Turn on: htop process monitor
# programs.htop.enable = ...;
# Which package to use
# programs.htop.package = ...;
# Extra global default configuration for htop which is read on first startup only
# programs.htop.settings = ...;

# ---------------- programs.iotop ----------------
# Turn on: iotop + setcap wrapper
# programs.iotop.enable = ...;
# Turn on
# programs.iotop.enableDelayacct = ...;
# Which package to use
# programs.iotop.package = ...;

# ---------------- programs.kdeconnect ----------------
# Turn on
# programs.kdeconnect.enable = ...;
# Whether to open the required TCP and UDP ports (1714-1764) needed by KDE Connect
# programs.kdeconnect.openFirewall = ...;
# Which package to use
# programs.kdeconnect.package = ...;

# ---------------- programs.lazygit ----------------
# Turn on: lazygit, a simple terminal UI for git commands
# programs.lazygit.enable = ...;
# Which package to use
# programs.lazygit.package = ...;
# Lazygit configuration
# programs.lazygit.settings = ...;

# ---------------- programs.less ----------------
# Clear all default commands
# programs.less.clearDefaultCommands = ...;
# Defines new command keys
# programs.less.commands = ...;
# Path to lesskey configuration file
# programs.less.configFile = ...;
# Turn on: less as the default pager
# programs.less.defaultPager = ...;
# Turn on: less, a file pager
# programs.less.enable = ...;
# Defines environment variables
# programs.less.envVariables = ...;
# When less closes a file opened in such a way, it will call another program, called the i
# programs.less.lessclose = ...;
# Before less opens a file, it first gives your input preprocessor a chance to modify the
# programs.less.lessopen = ...;
# Defines new line-editing keys
# programs.less.lineEditingKeys = ...;
# Which package to use
# programs.less.package = ...;

# ---------------- programs.localsend ----------------
# Turn on: localsend, an open source cross-platform alternative to AirDrop
# programs.localsend.enable = ...;
# Turn on: opening the firewall port for receiving files
# programs.localsend.openFirewall = ...;
# Which package to use
# programs.localsend.package = ...;

# ---------------- programs.mtr ----------------
# Whether to add mtr to the global environment and configure a setcap wrapper for it
# programs.mtr.enable = ...;
# Which package to use
# programs.mtr.package = ...;

# ---------------- programs.nano ----------------
# Turn on: nano as the default editor
# programs.nano.defaultEditor = ...;
# Turn on: nano, a small user-friendly console text editor
# programs.nano.enable = ...;
# The system-wide nano configuration
# programs.nano.nanorc = ...;
# Which package to use
# programs.nano.package = ...;
# Whether to enable syntax highlight for various languages
# programs.nano.syntaxHighlight = ...;

# ---------------- programs.nh ----------------
# How often cleanup is performed
# programs.nh.clean.dates = ...;
# Turn on: periodic garbage collection with nh clean all
# programs.nh.clean.enable = ...;
# Options given to nh clean when the service is run automatically
# programs.nh.clean.extraArgs = ...;
# Turn on: nh, yet another Nix CLI helper
# programs.nh.enable = ...;
# The string that will be used for the NH_FLAKE environment variable
# programs.nh.flake = ...;
# Which package to use
# programs.nh.package = ...;

# ---------------- programs.niri ----------------
# Turn on: Niri, a scrollable-tiling Wayland compositor
# programs.niri.enable = ...;
# Which package to use
# programs.niri.package = ...;
# Turn on: Nautilus as file-chooser for xdg-desktop-portal-gnome
# programs.niri.useNautilus = ...;

# ---------------- programs.nix-ld ----------------
# Turn on: nix-ld, Documentation:
# programs.nix-ld.enable = ...;
# Libraries that automatically become available to all programs
# programs.nix-ld.libraries = ...;
# Which package to use
# programs.nix-ld.package = ...;

# ---------------- programs.noctalia ----------------
# Turn on: noctalia, a sleek and customizable desktop shell for Wayland
# programs.noctalia.enable = ...;
# Which package to use
# programs.noctalia.package = ...;
# Turn on: the services used by noctalia's integrations, namely NetworkManager, bluetooth, UPower a
# programs.noctalia.recommendedServices.enable = ...;
# Turn on: a systemd user service for noctalia
# programs.noctalia.systemd.enable = ...;
# The systemd user target that will automatically start the noctalia service
# programs.noctalia.systemd.target = ...;

# ---------------- programs.obs-studio ----------------
# Turn on: Free and open source software for video recording and live streaming
# programs.obs-studio.enable = ...;
# Installs and sets up the v4l2loopback kernel module, necessary for OBS to start a virtua
# programs.obs-studio.enableVirtualCamera = ...;
# Resulting customized OBS Studio package
# programs.obs-studio.finalPackage = ...;
# Which package to use
# programs.obs-studio.package = ...;
# Optional OBS plugins
# programs.obs-studio.plugins = ...;

# ---------------- programs.partition-manager ----------------
# Turn on: KDE Partition Manager
# programs.partition-manager.enable = ...;
# Which package to use
# programs.partition-manager.package = ...;

# ---------------- programs.seahorse ----------------
# Turn on: Seahorse, a GNOME application for managing encryption keys and passwords in the GNOME Ke
# programs.seahorse.enable = ...;

# ---------------- programs.ssh ----------------
# A pattern-list of acceptable paths for PKCS#11 shared libraries that may be used with th
# programs.ssh.agentPKCS11Whitelist = ...;
# How long to keep the private keys in memory
# programs.ssh.agentTimeout = ...;
# Program used by SSH to ask for passwords
# programs.ssh.askPassword = ...;
# Specifies the ciphers allowed and their order of preference
# programs.ssh.ciphers = ...;
# Whether to configure SSH_ASKPASS in the environment
# programs.ssh.enableAskPassword = ...;
# Extra configuration text prepended to ssh_config
# programs.ssh.extraConfig = ...;
# Whether to request X11 forwarding on outgoing connections by default
# programs.ssh.forwardX11 = ...;
# Specifies the host key algorithms that the client wants to use in order of preference
# programs.ssh.hostKeyAlgorithms = ...;
# Per-host (or host-pattern) client configuration, added as Host blocks to ssh_config
# programs.ssh.hosts = ...;
# Specifies the available KEX (Key Exchange) algorithms
# programs.ssh.kexAlgorithms = ...;
# The set of system-wide known SSH hosts
# programs.ssh.knownHosts = ...;
# Files containing SSH host keys to set as global known hosts
# programs.ssh.knownHostsFiles = ...;
# Specifies the MAC (message authentication code) algorithms in order of preference
# programs.ssh.macs = ...;
# Which package to use
# programs.ssh.package = ...;
# Specifies the key lib.types that will be used for public key authentication
# programs.ssh.pubkeyAcceptedKeyTypes = ...;
# Whether to set the path to xauth for X11-forwarded connections
# programs.ssh.setXAuthLocation = ...;
# Whether to start the OpenSSH agent when you log in
# programs.ssh.startAgent = ...;
# Whether to enable systemd's ssh proxy plugin
# programs.ssh.systemd-ssh-proxy.enable = ...;

# ---------------- programs.starship ----------------
# Turn on: the Starship shell prompt
# programs.starship.enable = ...;
# Turn on: Bash integration
# programs.starship.enableBashIntegration = ...;
# Turn on: Fish integration
# programs.starship.enableFishIntegration = ...;
# Turn on: Nushell integration
# programs.starship.enableNushellIntegration = ...;
# Turn on: Xonsh integration
# programs.starship.enableXonshIntegration = ...;
# Turn on: zsh integration
# programs.starship.enableZshIntegration = ...;
# Turn on
# programs.starship.interactiveOnly = ...;
# Which package to use
# programs.starship.package = ...;
# Presets files to be merged with settings in order
# programs.starship.presets = ...;
# Configuration included in starship.toml
# programs.starship.settings = ...;

# ---------------- programs.thunderbird ----------------
# Turn on: Thunderbird mail client
# programs.thunderbird.enable = ...;
# The language packs to install
# programs.thunderbird.languagePacks = ...;
# Which package to use
# programs.thunderbird.package = ...;
# Group policies to install
# programs.thunderbird.policies = ...;
# Preferences to set from about:config
# programs.thunderbird.preferences = ...;
# The status of thunderbird.preferences
# programs.thunderbird.preferencesStatus = ...;

# ---------------- programs.tmux ----------------
# Resize the window to the size of the smallest session for which it is the current window
# programs.tmux.aggressiveResize = ...;
# Base index for windows and panes
# programs.tmux.baseIndex = ...;
# Use 24 hour clock
# programs.tmux.clock24 = ...;
# Override the hjkl and HJKL bindings for pane navigation and resizing in VI mode
# programs.tmux.customPaneNavigationAndResize = ...;
# Whenever to configure tmux system-wide
# programs.tmux.enable = ...;
# Time in milliseconds for which tmux waits after an escape is input
# programs.tmux.escapeTime = ...;
# Additional contents of /etc/tmux.conf, to be run after sourcing plugins
# programs.tmux.extraConfig = ...;
# Additional contents of /etc/tmux.conf, to be run before sourcing plugins
# programs.tmux.extraConfigBeforePlugins = ...;
# Maximum number of lines held in window history
# programs.tmux.historyLimit = ...;
# VI or Emacs style shortcuts
# programs.tmux.keyMode = ...;
# Automatically spawn a session if trying to attach and none are running
# programs.tmux.newSession = ...;
# Which package to use
# programs.tmux.package = ...;
# List of plugins to install
# programs.tmux.plugins = ...;
# Number of lines/columns when resizing
# programs.tmux.resizeAmount = ...;
# Reverse the window split shortcuts
# programs.tmux.reverseSplit = ...;
# Store tmux socket under /run, which is more secure than /tmp, but as a downside it doesn
# programs.tmux.secureSocket = ...;
# Ctrl following by this key is used as the main shortcut
# programs.tmux.shortcut = ...;
# Set the $TERM variable
# programs.tmux.terminal = ...;
# Whether to enable libutempter for tmux
# programs.tmux.withUtempter = ...;

# ---------------- programs.virt-manager ----------------
# Turn on: virt-manager, an UI for managing virtual machines in libvirt
# programs.virt-manager.enable = ...;
# Which package to use
# programs.virt-manager.package = ...;

# ---------------- programs.vlc ----------------
# Turn on:
# programs.vlc.chromecast.openFirewall = ...;
# Turn on: VideoLAN's VLC media player
# programs.vlc.enable = ...;
# Which package to use
# programs.vlc.package = ...;
# List of VLC plugins to use
# programs.vlc.plugins = ...;

# ---------------- programs.vscode ----------------
# Turn on:
# programs.vscode.defaultEditor = ...;
# Turn on: VSCode editor
# programs.vscode.enable = ...;
# System-wide policies for VSCode in /etc/vscode/policy.json
# programs.vscode.enterprisePolicies = ...;
# List of extensions to install
# programs.vscode.extensions = ...;
# Resulting customized VSCode package
# programs.vscode.finalPackage = ...;
# Which package to use
# programs.vscode.package = ...;

# ---------------- programs.wireshark ----------------
# Whether to allow users in the 'wireshark' group to capture network traffic
# programs.wireshark.dumpcap.enable = ...;
# Whether to add Wireshark to the global environment and create a 'wireshark' group
# programs.wireshark.enable = ...;
# Which package to use
# programs.wireshark.package = ...;
# Whether to allow users in the 'wireshark' group to capture USB traffic
# programs.wireshark.usbmon.enable = ...;

# ---------------- programs.wshowkeys ----------------
# Turn on
# programs.wshowkeys.enable = ...;
# Which package to use
# programs.wshowkeys.package = ...;

# ---------------- programs.xwayland ----------------
# Default font path
# programs.xwayland.defaultFontPath = ...;
# Turn on: Xwayland (an X server for interfacing X11 apps with the Wayland protocol)
# programs.xwayland.enable = ...;
# The Xwayland package to use
# programs.xwayland.package = ...;

# ---------------- programs.yazi ----------------
# Turn on: yazi terminal file manager
# programs.yazi.enable = ...;
# Pre-made themes
# programs.yazi.flavors = ...;
# The init.lua for Yazi itself
# programs.yazi.initLua = ...;
# Which package to use
# programs.yazi.package = ...;
# Lua plugins
# programs.yazi.plugins = ...;
# Configuration included in $YAZI_CONFIG_HOME
# programs.yazi.settings = ...;

# ---------------- programs.zoxide ----------------
# Turn on: zoxide, a smarter cd command that learns your habits
# programs.zoxide.enable = ...;
# Turn on: Bash integration
# programs.zoxide.enableBashIntegration = ...;
# Turn on: Fish integration
# programs.zoxide.enableFishIntegration = ...;
# Turn on: Xonsh integration
# programs.zoxide.enableXonshIntegration = ...;
# Turn on: Zsh integration
# programs.zoxide.enableZshIntegration = ...;
# List of flags for zoxide init
# programs.zoxide.flags = ...;
# Which package to use
# programs.zoxide.package = ...;

# ---------------- programs.zsh ----------------
# Whether to fetch suggestions asynchronously
# programs.zsh.autosuggestions.async = ...;
# Turn on: zsh-autosuggestions
# programs.zsh.autosuggestions.enable = ...;
# Attribute set with additional configuration values
# programs.zsh.autosuggestions.extraConfig = ...;
# Highlight style for suggestions ({fore,back}ground color)
# programs.zsh.autosuggestions.highlightStyle = ...;
# ZSH_AUTOSUGGEST_STRATEGY is an array that specifies how suggestions should be generated
# programs.zsh.autosuggestions.strategy = ...;
# Path passed to compinit with the -d option to set the completion dump file location
# programs.zsh.compInitDumpFile = ...;
# Disable reading and writing the completion dump file by passing the -D option to compini
# programs.zsh.disableCompInitDumpFile = ...;
# Whether to configure zsh as an interactive shell
# programs.zsh.enable = ...;
# Enable compatibility with bash's programmable completion system
# programs.zsh.enableBashCompletion = ...;
# Enable zsh completion for all interactive zsh shells
# programs.zsh.enableCompletion = ...;
# Enable execution of compinit call for all interactive zsh shells
# programs.zsh.enableGlobalCompInit = ...;
# Enable extra colors in directory listings (used by ls and tree)
# programs.zsh.enableLsColors = ...;
# Change history file
# programs.zsh.histFile = ...;
# Change history size
# programs.zsh.histSize = ...;
# Shell script code called during interactive zsh shell initialisation
# programs.zsh.interactiveShellInit = ...;
# Shell script code called during zsh login shell initialisation
# programs.zsh.loginShellInit = ...;
# Cache directory to be used by oh-my-zsh
# programs.zsh.ohMyZsh.cacheDir = ...;
# Path to a custom oh-my-zsh package to override config of oh-my-zsh
# programs.zsh.ohMyZsh.custom = ...;
# List of custom packages that should be loaded into oh-my-zsh
# programs.zsh.ohMyZsh.customPkgs = ...;
# Enable oh-my-zsh
# programs.zsh.ohMyZsh.enable = ...;
# Which package to use
# programs.zsh.ohMyZsh.package = ...;
# List of oh-my-zsh plugins
# programs.zsh.ohMyZsh.plugins = ...;
# Shell commands executed before the oh-my-zsh is loaded
# programs.zsh.ohMyZsh.preLoaded = ...;
# Name of the theme to be used by oh-my-zsh
# programs.zsh.ohMyZsh.theme = ...;
# Which package to use
# programs.zsh.package = ...;
# Shell script code used to initialise the zsh prompt
# programs.zsh.promptInit = ...;
# Configure zsh options
# programs.zsh.setOptions = ...;
# Set of aliases for zsh shell, which overrides environment.shellAliases
# programs.zsh.shellAliases = ...;
# Shell script code called during zsh shell initialisation
# programs.zsh.shellInit = ...;
# Turn on: zsh-syntax-highlighting
# programs.zsh.syntaxHighlighting.enable = ...;
# Specifies the highlighters to be used by zsh-syntax-highlighting
# programs.zsh.syntaxHighlighting.highlighters = ...;
# Specifies custom patterns to be highlighted by zsh-syntax-highlighting
# programs.zsh.syntaxHighlighting.patterns = ...;
# Specifies custom styles to be highlighted by zsh-syntax-highlighting
# programs.zsh.syntaxHighlighting.styles = ...;
# Whether to enable Zsh integration for VTE terminals
# programs.zsh.vteIntegration = ...;
# Loopback endpoint URL for Apple on-device Apfel service
# programs.zsh.zsh-ai.apfel.url = ...;
# Whether to use the inline comment hook
# programs.zsh.zsh-ai.commentHook = ...;
# Turn on: zsh-ai natural language shell command generator
# programs.zsh.zsh-ai.enable = ...;
# Model name for Ollama
# programs.zsh.zsh-ai.ollama.model = ...;
# Base URL for Ollama server (no /v1 suffix)
# programs.zsh.zsh-ai.ollama.url = ...;
# Maximum token limit for model outputs
# programs.zsh.zsh-ai.openai.maxTokens = ...;
# Model name for OpenAI or compatible endpoints
# programs.zsh.zsh-ai.openai.model = ...;
# Reasoning effort parameter for supported models
# programs.zsh.zsh-ai.openai.reasoningEffort = ...;
# Maps to chat_template_kwargs.enable_thinking for supported servers
# programs.zsh.zsh-ai.openai.thinking = ...;
# Full endpoint URL for OpenAI-compatible servers
# programs.zsh.zsh-ai.openai.url = ...;
# Additional instructions to extend the system prompt without replacing built-in command r
# programs.zsh.zsh-ai.promptExtend = ...;
# The AI provider backend to use for zsh-ai
# programs.zsh.zsh-ai.provider = ...;
# The inline prompt trigger string for zsh-ai
# programs.zsh.zsh-ai.trigger = ...;
# Turn on: zsh-autoenv
# programs.zsh.zsh-autoenv.enable = ...;
# Which package to use
# programs.zsh.zsh-autoenv.package = ...;

# ---------------- services.blueman ----------------
# Turn on: blueman, a bluetooth manager
# services.blueman.enable = ...;

# ---------------- services.displayManager ----------------
# Arguments to pass to the compositor (defaults to cage)
# services.displayManager.airlock.compositor.extraArgs = ...;
# Which package to use
# services.displayManager.airlock.compositor.package = ...;
# Turn on: Airlock, a clean and modern Material Design 3 Quickshell greeter for greetd
# services.displayManager.airlock.enable = ...;
# Extra command-line arguments to pass to astra-airlock (e.g
# services.displayManager.airlock.extraArgs = ...;
# Which package to use
# services.displayManager.airlock.package = ...;
# Turn on: sudoers permissions for wheel users to sync active desktop themes to the greeter non-int
# services.displayManager.airlock.syncDynamicScheme.enable = ...;
# Auto login configuration attrset
# services.displayManager.autoLogin = ...;
# Turn on: COSMIC greeter
# services.displayManager.cosmic-greeter.enable = ...;
# Which package to use
# services.displayManager.cosmic-greeter.package = ...;
# Graphical session to pre-select in the session chooser (only effective for GDM, LightDM
# services.displayManager.defaultSession = ...;
# Custom compositor configuration to use for the greeter session
# services.displayManager.dux-greeter.compositor.customConfig = ...;
# The Wayland compositor to run the greeter in
# services.displayManager.dux-greeter.compositor.name = ...;
# List of Dux Shell configuration files to copy into the greeter data directory at /var/li
# services.displayManager.dux-greeter.configFiles = ...;
# Path to a user's home directory from which to copy Dux Shell configuration files
# services.displayManager.dux-greeter.configHome = ...;
# Turn on: Dux Greeter
# services.displayManager.dux-greeter.enable = ...;
# File path where Dux Greeter logs will be saved
# services.displayManager.dux-greeter.logs.path = ...;
# Turn on: saving logs from Dux Greeter to a file
# services.displayManager.dux-greeter.logs.save = ...;
# Which package to use
# services.displayManager.dux-greeter.package = ...;
# The Quickshell package to use for the greeter
# services.displayManager.dux-greeter.quickshell.package = ...;
# Turn on: shared display manager integration
# services.displayManager.enable = ...;
# Seconds of inactivity after which the autologin will be performed
# services.displayManager.gdm.autoLogin.delay = ...;
# On the GNOME Display Manager login screen, suspend the machine after inactivity
# services.displayManager.gdm.autoSuspend = ...;
# Optional message to display on the login screen
# services.displayManager.gdm.banner = ...;
# Turn on: debugging messages in GDM
# services.displayManager.gdm.debug = ...;
# Turn on: GDM, the GNOME Display Manager
# services.displayManager.gdm.enable = ...;
# Additional packages to add to XDG_DATA_DIRS for GDM
# services.displayManager.gdm.extraPackages = ...;
# Options passed to the gdm daemon
# services.displayManager.gdm.settings = ...;
# Turn on: generic display manager integration - deprecated
# services.displayManager.generic.enable = ...;
# Additional environment variables needed by the display manager
# services.displayManager.generic.environment = ...;
# Command to start the display manager
# services.displayManager.generic.execCmd = ...;
# Script executed before the display manager is started
# services.displayManager.generic.preStart = ...;
# A list of users which will not be shown in the display manager
# services.displayManager.hiddenUsers = ...;
# Turn on:
# services.displayManager.lemurs.enable = ...;
# Which package to use
# services.displayManager.lemurs.package = ...;
# Configuration for lemurs, provided as a Nix attribute set and automatically serialized t
# services.displayManager.lemurs.settings = ...;
# Whether the display manager redirects the output of the session script to ~/.xsession-er
# services.displayManager.logToFile = ...;
# Whether the display manager redirects the output of the session script to the systemd jo
# services.displayManager.logToJournal = ...;
# Turn on: ly as the display manager
# services.displayManager.ly.enable = ...;
# Which package to use
# services.displayManager.ly.package = ...;
# Extra settings merged in and overwriting defaults in config.ini
# services.displayManager.ly.settings = ...;
# Whether to enable support for X11
# services.displayManager.ly.x11Support = ...;
# Name of the cursor theme to use for noctalia-greeter
# services.displayManager.noctalia-greeter.cursorTheme.name = ...;
# Which package to use
# services.displayManager.noctalia-greeter.cursorTheme.package = ...;
# Turn on: Noctalia Greeter, a minimal login greeter for greetd
# services.displayManager.noctalia-greeter.enable = ...;
# Arguments to add to the noctalia-greeter-session invocation
# services.displayManager.noctalia-greeter.extraArgs = ...;
# Which package to use
# services.displayManager.noctalia-greeter.package = ...;
# Local users allowed to apply the constrained appearance-only sync through Polkit without
# services.displayManager.noctalia-greeter.passwordlessSyncUsers = ...;
# Settings for noctalia-greeter written to greeter.toml
# services.displayManager.noctalia-greeter.settings = ...;
# Turn on
# services.displayManager.phrog.enable = ...;
# Home directory for greetd's greeter user
# services.displayManager.phrog.home = ...;
# Turn on
# services.displayManager.phrog.osk.enable = ...;
# Which package to use
# services.displayManager.phrog.osk.package = ...;
# Which package to use
# services.displayManager.phrog.package = ...;
# Config rendered to the phoc.ini the greeter's compositor is started with
# services.displayManager.phrog.phocConfig = ...;
# Which package to use
# services.displayManager.phrog.phocPackage = ...;
# Turn on: Plasma Login Manager
# services.displayManager.plasma-login-manager.enable = ...;
# Which package to use
# services.displayManager.plasma-login-manager.package = ...;
# Additional settings for Plasma Login Manager (see man plasmalogin.conf)
# services.displayManager.plasma-login-manager.settings = ...;
# Arguments to be passed to cage(https://github.com/cage-kiosk/cage) when using it as the
# services.displayManager.regreet.cageArgs = ...;
# Name of the cursor theme to use for regreet
# services.displayManager.regreet.cursorTheme.name = ...;
# Which package to use
# services.displayManager.regreet.cursorTheme.package = ...;
# Turn on
# services.displayManager.regreet.enable = ...;
# Extra CSS rules to apply on top of the GTK theme
# services.displayManager.regreet.extraCss = ...;
# Name of the font to use for regreet
# services.displayManager.regreet.font.name = ...;
# Which package to use
# services.displayManager.regreet.font.package = ...;
# Size of the font to use for regreet
# services.displayManager.regreet.font.size = ...;
# Name of the icon theme to use for regreet
# services.displayManager.regreet.iconTheme.name = ...;
# Which package to use
# services.displayManager.regreet.iconTheme.package = ...;
# Which package to use
# services.displayManager.regreet.package = ...;
# ReGreet configuration file
# services.displayManager.regreet.settings = ...;
# Name of the theme to use for regreet
# services.displayManager.regreet.theme.name = ...;
# Which package to use
# services.displayManager.regreet.theme.package = ...;
# Minimum user ID for auto-login user
# services.displayManager.sddm.autoLogin.minimumUid = ...;
# If true automatic login will kick in again on session exit (logout), otherwise it will o
# services.displayManager.sddm.autoLogin.relogin = ...;
# Enable numlock at login
# services.displayManager.sddm.autoNumlock = ...;
# Whether to enable sddm as the display manager
# services.displayManager.sddm.enable = ...;
# Whether to enable automatic HiDPI mode
# services.displayManager.sddm.enableHidpi = ...;
# Extra Qt plugins / QML libraries to add to the environment
# services.displayManager.sddm.extraPackages = ...;
# Which package to use
# services.displayManager.sddm.package = ...;
# Extra settings merged in and overwriting defaults in sddm.conf
# services.displayManager.sddm.settings = ...;
# A script to execute when starting the display server
# services.displayManager.sddm.setupScript = ...;
# A script to execute when stopping the display server
# services.displayManager.sddm.stopScript = ...;
# Greeter theme to use
# services.displayManager.sddm.theme = ...;
# The compositor to use:
# services.displayManager.sddm.wayland.compositor = ...;
# Command used to start the selected compositor
# services.displayManager.sddm.wayland.compositorCommand = ...;
# Turn on: experimental Wayland support
# services.displayManager.sddm.wayland.enable = ...;
# Data exported for display managers’ convenience
# services.displayManager.sessionData = ...;
# A list of packages containing x11 or wayland session files to be passed to the display m
# services.displayManager.sessionPackages = ...;

# ---------------- services.earlyoom ----------------
# Turn on: early out of memory killing
# services.earlyoom.enable = ...;
# Enable debugging messages
# services.earlyoom.enableDebugInfo = ...;
# Send notifications about killed processes via the system d-bus
# services.earlyoom.enableNotifications = ...;
# Extra command-line arguments to be passed to earlyoom
# services.earlyoom.extraArgs = ...;
# Minimum available memory (in percent) before sending SIGKILL
# services.earlyoom.freeMemKillThreshold = ...;
# Minimum available memory (in percent)
# services.earlyoom.freeMemThreshold = ...;
# Minimum free swap space (in percent) before sending SIGKILL
# services.earlyoom.freeSwapKillThreshold = ...;
# Minimum free swap space (in percent) before sending SIGTERM
# services.earlyoom.freeSwapThreshold = ...;
# An absolute path to an executable to be run for each process killed
# services.earlyoom.killHook = ...;
# Which package to use
# services.earlyoom.package = ...;
# Interval (in seconds) at which a memory report is printed (set to 0 to disable)
# services.earlyoom.reportInterval = ...;

# ---------------- services.flatpak ----------------
# Turn on: flatpak
# services.flatpak.enable = ...;
# Which package to use
# services.flatpak.package = ...;

# ---------------- services.fstrim ----------------
# How often we run fstrim
# services.fstrim.interval = ...;

# ---------------- services.fwupd ----------------
# Configurations for the fwupd daemon
# services.fwupd.daemonSettings = ...;
# Whether to enable fwupd, a DBus service that allows applications to update firmware
# services.fwupd.enable = ...;
# Enables extra remotes in fwupd
# services.fwupd.extraRemotes = ...;
# Installing a public key allows firmware signed with a matching private key to be recogni
# services.fwupd.extraTrustedKeys = ...;
# Which package to use
# services.fwupd.package = ...;
# UEFI capsule configurations for the fwupd daemon
# services.fwupd.uefiCapsuleSettings = ...;

# ---------------- services.gvfs ----------------
# Turn on: GVfs, a userspace virtual filesystem
# services.gvfs.enable = ...;
# Which package to use
# services.gvfs.package = ...;

# ---------------- services.locate ----------------
# If enabled, NixOS will periodically update the database of files used by the locate comm
# services.locate.enable = ...;
# Extra flags to pass to updatedb
# services.locate.extraFlags = ...;
# Update the locate database at this interval
# services.locate.interval = ...;
# The database file to build
# services.locate.output = ...;
# Which package to use
# services.locate.package = ...;
# Whether not to index bind mounts
# services.locate.pruneBindMounts = ...;
# Which filesystem types to exclude from indexing
# services.locate.pruneFS = ...;
# Directory components which should exclude paths containing them from indexing
# services.locate.pruneNames = ...;
# Which paths to exclude from indexing
# services.locate.prunePaths = ...;

# ---------------- services.logind ----------------
# Turn on: the systemd-logind login service
# services.logind.enable = ...;
# Settings option for systemd-logind
# services.logind.settings.Login = ...;

# ---------------- services.openssh ----------------
# Whether to enable the SFTP subsystem in the SSH daemon
# services.openssh.allowSFTP = ...;
# Specifies a program to be used to look up the user's public keys
# services.openssh.authorizedKeysCommand = ...;
# Specifies the user under whose account the AuthorizedKeysCommand is run
# services.openssh.authorizedKeysCommandUser = ...;
# Specify the rules for which files to read on the host
# services.openssh.authorizedKeysFiles = ...;
# Enables the use of the ~/.ssh/authorized_keys file
# services.openssh.authorizedKeysInHomedir = ...;
# Whether to enable the OpenSSH secure shell daemon, which allows secure remote logins
# services.openssh.enable = ...;
# Use algorithms curated and recommended by NixOS
# services.openssh.enableRecommendedAlgorithms = ...;
# Verbatim contents of sshd_config
# services.openssh.extraConfig = ...;
# Whether to generate SSH host keys
# services.openssh.generateHostKeys = ...;
# NixOS can automatically generate SSH host keys
# services.openssh.hostKeys = ...;
# List of addresses and ports to listen on (ListenAddress directive in config)
# services.openssh.listenAddresses = ...;
# Whether to automatically open the specified ports in the firewall
# services.openssh.openFirewall = ...;
# OpenSSH package to use for sshd
# services.openssh.package = ...;
# Specifies on which ports the SSH daemon listens
# services.openssh.ports = ...;
# Configuration for sshd_config(5)
# services.openssh.settings = ...;
# Commandline flags to add to sftp-server
# services.openssh.sftpFlags = ...;
# The sftp server executable
# services.openssh.sftpServerExecutable = ...;
# If set, sshd is socket-activated; that is, instead of having it permanently running as a
# services.openssh.startWhenNeeded = ...;

# ---------------- services.pipewire ----------------
# Turn on: ALSA support
# services.pipewire.alsa.enable = ...;
# Turn on: 32-bit ALSA support on 64-bit systems
# services.pipewire.alsa.support32Bit = ...;
# Whether to use PipeWire as the primary sound server
# services.pipewire.audio.enable = ...;
# List of packages that provide PipeWire configuration, in the form of share/pipewire/*/*.
# services.pipewire.configPackages = ...;
# Turn on: PipeWire service
# services.pipewire.enable = ...;
# Additional configuration for the PipeWire client library, used by most applications
# services.pipewire.extraConfig.client = ...;
# Additional configuration for the PipeWire JACK server and client library
# services.pipewire.extraConfig.jack = ...;
# Additional configuration for the PipeWire server
# services.pipewire.extraConfig.pipewire = ...;
# Additional configuration for the PipeWire PulseAudio server
# services.pipewire.extraConfig.pipewire-pulse = ...;
# List of packages that provide LADSPA plugins in lib/ladspa that should be made available
# services.pipewire.extraLadspaPackages = ...;
# List of packages that provide LV2 plugins in lib/lv2 that should be made available to Pi
# services.pipewire.extraLv2Packages = ...;
# Turn on: JACK audio emulation
# services.pipewire.jack.enable = ...;
# Which package to use
# services.pipewire.package = ...;
# Turn on: PulseAudio server emulation
# services.pipewire.pulse.enable = ...;
# Opens UDP/6001-6002, required by RAOP/Airplay for timing and control data
# services.pipewire.raopOpenFirewall = ...;
# Automatically run PipeWire when connections are made to the PipeWire socket
# services.pipewire.socketActivation = ...;
# If true, a system-wide PipeWire service and socket is enabled allowing all users in the
# services.pipewire.systemWide = ...;
# List of packages that provide WirePlumber configuration, in the form of share/wireplumbe
# services.pipewire.wireplumber.configPackages = ...;
# Whether to enable WirePlumber, a modular session / policy manager for PipeWire
# services.pipewire.wireplumber.enable = ...;
# Additional configuration for the WirePlumber daemon when run in single-instance mode (th
# services.pipewire.wireplumber.extraConfig = ...;
# List of packages that provide LADSPA plugins in lib/ladspa that should be made available
# services.pipewire.wireplumber.extraLadspaPackages = ...;
# List of packages that provide LV2 plugins in lib/lv2 that should be made available to Wi
# services.pipewire.wireplumber.extraLv2Packages = ...;
# Additional scripts for WirePlumber to be used by configuration files
# services.pipewire.wireplumber.extraScripts = ...;
# The WirePlumber derivation to use
# services.pipewire.wireplumber.package = ...;

# ---------------- services.power-profiles-daemon ----------------
# Whether to enable power-profiles-daemon, a DBus daemon that allows changing system behav
# services.power-profiles-daemon.enable = ...;
# Which package to use
# services.power-profiles-daemon.package = ...;

# ---------------- services.smartd ----------------
# Whenever smartd should monitor all devices connected to the machine at the time it's bei
# services.smartd.autodetect = ...;
# Like services.smartd.defaults.monitored, but for the autodetected devices
# services.smartd.defaults.autodetected = ...;
# Common default options for explicitly monitored (listed in services.smartd.devices) devi
# services.smartd.defaults.monitored = ...;
# List of devices to monitor
# services.smartd.devices = ...;
# Turn on: smartd daemon from smartmontools package
# services.smartd.enable = ...;
# Extra command-line options passed to the smartd daemon on startup
# services.smartd.extraOptions = ...;
# Whenever to send e-mail notifications
# services.smartd.notifications.mail.enable = ...;
# Sendmail-compatible binary to be used to send the messages
# services.smartd.notifications.mail.mailer = ...;
# Recipient of the notification messages
# services.smartd.notifications.mail.recipient = ...;
# Sender of the notification messages
# services.smartd.notifications.mail.sender = ...;
# Whenever to send systembus-notify notifications
# services.smartd.notifications.systembus-notify.enable = ...;
# Whenever to send a test notification on startup
# services.smartd.notifications.test = ...;
# Whenever to send wall notifications to all users
# services.smartd.notifications.wall.enable = ...;
# DISPLAY to send X11 notifications to
# services.smartd.notifications.x11.display = ...;
# Whenever to send X11 xmessage notifications
# services.smartd.notifications.x11.enable = ...;

# ---------------- services.syncthing ----------------
# Overwrites the all_proxy environment variable for the Syncthing process to the given val
# services.syncthing.all_proxy = ...;
# Path to the cert.pem file, which will be copied into Syncthing's configDir(#opt-services
# services.syncthing.cert = ...;
# The path where synchronised directories will exist
# services.syncthing.dataDir = ...;
# The directory containing the database and logs
# services.syncthing.databaseDir = ...;
# Turn on: Syncthing, a self-hosted open-source alternative to Dropbox and Bittorrent Sync
# services.syncthing.enable = ...;
# Extra flags passed to the syncthing command in the service definition
# services.syncthing.extraFlags = ...;
# The group to run Syncthing under
# services.syncthing.group = ...;
# The address to serve the web interface at
# services.syncthing.guiAddress = ...;
# Path to file containing the plaintext password for Syncthing's GUI
# services.syncthing.guiPasswordFile = ...;
# Path to the key.pem file, which will be copied into Syncthing's configDir(#opt-services.
# services.syncthing.key = ...;
# Whether to open the default ports in the firewall: TCP/UDP 22000 for transfers and UDP 2
# services.syncthing.openDefaultPorts = ...;
# Whether to delete the devices which are not configured via the devices(#opt-services.syn
# services.syncthing.overrideDevices = ...;
# Whether to delete the folders which are not configured via the folders(#opt-services.syn
# services.syncthing.overrideFolders = ...;
# Which package to use
# services.syncthing.package = ...;
# Path to the cert.pem file, which will be copied into dataDirectory
# services.syncthing.relay.cert = ...;
# Turn on: Syncthing relay service
# services.syncthing.relay.enable = ...;
# Extra command line arguments to pass to strelaysrv
# services.syncthing.relay.extraOptions = ...;
# Global bandwidth rate limit in bytes per second
# services.syncthing.relay.globalRateBps = ...;
# Path to the key.pem file, which will be copied into dataDirectory
# services.syncthing.relay.key = ...;
# Address to listen on for relay traffic
# services.syncthing.relay.listenAddress = ...;
# Per session bandwidth rate limit in bytes per second
# services.syncthing.relay.perSessionRateBps = ...;
# Relay pools to join
# services.syncthing.relay.pools = ...;
# Port to listen on for relay traffic
# services.syncthing.relay.port = ...;
# Human-readable description of the provider of the relay (you)
# services.syncthing.relay.providedBy = ...;
# Address to listen on for serving the relay status API
# services.syncthing.relay.statusListenAddress = ...;
# Port to listen on for serving the relay status API
# services.syncthing.relay.statusPort = ...;
# Path to the file containing the token
# services.syncthing.relay.token = ...;
# Extra configuration options for Syncthing
# services.syncthing.settings = ...;
# Whether to auto-launch Syncthing as a system service
# services.syncthing.systemService = ...;
# The user to run Syncthing as
# services.syncthing.user = ...;

# ---------------- services.tumbler ----------------
# Turn on: Tumbler, A D-Bus thumbnailer service
# services.tumbler.enable = ...;

# ---------------- services.udisks2 ----------------
# Turn on: udisks2, a DBus service that allows applications to query and manipulate storage devices
# services.udisks2.enable = ...;
# When enabled, instructs udisks2 to mount removable drives under /media/ directory, inste
# services.udisks2.mountOnMedia = ...;
# Which package to use
# services.udisks2.package = ...;
# services.udisks2.settings = ...;

# ---------------- services.upower ----------------
# Enable the risky critical power actions "Suspend" and "Ignore"
# services.upower.allowRiskyCriticalPowerAction = ...;
# The action to take when timeAction or percentageAction has been reached for the batterie
# services.upower.criticalPowerAction = ...;
# Whether to enable Upower, a DBus service that provides power management support to appli
# services.upower.enable = ...;
# Enable the Watts Up Pro device
# services.upower.enableWattsUpPro = ...;
# Do we ignore the lid state Some laptops are broken
# services.upower.ignoreLid = ...;
# Don't poll the kernel for battery level changes
# services.upower.noPollBatteries = ...;
# Which package to use
# services.upower.package = ...;
# When usePercentageForPolicy is true, the levels at which UPower will take action for the
# services.upower.percentageAction = ...;
# When usePercentageForPolicy is true, the levels at which UPower will consider the batter
# services.upower.percentageCritical = ...;
# When usePercentageForPolicy is true, the levels at which UPower will consider the batter
# services.upower.percentageLow = ...;
# When usePercentageForPolicy is false, the time remaining in seconds at which UPower will
# services.upower.timeAction = ...;
# When usePercentageForPolicy is false, the time remaining in seconds at which UPower will
# services.upower.timeCritical = ...;
# When usePercentageForPolicy is false, the time remaining in seconds at which UPower will
# services.upower.timeLow = ...;
# Policy for warnings and action based on battery levels Whether battery percentage based
# services.upower.usePercentageForPolicy = ...;

# ---------------- services.usbmuxd ----------------
# Enable the usbmuxd ("USB multiplexing daemon") service
# services.usbmuxd.enable = ...;
# The group usbmuxd should use to run after startup
# services.usbmuxd.group = ...;
# Which package to use for the usbmuxd daemon
# services.usbmuxd.package = ...;
# The user usbmuxd should use to run after startup
# services.usbmuxd.user = ...;

#  ################  USER desktop settings (59)  ################

# ---------------- dconf.databases ----------------
# Settings to write to specific dconf user databases
# dconf.databases = ...;

# ---------------- dconf.enable ----------------
# Whether to enable dconf settings
# dconf.enable = ...;

# ---------------- dconf.settings ----------------
# Settings to write to the dconf configuration system
# dconf.settings = ...;

# ---------------- gtk.colorScheme ----------------
# Default color scheme for all GTK versions
# gtk.colorScheme = ...;

# ---------------- gtk.cursorTheme ----------------
# Default cursor theme for all GTK versions
# gtk.cursorTheme = ...;

# ---------------- gtk.enable ----------------
# Turn on
# gtk.enable = ...;

# ---------------- gtk.font ----------------
# Default font for all GTK versions
# gtk.font = ...;

# ---------------- gtk.gtk2 ----------------
# The location of the GTK 2 configuration file
# gtk.gtk2.configLocation = ...;
# Cursor theme for GTK 2 applications
# gtk.gtk2.cursorTheme = ...;
# Turn on: GTK 2 configuration
# gtk.gtk2.enable = ...;
# Extra lines to add to ~/.gtkrc-2.0
# gtk.gtk2.extraConfig = ...;
# Font for GTK 2 applications
# gtk.gtk2.font = ...;
# Turn on: GTK 2 config force overwrite without creating a backup
# gtk.gtk2.force = ...;
# Icon theme for GTK 2 applications
# gtk.gtk2.iconTheme = ...;
# Theme for GTK 2 applications
# gtk.gtk2.theme = ...;

# ---------------- gtk.gtk3 ----------------
# File browser bookmarks
# gtk.gtk3.bookmarks = ...;
# Color scheme for GTK 3 applications
# gtk.gtk3.colorScheme = ...;
# Cursor theme for GTK 3 applications
# gtk.gtk3.cursorTheme = ...;
# Turn on: GTK 3 configuration
# gtk.gtk3.enable = ...;
# Extra settings for $XDG_CONFIG_HOME/gtk-3.0/settings.ini
# gtk.gtk3.extraConfig = ...;
# Extra CSS for $XDG_CONFIG_HOME/gtk-3.0/gtk.css
# gtk.gtk3.extraCss = ...;
# Font for GTK 3 applications
# gtk.gtk3.font = ...;
# Icon theme for GTK 3 applications
# gtk.gtk3.iconTheme = ...;
# Theme for GTK 3 applications
# gtk.gtk3.theme = ...;

# ---------------- gtk.gtk4 ----------------
# Color scheme for GTK 4 applications
# gtk.gtk4.colorScheme = ...;
# Cursor theme for GTK 4 applications
# gtk.gtk4.cursorTheme = ...;
# Turn on: GTK 4 configuration
# gtk.gtk4.enable = ...;
# Extra settings for $XDG_CONFIG_HOME/gtk-4.0/settings.ini
# gtk.gtk4.extraConfig = ...;
# Extra CSS for $XDG_CONFIG_HOME/gtk-4.0/gtk.css
# gtk.gtk4.extraCss = ...;
# Font for GTK 4 applications
# gtk.gtk4.font = ...;
# Icon theme for GTK 4 applications
# gtk.gtk4.iconTheme = ...;
# Theme for GTK 4 applications
# gtk.gtk4.theme = ...;

# ---------------- gtk.iconTheme ----------------
# Default icon theme for all GTK versions
# gtk.iconTheme = ...;

# ---------------- gtk.size ----------------
# The cursor size for gtk
# gtk.size = ...;

# ---------------- gtk.theme ----------------
# Default theme for GTK 2/3
# gtk.theme = ...;

# ---------------- home.pointerCursor ----------------
# Cursor configuration
# home.pointerCursor = ...;

# ---------------- qt.kde ----------------
# A set of values to be modified by kwriteconfig6
# qt.kde.settings = ...;

# ---------------- qt.kvantum ----------------
# Turn on: Kvantum configuration
# qt.kvantum.enable = ...;
# Global configuration settings written to $XDG_CONFIG_HOME/Kvantum/kvantum.kvconfig
# qt.kvantum.settings = ...;
# Theme packages to install to $XDG_CONFIG_HOME/Kvantum/
# qt.kvantum.themes = ...;

# ---------------- xdg.mimeApps ----------------
# Defines additional associations of applications with mimetypes, as if the .desktop file
# xdg.mimeApps.associations.added = ...;
# Removes associations of applications with mimetypes, as if the .desktop file was *not* l
# xdg.mimeApps.associations.removed = ...;
# Packages whose .desktop files will be used to establish default mimetype associations
# xdg.mimeApps.defaultApplicationPackages = ...;
# The default application to be used for a given mimetype
# xdg.mimeApps.defaultApplications = ...;
# Whether to manage $XDG_CONFIG_HOME/mimeapps.list
# xdg.mimeApps.enable = ...;

# ---------------- xdg.userDirs ----------------
# Turn on: automatic creation of the XDG user directories
# xdg.userDirs.createDirectories = ...;
# The Desktop directory
# xdg.userDirs.desktop = ...;
# The Documents directory
# xdg.userDirs.documents = ...;
# The Downloads directory
# xdg.userDirs.download = ...;
# Whether to manage $XDG_CONFIG_HOME/user-dirs.dirs
# xdg.userDirs.enable = ...;
# Other user directories
# xdg.userDirs.extraConfig = ...;
# The Music directory
# xdg.userDirs.music = ...;
# Which package to use
# xdg.userDirs.package = ...;
# The Pictures directory
# xdg.userDirs.pictures = ...;
# The Projects directory
# xdg.userDirs.projects = ...;
# The Public share directory
# xdg.userDirs.publicShare = ...;
# Whether to set the XDG user dir environment variables, like XDG_DESKTOP_DIR
# xdg.userDirs.setSessionVariables = ...;
# The Templates directory
# xdg.userDirs.templates = ...;
# The Videos directory
# xdg.userDirs.videos = ...;

#  ################  SYSTEM desktop and hardware settings (423)  ################

# ---------------- boot.initrd ----------------
# Whether the initrd can be built even though modules listed in boot.initrd.kernelModules
# boot.initrd.allowMissingModules = ...;
# The set of kernel modules in the initial ramdisk used during the boot process
# boot.initrd.availableKernelModules = ...;
# Whether to run fsck on journaling filesystems such as ext3
# boot.initrd.checkJournalingFS = ...;
# Encrypted devices that need to be unlocked at boot using Clevis
# boot.initrd.clevis.devices = ...;
# Turn on: Clevis in initrd
# boot.initrd.clevis.enable = ...;
# Which package to use
# boot.initrd.clevis.package = ...;
# Whether the Clevis JWE file used to decrypt the devices uses a Tang server as a pin
# boot.initrd.clevis.useTang = ...;
# Turn on: url
# boot.initrd.clevisLuksAskpass.enable = ...;
# Which package to use
# boot.initrd.clevisLuksAskpass.package = ...;
# Whether the Clevis headers used to decrypt the devices uses a Tang server as a pin
# boot.initrd.clevisLuksAskpass.useTang = ...;
# The compressor to use on the initrd image
# boot.initrd.compressor = ...;
# Arguments to pass to the compressor for the initrd image, or null to use the compressor'
# boot.initrd.compressorArgs = ...;
# Whether to enable the NixOS initial RAM disk (initrd)
# boot.initrd.enable = ...;
# Other firmware files (relative to "''/lib/firmware") to include in the final initrd we a
# boot.initrd.extraFirmwarePaths = ...;
# This option, if set, adds a collection of default kernel modules to boot.initrd.availabl
# boot.initrd.includeDefaultModules = ...;
# Set of modules that are always loaded by the initrd
# boot.initrd.kernelModules = ...;
# A list of cryptographic kernel modules needed to decrypt the root device(s)
# boot.initrd.luks.cryptoModules = ...;
# The encrypted disk that should be opened before the root filesystem is mounted
# boot.initrd.luks.devices = ...;
# Whether to configure luks support in the initrd, when no luks devices are configured
# boot.initrd.luks.forceLuksSupportInInitrd = ...;
# Unless enabled, encryption keys can be easily recovered by an attacker with physical acc
# boot.initrd.luks.mitigateDMAAttacks = ...;
# The amount of time in seconds to wait on the passphrase prompt
# boot.initrd.luks.timeout = ...;
# Add network connectivity support to initrd
# boot.initrd.network.enable = ...;
# Whether to clear the configuration of the interfaces that were set up in the initrd righ
# boot.initrd.network.flushBeforeStage2 = ...;
# IfState in initrd drastically increases the size of initrd, your boot partition may be t
# boot.initrd.network.ifstate.allowIfstateToDrasticlyIncreaseInitrdSize = ...;
# Content of IfState's initrd cleanup configuration file
# boot.initrd.network.ifstate.cleanupSettings = ...;
# Turn on: initrd networking using IfState
# boot.initrd.network.ifstate.enable = ...;
# The initrd IfState package to use
# boot.initrd.network.ifstate.package = ...;
# Content of IfState's initrd configuration file
# boot.initrd.network.ifstate.settings = ...;
# The configuration file for OpenVPN
# boot.initrd.network.openvpn.configuration = ...;
# Starts an OpenVPN client during initrd boot
# boot.initrd.network.openvpn.enable = ...;
# Authorized keys taken from files for the root user on initrd
# boot.initrd.network.ssh.authorizedKeyFiles = ...;
# Authorized keys for the root user on initrd
# boot.initrd.network.ssh.authorizedKeys = ...;
# Start SSH service during initrd boot
# boot.initrd.network.ssh.enable = ...;
# Verbatim contents of sshd_config
# boot.initrd.network.ssh.extraConfig = ...;
# Specify SSH host keys to import into the initrd
# boot.initrd.network.ssh.hostKeys = ...;
# Allow leaving config.boot.initrd.network.ssh.hostKeys empty, to deploy ssh host keys out
# boot.initrd.network.ssh.ignoreEmptyHostKeys = ...;
# Port on which SSH initrd service should listen
# boot.initrd.network.ssh.port = ...;
# Login shell of the remote user
# boot.initrd.network.ssh.shell = ...;
# Turn on: nix-store-veritysetup
# boot.initrd.nix-store-veritysetup.enable = ...;
# boot.initrd.osRelease = ...;
# Other initrd files to prepend to the final initrd we are building
# boot.initrd.prepend = ...;
# Secrets to append to the initrd
# boot.initrd.secrets = ...;
# Turn on: bcache support in the initrd
# boot.initrd.services.bcache.enable = ...;
# Turn on: booting from LVM2 in the initrd
# boot.initrd.services.lvm.enable = ...;
# Whether to enable resolved for stage 1 networking
# boot.initrd.services.resolved.enable = ...;
# *This will only be used when systemd is used in stage 1.* Packages to search for binarie
# boot.initrd.services.udev.binPackages = ...;
# *This will only be used when systemd is used in stage 1.* List of packages containing ud
# boot.initrd.services.udev.packages = ...;
# udev rules to include in the initrd *only*
# boot.initrd.services.udev.rules = ...;
# boot.initrd.supportedFilesystems = ...;
# Additional units shipped with systemd that shall be enabled
# boot.initrd.systemd.additionalUpstreamUnits = ...;
# Definition of systemd automount units
# boot.initrd.systemd.automounts = ...;
# Set of files that have to be linked into the initrd
# boot.initrd.systemd.contents = ...;
# Turn on: dbus in stage 1
# boot.initrd.systemd.dbus.enable = ...;
# Turn on: dm-verity
# boot.initrd.systemd.dmVerity.enable = ...;
# Set to true for unauthenticated emergency access, and false or null for no emergency acc
# boot.initrd.systemd.emergencyAccess = ...;
# Tools to add to /bin
# boot.initrd.systemd.extraBin = ...;
# Turn on: systemd FIDO2 support
# boot.initrd.systemd.fido2.enable = ...;
# Groups to include in initrd
# boot.initrd.systemd.groups = ...;
# Packages to include in /bin for the stage 1 emergency shell
# boot.initrd.systemd.initrdBin = ...;
# Environment variables of PID 1
# boot.initrd.systemd.managerEnvironment = ...;
# Definition of systemd mount units
# boot.initrd.systemd.mounts = ...;
# boot.initrd.systemd.network.networks = ...;
# The systemd package to use
# boot.initrd.systemd.package = ...;
# Packages providing systemd units and hooks
# boot.initrd.systemd.packages = ...;
# Definition of systemd path units
# boot.initrd.systemd.paths = ...;
# The device to operate on
# boot.initrd.systemd.repart.device = ...;
# Controls whether to issue the BLKDISCARD I/O control command on the space taken up by an
# boot.initrd.systemd.repart.discard = ...;
# Controls how to operate on empty devices that contain no partition table yet
# boot.initrd.systemd.repart.empty = ...;
# Turn on: systemd-repart
# boot.initrd.systemd.repart.enable = ...;
# Extra command-line arguments to pass to systemd-repart
# boot.initrd.systemd.repart.extraArgs = ...;
# Controls how systemd will interpret the root FS in initrd
# boot.initrd.systemd.root = ...;
# Definition of systemd service units
# boot.initrd.systemd.services = ...;
# Options for the global systemd service manager used in initrd
# boot.initrd.systemd.settings.Manager = ...;
# Turn on:
# boot.initrd.systemd.shell.enable = ...;
# Definition of slice configurations
# boot.initrd.systemd.slices = ...;
# Definition of systemd socket units
# boot.initrd.systemd.sockets = ...;
# Store paths to copy into the initrd as well
# boot.initrd.systemd.storePaths = ...;
# Store paths specified in the storePaths option that should not be copied
# boot.initrd.systemd.suppressedStorePaths = ...;
# A list of units to skip when generating system systemd configuration directory
# boot.initrd.systemd.suppressedUnits = ...;
# Definition of systemd target units
# boot.initrd.systemd.targets = ...;
# Definition of systemd timer units
# boot.initrd.systemd.timers = ...;
# boot.initrd.systemd.tmpfiles.settings = ...;
# Turn on: systemd initrd TPM2 support
# boot.initrd.systemd.tpm2.enable = ...;
# Turn on: systemd initrd boot phase OS userspace separator
# boot.initrd.systemd.tpm2.pcrosseparator.enable = ...;
# Turn on: systemd initrd boot phase measurements
# boot.initrd.systemd.tpm2.pcrphases.enable = ...;
# Definition of systemd units
# boot.initrd.systemd.units = ...;
# Users to include in initrd
# boot.initrd.systemd.users = ...;
# Turn on: load optional drivers
# boot.initrd.unl0kr.allowVendorDrivers = ...;
# Turn on: unl0kr in initrd
# boot.initrd.unl0kr.enable = ...;
# Which package to use
# boot.initrd.unl0kr.package = ...;
# Configuration for unl0kr
# boot.initrd.unl0kr.settings = ...;

# ---------------- boot.loader ----------------
# Whether the installation process is allowed to modify EFI boot variables
# boot.loader.efi.canTouchEfiVariables = ...;
# Where the EFI System Partition is mounted
# boot.loader.efi.efiSysMountPoint = ...;
# Turn on: using an external tool to install your bootloader
# boot.loader.external.enable = ...;
# The full path to a program of your choosing which performs the bootloader installation p
# boot.loader.external.installHook = ...;
# Whether to copy the necessary boot files into /boot, so /nix/store is not needed by the
# boot.loader.generationsDir.copyKernels = ...;
# Whether to create symlinks to the system generations under /boot
# boot.loader.generationsDir.enable = ...;
# Maximum number of configurations in the boot menu
# boot.loader.generic-extlinux-compatible.configurationLimit = ...;
# Whether to generate an extlinux-compatible configuration file under /boot/extlinux.conf
# boot.loader.generic-extlinux-compatible.enable = ...;
# Mirror the boot configuration to multiple paths
# boot.loader.generic-extlinux-compatible.mirroredBoots = ...;
# Contains the builder command used to populate an image, honoring all options except the
# boot.loader.generic-extlinux-compatible.populateCmd = ...;
# Whether to generate Device Tree-related directives in the extlinux configuration
# boot.loader.generic-extlinux-compatible.useGenerationDeviceTree = ...;
# Background color to be used for GRUB to fill the areas the image isn't filling
# boot.loader.grub.backgroundColor = ...;
# Maximum of configurations in boot menu
# boot.loader.grub.configurationLimit = ...;
# GRUB entry name instead of default
# boot.loader.grub.configurationName = ...;
# Whether the GRUB menu builder should copy kernels and initial ramdisks to /boot
# boot.loader.grub.copyKernels = ...;
# Index of the default menu item to be booted
# boot.loader.grub.default = ...;
# The device on which the GRUB boot loader will be installed
# boot.loader.grub.device = ...;
# The devices on which the boot loader, GRUB, will be installed
# boot.loader.grub.devices = ...;
# Whether to invoke grub-install with --removable
# boot.loader.grub.efiInstallAsRemovable = ...;
# Whether GRUB should be built with EFI support
# boot.loader.grub.efiSupport = ...;
# Whether to enable the GNU GRUB boot loader
# boot.loader.grub.enable = ...;
# Enable support for encrypted partitions
# boot.loader.grub.enableCryptodisk = ...;
# Options applied to the primary NixOS menu entry
# boot.loader.grub.entryOptions = ...;
# Additional GRUB commands inserted in the configuration file just before the menu entries
# boot.loader.grub.extraConfig = ...;
# Any additional entries you want added to the GRUB boot menu
# boot.loader.grub.extraEntries = ...;
# Whether extraEntries are included before the default option
# boot.loader.grub.extraEntriesBeforeNixOS = ...;
# A set of files to be copied to /boot
# boot.loader.grub.extraFiles = ...;
# Additional arguments passed to grub-install
# boot.loader.grub.extraGrubInstallArgs = ...;
# Additional shell commands inserted in the bootloader installer script after generating m
# boot.loader.grub.extraInstallCommands = ...;
# Additional GRUB commands inserted in the configuration file at the start of each NixOS m
# boot.loader.grub.extraPerEntryConfig = ...;
# Additional bash commands to be run at the script that prepares the GRUB menu entries
# boot.loader.grub.extraPrepareConfig = ...;
# Path to a TrueType, OpenType, or pf2 font to be used by Grub
# boot.loader.grub.font = ...;
# Font size for the grub menu
# boot.loader.grub.fontSize = ...;
# Whether to try and forcibly install GRUB even if problems are detected
# boot.loader.grub.forceInstall = ...;
# Whether to force the use of a ia32 boot loader on x64 systems
# boot.loader.grub.forcei686 = ...;
# Determines how GRUB will identify devices when generating the configuration file
# boot.loader.grub.fsIdentifier = ...;
# The gfxmode to pass to GRUB when loading a graphical boot interface under BIOS
# boot.loader.grub.gfxmodeBios = ...;
# The gfxmode to pass to GRUB when loading a graphical boot interface under EFI
# boot.loader.grub.gfxmodeEfi = ...;
# The gfxpayload to pass to GRUB when loading a graphical boot interface under BIOS
# boot.loader.grub.gfxpayloadBios = ...;
# The gfxpayload to pass to GRUB when loading a graphical boot interface under EFI
# boot.loader.grub.gfxpayloadEfi = ...;
# Set of iPXE scripts available for booting from the GRUB boot menu
# boot.loader.grub.ipxe = ...;
# Make Memtest86+, a memory testing program, available from the GRUB boot menu
# boot.loader.grub.memtest86.enable = ...;
# Parameters added to the Memtest86+ command line
# boot.loader.grub.memtest86.params = ...;
# Mirror the boot configuration to multiple partitions and install grub to the respective
# boot.loader.grub.mirroredBoots = ...;
# Background image used for GRUB
# boot.loader.grub.splashImage = ...;
# Whether to stretch the image or show the image in the top-left corner unstretched
# boot.loader.grub.splashMode = ...;
# Path to the Nix store when looking for kernels at boot
# boot.loader.grub.storePath = ...;
# Options applied to the secondary NixOS submenu entry
# boot.loader.grub.subEntryOptions = ...;
# Path to the grub theme to be used
# boot.loader.grub.theme = ...;
# - menu shows the menu
# boot.loader.grub.timeoutStyle = ...;
# If set to true, append entries for other OSs detected by os-prober
# boot.loader.grub.useOSProber = ...;
# User accounts for GRUB
# boot.loader.grub.users = ...;
# boot.loader.grub.version = ...;
# Which ZFS package to use if config.boot.loader.grub.zfsSupport is true
# boot.loader.grub.zfsPackage = ...;
# Whether GRUB should be built against libzfs
# boot.loader.grub.zfsSupport = ...;
# Some systems require a /sbin/init script which is started
# boot.loader.initScript.enable = ...;
# A set of files to be copied to /boot
# boot.loader.limine.additionalFiles = ...;
# Device to install the BIOS version of limine on
# boot.loader.limine.biosDevice = ...;
# Turn on: !config.boot.loader.limine.efiSupport && pkgs.stdenv.hostPlatform.isx86
# boot.loader.limine.biosSupport = ...;
# Turn on: !config.boot.loader.efi.canTouchEfiVariables
# boot.loader.limine.efiInstallAsRemovable = ...;
# Turn on: pkgs.stdenv.hostPlatform.isEfi
# boot.loader.limine.efiSupport = ...;
# Turn on: the Limine Bootloader
# boot.loader.limine.enable = ...;
# Turn on
# boot.loader.limine.enableEditor = ...;
# Turn on: boot.loader.limine.panicOnChecksumMismatch
# boot.loader.limine.enrollConfig = ...;
# A string which is prepended to limine.conf
# boot.loader.limine.extraConfig = ...;
# A string which is appended to the end of limine.conf
# boot.loader.limine.extraEntries = ...;
# Additional shell commands inserted in the bootloader installer script after generating m
# boot.loader.limine.extraInstallCommands = ...;
# Turn on
# boot.loader.limine.force = ...;
# Maximum number of latest generations in the boot menu
# boot.loader.limine.maxGenerations = ...;
# Which package to use
# boot.loader.limine.package = ...;
# Turn on
# boot.loader.limine.panicOnChecksumMismatch = ...;
# The 1-based index of the dedicated partition for limine's second stage
# boot.loader.limine.partitionIndex = ...;
# The framebuffer resolution to set when booting Linux entries
# boot.loader.limine.resolution = ...;
# Turn on: Enroll automatically generated keys
# boot.loader.limine.secureBoot.autoEnrollKeys.enable = ...;
# Extra arguments passed to sbctl
# boot.loader.limine.secureBoot.autoEnrollKeys.extraArgs = ...;
# Turn on: Generate keys automatically when none exists during bootloader installation
# boot.loader.limine.secureBoot.autoGenerateKeys = ...;
# Turn on: Setup Mode
# boot.loader.limine.secureBoot.enable = ...;
# Which package to use
# boot.loader.limine.secureBoot.sbctl = ...;
# Turn on: boot.loader.limine.secureBoot.enable
# boot.loader.limine.secureBoot.signAdditionalFiles.enable = ...;
# Destination paths, relative to /boot, of files listed in boot.loader.limine.additionalFi
# boot.loader.limine.secureBoot.signAdditionalFiles.skip = ...;
# Color to fill the rest of the screen with when wallpaper_style is centered in RRGGBB for
# boot.loader.limine.style.backdrop = ...;
# Text background color (TTRRGGBB)
# boot.loader.limine.style.graphicalTerminal.background = ...;
# Text background bright color (RRGGBB)
# boot.loader.limine.style.graphicalTerminal.brightBackground = ...;
# Text foreground bright color (RRGGBB)
# boot.loader.limine.style.graphicalTerminal.brightForeground = ...;
# A semicolon-separated array of 8 colors in the format RRGGBB: dark gray, bright red, bri
# boot.loader.limine.style.graphicalTerminal.brightPalette = ...;
# Turn on
# boot.loader.limine.style.graphicalTerminal.enable = ...;
# The scale of the font in the format x
# boot.loader.limine.style.graphicalTerminal.font.scale = ...;
# The horizontal spacing between characters in pixels
# boot.loader.limine.style.graphicalTerminal.font.spacing = ...;
# Text foreground color (RRGGBB)
# boot.loader.limine.style.graphicalTerminal.foreground = ...;
# The amount of margin around the terminal
# boot.loader.limine.style.graphicalTerminal.margin = ...;
# The thickness in pixels for the margin around the terminal
# boot.loader.limine.style.graphicalTerminal.marginGradient = ...;
# A semicolon-separated array of 8 colors in the format RRGGBB: black, red, green, brown,
# boot.loader.limine.style.graphicalTerminal.palette = ...;
# The title at the top of the screen
# boot.loader.limine.style.interface.branding = ...;
# Color of the title at the top of the screen in RRGGBB format (Limine defaults to #00AAAA
# boot.loader.limine.style.interface.brandingColor = ...;
# Color of the help text displayed beside keybinds in RRGGBB format (Limine defaults to #0
# boot.loader.limine.style.interface.helpColor = ...;
# Color of the bright help text used for the auto-boot countdown digit in RRGGBB format (L
# boot.loader.limine.style.interface.helpColorBright = ...;
# Turn on
# boot.loader.limine.style.interface.helpHidden = ...;
# The resolution of the interface
# boot.loader.limine.style.interface.resolution = ...;
# How the wallpaper should be fit to the screen
# boot.loader.limine.style.wallpaperStyle = ...;
# A list of wallpapers
# boot.loader.limine.style.wallpapers = ...;
# Turn on
# boot.loader.limine.validateChecksums = ...;
# A set of files to be copied to /boot
# boot.loader.refind.additionalFiles = ...;
# Turn on: !config.boot.loader.efi.canTouchEfiVariables
# boot.loader.refind.efiInstallAsRemovable = ...;
# Turn on: the rEFInd boot loader
# boot.loader.refind.enable = ...;
# A string which is prepended to refind.conf
# boot.loader.refind.extraConfig = ...;
# Maximum number of latest generations in the boot menu
# boot.loader.refind.maxGenerations = ...;
# Which package to use
# boot.loader.refind.package = ...;
# Whether the bootloader setup runs append-initrd-secrets
# boot.loader.supportsInitrdSecrets = ...;
# Turn on
# boot.loader.systemd-boot.bootCounting.enable = ...;
# Number of boot attempts a freshly written entry is given before it is considered bad
# boot.loader.systemd-boot.bootCounting.tries = ...;
# Maximum number of latest generations in the boot menu
# boot.loader.systemd-boot.configurationLimit = ...;
# The resolution of the console
# boot.loader.systemd-boot.consoleMode = ...;
# Whether to allow editing the kernel command-line before boot
# boot.loader.systemd-boot.editor = ...;
# Make the EDK2 UEFI Shell available from the systemd-boot menu
# boot.loader.systemd-boot.edk2-uefi-shell.enable = ...;
# systemd-boot orders the menu entries by their sort keys, so if you want something to app
# boot.loader.systemd-boot.edk2-uefi-shell.sortKey = ...;
# Whether to enable the systemd-boot (formerly gummiboot) EFI boot manager
# boot.loader.systemd-boot.enable = ...;
# Any additional entries you want added to the systemd-boot menu
# boot.loader.systemd-boot.extraEntries = ...;
# A set of files to be copied to $BOOT
# boot.loader.systemd-boot.extraFiles = ...;
# Additional shell commands inserted in the bootloader installer script after generating m
# boot.loader.systemd-boot.extraInstallCommands = ...;
# Invoke bootctl install with the --graceful option, which ignores errors when EFI variabl
# boot.loader.systemd-boot.graceful = ...;
# Install the devicetree blob specified by config.hardware.deviceTree.name to the ESP and
# boot.loader.systemd-boot.installDeviceTree = ...;
# Make Memtest86+ available from the systemd-boot menu
# boot.loader.systemd-boot.memtest86.enable = ...;
# systemd-boot orders the menu entries by their sort keys, so if you want something to app
# boot.loader.systemd-boot.memtest86.sortKey = ...;
# Make netboot.xyz available from the systemd-boot menu
# boot.loader.systemd-boot.netbootxyz.enable = ...;
# systemd-boot orders the menu entries by their sort keys, so if you want something to app
# boot.loader.systemd-boot.netbootxyz.sortKey = ...;
# Enable *EXPERIMENTAL* BitLocker support
# boot.loader.systemd-boot.rebootForBitlocker = ...;
# The sort key used for the NixOS bootloader entries
# boot.loader.systemd-boot.sortKey = ...;
# Make Windows bootable from systemd-boot
# boot.loader.systemd-boot.windows = ...;
# Where the XBOOTLDR partition is mounted
# boot.loader.systemd-boot.xbootldrMountPoint = ...;
# Timeout (in seconds) until loader boots the default menu item
# boot.loader.timeout = ...;

# ---------------- boot.plymouth ----------------
# Turn on: Plymouth boot splash screen
# boot.plymouth.enable = ...;
# Literal string to append to configFile and the config file generated by the plymouth mod
# boot.plymouth.extraConfig = ...;
# Font file made available for displaying text on the splash screen
# boot.plymouth.font = ...;
# Logo which is displayed on the splash screen
# boot.plymouth.logo = ...;
# The plymouth package to use
# boot.plymouth.package = ...;
# Time (in seconds) to delay the splash screen
# boot.plymouth.showDelay = ...;
# Splash screen theme
# boot.plymouth.theme = ...;
# Extra theme packages for plymouth
# boot.plymouth.themePackages = ...;
# Turn on: tpm2-totp using Plymouth
# boot.plymouth.tpm2-totp.enable = ...;
# Which package to use
# boot.plymouth.tpm2-totp.package = ...;

# ---------------- boot.tmp ----------------
# Whether to delete all files in /tmp during boot
# boot.tmp.cleanOnBoot = ...;
# - never - Do not allocate huge memory pages
# boot.tmp.tmpfsHugeMemoryPages = ...;
# Size of tmpfs in percentage
# boot.tmp.tmpfsSize = ...;
# Whether to mount a tmpfs on /tmp during boot
# boot.tmp.useTmpfs = ...;
# Whether to mount a zram device on /tmp during boot
# boot.tmp.useZram = ...;
# The compression algorithm to use for the zram device
# boot.tmp.zramSettings.compression-algorithm = ...;
# The file system to put on the device
# boot.tmp.zramSettings.fs-type = ...;
# By default, file systems and swap areas are trimmed on-the-go by setting "discard"
# boot.tmp.zramSettings.options = ...;
# The size of the zram device, as a function of MemTotal, both in MB
# boot.tmp.zramSettings.zram-size = ...;

# ---------------- console.colors ----------------
# The 16 colors palette used by the virtual consoles
# console.colors = ...;

# ---------------- console.earlySetup ----------------
# Enable setting virtual console options as early as possible (in initrd)
# console.earlySetup = ...;

# ---------------- console.enable ----------------
# Turn on: virtual console
# console.enable = ...;

# ---------------- console.font ----------------
# The font used for the virtual consoles
# console.font = ...;

# ---------------- console.keyMap ----------------
# The keyboard mapping table for the virtual consoles
# console.keyMap = ...;

# ---------------- console.packages ----------------
# List of additional packages that provide console fonts, keymaps and other resources for
# console.packages = ...;

# ---------------- console.useXkbConfig ----------------
# If set, configure the virtual console keymap from the xserver keyboard settings
# console.useXkbConfig = ...;

# ---------------- documentation.dev ----------------
# Whether to install documentation targeted at developers
# documentation.dev.enable = ...;

# ---------------- documentation.doc ----------------
# Whether to install documentation distributed in packages' /share/doc
# documentation.doc.enable = ...;

# ---------------- documentation.enable ----------------
# Whether to install documentation of packages from environment.systemPackages into the ge
# documentation.enable = ...;

# ---------------- documentation.info ----------------
# Whether to install info pages and the info command
# documentation.info.enable = ...;

# ---------------- documentation.man ----------------
# Whether to generate the manual page index caches
# documentation.man.cache.enable = ...;
# Whether to generate the manual page index caches at runtime using a systemd service
# documentation.man.cache.generateAtRuntime = ...;
# Whether to install manual pages
# documentation.man.enable = ...;
# Turn on: man-db as the default man page viewer
# documentation.man.man-db.enable = ...;
# The manual pages to generate caches for if documentation.man.cache.enable is enabled
# documentation.man.man-db.manualPages = ...;
# The man-db derivation to use
# documentation.man.man-db.package = ...;
# Packages to *not* include in the man-db
# documentation.man.man-db.skipPackages = ...;
# Change the paths where mandoc makewhatis(8)generates the manual page index caches
# documentation.man.mandoc.cachePath = ...;
# Turn on: mandoc as the default man page viewer
# documentation.man.mandoc.enable = ...;
# Extra configuration to write to man.conf(5)
# documentation.man.mandoc.extraConfig = ...;
# Change the paths included in the MANPATH environment variable, i
# documentation.man.mandoc.manPath = ...;
# The mandoc derivation to use
# documentation.man.mandoc.package = ...;
# Configuration for man.conf(5)
# documentation.man.mandoc.settings = ...;

# ---------------- documentation.nixos ----------------
# Check redirects for manualHTML
# documentation.nixos.checkRedirects = ...;
# Whether to install NixOS's own documentation
# documentation.nixos.enable = ...;
# Which extra NixOS module paths the generated NixOS's documentation should strip from opt
# documentation.nixos.extraModuleSources = ...;
# Modules for which to show options even when not imported
# documentation.nixos.extraModules = ...;
# Whether the generated NixOS's documentation should include documentation for all the opt
# documentation.nixos.includeAllModules = ...;
# Whether to split the option docs build into a cacheable and an uncacheable part
# documentation.nixos.options.splitBuild = ...;
# Treat warning emitted during the option documentation build (eg for missing option descr
# documentation.nixos.options.warningsAreErrors = ...;

# ---------------- fonts.fontconfig ----------------
# Font aliases that can substitute preferential fonts, or specify custom fallback fonts
# fonts.fontconfig.aliases = ...;
# Allow bitmap fonts
# fonts.fontconfig.allowBitmaps = ...;
# Allow Type-1 fonts
# fonts.fontconfig.allowType1 = ...;
# Enable font antialiasing
# fonts.fontconfig.antialias = ...;
# Generate system fonts cache for 32-bit applications
# fonts.fontconfig.cache32Bit = ...;
# Fontconfig configuration packages
# fonts.fontconfig.confPackages = ...;
# System-wide default emoji font(s)
# fonts.fontconfig.defaultFonts.emoji = ...;
# System-wide default monospace font(s)
# fonts.fontconfig.defaultFonts.monospace = ...;
# System-wide default sans serif font(s)
# fonts.fontconfig.defaultFonts.sansSerif = ...;
# System-wide default serif font(s)
# fonts.fontconfig.defaultFonts.serif = ...;
# If enabled, a Fontconfig configuration file will be built pointing to a set of default f
# fonts.fontconfig.enable = ...;
# Enable the autohinter in place of the default interpreter
# fonts.fontconfig.hinting.autohint = ...;
# Enable font hinting
# fonts.fontconfig.hinting.enable = ...;
# Hintstyle is the amount of font reshaping done to line up to the grid
# fonts.fontconfig.hinting.style = ...;
# Include the user configuration from ~/.config/fontconfig/fonts.conf or ~/.config/fontcon
# fonts.fontconfig.includeUserConf = ...;
# System-wide customization file contents, has higher priority than defaultFonts settings
# fonts.fontconfig.localConf = ...;
# Which package to use
# fonts.fontconfig.package = ...;
# FreeType LCD filter
# fonts.fontconfig.subpixel.lcdfilter = ...;
# Subpixel order
# fonts.fontconfig.subpixel.rgba = ...;
# Use embedded bitmaps in fonts like Calibri
# fonts.fontconfig.useEmbeddedBitmaps = ...;

# ---------------- hardware.bluetooth ----------------
# Built-in plugins to disable
# hardware.bluetooth.disabledPlugins = ...;
# Turn on: support for Bluetooth
# hardware.bluetooth.enable = ...;
# Turn on: support for hsphfpd-prototype implementation
# hardware.bluetooth.hsphfpd.enable = ...;
# Set configuration for the input service (/etc/bluetooth/input.conf)
# hardware.bluetooth.input = ...;
# Set configuration for the network service (/etc/bluetooth/network.conf)
# hardware.bluetooth.network = ...;
# Which package to use
# hardware.bluetooth.package = ...;
# Whether to power up the default Bluetooth controller on boot
# hardware.bluetooth.powerOnBoot = ...;
# Set configuration for system-wide bluetooth (/etc/bluetooth/main.conf)
# hardware.bluetooth.settings = ...;

# ---------------- hardware.graphics ----------------
# Whether to enable hardware accelerated graphics drivers
# hardware.graphics.enable = ...;
# On 64-bit systems, whether to also install 32-bit drivers for 32-bit applications (such
# hardware.graphics.enable32Bit = ...;
# Additional packages to add to the default graphics driver lookup path
# hardware.graphics.extraPackages = ...;
# Additional packages to add to 32-bit graphics driver lookup path on 64-bit systems
# hardware.graphics.extraPackages32 = ...;
# The package that provides the default driver set
# hardware.graphics.package = ...;
# The package that provides the 32-bit driver set
# hardware.graphics.package32 = ...;

# ---------------- i18n.inputMethod ----------------
# Turn on: an additional input method type
# i18n.inputMethod.enable = ...;
# Turn on: Gtk2 support
# i18n.inputMethod.enableGtk2 = ...;
# Turn on: Gtk3 support
# i18n.inputMethod.enableGtk3 = ...;
# Deprecated - use type and enable = true instead
# i18n.inputMethod.enabled = ...;
# Enabled Fcitx5 addons
# i18n.inputMethod.fcitx5.addons = ...;
# Ignore the user configures
# i18n.inputMethod.fcitx5.ignoreUserConfig = ...;
# Quick phrases
# i18n.inputMethod.fcitx5.quickPhrase = ...;
# Quick phrase files
# i18n.inputMethod.fcitx5.quickPhraseFiles = ...;
# The addon configures in conf folder in ini format with global sections
# i18n.inputMethod.fcitx5.settings.addons = ...;
# The global options in config file in ini format
# i18n.inputMethod.fcitx5.settings.globalOptions = ...;
# The input method configure in profile file in ini format
# i18n.inputMethod.fcitx5.settings.inputMethod = ...;
# Use the Wayland input method frontend
# i18n.inputMethod.fcitx5.waylandFrontend = ...;
# let enginesDrv = lib.filterAttrs (lib.const lib.isDerivation) pkgs.ibus-engines; engines
# i18n.inputMethod.ibus.engines = ...;
# Replace the IBus panel with another panel
# i18n.inputMethod.ibus.panel = ...;
# Use the Wayland input method frontend
# i18n.inputMethod.ibus.waylandFrontend = ...;
# List of enabled daemon modules
# i18n.inputMethod.kime.daemonModules = ...;
# extra kime configuration
# i18n.inputMethod.kime.extraConfig = ...;
# Color of the indicator icon
# i18n.inputMethod.kime.iconColor = ...;
# The input method method package
# i18n.inputMethod.package = ...;
# Select the enabled input method
# i18n.inputMethod.type = ...;
# selected UIM toolbar
# i18n.inputMethod.uim.toolbar = ...;

# ---------------- networking.firewall ----------------
# Additional shell commands executed as part of the firewall initialisation script
# networking.firewall.extraCommands = ...;
# Additional nftables rules to be appended to the forward-allow chain
# networking.firewall.extraForwardRules = ...;
# Additional nftables rules to be appended to the input-allow chain
# networking.firewall.extraInputRules = ...;
# Additional nftables rules to be appended to the rpfilter-allow chain
# networking.firewall.extraReversePathFilterRules = ...;
# Additional shell commands executed as part of the firewall shutdown script
# networking.firewall.extraStopCommands = ...;

# ---------------- networking.networkmanager ----------------
# A list of name servers that should be appended to the ones configured in NetworkManager
# networking.networkmanager.appendNameservers = ...;
# Configuration for the connection section of NetworkManager.conf
# networking.networkmanager.connectionConfig = ...;
# Which program (or internal library) should be used for DHCP
# networking.networkmanager.dhcp = ...;
# A list of scripts which will be executed in response to network events
# networking.networkmanager.dispatcherScripts = ...;
# Set the DNS (resolv.conf) processing mode
# networking.networkmanager.dns = ...;
# Whether to use NetworkManager to obtain an IP address and other configuration for all ne
# networking.networkmanager.enable = ...;
# Files to load as environment file
# networking.networkmanager.ensureProfiles.environmentFiles = ...;
# A list of secrets to provide to NetworkManager by reading their values from configured f
# networking.networkmanager.ensureProfiles.secrets.entries = ...;
# Which package to use
# networking.networkmanager.ensureProfiles.secrets.package = ...;
# A list of name servers that should be inserted before the ones configured in NetworkMana
# networking.networkmanager.insertNameservers = ...;
# Set the default logging verbosity level
# networking.networkmanager.logLevel = ...;
# Which package to use
# networking.networkmanager.package = ...;
# List of plugin packages to install
# networking.networkmanager.plugins = ...;
# Configuration added to the generated NetworkManager.conf, note that you can overwrite se
# networking.networkmanager.settings = ...;
# List of interfaces that will not be managed by NetworkManager
# networking.networkmanager.unmanaged = ...;
# Specify the Wi-Fi backend used for the device
# networking.networkmanager.wifi.backend = ...;
# Whether to enable Wi-Fi power saving
# networking.networkmanager.wifi.powersave = ...;
# Whether to enable MAC address randomization of a Wi-Fi device during scanning
# networking.networkmanager.wifi.scanRandMacAddress = ...;

# ---------------- nix.gc ----------------
# Automatically run the garbage collector at a specific time
# nix.gc.automatic = ...;
# How often or when garbage collection is performed
# nix.gc.dates = ...;
# Options given to nix-collect-garbage(https://nixos.org/manual/nix/stable/command-ref/nix
# nix.gc.options = ...;
# Takes a boolean argument
# nix.gc.persistent = ...;
# Add a randomized delay before each garbage collection
# nix.gc.randomizedDelaySec = ...;

# ---------------- nix.optimise ----------------
# Automatically run the nix store optimiser at a specific time
# nix.optimise.automatic = ...;
# Specification (in the format described by systemd.time(7)) of the time at which the opti
# nix.optimise.dates = ...;
# Takes a boolean argument
# nix.optimise.persistent = ...;
# Add a randomized delay before the optimizer will run
# nix.optimise.randomizedDelaySec = ...;

# ---------------- powerManagement.bootCommands ----------------
# Commands executed only once after initial boot
# powerManagement.bootCommands = ...;

# ---------------- powerManagement.cpuFreqGovernor ----------------
# Configure the governor used to regulate the frequency of the available CPUs
# powerManagement.cpuFreqGovernor = ...;

# ---------------- powerManagement.cpufreq ----------------
# The maximum frequency the CPU will use
# powerManagement.cpufreq.max = ...;
# The minimum frequency the CPU will use
# powerManagement.cpufreq.min = ...;

# ---------------- powerManagement.enable ----------------
# Whether to enable power management
# powerManagement.enable = ...;

# ---------------- powerManagement.powerDownCommands ----------------
# Commands executed when the machine powers down
# powerManagement.powerDownCommands = ...;

# ---------------- powerManagement.powerUpCommands ----------------
# Commands executed when the machine powers up
# powerManagement.powerUpCommands = ...;

# ---------------- powerManagement.powertop ----------------
# Turn on: powertop auto tuning on startup
# powerManagement.powertop.enable = ...;
# Shell commands executed after powertop is started
# powerManagement.powertop.postStart = ...;
# Shell commands executed before powertop is started
# powerManagement.powertop.preStart = ...;

# ---------------- powerManagement.resumeCommands ----------------
# Commands executed after the system resumes from suspend-to-RAM
# powerManagement.resumeCommands = ...;

# ---------------- powerManagement.scsiLinkPolicy ----------------
# SCSI link power management policy
# powerManagement.scsiLinkPolicy = ...;

# ---------------- security.polkit ----------------
# Specifies which users are considered “administrators”, for those actions that require th
# security.polkit.adminIdentities = ...;
# Turn on: polkit
# security.polkit.enable = ...;
# Turn on: the setuid pkexec wrapper
# security.polkit.enablePkexecWrapper = ...;
# List of arguments to pass to the polkitd executable
# security.polkit.extraArgs = ...;
# Any polkit rules to be added to config (in JavaScript ;-)
# security.polkit.extraConfig = ...;
# Which package to use
# security.polkit.package = ...;
# Options for polkitd
# security.polkit.settings = ...;

# ---------------- security.sudo ----------------
# This string contains the contents of the sudoers file
# security.sudo.configFile = ...;
# Options used for the default rules, granting root and the wheel group permission to run
# security.sudo.defaultOptions = ...;
# Whether to enable the sudo command, which allows non-root users to execute commands as r
# security.sudo.enable = ...;
# Only allow members of the wheel group to execute sudo by setting the executable's permis
# security.sudo.execWheelOnly = ...;
# Extra configuration text appended to sudoers
# security.sudo.extraConfig = ...;
# Define specific rules to be in the sudoers file
# security.sudo.extraRules = ...;
# Whether to preserve the TERMINFO and TERMINFO_DIRS environment variables, for root and t
# security.sudo.keepTerminfo = ...;
# Which package to use
# security.sudo.package = ...;
# Whether users of the wheel group must provide a password to run commands as super user v
# security.sudo.wheelNeedsPassword = ...;

# ---------------- time.hardwareClockInLocalTime ----------------
# If set, keep the hardware clock in local time instead of UTC
# time.hardwareClockInLocalTime = ...;

# ---------------- time.timeZone ----------------
# The time zone used when displaying times and dates
# time.timeZone = ...;

# ---------------- virtualisation.libvirtd ----------------
# List of bridge devices that can be used by qemu:///session
# virtualisation.libvirtd.allowedBridges = ...;
# Turn on: exposing libvirtd APIs over D-Bus
# virtualisation.libvirtd.dbus.enable = ...;
# Which package to use
# virtualisation.libvirtd.dbus.package = ...;
# This option enables libvirtd, a daemon that manages virtual machines
# virtualisation.libvirtd.enable = ...;
# Extra contents appended to the libvirtd configuration file, libvirtd.conf
# virtualisation.libvirtd.extraConfig = ...;
# Extra command line arguments passed to libvirtd on startup
# virtualisation.libvirtd.extraOptions = ...;
# The backend used to setup virtual network firewall rules
# virtualisation.libvirtd.firewallBackend = ...;
# Hooks related options
# virtualisation.libvirtd.hooks = ...;
# libvirt NSS module options
# virtualisation.libvirtd.nss = ...;
# Specifies the action to be done to / on the guests when the host boots
# virtualisation.libvirtd.onBoot = ...;
# When shutting down / restarting the host what method should be used to gracefully halt t
# virtualisation.libvirtd.onShutdown = ...;
# Which package to use
# virtualisation.libvirtd.package = ...;
# Number of guests that will be shutdown concurrently, taking effect when onShutdown is se
# virtualisation.libvirtd.parallelShutdown = ...;
# QEMU related options
# virtualisation.libvirtd.qemu = ...;
# Number of seconds we're willing to wait for a guest to shut down
# virtualisation.libvirtd.shutdownTimeout = ...;
# Whether to configure OpenSSH to use the SSH Proxy(https://libvirt.org/ssh-proxy.html)
# virtualisation.libvirtd.sshProxy = ...;
# Number of seconds to wait between each guest start
# virtualisation.libvirtd.startDelay = ...;

# ---------------- virtualisation.waydroid ----------------
# Turn on: Waydroid
# virtualisation.waydroid.enable = ...;
# Which package to use
# virtualisation.waydroid.package = ...;

# ---------------- xdg.portal ----------------
# Sets which portal backend should be used to provide the implementation for the requested
# xdg.portal.config = ...;
# List of packages that provide XDG desktop portal configuration, usually in the form of s
# xdg.portal.configPackages = ...;
# Turn on: xdg desktop integration(https://github.com/flatpak/xdg-desktop-portal)
# xdg.portal.enable = ...;
# List of additional portals to add to path
# xdg.portal.extraPortals = ...;
# Turn on
# xdg.portal.lxqt.enable = ...;
# Extra Qt styles that will be available to the lxqt.xdg-desktop-portal-lxqt
# xdg.portal.lxqt.styles = ...;
# Turn on
# xdg.portal.wlr.enable = ...;
# Configuration for xdg-desktop-portal-wlr
# xdg.portal.wlr.settings = ...;
# Sets environment variable NIXOS_XDG_OPEN_USE_PORTAL to 1 This will make xdg-open use the
# xdg.portal.xdgOpenUsePortal = ...;

# ---------------- zramSwap.algorithm ----------------
# Compression algorithm
# zramSwap.algorithm = ...;

# ---------------- zramSwap.enable ----------------
# Enable in-memory compressed devices and swap space provided by the zram kernel module
# zramSwap.enable = ...;

# ---------------- zramSwap.memoryMax ----------------
# Maximum total amount of memory (in bytes) that can be stored in the zram swap devices
# zramSwap.memoryMax = ...;

# ---------------- zramSwap.memoryPercent ----------------
# Maximum total amount of memory that can be stored in the zram swap devices (as a percent
# zramSwap.memoryPercent = ...;

# ---------------- zramSwap.priority ----------------
# Priority of the zram swap devices
# zramSwap.priority = ...;

# ---------------- zramSwap.swapDevices ----------------
# Number of zram devices to be used as swap, recommended is 1
# zramSwap.swapDevices = ...;

# ---------------- zramSwap.writebackDevice ----------------
# Write incompressible pages to this device, as there's no gain from keeping them in RAM
# zramSwap.writebackDevice = ...;
