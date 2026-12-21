{ inputs, ... }:
let
  sharedPackages =
    pkgs: with pkgs; [
      fzf
      ripgrep
      fd
      lazygit
      harper
    ];

  sharedNvf = pkgs: {
    enable = true;

    settings.vim = {
      viAlias = true;
      vimAlias = true;
      preventJunkFiles = true;

      clipboard = {
        enable = true;
        registers = "unnamedplus";
        providers = {
          wl-copy.enable = true;
        };
      };

      globals = {
        loaded_netrw = 1;
        loaded_netrwPlugin = 1;
      };

      options = {
        number = true;
        relativenumber = true;

        tabstop = 2;
        shiftwidth = 2;
        softtabstop = 2;
        expandtab = true;

        smartindent = true;
        scrolloff = 5;

        ignorecase = true;
        smartcase = true;

        splitbelow = true;
        splitright = true;

        updatetime = 250;
        timeoutlen = 400;
        termguicolors = true;
      };

      lsp = {
        enable = true;
        formatOnSave = false;

        trouble.enable = true;
        lightbulb.enable = true;
      };

      autocomplete.blink-cmp.enable = true;

      languages = {
        enableTreesitter = true;

        nix = {
          enable = true;
          format = {
            enable = true;
            type = [ "nixfmt" ];
          };

          lsp = {
            enable = true;
            servers = [ "nixd" ];
          };
        };
      };

spellcheck = {
        enable = true;
        languages = [ "en_gb" ];
      };

      git = {
        enable = true;
        gitsigns.enable = true;
      };

      debugger.nvim-dap = {
        enable = true;
        ui.enable = true;
      };

      autopairs.nvim-autopairs.enable = true;

      comments.comment-nvim.enable = true;

      utility = {
        surround.enable = true;
        undotree.enable = true;
        grug-far-nvim.enable = true;
        motion.leap.enable = true;
        yazi-nvim = {
          enable = true;
          setupOpts = {
            open_for_directories = true;
          };
        };
      };

      statusline.lualine.enable = true;

      binds.whichKey.enable = true;

      notify.nvim-notify.enable = true;

      notes.todo-comments.enable = true;

      ui = {
        borders.enable = true;
        colorizer.enable = true;
        illuminate.enable = true;

        smartcolumn = {
          enable = true;

          setupOpts.custom_colorcolumn = {
            nix = "110";
            rust = "100";
            go = "100";
            python = "88";
          };
        };

        fastaction.enable = true;
      };

      fzf-lua = {
        enable = true;
        profile = "telescope";
      };

      extraPlugins = {
        nvim-lspconfig = {
          package = pkgs.vimPlugins.nvim-lspconfig;
        };

        lazygit-nvim = {
          package = pkgs.vimPlugins.lazygit-nvim;
        };

        smart-splits-nvim = {
          package = pkgs.vimPlugins.smart-splits-nvim;
        };

        smart-splits-backend-kitty = {
          package = pkgs.vimUtils.buildVimPlugin {
            pname = "smart-splits-backend-kitty";
            version = "3.0.0";
            src = inputs.smart-splits-backend-kitty;
          };
        };
      };

      luaConfigRC.smart-splits = ''
        require("smart-splits").setup({
          mux = {
            backend = "smart-splits-backend-kitty",
          },
          move = {
            at_edge = function(ctx)
              local kitty = require("smart-splits-backend-kitty.kitty")
              if not kitty.usable() then
                return
              end
              if ctx.direction == "left" then
                kitty.request("action", { action = "previous_tab" }, { no_response = true })
              elseif ctx.direction == "right" then
                kitty.request("action", { action = "next_tab" }, { no_response = true })
              end
            end,
          },
        })
      '';

      luaConfigRC.nix-develop-lsp = ''
        local shell_lsps = {
          rust_analyzer = "rust-analyzer",
          gopls = "gopls",
          golangci_lint_ls = "golangci-lint-langserver",
          basedpyright = "basedpyright-langserver",
          pyright = "pyright-langserver",
          ruff = "ruff",
          bashls = "bash-language-server",

          terraformls = "terraform-ls",
          tflint = "tflint",
          yamlls = "yaml-language-server",
          helm_ls = "helm_ls",
          ansiblels = "ansible-language-server",
          dockerls = "docker-langserver",
          docker_compose_language_service = "docker-compose-langserver",
          nginx_language_server = "nginx-language-server",

          jsonls = "vscode-json-language-server",
          taplo = "taplo",
          marksman = "marksman",
          tinymist = "tinymist",
        }

        for server, bin in pairs(shell_lsps) do
          if vim.fn.executable(bin) == 1 then
            vim.lsp.enable(server)
          end
        end
      '';

      luaConfigRC.harper-setup = ''
        vim.lsp.config("harper_ls", {
          settings = {
            ["harper-ls"] = {
              dialect = "British",
            },
          },
        })
        vim.lsp.enable("harper_ls")
      '';

      keymaps = [
        {
          key = "<leader>y";
          mode = "n";
          action = "<cmd>Yazi<cr>";
          desc = "Yazi";
        }

        {
          key = "<leader><space>";
          mode = "n";
          action = "<cmd>FzfLua files<cr>";
          desc = "Find files";
        }

        {
          key = "<leader>sf";
          mode = "n";
          action = "<cmd>FzfLua lsp_document_symbols<cr>";
          desc = "Document symbols";
        }

        {
          key = "<leader>/";
          mode = "n";
          action = "<cmd>FzfLua live_grep<cr>";
          desc = "Grep text";
        }

        {
          key = "<leader>sb";
          mode = "n";
          action = "<cmd>FzfLua buffers<cr>";
          desc = "Search buffers";
        }

        {
          key = "<leader>gl";
          mode = "n";
          action = "<cmd>LazyGit<cr>";
          desc = "LazyGit";
        }

        {
          key = "<leader>fm";
          mode = [
            "n"
            "v"
          ];
          action = "<cmd>lua require('conform').format({ async = true, lsp_fallback = true })<cr>";
          desc = "Format buffer or selection";
        }

        {
          key = "<leader>xx";
          mode = "n";
          action = "<cmd>Trouble diagnostics toggle<cr>";
          desc = "Diagnostics";
        }

        {
          key = "<leader>dd";
          mode = "n";
          action = "<cmd>lua require('dap').continue()<cr>";
          desc = "Debug continue";
        }

        {
          key = "<leader>db";
          mode = "n";
          action = "<cmd>lua require('dap').toggle_breakpoint()<cr>";
          desc = "Debug breakpoint";
        }

        {
          key = "<leader>df";
          mode = "n";
          action = "<cmd>lua require('dap').repl.open()<cr>";
          desc = "Debug REPL";
        }
        {
          key = "<C-h>";
          mode = "n";
          action = "<cmd>lua require('smart-splits').move_cursor_left()<cr>";
          desc = "Move cursor left";
        }
        {
          key = "<C-j>";
          mode = "n";
          action = "<cmd>lua require('smart-splits').move_cursor_down()<cr>";
          desc = "Move cursor down";
        }
        {
          key = "<C-k>";
          mode = "n";
          action = "<cmd>lua require('smart-splits').move_cursor_up()<cr>";
          desc = "Move cursor up";
        }
        {
          key = "<C-l>";
          mode = "n";
          action = "<cmd>lua require('smart-splits').move_cursor_right()<cr>";
          desc = "Move cursor right";
        }
        {
          key = "<A-h>";
          mode = "n";
          action = "<cmd>lua require('smart-splits').resize_left()<cr>";
          desc = "Resize split left";
        }
        {
          key = "<A-j>";
          mode = "n";
          action = "<cmd>lua require('smart-splits').resize_down()<cr>";
          desc = "Resize split down";
        }
        {
          key = "<A-k>";
          mode = "n";
          action = "<cmd>lua require('smart-splits').resize_up()<cr>";
          desc = "Resize split up";
        }
        {
          key = "<A-l>";
          mode = "n";
          action = "<cmd>lua require('smart-splits').resize_right()<cr>";
          desc = "Resize split right";
        }
        {
          key = "<leader>sp";
          mode = "n";
          action = "<cmd>lua vim.ui.open('https://www.oxfordlearnersdictionaries.com/definition/english/' .. vim.fn.expand('<cword>'))<cr>";
          desc = "Look up UK pronunciation";
        }
      ];
    };
  };
in
{
  flake-file.inputs = {
    nvf = {
      url = "github:notashelf/nvf";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    smart-splits-backend-kitty = {
      url = "github:smart-splits-nvim/backend-kitty";
      flake = false;
    };
  };

  flake.modules.nixos.nvf =
    { pkgs, ... }:
    {
      imports = [
        inputs.nvf.nixosModules.default
      ];

      environment.systemPackages = sharedPackages pkgs;

      environment.sessionVariables = {
        EDITOR = "nvim";
        VISUAL = "nvim";
      };

      programs.nvf = sharedNvf pkgs;
    };

  flake.modules.homeManager.nvf =
    { pkgs, ... }:
    {
      imports = [
        inputs.nvf.homeModules.default
      ];

      home.packages = sharedPackages pkgs;

      home.sessionVariables = {
        EDITOR = "nvim";
        VISUAL = "nvim";
      };

      programs.nvf = sharedNvf pkgs;
    };
}
