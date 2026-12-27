{pkgs, ...}: {
  programs.nvf.settings.vim.lazy.plugins = {
    "claudecode.nvim" = {
      package = pkgs.vimPlugins.claudecode-nvim;
      setupModule = "claudecode";
      lazy = false;
    };
  };
}
