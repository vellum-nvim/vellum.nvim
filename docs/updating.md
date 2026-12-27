# Updating

`:VellumUpdate` updates Vellum itself when it is managed by `vim.pack`, updates the plugins Vellum manages, and then synchronizes Mason packages and treesitter parsers when requested. Plugins whose files changed run their build step after the update.

## Update everything

Run `:VellumUpdate` with no target. It opens the `vim.pack` confirmation buffer; `:write` applies the update and `:quit` cancels it. `:VellumUpdate!` applies the update without the buffer.

## Update one part

`:VellumUpdate [target]` narrows the work:

| Target | Updates |
| --- | --- |
| `all` | Vellum and plugins, then Mason packages and parsers |
| `plugins` | Plugins only |
| `mason` | Mason packages only |
| `parsers` | Treesitter parsers only |
| `sync` | Mason and parsers without a plugin update |

## Builds

Plugins whose files changed run their build step automatically. Run `:VellumBuild` to build every enabled section that declares one, or name sections to build only those: `:VellumBuild blink-cmp`. Use it after adding a build tool or to rebuild Blink's native fuzzy matcher. Restart Neovim if the plugin was already loaded.

## Cleanup

`:VellumClean` previews installed `vim.pack` plugins that are not part of the configuration and are not active. With names, it previews only those plugins. With a bang, it removes all previewed plugins after confirmation, or only the named ones.

## Lockfile and rollback

The lockfile path comes from the `'packlockfile'` option (by default `nvim-pack-lock.json` in `stdpath("config")`); commit it. To roll back, restore the lockfile, restart Neovim, and run `:VellumUpdate plugins` so `vim.pack` checks out the locked revisions. `:help vellum-update` is the reference.

A local checkout of Vellum is not updated by `:VellumUpdate`; run `git pull` and restart Neovim.
