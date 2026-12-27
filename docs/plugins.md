# Plugins, extras, and colorschemes

Vellum ships a default plugin set, 13 built-in extras, and eight colorscheme families. The effective set depends on the preset and the `extras` option; `:VellumConfig` shows the merged result and `:VellumExtras` lists the extras.

## Plugin set

- Editing: autopairs, better-escape, surround, indent-blankline, nvim-tree, telescope, hop, todo-comments, grug-far.
- LSP: the `lsp` extra enables mason, mason-lspconfig, nvim-lspconfig, none-ls (+ extras), blink.cmp, lspsaga, trouble, and fidget.
- Language plugins: flutter-tools, rustaceanvim, and typst-preview are enabled by `lang.flutter`, `lang.rust`, and `lang.typst` respectively.
- Git: gitsigns, neogit.
- UI: lualine, dashboard, which-key, scrollview, colorful-winsep, transparent, colorizer, render-markdown.
- Syntax and folding: nvim-treesitter, nvim-ufo.

LuaSnip is not bundled.

## Extras

13 extras ship with Vellum: 12 language packs plus `lsp`. Together they carry 16 LSP server registrations, and no server is registered until a language extra is enabled. A language extra registers its server, enables its plugin (when it has one), appends its parsers, and pulls in the `lsp` extra.

`:VellumExtras` lists the built-in extras, their descriptions, and which ones are enabled.

## Colorschemes

cyberdream, everforest, gruvbox, kanagawa, monet, nightfox, tokyonight, and vague, with 21 selectable light and dark variants. Run `:VellumColorscheme <name>`; tab completion lists the variants.
