# Working on Sphynx

Sphynx contains the `sx` Bash CLI, shell configuration, and functions that run external tools in
Docker.

## Find the code

- Use `./sx` from the repository root to run the checkout. Use Bash 5 or later on Linux and macOS.
  Commands need Python (`python3`, `python`, or `python2`) to parse arguments and to show `--help`.
  The dispatcher rejects root.
- `./sx --namespaces` lists namespaces and global commands. `./sx --commands` lists commands. A
  namespace or a global command accepts a unique prefix. A command in a namespace needs its full
  name.
- `modules/cli/` contains namespace directories and executable wrappers for global commands such as
  `test`. Their implementations are in `modules/cli/.internal/global-commands/`.
- `modules/cli/.internal/all.sh` loads the CLI libraries and global command functions. Check
  `modules/cli/.internal/library/` for existing helpers before adding one.
- `modules/dotfiles/` separates common configuration from Linux and macOS configuration. The Docker
  wrappers are in `modules/dotfiles/common/scripts/external_tools.sh`.

## Add or change a command

Follow `modules/cli/docker/ls` and `modules/cli/docker/core/ls.sh` for a namespaced command.

1. Add an executable Bash wrapper at `modules/cli/<namespace>/<command>`. The dispatcher discovers
   executable files without a registry.
2. Enable `errexit`, `nounset`, and `pipefail`. Source `${SPHYNX_CLI_DIR}/.internal/all.sh`, then
   the namespace files relative to `${SPHYNX_NAMESPACE_DIR}`.
3. Put the implementation in `core/<command>.sh`. Keep the name in sync with the wrapper so `--raw`
   can find it. Put helpers shared within the namespace in `shared/shared.sh`.
4. Define the `##?` help template in the wrapper. Call `sx::parse_arguments "${@}"` before checking
   tool dependencies or running the command. Pass the parsed values to the core function named
   `sx::<namespace>::<function>`.

Keep sourced files free of actions that contact services or change state. The test suite sources
them to check function references.

Use two spaces for shell indentation and follow `.editorconfig`. Check platform-specific utilities
and flags on both Linux and macOS.

## Command help

The `##?` block defines both the help text and the Docopt argument parser. For example, the
`docker/ls` wrapper uses this pattern.

```bash
##? List objects
##?
##? Usage:
##?     ls [--ips]
##?
##? Options:
##?     --ips  Show only containers and their respective IPs
##?
##? Examples:
##?     ls
##?     ls --ips
```

- Start each usage pattern with the command name. Keep it on one line. Use five spaces after `##?`
  so the parser sees four spaces of indentation.
- Document each option that the patterns use, and no other option. Reserve `--help`, `--raw`, and
  `--github` for the CLI.
- Add an `Examples:` section. Start at least one example line with the command name. Each such line
  must match a usage pattern.
- Reference each parsed variable in the wrapper with braces, for example `${ips:-}`.
- `./sx test` enforces these rules and hides the reason for a failure. Run
  `python3 modules/cli/.internal/docopt/docopt_lint.py modules/cli/<namespace>/<command>` to see it.
  The docstring of that script has the full list of rules.
- Update the help and examples when behavior changes. Update `README.md` if the change affects its
  instructions or examples. If the change affects the `sphynx` agent skill in the `workstation`
  repository (`modules/dotfiles/.agents/skills/sphynx/SKILL.md`), report that the skill needs an
  update.

## Verify changes

Before running tests, inspect the wrappers and sourced files for side effects. Use fake credentials
and local substitutes for external commands. Some namespaces read the tool name from a variable such
as `SX_K8SCTL`, `SX_FLUXCTL`, `SX_EGCTL`, or `SX_DOTBOT`. Set it to a stand-in script to see the
arguments without a real request. Point `HOME` and relevant configuration paths at a temporary
directory that the test creates and removes.

- `./sx test` checks `--help`, `--raw`, rejection of unsupported flags, help templates, and function
  references. It also tests library and dispatcher behavior. The Docopt checks need Python.
- Add behavior tests in `modules/cli/.internal/global-commands/test.sh`. Follow
  `sx::behavior::test_library` or `sx::behavior::test_dispatcher`. Check output and exit status
  separately because the output assertions ignore exit status.
- `./sx lint` runs shfmt, ShellCheck, Hadolint, and Prettier. `./sx fmt` rewrites files across the
  checkout with shfmt and Prettier. Both commands use Docker and can pull missing images. Run one at
  a time, because the containers have fixed names.
- `.github/workflows/checks.yml` runs lint on Linux and tests on Linux and macOS, for pull requests
  to `main` and pushes to `main`.

## Protect the workstation

- Inspect a command with `./sx <namespace> <command> --help` or `--raw` before use. Never use live
  clusters, databases, cloud accounts, or real credentials for tests.
- Do not run `install/install.sh` for validation. It can generate SSH keys, install software, and
  clone repositories.
- Do not run `./sx workstation setup` or `./sx workstation sync` against a real home directory. Both manifests can replace files. Use a temporary `SX_WORKSTATION_DIR` and fake Homebrew, Ansible and Dotbot for tests.
- `./sx workstation fmt` rewrites files in the private checkout. Use a temporary checkout and a fake Docker command for tests.
