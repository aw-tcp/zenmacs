# Zenmacs

[![Check](https://github.com/aw-tcp/zenmacs/actions/workflows/check.yml/badge.svg)](https://github.com/aw-tcp/zenmacs/actions/workflows/check.yml)

An Emacs distribution with modal editing, one leader key and a quiet interface.
The configuration is literate: every part explains itself.

> Early days: the layout may still change.

![The dashboard, with recent files and projects](docs/dashboard.png)

| Code and Magit | Notes in Org |
|---|---|
| ![Python code beside the Git status](docs/git.png) | ![Notes with a table, tasks and code](docs/org.png) |

The colors are [Bark](https://github.com/if-not-nil/bark), prod. if-not-nil. They
come from `themes/bark.json`; set `zen/palette-file` to another file of that shape
to follow your desktop, or to `nil` for Modus Vivendi. The transparency depends on
the compositor.

## Requirements

Emacs 31 or later with tree-sitter and SQLite, Git, a C compiler, `rg` and `fd`.
Spelling needs Enchant with its headers. The interface is set in Iosevka with
Nerd Font icons. `SPC k d` lists what is missing.

## Try it

It does not touch your current configuration:

```sh
git clone https://github.com/aw-tcp/zenmacs.git ~/zenmacs
emacs --init-directory ~/zenmacs
```

The first start downloads the packages, at the commits in `elpaca.lock`.
Press `SPC k ?` for the quick start and `SPC k g` to search the keys.

## Make it yours

`SPC f c` opens `~/.config/zenmacs/user.el`, which stays out of this repository:

```elisp
;;; user.el -*- lexical-binding: t; -*-
(setq zen/modules '(prog git org terminal)
      zen/notes-directory "~/Notes/"
      zen/spell-languages "en_US")
```

| Module | What it adds |
|---|---|
| `prog` | Language servers, debugger, formatting, diagnostics |
| `git` | Magit, Forge, changes in the fringe, conflicts |
| `org` | Tasks, agenda, linked notes, export |
| `reading` | PDF, EPUB, feeds, offline manuals |
| `terminal` | Ghostel, per project or floating |
| `media` | Audio and video player |
| `agent` | Coding agents in Agent Shell |
| `mail` | mu4e; off by default, needs an account |

A module left out leaves no dead keys. Every variable is described in
[`core/startup.org`](core/startup.org), under "Personal settings".

## Change the code

Edit the `.org` files in `core/` and `modules/`. Saving one in Zenmacs writes the
`.el` next to it; so does `emacs -Q --batch -l tests/tangle.el`.

```sh
emacs -Q --batch -l tests/check.el   # Keys, tools and generated files.
sh tests/install.sh                  # Install from nothing and start.
```

Everything of Zenmacs starts with `zen/` (commands and settings) or `zen-` (files
and tests).

## License

Zenmacs is free software: you can redistribute it and modify it under the terms
of the [GNU General Public License](LICENSE), version 3 or, at your option, any
later version. It comes with no warranty.

The Bark colors keep [their own license](themes/bark.LICENSE).
