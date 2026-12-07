local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"

if not vim.loop.fs_stat(lazypath) then
  vim.fn.system({
    "git",
    "clone",
    "--filter=blob:none",
    "https://github.com/folke/lazy.nvim.git",
    "--branch=stable", -- latest stable release
    lazypath,
  })
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
  -- Colorschemes
  {
    "oskarnurm/koda.nvim",
    lazy = false, -- make sure we load this during startup if it is your main colorscheme
    priority = 1000, -- make sure to load this before all the other start plugins
  },
  require 'plugins.themery', -- Themery for colorschemes
  require 'plugins.omarchy-theme', -- Follow the Omarchy system theme (no-op off Omarchy)
  'FrenzyExists/aquarium-vim', -- Aquarium colorscheme i mostly use
  {
    'AlexvZyl/nordic.nvim',
    lazy = false,
    priority = 1000,
    config = function()
      require 'nordic' .load()
      require 'nordic'.setup {
        swap_backgrounds = true
      }
    end
  },
  {
    "zenbones-theme/zenbones.nvim",
    dependencies = "rktjmp/lush.nvim"
  },
  { 'datsfilipe/vesper.nvim' },
  require 'plugins.rosepine', -- Rosepine colorscheme
  { 'yorickpeterse/nvim-grey' }, -- Github colorscheme
  { 'cocopon/iceberg.vim' }, -- Iceberg colorscheme
  { 'sainnhe/everforest' }, -- Everforest colorscheme
  { "EdenEast/nightfox.nvim" }, -- Nightfox colorscheme

  -- Commands
  'danro/rename.vim', -- :Rename filename
  require 'plugins.ack', -- :Ack to find word appearances on project
  'tpope/vim-dispatch', -- :Dispatch command
  'ThePrimeagen/git-worktree.nvim',
  {
    "jcarlos7121/neogit",
    dependencies = {
      "nvim-lua/plenary.nvim",         -- required
      "sindrets/diffview.nvim",        -- optional - Diff integration
    },
    config = function()
      require('neogit').setup {
        integrations = {
          diffview = false
        },
        auto_close_console = true,
        stream_hook_output = true
      }
    end
  }, -- Adds :Neogit command
  {
    "linrongbin16/gitlinker.nvim",
    cmd = "GitLink",
    opts = {}
  },
  {
    {
      "FabijanZulj/blame.nvim",
      lazy = false,
      config = function()
        require('blame').setup {}
      end,
      opts = {
        blame_options = { '-w' },
      },
    },
  }, -- Adds :Blame command
  'tpope/vim-rails', -- Adds :Rails command
  'tpope/vim-rake', -- Adds :Rake command
  'mattreduce/vim-mix', -- Adds :Mix elixir command
  { 'rizzatti/dash.vim', cond = vim.fn.has('mac') == 1 }, -- Adds :Dash command to search on Dash docs (macOS only)
  'adelarsq/vim-matchit', --% to match closing tag on xml/html

  -- FileSearch
  'tpope/vim-vinegar', -- Type - and go to folder up
  'kyazdani42/nvim-web-devicons', -- Adds icons to nvim-tree
  'justinmk/vim-gtfo', -- TOUSE: opens a file opener on the file opened on vim typing 'gof'
  -- {
  --   "vhyrro/luarocks.nvim",
  --   priority = 1001, -- this plugin needs to run before anything else
  --   opts = {
  --     rocks = { "magick" },
  --   },
  -- },
  require 'plugins.nvim-tree', -- Adds nvim-tree for file navigation
  require 'plugins.image-preview', -- Adds image preview for nvim
  require 'plugins.telescope', -- Adds telescope for file search

  -- Code editing
  'junegunn/vim-easy-align', -- Press Enter and character to align multiple lines
  {
    'akinsho/git-conflict.nvim',
    event = "VeryLazy",
    version = "*",
    config = true
  }, -- Resolve git conflicts from within nvim
  {
    'smoka7/hop.nvim',
    config = function()
      require'hop'.setup()
    end
  }, -- Adds hop motion for jumping between words
  { 'numToStr/Comment.nvim' }, -- Comment and uncomment with gc
  'tpope/vim-ragtag', -- Adds autoclose for things like <% %> and <%= %>
  'kana/vim-smartinput', -- Automatically closes ([{}])
  'tpope/vim-surround', -- Adds mechanigs for surrownding words for example: csw)
  {
    "cappyzawa/trim.nvim",
    config = function()
      require("trim").setup({
        patterns = {
          [[%s/\(\n\n\)\n\+/\1/]]
        }
      })
    end
  }, -- replace multiple blank lines with a single line
  {
    'jcarlos7121/blockle.nvim',
    ft = 'ruby',
    opts = {},
  }, -- Toggle Ruby blocks between do/end and { } with <Leader>b
  'bkad/CamelCaseMotion', -- Allows you to move word by word
  'mg979/vim-visual-multi', -- Allows to select multiple lines with Ctrl + N
  {
    "folke/todo-comments.nvim",
    dependencies = "nvim-lua/plenary.nvim",
    config = function()
      require("todo-comments").setup { }
    end
  }, -- Adds colors to todo comments

  -- UI Utilities
  'yggdroot/indentline', -- displays identation lines
  {
    'lewis6991/gitsigns.nvim',
    event = "VeryLazy",
    config = function()
      require('gitsigns').setup()
    end
  }, -- Add Git visual symbols for changes in the file
  {
    'NvChad/nvim-colorizer.lua',
    config = function()
      require('colorizer').setup()
    end
  },
  require 'plugins.lualine', -- Adds lualine for status line
  require 'plugins.noice', -- Adds noice for notifications and better UI

  -- Utilities
  require 'plugins.neotest', -- Adds neotest for testing

  { "alexghergh/nvim-tmux-navigation" }, -- Allows to navigate between tmux panes
  { 'mrjones2014/smart-splits.nvim', cond = vim.env.HERDR_ENV ~= '1' }, -- outside herdr (tmux/plain)
  {
    'lmilojevicc/herdr-splits.nvim', -- smart-splits equivalent for herdr panes
    cond = vim.env.HERDR_ENV == '1',
    config = function()
      require('herdr-splits').setup()
    end,
  },
  {
    'jcarlos7121/herdr-sidekick-agents.nvim', -- Agent panes in herdr (,4 toggle / ,5 send / ,6 extra — keymaps.lua)
    cond = vim.env.HERDR_ENV == '1',
    lazy = false,
    main = 'herdr-sidekick-agents',
    opts = {
      agents = {
        claude = { args = { '--dangerously-skip-permissions', '--continue' } },
        codex = { args = { 'resume', '--yolo' } },
        grok = { args = { '--continue', '--yolo' } },
        ['opencode'] = { kind = 'opencode', args = { '--standalone' }, pane_env = { 'Q_TERM=1', 'FILIAL_BEDROCK=pentest' } }, -- no PHI;
        ['opus-phi'] = { kind = 'claude', args = { '--dangerously-skip-permissions', '--model', 'us.anthropic.claude-opus-5-5' }, pane_env = { 'Q_TERM=1', 'FILIAL_BEDROCK=phi' } }, -- PHI: no skip-permissions
      },
    },
  },
  'MattesGroeger/vim-bookmarks', -- Allows to bookmark lines to come back
  {
    'nacro90/numb.nvim',
    config = function()
      require('numb').setup()
    end,
  }, -- Quicker line search for neovim
  require 'plugins.octo', -- Github UI for nvim
  {
    "mgierada/lazydocker.nvim",
    dependencies = { "akinsho/toggleterm.nvim" },
    config = function()
      require("lazydocker").setup({
        border = "curved", -- valid options are "single" | "double" | "shadow" | "curved"
        width = 0.9, -- width of the floating window (0-1 for percentage, >1 for absolute columns)
        height = 0.9, -- height of the floating window (0-1 for percentage, >1 for absolute rows)
      })
    end,
    event = "BufRead",
    keys = {
      {
        "<leader>ld",
        function()
          require("lazydocker").open()
        end,
        desc = "Open Lazydocker floating window",
      },
    },
  }, -- lazydocker.nvim
  {
    'matbme/JABS.nvim',  -- Browse between buffers
    config = function()
      require 'jabs'.setup {
        position = 'center',
        border = 'single', -- none, single, double, rounded, solid, shadow, (or an array or chars). Default shadow

        preview = {
          border = 'single' -- none, single, double, rounded, solid, shadow, (or an array or chars). Default double
        },

        keymap = {
          preview = "p", -- Jump to buffer. Default <cr>
          jump = "o" -- Jump to buffer. Default <cr>
        }
      }
    end
  },
  {
    "ThePrimeagen/harpoon",
    branch = "harpoon2",
    dependencies = { "nvim-lua/plenary.nvim" },
    config = function()
      require("harpoon").setup()
    end
  }, -- Move between most used files

  -- Terminal
  {
    'akinsho/toggleterm.nvim',
    config = function()
      require('toggleterm').setup {
        -- kiro-cli-term where it's installed (Mac), plain fish elsewhere
        shell = vim.fn.executable(vim.fn.expand('~/.local/bin/kiro-cli-term')) == 1
          and vim.fn.expand('~/.local/bin/kiro-cli-term') .. ' -- fish' or 'fish',
      }
    end
  },

  -- NEOVIM configuration
  'nvim-lua/plenary.nvim',
  'b0o/mapx.nvim', -- Better key mappings on LUA

  'HiPhish/rainbow-delimiters.nvim', -- Adds rainbow colors to delimiters

  require 'plugins.treesitter', -- Treesitter configurations

  -- Autocompletion and LSP
  require 'plugins.lsp_configurations',

  -- Debuggers
  require 'plugins.dap-debuggers',

  -- AI
  'github/copilot.vim', -- Enables copilot for vim

  {
    "folke/snacks.nvim",
    lazy = false,
    -- snacks.picker's ui_select default replaces vim.ui.select. Octo's <CR>
    -- action menu is a vim.ui.select call; the built-in fallback renders in the
    -- message area, which cannot scroll past ~11 items.
    opts = {
      picker = {},
    },
  },

  {
    "coder/claudecode.nvim",
    dependencies = { "folke/snacks.nvim" },
    lazy = false,
    -- inside herdr, ,4/,5 open Claude in a real herdr pane instead (herdr-claude-nvim)
    cond = vim.env.HERDR_ENV ~= "1",
    config = true,
    opts = {
      terminal_cmd = "claude --dangerously-skip-permissions --continue",
    }
  },

  require 'plugins.herdr-context', -- Send code context to Herdr agents (,a* keymaps)

  -- annotations on <leader>h* (,hc/,hl/,hs/,hS) — <leader>a* belongs to herdr-context
  { "ChmaraX/herdr-nvim", cond = vim.env.HERDR_ENV == "1", opts = { prefix = "<leader>h" } },

  {
    "jcarlos7121/codex.nvim",
    -- inside herdr, ,6/,7 open Codex in a real herdr pane instead (herdr-claude-nvim)
    cond = vim.env.HERDR_ENV ~= "1",
    config = function()
      require("codex").setup()
    end
  }
})
