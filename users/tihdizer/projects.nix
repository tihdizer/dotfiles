{ ... }:
let
  projects = [
    # personal
    {
      name = "dotfiles";
      workspace = "personal";
      url = "github:tihdizer/dotfiles";
    }
    {
      name = "janua";
      workspace = "personal";
      url = "github:tihdizer/janua";
    }
    {
      name = "life";
      workspace = "personal";
      url = "github:tihdizer/life";
    }
    {
      name = "notes";
      workspace = "personal";
      url = "github:tihdizer/notes";
    }
    {
      name = "templates";
      workspace = "personal";
      url = "github:tihdizer/templates";
    }
    {
      name = "tihdizer";
      workspace = "personal";
      url = "github:tihdizer/tihdizer";
    }

    # study
    {
      name = "agents";
      workspace = "study";
      url = "github:tihdizer/agents";
    }
    {
      name = "cloud";
      workspace = "study";
      url = "github:tihdizer/cloud";
    }
    {
      name = "containers";
      workspace = "study";
      url = "github:tihdizer/containers";
    }
    {
      name = "contests";
      workspace = "study";
      url = "github:tihdizer/contests";
    }
    {
      name = "currusignis";
      workspace = "study";
      url = "github:tihdizer/currusignis";
    }
    {
      name = "databases";
      workspace = "study";
      url = "github:tihdizer/databases";
    }
    {
      name = "english";
      workspace = "study";
      url = "github:tihdizer/english";
    }
    {
      name = "golang";
      workspace = "study";
      url = "github:tihdizer/golang";
    }
    {
      name = "networking";
      workspace = "study";
      url = "github:tihdizer/networking";
    }
    {
      name = "nix";
      workspace = "study";
      url = "github:tihdizer/nix";
    }
    {
      name = "qa";
      workspace = "study";
      url = "github:tihdizer/qa";
    }
    {
      name = "rust";
      workspace = "study";
      url = "github:tihdizer/rust";
    }
    {
      name = "vestigium";
      workspace = "study";
      url = "github:tihdizer/vestigium";
    }

    # work
    {
      name = "career";
      workspace = "work";
      url = "github:tihdizer/career";
    }
    {
      name = "treemd";
      workspace = "work";
      url = "github:tihdizer/treemd";
    }
  ];
in
{
  flake.modules.homeManager.tihdizer-projects =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      projectsDir = "${config.home.homeDirectory}/projects";
      git = lib.getExe pkgs.git;
      toUrl =
        url:
        if lib.hasPrefix "github:" url then "git@github.com:${lib.removePrefix "github:" url}.git" else url;

      syncProjects = pkgs.writeShellScriptBin "sync-projects" ''
        export PATH="${
          lib.makeBinPath [
            pkgs.git
            pkgs.openssh
          ]
        }:$PATH"

        if ! getent hosts github.com >/dev/null 2>&1; then
          echo "Cannot resolve github.com" >&2
          exit 1
        fi

        mkdir -p "${projectsDir}"

        sync_one() {
          local name="$1" url="$2"
          if [ -d "${projectsDir}/$name/.git" ]; then
            ${git} -C "${projectsDir}/$name" fetch --all --prune || true
          elif [ ! -e "${projectsDir}/$name" ]; then
            ${git} clone "$url" "${projectsDir}/$name" || true
          fi
        }

        max_jobs=6
        run_job() {
          local running
          while true; do
            mapfile -t running < <(jobs -rp)
            [ "''${#running[@]}" -lt "$max_jobs" ] && break
            wait -n || true
          done
          sync_one "$1" "$2" &
        }

        ${lib.concatMapStringsSep "\n" (p: ''
          run_job ${lib.escapeShellArg p.name} ${lib.escapeShellArg (toUrl p.url)}
        '') projects}
        wait
      '';
    in
    {
      home.packages = [ syncProjects ];

      home.file = builtins.listToAttrs (
        map (p: {
          name = "${p.workspace}/${p.name}";
          value.source = config.lib.file.mkOutOfStoreSymlink "${projectsDir}/${p.name}";
        }) projects
      );

      systemd.user.services.sync-projects = {
        Unit = {
          Description = "Sync workspace git projects";
          After = [ "graphical-session.target" ];
          StartLimitIntervalSec = 300;
          StartLimitBurst = 10;
        };
        Service = {
          Type = "simple";
          RemainAfterExit = true;
          Restart = "on-failure";
          RestartSec = "15s";
          Environment = [ "GIT_TERMINAL_PROMPT=0" ];
          ExecStart = lib.getExe syncProjects;
        };
        Install = {
          WantedBy = [ "graphical-session.target" ];
        };
      };
    };
}
