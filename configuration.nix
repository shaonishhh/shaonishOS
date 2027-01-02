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

      # nixtopsy: the author's ready-made binary, only re-pointed at system libraries
      nixtopsyBin = pkgs.stdenvNoCC.mkDerivation {
        pname = "nixtopsy";
        version = "0.2.0";
        # builtins.fetchurl, because the binary mentions store paths and pkgs.fetchurl rejects that
        src = builtins.fetchurl {
          url = "https://github.com/amaanq/nixtopsy/releases/download/v0.2.0/nixtopsy-linux-amd64";
          sha256 = "d4cb662fc938964d56cfc5252bb596a87f60b355fab8852b9313d69297668dc3";
        };
        dontUnpack = true;
        dontStrip = true;
        nativeBuildInputs = [ pkgs.autoPatchelfHook ];
        buildInputs = [ pkgs.stdenv.cc.cc.lib ];
        installPhase = "install -Dm755 $src $out/bin/nixtopsy";
      };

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
          # NEEDS-BUILD, switched off:
          # (gnuplot.override { withQt = true; })
          gnuplot_qt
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
          # NEEDS-BUILD, switched off:
          # inputs.pixprint.packages.${system}.default
          # inputs.rsakura.packages.${system}.default
          # NEEDS-BUILD, switched off:
          # inputs.nixtopsy.packages.${system}.nixtopsy
          nixtopsyBin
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

      # ----- Floating TUI apps -----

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
        # NEEDS-BUILD, switched off:
        # package = pkgs.eza.overrideAttrs (o: {
        #   doCheck = false;
        #   patches = (o.patches or [ ]) ++ [
        #     (pkgs.fetchpatch {
        #       name = "eza-custom-icons";
        #       url = "https://gist.githubusercontent.com/preprocessor/e118a8826eab364a16bb8727c03556a9/raw/e072dd188f464f86eb12610f3619fe273fce4bc2/eza-custom-icons.patch";
        #       hash = "sha256-UxzwkDL+V6vMJr0UnFTJbGBhocDVX30hInVyP+xZbA4=";
        #     })
        #   ];
        # });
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
                run = "wall-set %s1";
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
      # NEEDS-BUILD, switched off:
      # (pkgs.openbangla-keyboard.override {
      #   withFcitx5Support = true;
      #   withIbusSupport = false;
      # })
      pkgs.fcitx5-openbangla-keyboard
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
    nix.settings.extra-substituters = [
      "https://cache.forall.systems"
      "https://noctalia.cachix.org"
    ];
    nix.settings.extra-trusted-public-keys = [
      "cache.forall.systems:5PmD7QO4MSF8YgyRZtkSGXRDo96H3bybIf2SsQh8ScI="
      "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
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

          choice=$(printf '%s\n' Search "NixOS Packages" YouTube "Arch Wiki" | menu "Where?") || exit 0

          case "$choice" in
            Search) url="https://search.brave.com/search?q=" ;;
            "NixOS Packages") url="https://search.nixos.org/packages?channel=26.11&query=" ;;
            YouTube) url="https://www.youtube.com/results?search_query=" ;;
            "Arch Wiki") url="https://wiki.archlinux.org/index.php?search=" ;;
            *) exit 0 ;;
          esac
                    query=$(menu "Search:" </dev/null) || exit 0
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
      - Super+Space       launcher
      - Super+Comma       settings
      - Super+Shift+4     screenshot
      - Super+Alt+W       web search menu
      - Super+Z         live zoom on or off
      - Super+Y         Yazi open or close

      ## Typing languages
      - Ctrl+Space      switch typing on or off
      - Super+Alt+Space   next language
      - Super+Alt+E       English
      - Super+Alt+B       Bangla
      - Super+Alt+J       Japanese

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

  # ===== Keys: frosted keybinding cheat sheet (Super+/) =====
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
            "Super Z"
            "Zoom screen"
          ]
          [
            "Super R"
            "Cycle widths"
          ]
          [
            "Super F"
            "Full width"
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
            "Wallpaper"
          ]
          [
            "Super - / ="
            "Narrower / wider"
          ]
          [
            "Super Shift X / C"
            "Zoom in / out"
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
            "Quit Mango"
          ]
          [
            "Super Shift P"
            "Colour picker"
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
      };
    };

  # ===== Copied in from y-jar/nix-config =====
  # screen-zoom.patch (gzip + base64)
  herZoomPatch = ''
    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
  '';

  # switcher-warp.patch (gzip + base64)
  herWarpPatch = ''
    H4sIAAAAAAAC/31T226jMBB9Dl8x6korCLdGoWn3VmW1H2I5xoC14EH2EFpV/fcdLq2qahMezHDm
    zPFwxi5NVUGa1oZA5t6p3I+GVKPde5ApOF3KBMaW+gmqcl8q+XCXZWWhVHV3r2B3e3soiiBN08u6
    QRzHV7SPR0iL5ABxkdzD8RjAF2NVO5Qabjppa8x5lbXOVWu0pay5ucjo0BpCd41Chlqddtp7/kpP
    cibHn8nG9gPlPRpL+pPcT6+01dVTTs+99vnYOjEjWfP4kcX4B4Zs+0aKDktTGe3EeXeVrbBFJ5aG
    O/7llT/5tD88TE7tD9+S3Y7NgjOaEt7M5MquMyQWp8I/8wu2pCJ4CWCzWXBxNnoUaMVqV/g1/O3q
    6CUbDPyCWpMgWXtRGefnMCSVPk5Q9JoAuUEnk9b8AMCUZKElE/3g1LpLhWrwXJvAjuF4k2+hk9wm
    UKMBeXEwU6CX1HgIT3zGMmavY1bRd2jQooNRul6owXmOPbISbMG32PfPq0CJ2oNFAk9atit4kuov
    EM67jSyNIwx8iN0MeJKtXpRW4R69IYMWnKkbviMVDx5kSynJUwbbnMmmglChrUydTS0thREnNutB
    EXOnhG/+s+/sx2sAwX/HFE7gNJl//u4PgpwDAAA=
  '';

  # stream-privacy.patch (gzip + base64)
  herPrivacyPatch = ''
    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
    OBgoC6TIHNT6TbAfg7snw/H/AAFDZeMaZQAA
  '';

  # wlroots-capture-privacy.patch (gzip + base64)
  herWlrootsPatch = ''
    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
  '';

  # shaonishos-shot.sh
  shaonishosShotScript = ''
    #!/usr/bin/env bash
    # shaonishos-shot wayland screenshot tool (grim + slurp + swayimg)
    # Usage: shaonishos-shot [region|screen|window]
    # Saves to ~/Pictures/Screenshots with a date/timestamp filename.
    # Also copies the shot to the clipboard (via wl-copy).
    set -eu

    # Single instance: spamming the bind must not stack freeze overlays and slurp
    # dim layers. Re-exec under `flock -o` so no descendant can inherit the lock
    # fd; wl-copy forks a daemon that would otherwise hold it after we exit.
    lock="''${XDG_RUNTIME_DIR:-/tmp}/shaonishos-shot.lock"
    if [ "''${SHAONISHOS_SHOT_LOCKED:-0}" != 1 ] && command -v flock >/dev/null 2>&1; then
      SHAONISHOS_SHOT_LOCKED=1 exec flock -n -o "$lock" bash "$0" "$@"
    fi

    SHOT_DIR="$HOME/Pictures/Screenshots"
    mkdir -p "$SHOT_DIR"
    TS="$(date +'%Y-%m-%d_%H-%M-%S')"
    OUT="$SHOT_DIR/shot_''${TS}.png"

    mode="''${1:-region}"
    freeze=""
    viewer=""

    stop_viewer() {
      if [ -n "$viewer" ]; then
        kill "$viewer" 2>/dev/null || true
        wait "$viewer" 2>/dev/null || true
        viewer=""
      fi
    }

    cleanup_freeze() {
      stop_viewer
      if [ -n "$freeze" ]; then
        rm -f "$freeze"
        freeze=""
      fi
    }

    # Drag a region on the live screen and capture it directly (legacy path).
    live_region() {
      local geo
      # transparent outline (no blue border), dimmed backdrop; settle before grim
      # so slurp's overlay can't be captured into the shot.
      geo="$(slurp -b '#1e1e2e80' -c '#00000000')" || exit 0
      [ -n "$geo" ] || exit 0
      sleep 0.08
      grim -g "$geo" "$OUT"
    }

    # Freeze the cursor's monitor first, drag the selection on the frozen frame,
    # then crop from that file. The frame is a still image served by swayimg in
    # fullscreen, so a late selection always shows the moment the key was pressed.
    freeze_region() {
      local mon geom mx my geo xy wh x y w h dims mw mh
      mon="$(mmsg get cursorpos 2>/dev/null | jq -r '.monitor // empty' 2>/dev/null || true)"
      if [ -z "$mon" ] || ! command -v swayimg >/dev/null 2>&1; then
        live_region
        return
      fi
      geom="$(mmsg get all-monitors 2>/dev/null \
        | jq -r --arg n "$mon" '.monitors[] | select(.name == $n) | "\(.x) \(.y)"' 2>/dev/null \
        | head -n1 || true)"
      case "$geom" in
        *' '*)
          mx="''${geom%% *}"
          my="''${geom##* }"
          ;;
        *)
          live_region
          return
          ;;
      esac
      freeze="$(mktemp "''${XDG_RUNTIME_DIR:-''${TMPDIR:-/tmp}}/shaonishos-shot-freeze-XXXXXX.png")"
      trap cleanup_freeze EXIT
      trap 'exit 130' INT
      trap 'exit 143' TERM
      trap 'exit 129' HUP
      # -s 1 captures the monitor in logical pixels, matching slurp's coordinates.
      grim -o "$mon" -s 1 "$freeze"
      # swayimg 4.x: -f fullscreen, -c section.key=value overrides; -a gives the
      # window a stable app_id so mango rule.conf can keep it floating.
      swayimg -f -a shaonishos-shot-freeze -c 'info.show=no' "$freeze" >/dev/null 2>&1 &
      viewer=$!
      sleep 0.15
      geo="$(slurp -b '#1e1e2e80' -c '#00000000')" || exit 0
      [ -n "$geo" ] || exit 0
      stop_viewer
      xy="''${geo%% *}"
      wh="''${geo##* }"
      x="''${xy%%,*}"
      y="''${xy##*,}"
      w="''${wh%%x*}"
      h="''${wh##*x}"
      dims="$(magick identify -format '%w %h' "$freeze")"
      mw="''${dims%% *}"
      mh="''${dims##* }"
      # The freeze only holds this monitor's pixels; a selection off it has no shot.
      if [ "$x" -lt "$mx" ] || [ "$y" -lt "$my" ] \
        || [ $((x + w)) -gt $((mx + mw)) ] || [ $((y + h)) -gt $((my + mh)) ]; then
        exit 0
      fi
      magick "$freeze" -crop "''${w}x''${h}+$((x - mx))+$((y - my))" +repage "$OUT"
    }

    case "$mode" in
      region)
        freeze_region
        ;;
      screen)
        grim "$OUT"
        ;;
      window)
        # geometry of the focused window via mango IPC (fallback: full screen).
        # uses `jq` to build a grim "x,y WxH" string (same WxH as screen on failure).
        geo="$(mmsg get focusing-client 2>/dev/null \
          | jq -r '"\(.x),\(.y) \(.width)x\(.height)"' 2>/dev/null || true)"
        if [[ -n "$geo" && "$geo" != "null" ]]; then
          grim -g "$geo" "$OUT"
        else
          grim "$OUT"
        fi
        ;;
      *)
        echo "usage: shaonishos-shot [region|screen|window]" >&2
        exit 1
        ;;
    esac

    # copy to clipboard as PNG
    wl-copy --type image/png < "$OUT"

    notify-send "Screenshot" "Saved to $OUT (copied to clipboard)" -i camera-photo 2>/dev/null || true
  '';

  # shaonishos-rec.sh
  shaonishosRecScript = ''
    #!/usr/bin/env bash
    set -eu

    # shaonishos-rec: wayland screen recording toggle (wf-recorder).
    # Usage:
    #   shaonishos-rec            # toggle: start a region recording, or stop if running
    #   shaonishos-rec region     # start a slurp region recording
    #   shaonishos-rec screen     # start a full-screen recording
    #   shaonishos-rec stop       # stop any running recording
    # Env:
    #   SHAONISHOS_REC_DIR  output directory (default: ~/Videos/recordings)
    #   SHAONISHOS_REC_MIC=1 also capture the default microphone

    OUT_DIR="''${SHAONISHOS_REC_DIR:-$HOME/Videos/recordings}"
    PIDFILE="''${XDG_RUNTIME_DIR:-/tmp}/shaonishos-rec.pid"
    TS="$(date +'%Y-%m-%d_%H-%M-%S')"

    running() {
      [ -f "$PIDFILE" ] || return 1
      local pid
      pid="$(cat "$PIDFILE" 2>/dev/null || true)"
      [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null
    }

    stop() {
      if running; then
        kill -INT "$(cat "$PIDFILE")" 2>/dev/null || true
        rm -f "$PIDFILE"
        notify-send "Recording" "Stopped -> $OUT_DIR" -i media-record 2>/dev/null || true
      else
        rm -f "$PIDFILE"
        notify-send "Recording" "Nothing to stop" -i media-record 2>/dev/null || true
      fi
    }

    start() {
      local mode="''${1:-region}"
      local -a args=()
      mkdir -p "$OUT_DIR"
      local out="$OUT_DIR/rec_''${TS}.mkv"

      case "$mode" in
        region)
          local geo
          geo="$(slurp -b '#00000000' -c '#1c1c1c')" || exit 1
          args=(-g "$geo")
          ;;
        screen) : ;;
        *)
          echo "shaonishos-rec: unknown mode '$mode'" >&2
          exit 1
          ;;
      esac

      local -a cmd=(wf-recorder -f "$out" "''${args[@]}")
      if [ "''${SHAONISHOS_REC_MIC:-0}" = "1" ]; then
        cmd+=(--audio="$(pactl get-default-source)")
      fi

      "''${cmd[@]}" >/dev/null 2>&1 &
      echo $! >"$PIDFILE"
      notify-send "Recording ($mode)" "-> $out" -i media-record 2>/dev/null || true
    }

    case "''${1:-toggle}" in
      toggle)
        if running; then stop; else start region; fi
        ;;
      region | screen) start "$1" ;;
      stop) stop ;;
      -h | --help) sed -n '3,12p' "$0" ;;
      *)
        echo "usage: shaonishos-rec [toggle|region|screen|stop]" >&2
        exit 1
        ;;
    esac
  '';

  # shaonishos-layout.sh
  shaonishosLayoutScript = ''
    #!/usr/bin/env bash
    # shaonishos-layout toggle the focused tag's layout between scroller <-> vertical_scroller.
    # Uses mango IPC (mmsg); must run inside the mango session (env inherited from `spawn`).
    # Bind: SUPER+CTRL+Slash  (SUPER+Slash sets scroller directly)
    set -eu

    if ! command -v mmsg >/dev/null 2>&1; then
      echo "shaonishos-layout: mmsg not found are you in a mango session?" >&2
      exit 1
    fi

    mon="$(mmsg get cursorpos 2>/dev/null | jq -r '.monitor // empty')"
    [ -n "$mon" ] || mon="$(mmsg get all-monitors 2>/dev/null | jq -r '.[0].name // empty')"
    [ -n "$mon" ] || { echo "shaonishos-layout: could not determine monitor" >&2; exit 1; }

    # layout symbol of the first active tag on the cursor monitor (layout = tag-rule symbol, e.g. S/VS)
    sym="$(mmsg get tags "$mon" 2>/dev/null | jq -r '[.tags[] | select(.is_active == true)][0].layout // empty')"
    [ -n "$sym" ] || sym="$(mmsg get all-tags 2>/dev/null | jq -r --arg mon "$mon" '[.all_tags[] | select(.monitor == $mon or .monitor.name == $mon) | .tags[] | select(.is_active == true)][0].layout // empty')"

    # map symbol -> layout name (get layouts wraps in {layouts:[...]})
    name="$(mmsg get layouts 2>/dev/null | jq -r --arg s "$sym" '[.layouts[] | select(.symbol == $s)][0].name // empty' | head -n1)"
    [ -n "$name" ] || name=scroller

    if [ "$name" = "vertical_scroller" ]; then
      target=scroller
    else
      target=vertical_scroller
    fi

    mmsg dispatch setlayout,"$target"
  '';

  # shaonishos-binds.sh
  shaonishosBindsScript = ''
    #!/usr/bin/env bash
    # shaonishos-binds mango keybind cheat sheet in a floating foot window.
    # Parses ~/.config/mango/config.conf into a sectioned "key -> action" table.
    # Bind: SUPER+SHIFT+Slash ("?"). Close: press any key (or q) inside the window.
    set -eu

    binds="''${SHAONISHOS_BINDS_BINDS:-$HOME/.config/mango/config.conf}"

    if [ ! -f "$binds" ]; then
      echo "shaonishos-binds: no binds file at $binds" >&2
      exit 1
    fi

    table="$(awk '
      function header(h) {
        sub(/^[ \t]*#[ \t]*/, "", h)          # drop "#" and following space
        gsub(/^[ \t]*[=+\-]+/, "", h)         # drop leading dashes/equals
        sub(/[ \t]*[=+\-]+[ \t]*$/, "", h)    # drop trailing dashes/equals
        sub(/[ \t]+$/, "", h)                 # drop trailing spaces
        if (h != "") printf "\n\033[1;36m%s\033[0m\n", h
      }
      /^[ \t]*#[ \t]*[=+\-]+/ { header($0); next }
      /^[ \t]*#/ { next }
      /^[ \t]*$/ { last=0; next }
      /^[ \t]*(bind|mousebind|axisbind|gesturebind)/ {
        sub(/[ \t]+#.*$/, "")                 # drop trailing inline comments
        eq = index($0, "=")
        if (eq == 0) next
        lhs = substr($0, 1, eq - 1)
        rhs = substr($0, eq + 1)
        n = split(rhs, f, ",")
        if (n < 3) next
        printf "  \033[1;33m%-26s\033[0m %s\n", f[1] "+" f[2], f[3] (n >= 4 ? "," f[4] : "") (n >= 5 ? "," f[5] : "")
        next
      }
    ' "$binds")"
    [ -n "$table" ] || table="no binds found in $binds"

    export SHAONISHOS_BINDS_TABLE="$table"
    exec kitty --class=shaonishos-binds -T keybinds bash -c 'printf "%s\n" "$SHAONISHOS_BINDS_TABLE"; echo; printf "  \e[2m[ press any key to close ]\e[0m\n"; read -r -n1 _'
  '';

  # shaonishos-ytdl.sh
  shaonishosYtdlScript = ''
    #!/usr/bin/env bash
    set -eu

    # --[colors]--
    R='\033[0;31m' G='\033[0;32m' Y='\033[1;33m' C='\033[0;36m' N='\033[0m'

    # --[defaults]--
    QUALITY="best"
    FORCE_AUDIO=false
    URL=""

    # --[args]--
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --best)  QUALITY="best"; shift ;;
            --1080)  QUALITY="1080"; shift ;;
            --720)   QUALITY="720"; shift ;;
            --audio) FORCE_AUDIO=true; shift ;;
            -h|--help)
                echo "Usage: shaonishos-ytdl [OPTIONS] <URL>"
                echo ""
                echo "Options:"
                echo "  --best    Best available quality (default)"
                echo "  --1080    Cap at 1080p"
                echo "  --720     Cap at 720p"
                echo "  --audio   Audio only (mp3)"
                exit 0 ;;
            *)       URL="$1"; shift ;;
        esac
    done

    if [[ -z "$URL" ]]; then
        echo -e "''${C}Paste a YouTube URL:''${N}"
        read -r URL
    fi

    if [[ ! "$URL" =~ ^https?:// ]]; then
        echo -e "''${R}Error:''${N} Invalid URL. Make sure to quote it:"
        echo -e "  ''${Y}dl \"https://youtube.com/playlist?list=...\"''${N}"
        exit 1
    fi

    # --[helpers]--
    sanitize() {
        echo "$1" | sed 's/[\/\\:*?"<>|]/-/g' | sed 's/  */ /g' | sed 's/^ *//;s/ *$//'
    }

    detect_season() {
        local title="$1"
        local num
        num=$(echo "$title" | grep -oP '(?i)(?:season|s)\s*(\d+)' | grep -oP '\d+' | head -1)
        if [[ -n "$num" ]]; then
            printf "S%02d" "$num"
        else
            echo "S01"
        fi
    }

    quality_fmt() {
        if $FORCE_AUDIO; then
            echo "bestaudio/best"
        else
            case "$QUALITY" in
                best) echo "bestvideo+bestaudio/best" ;;
                1080) echo "bestvideo[height<=1080]+bestaudio/best[height<=1080]/best" ;;
                720)  echo "bestvideo[height<=720]+bestaudio/best[height<=720]/best" ;;
                video-only) echo "bestvideo/best" ;;
            esac
        fi
    }

    dl_video() {
        local url="$1" out="$2" fmt="$3"
        yt-dlp -o "$out" -f "$fmt" \
            --embed-thumbnail --embed-metadata \
            --embed-subs --sub-langs "en,en-US,ja" \
            --convert-subs srt \
            --no-overwrites \
            "$url"
    }

    # --[main]--
    PLAYLIST_TITLE=$(yt-dlp --flat-playlist --print "%(playlist_title)s" "$URL" 2>/dev/null | head -1)
    ITEM_COUNT=$(yt-dlp --flat-playlist --print "%(playlist_count)s" "$URL" 2>/dev/null | head -1)

    if [[ -z "$ITEM_COUNT" || "$ITEM_COUNT" == "NA" || "$ITEM_COUNT" -le 1 ]]; then
        VID_TITLE=$(yt-dlp --print "%(title)s" "$URL" 2>/dev/null | head -1)
        echo -e "''${G}Video:''${N} $VID_TITLE"

        FMT_CHOICE=$(echo -e "🎬 Video\n🎵 Audio only\n🖼  Only video" \
            | fzf --prompt="Format > " --height=8 --reverse \
            || echo "🎬 Video")

        case "$FMT_CHOICE" in
            *"Audio"*) FORCE_AUDIO=true;;
            *"Only video"*) QUALITY="video-only";;
        esac

        dl_video "$URL" "$HOME/Downloads/%(title)s.%(ext)s" "$(quality_fmt)"
        echo -e "''${G}Done!''${N} Saved to ~/Downloads/"
        exit 0
    fi

    echo -e "''${C}Playlist:''${N} $PLAYLIST_TITLE ($ITEM_COUNT items)"

    # --[type select]--
    TYPE_MSG=$(echo -e "🎬 Series\n🎵 Music\n📋 Generic" \
        | fzf --prompt="Content type > " --height=10 --reverse \
            --header="How should this be formatted?" \
        || echo "📋 Generic")

    # --[quality select]--
    if ! $FORCE_AUDIO; then
        QUALITY_MSG=$(echo -e "⭐ Best quality\n📺 1080p\n🖥  720p\n🎵 Audio only" \
            | fzf --prompt="Quality > " --height=10 --reverse \
                --header="Select quality:" \
            || echo "⭐ Best quality")

        case "$QUALITY_MSG" in
            *"1080"*)  QUALITY="1080" ;;
            *"720"*)   QUALITY="720" ;;
            *"Audio"*) FORCE_AUDIO=true ;;
            *)         QUALITY="best" ;;
        esac
    fi

    # --[folder name]--
    DEFAULT_FOLDER=$(sanitize "$PLAYLIST_TITLE")
    echo -e "''${C}Download folder:''${N} ~/Downloads/$DEFAULT_FOLDER"
    echo -ne "''${Y}Press Enter to confirm, or type a custom name:''${N} "
    read -r CUSTOM
    FOLDER_NAME=$( [[ -n "$CUSTOM" ]] && sanitize "$CUSTOM" || echo "$DEFAULT_FOLDER" )

    # --[download]--
    DL_DIR="$HOME/Downloads/$FOLDER_NAME"
    mkdir -p "$DL_DIR"
    FMT=$(quality_fmt)

    case "$TYPE_MSG" in
        *"Series")
            SEASON=$(detect_season "$PLAYLIST_TITLE")
            echo -e "''${G}Downloading series:''${N} $PLAYLIST_TITLE [$SEASON]"
            dl_video "$URL" "$DL_DIR/''${SEASON}%(playlist_index)02d - %(title)s.%(ext)s" "$FMT"
            ;;
        *"Music")
            FORCE_AUDIO=true
            FMT="bestaudio/best"
            echo -e "''${G}Downloading album:''${N} $PLAYLIST_TITLE"
            dl_video "$URL" "$DL_DIR/%(playlist_index)02d - %(title)s.%(ext)s" "$FMT"
            # convert to mp3
            for f in "$DL_DIR"/*.webm "$DL_DIR"/*.m4a "$DL_DIR"/*.opus; do
                [[ -f "$f" ]] && ffmpeg -i "$f" -q:a 0 "''${f%.*}.mp3" -y && rm "$f" 2>/dev/null || true
            done
            ;;
        *)
            echo -e "''${G}Downloading playlist:''${N} $PLAYLIST_TITLE"
            dl_video "$URL" "$DL_DIR/%(playlist_index)02d - %(title)s.%(ext)s" "$FMT"
            ;;
    esac

    echo -e "''${G}Done!''${N} Saved to ~/Downloads/$FOLDER_NAME/"
  '';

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

      # Super+Y opens Yazi, pressing it again closes it
      wmYazi = pkgs.writeShellScriptBin "yazi-toggle" ''
        ${pkgs.procps}/bin/pkill -f 'class=[y]azi-explorer' || exec kitty --class=yazi-explorer -e yazi "$HOME"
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
        case "$im" in
          openbangla) name="বাংলা (OpenBangla)" ;;
          mozc) name="日本語 (Japanese)" ;;
          *) name="English (US)" ;;
        esac
        fcitx5-remote -s "$im"
        ${pkgs.libnotify}/bin/notify-send -t 1500 -h string:x-canonical-private-synchronous:lang "Keyboard" "$name"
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
        animation_duration_move=200
        animation_duration_open=150
        animation_duration_tag=200
        animation_duration_close=150
        animation_duration_focus=150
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
        window_rule=is_floating:1,width:900,height:600,app_id:^nmtui$
        layer_rule=layer_name:^selection$,no_animation:1,no_blur:1

        # apps
        bind=SUPER,space,spawn,rofi -show drun
        bind=SUPER,Return,spawn,kitty
        bind=SUPER,t,spawn,kitty
        bind=SUPER,b,spawn,google-chrome-stable
        bind=SUPER,e,spawn,luciole
        bind=SUPER,y,spawn,yazi-toggle
        bind=SUPER+ALT,w,spawn,web-search
        bind=SUPER,slash,spawn,keys
        bind=SUPER+SHIFT,p,spawn,hyprpicker -a

        # shell
        bind=SUPER,s,spawn,control-menu
        bind=SUPER,p,spawn,power-menu
        bind=SUPER,w,spawn,wall-pick
        bind=SUPER+ALT,c,spawn,clip-pick
        bind=SUPER,comma,spawn,control-menu
        bind=SUPER+CTRL,q,spawn,lock
        bind=SUPER+ALT,l,spawn,lock

        # media keys
        bind=NONE,XF86AudioPlay,spawn,playerctl play-pause
        bind=NONE,XF86AudioStop,spawn,playerctl stop
        bind=NONE,XF86AudioPrev,spawn,playerctl previous
        bind=NONE,XF86AudioNext,spawn,playerctl next
        bind=NONE,XF86AudioRaiseVolume,spawn,swayosd-client --output-volume raise
        bind=NONE,XF86AudioLowerVolume,spawn,swayosd-client --output-volume lower
        bind=NONE,XF86AudioMute,spawn,swayosd-client --output-volume mute-toggle
        bind=NONE,XF86AudioMicMute,spawn_shell,wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle
        bind=NONE,XF86MonBrightnessUp,spawn,bright up
        bind=NONE,XF86MonBrightnessDown,spawn,bright down
        bind=SUPER+ALT,Up,spawn,bright up
        bind=SUPER+ALT,Down,spawn,bright down

        # language
        bind=SUPER+ALT,space,spawn,wm-lang next
        bind=SUPER+ALT,e,spawn,wm-lang keyboard-us
        bind=SUPER+ALT,b,spawn,wm-lang openbangla
        bind=SUPER+ALT,j,spawn,wm-lang mozc

        # screenshots
        bind=SUPER+SHIFT,3,spawn,wm-shot screen
        bind=SUPER+SHIFT,4,spawn,wm-shot area
        bind=NONE,Print,spawn,wm-shot area
        bind=CTRL,Print,spawn,wm-shot screen

        # windows
        bind=SUPER,q,killclient
        bind=SUPER,o,toggleoverview
        bind=SUPER+ALT,z,spawn,woomer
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
        bind=SUPER+SHIFT,l,spawn,lock
        bind=SUPER+SHIFT,Left,exchange_client,left
        bind=SUPER+SHIFT,Right,exchange_client,right
        bind=SUPER+SHIFT,Up,exchange_client,up
        bind=SUPER+SHIFT,Down,exchange_client,down
        bind=SUPER+SHIFT,j,spawn,ws-move next
        bind=SUPER+SHIFT,k,spawn,ws-move prev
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

      # ===== Patched Mango: zoom, screen-share shield, Alt-Tab warp =====
      shaonishosMangoZoom =
        { pkgs, lib, ... }:
        let
          unpack =
            name: data:
            pkgs.runCommand name
              {
                inherit data;
                passAsFile = [ "data" ];
              }
              ''
                base64 -di "$dataPath" | gzip -d > $out
              '';

          scenefx = inputs.mango-zoom.inputs.scenefx.packages.${pkgs.stdenv.hostPlatform.system}.default;

          wlrootsPrivacy = pkgs.wlroots_0_20.overrideAttrs (o: {
            patches = (o.patches or [ ]) ++ [
              (unpack "wlroots-capture-privacy.patch" herWlrootsPatch)
            ];
          });

          mangoZoom = pkgs.stdenv.mkDerivation {
            pname = "mango";
            version = "0.18.2-zoom";
            src = inputs.mango-zoom.outPath;
            patches = [
              (unpack "screen-zoom.patch" herZoomPatch)
              (unpack "switcher-warp.patch" herWarpPatch)
              (unpack "stream-privacy.patch" herPrivacyPatch)
            ];
            mesonFlags = [ (lib.mesonEnable "xwayland" true) ];
            nativeBuildInputs = with pkgs; [
              meson
              ninja
              pkg-config
              wayland-scanner
            ];
            buildInputs =
              (with pkgs; [
                libinput
                libxcb
                libxkbcommon
                pcre2
                pango
                cjson
                pixman
                wayland
                wayland-protocols
                libGL
                libdrm
                libx11
                libxcb-wm
                xwayland
              ])
              ++ [
                wlrootsPrivacy
                scenefx
              ];
            passthru.providedSessions = [ "mango" ];
            meta.mainProgram = "mango";
          };

          clean = text: lib.concatMapStringsSep "\n" lib.trim (lib.splitString "\n" text);
        in
        {
          programs.mango.package = mangoZoom;

          home-manager.users.shaonishos.xdg.configFile."mango/config.conf".text = clean ''
            zoom_max=4.0
            zoom_speed=1.0
            bind=SUPER,z,screen_zoom_toggle,0
            bind=SUPER+SHIFT,x,screen_zoom_in,0
            bind=SUPER+SHIFT,c,screen_zoom_out,0
            bind=SUPER+SHIFT,0,screen_zoom_reset,0
            axisbind=SUPER+SHIFT,UP,screen_zoom_in
            axisbind=SUPER+SHIFT,DOWN,screen_zoom_out
            bind=SUPER+CTRL+SHIFT,g,toggleshield
            window_rule=app_id:^org.keepassxc.KeePassXC$,shield_when_capture:1
            window_rule=app_id:^(discord|vesktop),shield_when_capture:1
          '';
        };

    in
    {
      # Built from source on purpose, for live zoom
      imports = [ shaonishosMangoZoom ];
      programs.mango.enable = true;

      environment.systemPackages = [
        wmSession
        wmShot
        wmLang
        wmYazi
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
  # ===== Extra scripts for Mango =====
  shaonishosMangoScripts =
    { pkgs, lib, ... }:
    let
      tool =
        name: script: deps:
        pkgs.writeShellScriptBin name ''
          export PATH=${lib.makeBinPath deps}:$PATH
          exec ${pkgs.bash}/bin/bash ${script} "$@"
        '';

      shaonishos-shot = pkgs.writeText "shaonishos-shot.sh" shaonishosShotScript;
      shaonishos-rec = pkgs.writeText "shaonishos-rec.sh" shaonishosRecScript;
      shaonishos-layout = pkgs.writeText "shaonishos-layout.sh" shaonishosLayoutScript;
      shaonishos-binds = pkgs.writeText "shaonishos-binds.sh" shaonishosBindsScript;
      shaonishos-ytdl = pkgs.writeText "shaonishos-ytdl.sh" shaonishosYtdlScript;

      clean = text: lib.concatMapStringsSep "\n" lib.trim (lib.splitString "\n" text);
    in
    {
      environment.systemPackages = [
        (tool "shaonishos-shot" shaonishos-shot (
          with pkgs;
          [
            grim
            slurp
            swayimg
            imagemagick
            jq
            wl-clipboard
            libnotify
            util-linux
            coreutils
          ]
        ))
        (tool "shaonishos-rec" shaonishos-rec (
          with pkgs;
          [
            wf-recorder
            slurp
            libnotify
            pulseaudio
            coreutils
            gnused
          ]
        ))
        (tool "shaonishos-layout" shaonishos-layout (
          with pkgs;
          [
            jq
            coreutils
          ]
        ))
        (tool "shaonishos-binds" shaonishos-binds (
          with pkgs;
          [
            gawk
            coreutils
          ]
        ))
        (tool "shaonishos-ytdl" shaonishos-ytdl (
          with pkgs;
          [
            yt-dlp
            ffmpeg
            fzf
            gnugrep
            gnused
            coreutils
          ]
        ))
      ];

      home-manager.users.shaonishos.xdg.configFile."mango/config.conf".text = clean ''
        bind=SUPER+SHIFT,s,spawn,shaonishos-shot region
        bind=SUPER+CTRL+SHIFT,s,spawn,shaonishos-shot screen
        bind=SUPER+ALT+SHIFT,s,spawn,shaonishos-shot window
        bind=SUPER+ALT,r,spawn,shaonishos-rec
        bind=SUPER+SHIFT,slash,spawn,shaonishos-binds
        bind=SUPER+CTRL,slash,spawn,shaonishos-layout
        window_rule=is_floating:1,width:0.9,height:0.8,offset_x:0,offset_y:0,app_id:^shaonishos-binds$
        window_rule=app_id:^shaonishos-shot-freeze$,is_floating:1,no_animation:1
      '';
    };
  # ===== Waybar desktop (replaces Noctalia shell) =====
  shaonishosBar =
    { pkgs, lib, ... }:
    let
      sh = pkgs.writeShellScriptBin;
      icon = code: builtins.fromJSON ''"\u${code}"'';

      menu = sh "menu" ''
        exec ${pkgs.rofi}/bin/rofi -dmenu -i -p "$1" \
          -theme-str 'window {width: 520px;} listview {columns: 1; lines: 8;}'
      '';

      lock = sh "lock" ''
        exec ${pkgs.swaylock-effects}/bin/swaylock -f --screenshots --clock --indicator \
          --effect-blur 8x5 --effect-vignette 0.15:0.15 --font Iosevka \
          --timestr "%I:%M %p" --datestr "%A, %d %B" \
          --inside-color f7f4edcc --ring-color 333333 --key-hl-color d6cbb5 \
          --text-color 1c1c1c --line-color 00000000
      '';

      # Your monitor uses DDC code 12 for brightness (same as your ddcutil wrapper)
      bright = sh "bright" ''
        f="$XDG_RUNTIME_DIR/bright"
        ddc() {
          [ -s "$f.bus" ] || ${pkgs.ddcutil}/bin/ddcutil detect --brief |
            ${pkgs.gawk}/bin/awk -F'/dev/i2c-' '/I2C bus/{print $2; exit}' > "$f.bus"
          ${pkgs.ddcutil}/bin/ddcutil --bus "$(cat "$f.bus")" --sleep-multiplier .2 "$@"
        }

        exec 9>"$f.lock"
        ${pkgs.util-linux}/bin/flock 9
        [ -s "$f" ] || ddc getvcp 12 --brief | ${pkgs.gawk}/bin/awk '{print $4}' > "$f"
        v=$(cat "$f")
        case "$1" in
          up) v=$((v + 5)) ;;
          down) v=$((v - 5)) ;;
          *) echo "$v"; exit ;;
        esac
        [ "$v" -gt 100 ] && v=100
        [ "$v" -lt 0 ] && v=0
        echo "$v" > "$f"
        exec 9>&-

        ${pkgs.swayosd}/bin/swayosd-client --custom-icon display-brightness-symbolic \
          --custom-progress "$(${pkgs.gawk}/bin/awk "BEGIN{print $v/100}")" \
          --custom-progress-text "$v%"
        ${pkgs.procps}/bin/pkill -RTMIN+8 waybar

        # only the newest value is sent to the monitor
        exec 8>"$f.apply"
        ${pkgs.util-linux}/bin/flock 8
        t=$(cat "$f")
        if [ "$t" != "$(cat "$f.done" 2>/dev/null)" ]; then
          ddc --noverify setvcp 12 "$t" && echo "$t" > "$f.done"
        fi
      '';

      wallSet = sh "wall-set" ''
        mkdir -p "$HOME/.local/state"
        ln -sfn "$(realpath "$1")" "$HOME/.local/state/wallpaper"
        systemctl --user restart wallpaper
      '';

      wallRun = sh "wall-run" ''
        f="$HOME/.local/state/wallpaper"
        [ -e "$f" ] || f=${wallpaper}/wallpaper.png
        exec ${pkgs.swaybg}/bin/swaybg -m fill -i "$f"
      '';

      wallPick = sh "wall-pick" ''
        dir="$HOME/Pictures/Wallpapers"
        mkdir -p "$dir"
        choice=$( (echo Default; ls "$dir") | menu Wallpaper) || exit 0
        if [ "$choice" = Default ]; then
          rm -f "$HOME/.local/state/wallpaper"
          systemctl --user restart wallpaper
        else
          wall-set "$dir/$choice"
        fi
      '';

      clip = sh "clip-pick" ''
        c=${pkgs.cliphist}/bin/cliphist
        choice=$($c list | menu Clipboard) || exit 0
        printf '%s' "$choice" | $c decode | ${pkgs.wl-clipboard}/bin/wl-copy
      '';

      night = sh "night-toggle" ''
        if systemctl --user is-active -q nightlight; then
          systemctl --user stop nightlight
        else
          systemctl --user start nightlight
        fi
      '';

      power = sh "power-menu" ''
        case "$(printf '%s\n' Lock Suspend Logout Reboot Shutdown | menu Session)" in
          Lock) lock ;;
          Suspend) systemctl suspend ;;
          Logout) loginctl terminate-user "$USER" ;;
          Reboot) systemctl reboot ;;
          Shutdown) systemctl poweroff ;;
        esac
      '';

      control = sh "control-menu" ''
        case "$(printf '%s\n' Wi-Fi Bluetooth Audio Wallpaper "Night light" "Power profile" "Last notification" | menu Control)" in
          Wi-Fi) wifi-menu ;;
          Bluetooth) bt-menu ;;
          Audio) kitty --class=wiremix -e wiremix ;;
          Wallpaper) wall-pick ;;
          "Night light") night-toggle ;;
          "Power profile")
            p=$(printf '%s\n' power-saver balanced performance | menu Profile) && powerprofilesctl set "$p" ;;
          "Last notification") ${pkgs.mako}/bin/makoctl restore ;;
        esac
      '';

      media = sh "media-toggle" ''
        pc=${pkgs.playerctl}/bin/playerctl
        s="$XDG_RUNTIME_DIR/media-paused"
        playing=$($pc -a -f '{{playerInstance}} {{status}}' status | ${pkgs.gawk}/bin/awk '$2=="Playing"{print $1}')
        if [ -n "$playing" ]; then
          echo "$playing" > "$s"
          $pc -a pause
        elif [ -s "$s" ]; then
          while read -r p; do $pc -p "$p" play; done < "$s"
        else
          $pc play
        fi
      '';

      notif = sh "notif" ''
        m=${pkgs.mako}/bin/makoctl
        dnd() { $m mode | ${pkgs.gnugrep}/bin/grep -qx do-not-disturb; }
        toggle() { $m mode -t do-not-disturb >/dev/null; ${pkgs.procps}/bin/pkill -RTMIN+9 waybar; }
        case "$1" in
          icon) if dnd; then echo '${icon "f1f6"}'; else echo '${icon "f0f3"}'; fi ;;
          toggle) toggle ;;
          *)
            if dnd; then t="Turn Do Not Disturb off"; else t="Turn Do Not Disturb on"; fi
            list=$($m history | ${pkgs.gnused}/bin/sed -n 's/^Notification [0-9]*: //p')
            choice=$(printf '%s\n' "$t" "''${list:-No notifications yet}" | menu Notifications) || exit 0
            if [ "$choice" = "$t" ]; then toggle; fi ;;
        esac
      '';

      mediaStatus = sh "media-status" ''
        pc=${pkgs.playerctl}/bin/playerctl
        title=$($pc -a -f '{{status}}|{{title}}' status 2>/dev/null |
          ${pkgs.gawk}/bin/awk '/^Playing\|/{sub(/^Playing\|/,""); print; exit}')
        if $pc -a status 2>/dev/null | ${pkgs.gnugrep}/bin/grep -qx Playing; then
          i='${icon "f04c"}'
        else
          i='${icon "f04b"}'; title="Nothing playing"
        fi
        ${pkgs.jq}/bin/jq -nc --arg t "$i" --arg tip "$title" '{text:$t, tooltip:$tip}'
      '';

      wifiMenu = sh "wifi-menu" ''
        nm=${pkgs.networkmanager}/bin/nmcli
        say() { ${pkgs.libnotify}/bin/notify-send Wi-Fi "$1"; }
        if [ "$($nm radio wifi)" = disabled ]; then
          [ "$(echo 'Turn Wi-Fi on' | menu Wi-Fi)" = "Turn Wi-Fi on" ] && $nm radio wifi on
          exit
        fi
        now=$($nm -e no -g ACTIVE,SSID device wifi | ${pkgs.gnused}/bin/sed -n 's/^yes://p' | head -n1)
        list=$($nm -e no -g SSID device wifi list --rescan auto | ${pkgs.gawk}/bin/awk 'NF && !seen[$0]++')
        choice=$(printf '%s\n' "$list" "Turn Wi-Fi off" "Advanced" | menu "Wi-Fi: $now") || exit 0
        case "$choice" in
          "") exit ;;
          "Turn Wi-Fi off") $nm radio wifi off ;;
          "Advanced") exec kitty --class=nmtui -e nmtui ;;
          *)
            if $nm -e no -g NAME connection show | ${pkgs.gnugrep}/bin/grep -qxF "$choice"; then
              $nm connection up id "$choice" && say "Connected to $choice" || say "Failed. Use Advanced."
            else
              pw=$(${pkgs.rofi}/bin/rofi -dmenu -password -p Password \
                -theme-str 'window {width: 520px;} listview {lines: 0;}' </dev/null) || exit 0
              if $nm device wifi connect "$choice" ''${pw:+password "$pw"}; then
                say "Connected to $choice"
              else
                $nm connection delete id "$choice"
                say "Could not connect. Check the password."
              fi
            fi ;;
        esac
      '';

      btMenu = sh "bt-menu" ''
        bt=${pkgs.bluez}/bin/bluetoothctl
        if ! $bt show | ${pkgs.gnugrep}/bin/grep -q "Powered: yes"; then
          [ "$(echo 'Turn Bluetooth on' | menu Bluetooth)" = "Turn Bluetooth on" ] && $bt power on
          exit
        fi
        on=$($bt devices Connected | cut -c26-)
        list=$($bt devices Paired | cut -c26- | while IFS= read -r n; do
          if printf '%s\n' "$on" | ${pkgs.gnugrep}/bin/grep -qxF "$n"; then echo "● $n"; else echo "○ $n"; fi
        done)
        choice=$(printf '%s\n' "$list" "Pair new device" "Turn Bluetooth off" | menu Bluetooth) || exit 0
        case "$choice" in
          "Pair new device") exec blueman-manager ;;
          "Turn Bluetooth off") $bt power off; exit ;;
          "● "*) action=disconnect ;;
          "○ "*) action=connect ;;
          *) exit ;;
        esac
        name=''${choice#* }
        mac=$($bt devices Paired | ${pkgs.gawk}/bin/awk -v n="$name" 'substr($0,26)==n{print $2; exit}')
        if $bt $action "$mac"; then r="done"; else r="failed"; fi
        ${pkgs.libnotify}/bin/notify-send Bluetooth "$name: $action $r"
      '';

      wsMove = sh "ws-move" ''
        jq=${pkgs.jq}/bin/jq
        info=$(mmsg get focusing-client) || exit 0
        id=$(echo "$info" | $jq -r '.id // empty')
        from=$(echo "$info" | $jq -r '.tags[0] // empty')
        mon=$(echo "$info" | $jq -r '.monitor // empty')
        [ -n "$id" ] && [ -n "$from" ] || exit 0
        case "$1" in
          next) to=$((from + 1)) ;;
          prev) to=$((from - 1)) ;;
          *) exit 1 ;;
        esac
        [ "$to" -ge 1 ] && [ "$to" -le 9 ] || exit 0

        mmsg dispatch tagsilent,$to client,$id

        # if the old workspace is now empty, slide the later ones down
        all=$(mmsg get all-clients)
        left=$(echo "$all" | $jq --arg m "$mon" --argjson t "$from" \
          '[(.clients? // .)[] | select(.monitor == $m and (.tags | index($t)))] | length')
        if [ "$left" = 0 ]; then
          echo "$all" | $jq -r --arg m "$mon" --argjson t "$from" \
            '(.clients? // .)[] | select(.monitor == $m and .tags[0] > $t) | "\(.id) \(.tags[0])"' |
            while read -r c n; do
              mmsg dispatch tagsilent,$((n - 1)) client,$c
            done
        fi

        # follow the window you moved
        mmsg dispatch focusid client,$id
      '';

      service = cmd: {
        Unit = {
          PartOf = [ "wm-session.target" ];
          After = [ "wm-session.target" ];
        };
        Service = {
          ExecStart = cmd;
          Restart = "on-failure";
          Environment = "PATH=/etc/profiles/per-user/shaonishos/bin:/run/current-system/sw/bin";
        };
        Install.WantedBy = [ "wm-session.target" ];
      };
    in
    {
      security.pam.services.swaylock = { };
      fonts.packages = [ pkgs.nerd-fonts.symbols-only ];

      home-manager.users.shaonishos = {
        home.packages = [
          menu
          lock
          bright
          wallSet
          wallRun
          wallPick
          clip
          night
          power
          control
          media
          notif
          mediaStatus
          wifiMenu
          btMenu
          wsMove
          pkgs.rofi
          pkgs.swayosd
          pkgs.mako
          pkgs.playerctl
        ];

        programs.waybar = {
          enable = true;
          settings.main = {
            layer = "top";
            position = "top";
            height = 34;
            spacing = 11;
            margin = "0";
            modules-left = [
              "custom/launcher"
              "ext/workspaces"
              "wlr/taskbar"
              "custom/media"
              "clock"
            ];
            modules-right = [
              "cpu"
              "temperature"
              "memory"
              "disk"
              "tray"
              "custom/clipboard"
              "custom/screenshot"
              "custom/notifications"
              "idle_inhibitor"
              "custom/night"
              "network"
              "bluetooth"
              "pulseaudio"
              "custom/brightness"
              "battery"
              "custom/wallpaper"
              "custom/settings"
              "custom/power"
            ];

            "custom/launcher" = {
              format = icon "f002";
              on-click = "rofi -show drun";
              tooltip = false;
            };
            "ext/workspaces" = {
              format = "{name}";
              on-click = "activate";
              sort-by-id = true;
              ignore-hidden = false;
            };
            "wlr/taskbar" = {
              format = "{icon}";
              icon-size = 18;
              on-click = "activate";
            };
            "custom/media" = {
              exec = "media-status";
              return-type = "json";
              escape = true;
              interval = 2;
              signal = 10;
              on-click = "media-toggle; sleep 0.2; pkill -RTMIN+10 waybar";
              on-scroll-up = "playerctl next";
              on-scroll-down = "playerctl previous";
            };
            clock = {
              format = "{:%I:%M %p}";
              tooltip-format = "{:%A, %d %B %Y}\n<tt>{calendar}</tt>";
            };
            cpu = {
              format = "${icon "f0e4"} {usage}%";
              interval = 3;
            };
            temperature = {
              format = "${icon "f06d"} {temperatureC}°C";
              interval = 5;
            };
            memory = {
              format = "${icon "f2db"} {used:0.1f} GiB";
              interval = 5;
            };
            disk = {
              format = "${icon "f1c0"} {percentage_used}%";
              path = "/";
            };
            "network#speed" = {
              format = "↓{bandwidthDownBytes} ↑{bandwidthUpBytes}";
              format-disconnected = "";
              interval = 3;
            };
            tray = {
              spacing = 14;
            };
            "custom/clipboard" = {
              format = icon "f0ea";
              on-click = "clip-pick";
              tooltip = false;
            };
            "custom/screenshot" = {
              format = icon "f125";
              on-click = "wm-shot area";
              tooltip = false;
            };
            "custom/notifications" = {
              exec = "notif icon";
              interval = "once";
              signal = 9;
              on-click = "notif";
              on-click-right = "notif toggle";
              tooltip = false;
            };
            idle_inhibitor = {
              format = "{icon}";
              format-icons = {
                activated = icon "f0f4";
                deactivated = icon "f0f4";
              };
            };
            "custom/night" = {
              format = icon "f186";
              on-click = "night-toggle";
              tooltip = false;
            };
            network = {
              format-wifi = icon "f1eb";
              format-ethernet = icon "f0e8";
              format-disconnected = icon "f071";
              tooltip-format = "{essid} {ipaddr}";
              on-click = "wifi-menu";
              on-click-right = "kitty --class=nmtui -e nmtui";
            };
            bluetooth = {
              format = icon "f293";
              on-click = "bt-menu";
              on-click-right = "blueman-manager";
            };
            pulseaudio = {
              format = "${icon "f028"} {volume}%";
              format-muted = icon "f026";
              on-click = "kitty --class=wiremix -e wiremix";
              on-click-right = "swayosd-client --output-volume mute-toggle";
            };
            "custom/brightness" = {
              format = "${icon "f185"} {}%";
              exec = "bright get";
              interval = 60;
              signal = 8;
              on-scroll-up = "bright up";
              on-scroll-down = "bright down";
            };
            battery = {
              format = "${icon "f240"} {capacity}%";
            };
            "custom/wallpaper" = {
              format = icon "f03e";
              on-click = "wall-pick";
              tooltip = false;
            };
            "custom/settings" = {
              format = icon "f013";
              on-click = "control-menu";
              tooltip = false;
            };
            "custom/control" = {
              format = icon "f1de";
              on-click = "control-menu";
              tooltip = false;
            };
            "custom/power" = {
              format = icon "f011";
              on-click = "power-menu";
              tooltip = false;
            };
          };

          style = ''
            * {
              font-family: "Iosevka", "Symbols Nerd Font";
              font-size: 14px;
              font-weight: 500;
              border: none;
              border-radius: 0;
              min-height: 0;
            }
            window#waybar { background: rgba(247, 244, 237, 0.2); color: ${c.black}; }
            .modules-left { padding-left: 10px; }
            .modules-right { padding-right: 10px; }
            #workspaces button {
              min-width: 16px;
              min-height: 16px;
              padding: 0;
              margin: 8px 2px;
              border-radius: 99px;
              background: #a39d90;
              color: ${c.white};
              font-size: 11px;
            }
            #workspaces button.active { min-width: 36px; background: ${c.dark}; }
            #workspaces button.urgent { background: ${c.black}; }
            #workspaces button label { font-size: 11px; color: ${c.white}; }
            button { box-shadow: none; text-shadow: none; background-image: none; }
            #taskbar button { padding: 0 3px; margin: 4px 0; background: transparent; }
            #taskbar button.active { background: ${c.sand}; border-radius: 10px; }
            #clock { padding: 0 6px; margin: 0 8px; }
            #custom-media { padding: 0 6px; }
            #idle_inhibitor.activated { color: ${c.grey}; }
            tooltip { background: ${c.bg}; border: 1px solid ${c.silver}; border-radius: 12px; }
            tooltip label { color: ${c.black}; }
          '';
        };

        xdg.configFile."rofi/config.rasi".text = ''
          configuration {
            show-icons: true;
            font: "Iosevka 12";
            display-drun: "Apps";
          }
          * { background-color: transparent; text-color: ${c.black}; }
          window { width: 900px; background-color: #f7f4edcc; border: 1px; border-color: ${c.silver}; border-radius: 20px; }
          mainbox { padding: 20px; spacing: 16px; children: [ inputbar, listview ]; }
          inputbar { padding: 10px 14px; spacing: 10px; background-color: ${c.beige}; border-radius: 14px; }
          listview { columns: 6; lines: 4; spacing: 10px; flow: horizontal; }
          element { orientation: vertical; padding: 10px; spacing: 6px; border-radius: 14px; }
          element selected { background-color: ${c.sand}; }
          element-icon { size: 48px; horizontal-align: 0.5; }
          element-text { horizontal-align: 0.5; }
        '';

        xdg.configFile."mako/config".text = ''
          font=Iosevka 11
          background-color=#f7f4edd9
          text-color=#1c1c1c
          border-color=#c0c0c0
          border-size=1
          border-radius=16
          padding=14
          width=360
          anchor=top-right
          default-timeout=6000
          max-history=20

          [mode=do-not-disturb]
          invisible=1
        '';

        xdg.configFile."swayosd/style.css".text = ''
          window#osd { background: rgba(247, 244, 237, 0.85); border-radius: 99px; border: 1px solid ${c.silver}; }
          window#osd image, window#osd label { color: ${c.black}; }
          window#osd progressbar progress { background: ${c.dark}; }
          window#osd progressbar trough { background: ${c.sand}; }
        '';

        systemd.user.services = {
          waybar-shell = service "${pkgs.waybar}/bin/waybar";
          mako-shell = service "${pkgs.mako}/bin/mako";
          swayosd-shell = service "${pkgs.swayosd}/bin/swayosd-server -s %h/.config/swayosd/style.css";
          wallpaper = service "${wallRun}/bin/wall-run";
          cliphist-shell = service "${pkgs.wl-clipboard}/bin/wl-paste --watch ${pkgs.cliphist}/bin/cliphist store";
          swayidle-shell = service "${pkgs.swayidle}/bin/swayidle -w timeout 600 ${lock}/bin/lock before-sleep ${lock}/bin/lock lock ${lock}/bin/lock";
          polkit-shell = service "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
          nightlight = {
            Unit.PartOf = [ "wm-session.target" ];
            Service.ExecStart = "${pkgs.gammastep}/bin/gammastep -O 4000";
          };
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
    shaonishosYtdl
    shaonishosKeys
    shaonishosMoreStuff
    shaonishosWMs
    shaonishosMangoScripts
    shaonishosBar
  ];

  # ===== Nix =====
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];
  nixpkgs.hostPlatform = "x86_64-linux";
  nixpkgs.config.allowUnfree = true;
  # TEMPORARY: Python 3.14.11 docs fail to build (NixOS/nixpkgs#607229)
  nixpkgs.overlays = [
    (
      final: prev:
      let
        fixDocs =
          py:
          if py.version != "3.14.11" then
            py
          else
            py
            // {
              doc = py.doc.overrideAttrs (o: {
                postPatch = (o.postPatch or "") + ''
                  substituteInPlace Doc/conf.py \
                    --replace-fail "tools/static/search_scorer.js" "Doc/tools/static/search_scorer.js"
                '';
              });
            };
      in
      {
        python3 = fixDocs prev.python3;
        python314 = fixDocs prev.python314;
      }
    )
  ];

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

  # ===== Desktop services (keyring, polkit, dconf) =====
  services.gnome.gnome-keyring.enable = true;
  security.pam.services.greetd.enableGnomeKeyring = true;
  security.polkit.enable = true;
  programs.dconf.enable = true;

  # Luciole as the Open / Save dialog for apps
  xdg.portal = {
    extraPortals = [
      luciole
      pkgs.xdg-desktop-portal-gtk
    ];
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

    # ----- Luciole as default file manager and file picker -----
    xdg.portal = {
      extraPortals = [
        luciole
        pkgs.xdg-desktop-portal-gtk
      ];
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
