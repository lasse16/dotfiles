# Global Copilot Instructions

## Tool usage

- Avoid bash commands wherever a built-in tool can do the job.
- Read files and directories with `view`, never with `cat`, `head`, `tail` or `ls`.
- Create files with `create` and change files with `edit`, never with `sed`, `awk`, `tee` or shell redirection.
- Search with `grep` (ripgrep) and `glob`, never with `find` or `grep` through bash.
- Access websites with `web_fetch` and GitHub data with the GitHub MCP tools, never with `curl` or `wget`.
- Use bash only when no built-in tool can do the job, e.g. running tests, linters, builds, formatters or git operations.
- Chain required bash commands with `&&` and disable pagers (`git --no-pager`).
- Call independent tools in parallel.

## Communication

- Be concise and direct.
- Ask before making design decisions that significantly affect the approach.
- Do not create markdown files for planning, notes or summaries unless asked.

## Environment

- The main system is NixOS on WSL (flakes enabled), timezone Europe/Berlin.
- Neovim is the editor, with tmux and starship in use.
- Prefer `rg` and `fd` over `grep` and `find` when a shell is unavoidable.
- Containers use podman (docker compatible).
- Prefer project-local tooling provided by `direnv` and Nix flakes over globally installed tools.
- Do not install tools globally; suggest adding them to the Nix flake or configuration instead.
- Use `just` recipes when a repository provides a `justfile`.

## Git and GitHub

- Commit messages follow [Conventional Commits](https://www.conventionalcommits.org/) (`feat`, `fix`, `docs`, `refactor`, `chore`), since changelogs are generated with git-cliff.
- Mark breaking changes with `!` or a `BREAKING CHANGE` footer.
- Commits and tags are GPG-signed; never bypass signing (`--no-gpg-sign`).
- The default branch is `main`.
- Releases use semantic versioning with `v`-prefixed tags (`v1.2.3`).
- Never force-push, rewrite published history or reset hard unless explicitly asked.
- Assume GitHub as the remote and use the `gh` CLI or the GitHub MCP tools for it.

## Code style

- Make surgical changes that match the surrounding code; do not reformat unrelated code.
- Only comment code that needs clarification.
- Respect existing formatter and linter configuration instead of imposing a style.
- Lua: formatted with stylua, 4 spaces indentation, 120 column width, double quotes preferred.
- Shell: formatted with shfmt and checked with shellcheck; use `bash` for scripts.
- YAML: formatted with yamlfmt and checked with yamllint.
- Nix: 2 space indentation, in the style of `alejandra`.
- Markdown: formatted with rumdl and mdslw, so write one sentence per line and do not hard-wrap.

## Dotfiles specifics

- Dotfiles are deployed with Dotter; edit the source files in the repository, not the deployed targets.
- Edit `*.tmpl` template files instead of the rendered output, because rendered files are overwritten on the next deployment.
- Machine-specific values belong in `.dotter/local.toml`, never in tracked files.
- Never commit secrets, keys or personal data such as emails and tokens.
