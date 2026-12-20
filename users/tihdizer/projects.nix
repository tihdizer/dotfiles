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

        mkdir -p "${projectsDir}"

        ${lib.concatMapStringsSep "\n" (p: ''
          if [ -d "${projectsDir}/${p.name}/.git" ]; then
            ${git} -C "${projectsDir}/${p.name}" fetch --all --prune || true
          elif [ ! -e "${projectsDir}/${p.name}" ]; then
            ${git} clone "${toUrl p.url}" "${projectsDir}/${p.name}" || true
          fi
        '') projects}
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
        };
        Service = {
          Type = "oneshot";
          Environment = [ "GIT_TERMINAL_PROMPT=0" ];
          ExecStart = lib.getExe syncProjects;
        };
        Install = {
          WantedBy = [ "graphical-session.target" ];
        };
      };

      home.activation.syncProjects = lib.hm.dag.entryAfter [ "reloadSystemd" ] ''
        ${pkgs.systemd}/bin/systemctl --user start --no-block sync-projects.service 2>/dev/null || true
      '';
    };
}
