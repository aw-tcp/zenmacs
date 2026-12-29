# Zenmacs

An Emacs 31+ distribution: Meow for modal editing, one leader key, literate Org files.
`README.org` is for users; this file is for agents that change the code.

## Commands

Run them in the root, in this order after a change:

```sh
emacs -Q --batch -l tests/tangle.el   # Write every .el from its .org.
emacs -Q --batch -l tests/check.el    # All the tests; there is no filter for one.
```

`check.el` never downloads. It uses the packages already built in
`~/.config/emacs/elpaca/builds/`, or in the `elpaca/` of the folder named by
`ZENMACS_PACKAGES`.

`sh tests/install.sh` installs whatever is missing at the commits in `elpaca.lock`,
starts a daemon and checks it. It writes `elpaca/` and `var/` in the root, so run it
in a separate clone. CI runs it and then `check.el` on every
push, in Ubuntu and Arch Linux (`check.yml`).

## This folder may be a live configuration

`~/.config/emacs` can be a link to it, with an Emacs running from here.

- Do not start another Emacs on this folder to try something: both would write the
  same history and session in `var/`. Copy the folder and use `--init-directory`.
- Never restart or kill the user's daemon. You may be running inside it.
- Leave the ignored files alone (`var/`, `elpaca/`, `bookmarks.eld`, `agent-shell/`…):
  they are the user's state, not build output.
- A change only takes effect after a restart. Say so instead of claiming it is active.

## Layout

| Path | What it is |
|---|---|
| `init.el` | Written by hand. Loads `core/`, then the modules in `zen/modules`, then `core/session` |
| `core/*.org`, `modules/*.org` | The source. Each writes the `.el` of the same name |
| `early-init.el`, `banner.txt`, `templates.eld` | Generated from `core/startup`, `core/appearance` and `core/completion` |
| `lisp/zen-*.el` | Longer code, written by hand |
| `lisp/zen-languages.el` | `zen/languages`: server, REPL, run and tests of each language |
| `lisp/zen-menu.el` | What `?` shows in each mode |
| `themes/bark-theme.el` | Takes its colors from the JSON that `zen/palette` returns, dark or light |
| `tests/zen-*-test.el` | Loaded by `check.el` |

## Rules

- **Edit the `.org`, never the generated `.el`**, and commit both. A test compares them.
- **Nothing personal.** The repository is public. Accounts, folders and languages go in
  `~/.config/zenmacs/user.el`, read before everything. A new setting is a `defvar` with a
  neutral default under "Personal settings" in `core/startup.org`; it lands in
  `early-init.el`, so no package and no frame exists yet.
- `~/.config/zenmacs/config.el` is the user's, read last. Never edit either file unasked.
- **The core does not depend on modules.** A module adds its own keys, with
  `define-keymap :keymap zen/open-map …` or `zen/leader-group`, so that leaving it out
  leaves no dead keys. In the core, guard optional commands with `fboundp`.
- A new module also goes in `zen-test/modules` in `tests/check.el`, in the table of
  `README.org` and, if it is on by default, in `zen/modules`.
- Names start with `zen/` (commands and settings) or `zen-` (files, features and tests).
  `aw-keys`, `aw-scope` and `aw-leading-char-face` belong to ace-window: do not rename them.
- Never ask "are you sure?" about what can be undone or what the user just asked for. Ask only
  before losing something for good or running code from a file.
- State goes in `var/`, through `locate-user-emacs-file`. Anything new that stores the text
  or the name of a file must skip `zen/private-p` in `modules/security.org`.
- Prefer what Emacs already has to a new package. After adding or updating one, the user
  runs `M-x zen/lock-packages` to write `elpaca.lock`; do not edit it by hand. A new Ghostel
  also needs its sums in `modules/terminal.org`; a test compares the version.
- Inside a source block, a line that starts with `*` or `#+` needs a comma before it, or
  Org ends the block there.
- What a user notices goes in `CHANGELOG.org`. A release changes `zen/version` in
  `core/tools.org`, the changelog and the tag together.
- Users update from the branch `stable`. CI moves it after the tests pass; never push to it.

## Keys

- Object, then action: `SPC w d`. The same action keeps the same letter in every group.
- Never replace a key that Emacs already has, globally or in a mode: add to the leader, or use
  one that is free there. `tests/native-keys.el`, run by `install.sh`, compares them.
  The exception is `j` and `k`, which move in every list: `M-j` and `M-k` do what the mode had.
  A command that does the same job better may take the place of the native one on its keys:
  list it in `zen/better-commands`, in `lisp/zen-native.el`, as `consult-line` for Isearch.
  A good key with a useless command may move, if that command stays on another key; list it in
  `zen-native/moved`.
- Each command has a single key in the leader. A test enforces it, aliases included.
- What makes sense only in some place also goes in its menu, in `lisp/zen-menu.el`, with a
  function that hides it where it cannot work.
- A new command gets a title in `lisp/zen-key-guide.el`; Which-Key shows it too.
- The tour in `lisp/zen-tutor.el` is the only documentation for users. What a person has to
  learn gets a lesson there, and so does each module; a test asks for the second.
- Every `=SPC …=` in `README.org` must exist. A test presses them, and the ones of the tour
  in `lisp/zen-tutor.el`.

## Style

- Everything is in English: code, comments, messages, documentation and commits.
- Comments say why, not what, in short sentences. The prose of the Org files explains the
  choice to someone reading the configuration for the first time.
- Commits are one short sentence about the result, such as "Bark colors by default".
- A bug that froze or broke Emacs gets a test with the reason in a comment.

## What the tests do not see

They run without a screen. For anything visual, say it was not checked, or look at it in a
real frame. A daemon loads files before it has one, so colors and `display-graphic-p` may
be wrong at load time; `zen/first-frame` in `core/session.org` handles that.
