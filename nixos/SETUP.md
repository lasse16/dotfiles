# NixOS Multi-Host Dotfiles Setup — Research & Decision Report

**Context:** This repo currently uses [Dotter](https://github.com/SuperCuber/dotter) for templating and symlinking dotfiles (but not package installation), plus a single-host NixOS-WSL flake in `nixos/`.
**Goal:** declarative package installation and multiple NixOS host configurations driven by the flake.

---

## Executive Summary

Dotter currently does two jobs:
(1) symlinking/templating user configs, and (2) symlinking `nixos/{configuration,flake}.nix` into `/etc/nixos`.[^1] Package installation already happens declaratively in `configuration.nix` via `users.users.lasse.packages` and `environment.systemPackages`.[^2] The target setup rests on four changes:

1. **Adopt home-manager as a NixOS module** for user packages and dotfiles — it subsumes nearly everything Dotter does on NixOS machines and ties packages to their configs.[^3]
2. **Restructure `nixos/` into per-host directories + shared modules**, with one `nixosConfigurations.<hostname>` output per machine and a small `mkHost` helper.[^4][^5]
3. **Name outputs after hostnames** — `nixos-rebuild` auto-selects `nixosConfigurations."<hostname>"` when the `#name` fragment is omitted.[^6]
4. **Make `/etc/nixos/flake.nix` a link to the repo** (one-time manual symlink, or declaratively via `systemd.tmpfiles`) so plain `sudo nixos-rebuild switch` works with no flags.[^7][^8]

Keep Dotter only for machines that cannot run Nix at all, if any exist.

---

## 1. Current State

### 1.1 What Dotter does today

From `.dotter/global.toml`:[^1]

| Dotter feature | Where it's used |
|---|---|
| **Symlinks** | nvim (`init.lua`, `lua/`, `after/`, …), zk, khard, himalaya, git-cliff, yaml formatter/linter configs, fzf completions |
| **Templates** | `bash/.bashrc.tmpl`, `bash/.profile.tmpl`, `git/.gitconfig.tmpl`, `starship/config.toml.tmpl`, `bash/helpers/ssh_agent.sh.tmpl` |
| **Variables** | `git.name`, `git.email`, `git.default_ssh_key`, `git.special-dirs`, `gpg.signingKey`, `starship.weather-widget-home`, `bash.browser`, `ssh.key-files`, … |
| **Conditionals** | `{{#if dotter.packages.gpg}}` etc. in the bashrc/gitconfig/profile templates[^9][^10] |
| **Per-machine overrides** | `.dotter/local.toml` (gitignored) selects packages and sets variables per machine[^11][^12] |
| **System file deployment** | `nixos/configuration.nix` → `/etc/nixos/configuration.nix`, `nixos/flake.nix` → `/etc/nixos/flake.nix`[^1] |

Note:
`.bashrc` is not self-contained — it sources helpers, aliases and scripts straight out of `$DOTFILES/bash/...` at runtime.[^9] Any target design must keep the repo on disk and reference it.

### 1.2 What the flake does today

From `nixos/flake.nix` and `nixos/configuration.nix`:[^13][^2]

- Single host:
  `nixosConfigurations.nixos`, `x86_64-linux`, NixOS-WSL.
- Two nixpkgs inputs:
  `nixos-25.11` plus a pinned `nixpkgs-neovim` (neovim 0.12.2), passed via `specialArgs`.
- Packages in two places:
  `users.users.lasse.packages` (neovim, starship, eza, fzf, tmux, direnv, fd, gh, ripgrep, git-trim, just) and `environment.systemPackages` (wslu, git).
- **Impurity:** the WSL module comes from the channel path `<nixos-wsl/modules>`, which is not pinned by `flake.lock` — it should become a flake input.[^2][^14]

### 1.3 The gap

One hardcoded host; no shared-module structure; Dotter deploys system files into `/etc/nixos` (unnecessary with flakes); user packages are declared at the NixOS level, disconnected from the dotfiles that configure them.

---

## 2. Target Architecture

```text
~/dotfiles (git repo)
└── nixos/                        # flake root (flake.nix lives here)
    ├── flake.nix
    ├── flake.lock
    ├── modules/
    │   └── common.nix            # shared system config: nix settings, timezone,
    │                             # user account, podman, ssh/gpg agents, base packages
    └── hosts/
        ├── wsl/                  # current machine
        │   ├── default.nix       # WSL-specific config (was configuration.nix)
        │   └── home.nix          # this host's home-manager config
        └── desktop/              # future machine
            ├── default.nix
            ├── hardware-configuration.nix
            └── home.nix
```

```text
┌────────────────────────────────────────────────────────────────┐
│  nixos/flake.nix ──► nixosConfigurations.wsl                   │
│                  └─► nixosConfigurations.desktop               │
│                         │                                      │
│        ┌────────────────┼─────────────────┐                    │
│        ▼                ▼                 ▼                    │
│  modules/common.nix  hosts/<name>/   home-manager              │
│  (shared system)     default.nix     (as NixOS module)         │
│                                        │                       │
│                     ┌──────────────────┼───────────────┐       │
│                     ▼                  ▼               ▼       │
│              programs.git      home.packages    xdg.configFile │
│              programs.starship (user pkgs)      (nvim via      │
│              programs.bash …                    mkOutOfStore-  │
│                                                 Symlink)       │
│                                                                │
│  Dotter: only for non-Nix machines (if any)                    │
└────────────────────────────────────────────────────────────────┘

Deploy:  sudo nixos-rebuild switch            # after bootstrap (see §5)
```

### 2.1 Directory layout is pure convention

The Nix manual defines a flake as "a filesystem tree … that contains a file named `flake.nix` in the root directory" — the location of `flake.nix` is the **only fixed point**, because it defines the flake root passed to `--flake`.[^15] Everything referenced from it (`modules = [ ...
]`, `import ./home`, …) is just relative paths; `hosts/`, `modules/`, `home/` are conventions, not requirements.
Self-contained host dirs (each host's system *and* home config under `hosts/<name>/`, as shown above), flat layouts, or even a flake at the dotfiles repo root are all equally valid.

Two real constraints:

1. **Git tracking.** A flake inside a git repo is fetched as a `git+file:` URL, and "files are fetched directly from the local path as long as they have been added to the Git repository" — untracked files are invisible to builds.
   New `.nix` files must be `git add`-ed (not committed) before `nixos-rebuild` sees them.[^15]
2. **Tree confinement.** Relative references must stay inside the flake's tree — but because this flake is a *subdirectory* of the dotfiles git repo, the whole repo is the tree:
   the manual explicitly notes "a flake in the `/foo` directory of a tree can use `path:../bar` to refer to the flake in `/bar`".[^15] So `../nvim`-style references from `nixos/` resolve fine (tracked files only).
   Still, prefer `mkOutOfStoreSymlink` with absolute paths for live-edited dotfiles (§3.3), and keep Nix code under `nixos/` for clarity.

---

## 3. Key Decisions

### 3.1 Dotter vs. home-manager

| | **A.
Dotter only** (+ multi-host flake) | **B.
home-manager** (NixOS hosts) | **C.
Hybrid** (HM on NixOS, Dotter elsewhere) | |---|---|---|---| | Package installation | NixOS `users.users.*.packages` — works, but detached from configs | `home.packages` + `programs.*` — packages and configs declared together | Same as B on NixOS hosts | | Templating (git email, gpg key, …) | Dotter variables in `local.toml` (uncommitted) | Per-host Nix attrset via `extraSpecialArgs` (committed, type-checked) | Both | | Conditionals (`{{#if packages.gpg}}`) | Dotter package flags | `lib.mkIf` / per-host module imports | Both | | Live-edit workflow (nvim, scripts) | Native (symlinks to repo) | `config.lib.file.mkOutOfStoreSymlink`[^16] | Both | | Machines without Nix | ✅ | ❌ | ✅ Dotter kept for those | | Rebuild granularity | Instant (`dotter deploy`) | `nixos-rebuild switch` for managed files; instant for out-of-store symlinks | Mixed |

**Recommendation:
C, converging toward B.** The Dotter templates map almost 1:1 onto home-manager modules:

- `git/.gitconfig.tmpl` → `programs.git` — `settings` (free-form gitconfig attrset), `signing.key`/`signing.signByDefault`, and `includes` with `condition = "gitdir:..."` cover the `special-dirs` IncludeIf blocks; aliases move into `settings.alias`.[^17]
- `starship/config.toml.tmpl` → `programs.starship.settings` (weather location becomes a per-host variable).
- `bash/.bashrc.tmpl` / `.profile.tmpl` → `programs.bash` (`initExtra`, `profileExtra`, `sessionVariables`).
  The existing pattern of sourcing `$DOTFILES/bash/...` can be kept:
  a small managed bashrc that sources the repo, or an out-of-store symlink for the whole file.
- `ssh_agent.sh.tmpl` → mostly obsolete:
  `programs.ssh.startAgent` and `programs.gnupg.agent` are already enabled at the NixOS level.[^2]
- nvim → `xdg.configFile."nvim".source = config.lib.file.mkOutOfStoreSymlink "${dotfiles}/nvim";` preserves the edit-in-place workflow exactly like Dotter's symlink.[^16]
- himalaya, khard, zk, git-cliff, alacritty, tmux, direnv, fzf → all have `programs.*` modules or can be linked via `xdg.configFile`.

**Migration caveats** (from the home-manager manual):[^16]

1. **File collisions.** Home-manager refuses to overwrite existing unmanaged files (e.g. a Dotter-deployed `~/.gitconfig`).
   Set `home-manager.backupFileExtension = "hm-backup";` during the transition so activation moves Dotter's files aside instead of failing.
2. **Store vs. live paths.** Managed files are symlinked into the read-only Nix store by default — edits go through config + rebuild.
   Use `mkOutOfStoreSymlink` for anything edited frequently (nvim, scripts); store-managed files for everything else (that's what buys reproducibility).

Home-manager also runs standalone on non-NixOS Linux/macOS *with Nix installed* via `homeConfigurations."user@host"` outputs, so "non-NixOS" alone is no reason to keep Dotter — only "no Nix at all" is.[^18][^5]

### 3.2 Package placement

| Layer | Put here |
|---|---|
| `environment.systemPackages` | Tools needed before login / by root / by system services (git, wslu) |
| `home.packages` (home-manager) | All user CLI tools: neovim (pinned input), starship, eza, fzf, tmux, direnv, fd, gh, ripgrep, git-trim, just |
| `programs.<x>.enable` | Anything home-manager has a module for — installs the package *and* wires up its config |

### 3.3 Per-host variables (the `local.toml` replacement)

Define an attrset per host and pass it through `specialArgs` / `home-manager.extraSpecialArgs` (the `myvars` pattern from ryan4yin/nix-config):[^19]

```nix
specialArgs = {
  inherit inputs;
  myvars = {
    dotfiles = "/home/lasse/dotfiles";
    email = "lasse@haffke.me";
    gpgKey = "EC63C8247067CFA8";
    weatherHome = "22453";
    browser = "zen.exe";
  };
};
```

Then in home modules:
`programs.git.settings.user.email = myvars.email;`.
Unlike `local.toml`, this is committed and shared — fine for non-secret data (a GPG key *fingerprint* is public by nature).
For real secrets later, use sops-nix or agenix, not Dotter variables.[^19]

---

## 4. Reference Implementation

```nix
# nixos/flake.nix
{
  description = "Multi-host NixOS configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-25.11";
    nixpkgs-neovim.url = "github:nixos/nixpkgs/4a29d733e8a7d5b824c3d8c958a946a9867b3eb2";

    # Replaces the impure <nixos-wsl/modules> channel import
    nixos-wsl.url = "github:nix-community/NixOS-WSL/main";
    nixos-wsl.inputs.nixpkgs.follows = "nixpkgs";

    home-manager.url = "github:nix-community/home-manager/release-25.11";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = { self, nixpkgs, nixos-wsl, home-manager, ... }@inputs:
    let
      mkHost = hostname: myvars: extraModules:
        nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = { inherit inputs myvars; };
          modules = [
            ./modules/common.nix
            ./hosts/${hostname}
            home-manager.nixosModules.home-manager
            {
              networking.hostName = hostname;
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.backupFileExtension = "hm-backup";
              home-manager.extraSpecialArgs = { inherit inputs myvars; };
              home-manager.users.lasse = import ./hosts/${hostname}/home.nix;
            }
          ] ++ extraModules;
        };
    in {
      nixosConfigurations = {
        wsl = mkHost "wsl" {
          dotfiles = "/home/lasse/dotfiles";
          email = "lasse@haffke.me";
          gpgKey = "EC63C8247067CFA8";
          weatherHome = "22453";
          browser = "zen.exe";
        } [ nixos-wsl.nixosModules.default ];

        desktop = mkHost "desktop" { /* ... */ } [ ];
      };
    };
}
```

This mirrors the official home-manager NixOS-module integration (`home-manager.nixosModules.home-manager` + `useGlobalPkgs`/`useUserPackages` + `extraSpecialArgs`)[^3] and the helper-function approach of mature multi-host configs like ryan4yin/nix-config, whose `lib/nixosSystem.nix` wraps `nixpkgs.lib.nixosSystem` and conditionally attaches home-manager per host.[^20] The `inputs.nixpkgs.follows = "nixpkgs"` lines keep home-manager and NixOS-WSL on the same nixpkgs revision as the system, avoiding duplicate evaluations and version skew.[^19]

**WSL fix:** replace `imports = [ <nixos-wsl/modules> ];` with the pinned flake input above (`nixos-wsl.nixosModules.default` in the host's module list) — the officially documented flake integration, removing the last channel dependency.[^14]

**Shared vs. host-specific:** shared settings (timezone, `nix.settings.experimental-features`, podman, ssh/gpg agents, the `lasse` user) go in `modules/common.nix`; per-host differences (hardware, WSL vs. bare-metal, host packages) go in `hosts/<name>/default.nix`.
Use `lib.mkDefault` in shared modules for values a host may override — the host's plain value wins automatically.[^4]

---

## 5. The Daily Workflow: How `nixos-rebuild` Finds the Config

### 5.1 Hostname-based output selection

When the `#name` fragment is omitted from `--flake`, `nixos-rebuild` looks up `nixosConfigurations."<current hostname>"`.
From the `nixos-rebuild-ng` source:[^6]

```python
nixos_attr = f'nixosConfigurations."{attr or cls._get_hostname(target_host) or "default"}"'
```

- `_get_hostname()` returns `platform.node()` locally (the *runtime* hostname, same as `hostname`/`uname -n`), or runs `uname -n` on the remote with `--target-host`.[^6]
- If the hostname cannot be determined, it falls back to `nixosConfigurations.default` — worth defining as a safety net.[^6]
- **Bootstrap caveat:** detection uses the *current* hostname, not the configured `networking.hostName`.
  On a fresh install (hostname still `nixos`), pass `#<name>` explicitly for the first rebuild; after the first switch the configured hostname is live and auto-detection works.
- **WSL:** `wsl.wslConf.network.hostname` defaults to `config.networking.hostName`, so setting `networking.hostName` in the host config is sufficient.[^21]
- This is only output *selection* — no hardware auto-detection; each host still needs its own output with its own `hardware-configuration.nix`.
- Standalone home-manager behaves analogously:
  `home-manager switch --flake .` defaults to `homeConfigurations."<user>@<hostname>"`.[^18][^5]

### 5.2 Flake auto-discovery (avoiding `--flake` entirely)

When `--flake` is absent, `nixos-rebuild` auto-discovers `/etc/nixos/flake.nix`:[^7]

```python
# Use /etc/nixos/flake.nix if it exists.
default_path = Path("/etc/nixos/flake.nix")
if default_path.exists():
    # It can be a symlink to the actual flake.
    default_path = default_path.resolve()
    return cls.parse(str(default_path.parent), target_host)
```

Options, most to least automatic:

| Approach | Command |
|---|---|
| `/etc/nixos/flake.nix` exists (see §5.3) | `sudo nixos-rebuild switch` |
| `cd` into flake dir + bare flag (`--flake` is `nargs="?"`, defaults to `.`) | `sudo nixos-rebuild switch --flake` |
| Alias in `bash/aliases/nix_aliases.sh` | `alias nrs='sudo nixos-rebuild switch --flake ~/dotfiles/nixos'` |

Notes:
there is **no environment variable** for the flake path (`NIXOS_CONFIG` is classic-mode only); auto-discovery is disabled by `--file`/`--attr`/`--store-path` and by `--no-flake`; the same discovery applies to `nixos-rebuild edit` and `repl`.[^7][^22]

### 5.3 Creating the `/etc/nixos/flake.nix` link

`/etc/nixos` is root-owned, so every approach needs root *somehow* — the question is whether that root step is one-time, outsourced to Dotter, or eliminated.

**a) Manual, once:**

```bash
sudo ln -s /home/lasse/dotfiles/nixos/flake.nix /etc/nixos/flake.nix
```

The symlink never changes, so no tooling is needed to maintain it.
Because `nixos-rebuild` resolves it, the repo's own `flake.lock` is used.[^7] Only `flake.nix` needs linking.

**b) Dotter:** the current `global.toml` already deploys this,[^1] but those targets need root privileges, and keeping Dotter for one static symlink is a poor trade.

**c) Declarative, no Dotter (recommended):** let NixOS create the link during activation (runs as root, self-healing):

```nix
# modules/common.nix — tmpfiles symlink to the live repo
systemd.tmpfiles.rules = [
  "L+ /etc/nixos/flake.nix - - - - ${myvars.dotfiles}/nixos/flake.nix"
];
```

`L+` (re)creates the symlink on every activation/boot — an established NixOS idiom for live-path symlinks.[^8] `myvars.dotfiles` makes the repo path per-host configurable.

**d) Declarative stub flake** (real-world example:
[toof-jp/dotfiles](https://github.com/toof-jp/dotfiles)):[^23]

```nix
environment.etc."nixos/flake.nix".text = ''
  {
    inputs.dotfiles.url = "github:USERNAME/dotfiles?dir=nixos";
    outputs = { dotfiles, ... }: {
      nixosConfigurations.HOST = dotfiles.nixosConfigurations.HOST;
    };
  }
'';
```

With a `github:` URL this builds the *pushed* state (re-fetch with `--refresh`) — ideal for servers and fresh machines without a local clone.
With `path:/home/lasse/dotfiles/nixos` it tracks the local checkout like variant (c).

**Bootstrap caveat (c and d):** the link/stub only exists *after* the first rebuild, so the first deployment on a new machine still needs one explicit reference:
`sudo nixos-rebuild switch --flake ~/dotfiles/nixos#<hostname>` (or `nixos-install --flake ...` on fresh installs).
Every rebuild after that is flag-free.

**Recommendation:** variant **c** in `modules/common.nix` (live repo, local edits take effect immediately, works offline) — or skip `/etc/nixos` entirely and use a shell alias.
Use variant **d** with a `github:` URL for machines provisioned remotely.

---

## 6. Migration Plan (Incremental, Always Working)

1. **Restructure the flake, change nothing else.** Create `hosts/wsl/default.nix` from the current `configuration.nix`, add `modules/common.nix`, add the `nixos-wsl` flake input (removing `<nixos-wsl/modules>`), and verify:
   `sudo nixos-rebuild switch --flake ~/dotfiles/nixos#wsl`.[^14]
2. **Replace the Dotter `/etc/nixos` deployment** with the tmpfiles rule (§5.3c), remove the `[nixos]` package from `.dotter/global.toml` and `nixos` from `.dotter/local.toml`, and `./dotter deploy` once to clean up.[^1]
3. **Add the second host** when it exists:
   `nixos-generate-config` on the machine, copy `hardware-configuration.nix` into `hosts/<name>/`, write a small `default.nix`, add one line to `flake.nix`.
4. **Add home-manager as a NixOS module** with `backupFileExtension` set, initially with an almost empty per-host `home.nix` (`home.stateVersion`, `home.username`, `home.homeDirectory`).
   Rebuild — nothing changes yet.[^3][^16]
5. **Move user packages** from `users.users.lasse.packages` into `home.packages`.
   Rebuild; verify tools stay on PATH.
6. **Migrate Dotter packages one at a time**, easiest first:
   starship → `programs.starship`, git → `programs.git` (port template conditionals to `lib.mkIf`/host vars), then bash, tmux, direnv, fzf.
   After each migration, remove the package from `.dotter/local.toml` and deploy.
   Use `mkOutOfStoreSymlink` for nvim and the `$DOTFILES/bash` sourced files so the live-edit workflow survives.[^16][^17]
7. **Decide Dotter's fate.** If every machine runs Nix, retire Dotter (and `setup.sh`/`disable.sh`/`just deploy`) once the last package is migrated.
   If some machines can't run Nix, keep Dotter scoped to those.
8. **Convenience:** add to the justfile — `switch:
   sudo nixos-rebuild switch` (post-bootstrap) and `update:
   cd nixos && nix flake update`.

---

## 7. Alternatives Considered and Rejected

- **Keeping Dotter's `/etc/nixos` symlinks:** works, but adds a deploy step with zero benefit over a one-time manual symlink or a tmpfiles rule.[^7]
- **Dotter for dotfiles + NixOS only for packages (Option A):** viable and lowest-effort, but keeps two sources of truth for "which tools exist on this machine" (Dotter package list vs. NixOS package list), and Dotter's conditionals duplicate logic that Nix modules express more safely.
  Fine as a transitional state, not as the target.
- **Standalone home-manager (`homeConfigurations`) instead of the NixOS module:** better for non-NixOS hosts, but on NixOS the module integration is strictly more convenient — one `nixos-rebuild` rebuilds system and user config together.[^3][^18] Standalone outputs can be added later for non-NixOS machines that have Nix.
- **flake-parts / haumea / other frameworks:** popular in large configs, but unnecessary overhead for 2–5 hosts; plain `nixosSystem` + a `mkHost` helper is the documented, widely-used pattern.[^4][^20]

---

## Confidence Assessment

**High confidence (verified against this repo and official sources):** the current Dotter/NixOS setup as described in §1 (read directly from the files); hostname-based output selection, `/etc/nixos/flake.nix` auto-discovery with symlink resolution, and bare-`--flake` behavior (read from the `nixos-rebuild-ng` source);[^6][^7][^22] the home-manager NixOS-module integration, collision handling, and `mkOutOfStoreSymlink` (official manual);[^3][^16] the `nixos-wsl` flake input replacing `<nixos-wsl/modules>` (official docs);[^14] `programs.git` covering the templated gitconfig including conditional includes and signing (module source).[^17]

**Assumptions made:** all future hosts run NixOS (the question implies it; if non-Nix machines exist, Option C covers them); the Dotter variables (email, GPG fingerprint, weather location) are non-secret and can be committed; "package installation" means declarative Nix packages, not replacing language-level managers (volta, cargo) — those can stay or be migrated later; the pinned `nixpkgs-neovim` input is preserved as-is via `specialArgs`/`extraSpecialArgs`.

---

## Sources

[^1]:
`.dotter/global.toml` in this repo — lines 75–78 (nixos symlinks), 30–123 (all packages, files, variables).
[^2]:
`nixos/configuration.nix` in this repo — lines 15–48 (WSL import, user packages, system packages).
[^3]:
[nix-community/home-manager](https://github.com/nix-community/home-manager), `docs/manual/nix-flakes/nixos.md` — minimal NixOS-module flake:
`home-manager.nixosModules.home-manager`, `useGlobalPkgs`, `useUserPackages`, `extraSpecialArgs`, `home-manager.users.<name>`.
[^4]:
[NixOS and Flakes Book — Modularize Your NixOS Configuration](https://nixos-and-flakes.thiscute.world/nixos-with-flakes/modularize-the-configuration) — `hosts/<name>/` + `modules/` layout, `imports` merging, `lib.mkDefault`/`mkForce` semantics.
[^5]:
[Misterio77/nix-starter-configs](https://github.com/Misterio77/nix-starter-configs), `standard/flake.nix` — canonical starter with `nixosConfigurations` + `homeConfigurations."user@host"`, overlays, module directories.
[^6]:
[NixOS/nixpkgs](https://github.com/NixOS/nixpkgs), `pkgs/by-name/ni/nixos-rebuild-ng/src/nixos_rebuild/models.py` — `Flake.parse()` (hostname fallback to `"default"`), `Flake._get_hostname()` (`platform.node()` / remote `uname -n`).
[^7]:
[NixOS/nixpkgs](https://github.com/NixOS/nixpkgs), `pkgs/by-name/ni/nixos-rebuild-ng/src/nixos_rebuild/models.py` — `Flake.from_arg()`:
`/etc/nixos/flake.nix` fallback with symlink resolution ("It can be a symlink to the actual flake"); bare-`--flake` (`True`) mapping to `"."`.
[^8]:
Established `systemd.tmpfiles.rules` + `L+` idiom for live-path symlinks; e.g. [Gerg-L/nixos](https://github.com/Gerg-L/nixos) `nixosConfigurations/gerg-desktop/zfs.nix` and [hlbobo/nixos-config](https://github.com/hlbobo/nixos-config) `configuration.nix`.
[^9]:
`bash/.bashrc.tmpl` in this repo — lines 1–18 (sources `$DOTFILES/bash/...`), 81–147 (Dotter conditionals).
[^10]:
`git/.gitconfig.tmpl` in this repo — lines 1–6, 36–41, 95–106 (variables, package conditionals, `special-dirs` IncludeIf loop).
[^11]:
`.dotter/local.toml` in this repo — lines 3–41.
[^12]:
`.gitignore` in this repo — line 9 (`.dotter/local.toml` is gitignored).
[^13]:
`nixos/flake.nix` in this repo — lines 1–27.
[^14]:
[nix-community/NixOS-WSL](https://github.com/nix-community/NixOS-WSL), `docs/src/how-to/nix-flakes.md` — "First add a `nixos-wsl` input, then add `nixos-wsl.nixosModules.default` to your nixos configuration." [^15]:
[Nix Manual — `nix flake`](https://nixos.org/manual/nix/stable/command-ref/new-cli/nix3-flake) — flake definition ("a file named `flake.nix` in the root directory"), path-like reference semantics ("treated as a `git+file:` URL"; "files … as long as they have been added to the Git repository"), and the `path:../bar` legality note for flakes in subdirectories of a tree.
[^16]:
[nix-community/home-manager](https://github.com/nix-community/home-manager), `docs/manual/usage/dotfiles.md` — collision detection ("Existing file … is in the way"), `home-manager.backupFileExtension` for the NixOS-module case, and "To make Home Manager create a link to a live path outside the store, use `config.lib.file.mkOutOfStoreSymlink`".
[^17]:
[nix-community/home-manager](https://github.com/nix-community/home-manager), `modules/programs/git.nix` — `programs.git.settings` (free-form gitconfig), `signing.key`/`signByDefault`/`format`, `includes` with `condition = "gitdir:..."`, `ignores`, `lfs.enable`.
[^18]:
[nix-community/home-manager](https://github.com/nix-community/home-manager), `docs/manual/nix-flakes/standalone.md` — standalone `homeConfigurations` with `home-manager.lib.homeManagerConfiguration`, `home-manager switch --flake`.
[^19]:
[ryan4yin/nix-config](https://github.com/ryan4yin/nix-config), `flake.nix` — `inputs.nixpkgs.follows` usage; per-host variable pattern (`myvars`) referenced from `lib/nixosSystem.nix`.
[^20]:
[ryan4yin/nix-config](https://github.com/ryan4yin/nix-config), `lib/nixosSystem.nix` — helper wrapping `nixpkgs.lib.nixosSystem`, conditionally attaching `home-manager.nixosModules.home-manager` with `useGlobalPkgs`/`useUserPackages`/`backupFileExtension` when `home-modules` are provided.
[^21]:
[nix-community/NixOS-WSL](https://github.com/nix-community/NixOS-WSL), `modules/wsl-conf.nix` — `wsl.wslConf.network.hostname` has `default = config.networking.hostName`.
[^22]:
[NixOS/nixpkgs](https://github.com/NixOS/nixpkgs), `pkgs/by-name/ni/nixos-rebuild-ng/src/nixos_rebuild/__init__.py` — argparse definition of `--flake` (`nargs="?", const=True`), `--no-flake` ("Do not imply --flake if /etc/nixos/flake.nix exists"), auto-detection disabled for `--file`/`--attr`/`--store-path`.
[^23]:
[toof-jp/dotfiles](https://github.com/toof-jp/dotfiles), `nix/hosts/nuc/configuration.nix` — `environment.etc."nixos/flake.nix".text` stub forwarding to `github:toof-jp/dotfiles?dir=nix`:
"Lets plain `sudo nixos-rebuild switch` work on the node (nixos-rebuild picks up /etc/nixos/flake.nix and the attr matching the hostname).
Use `--refresh` to force-fetch the latest dotfiles."
