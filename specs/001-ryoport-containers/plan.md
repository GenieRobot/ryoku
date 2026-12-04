# Plan: Ryoport Containers page

Based on: spec.md (FR-1 to FR-11).

## Architecture

- `ryoku/apps/ryovm/bin/ryopod`: the helper. Speaks the Podman REST API over the
  user socket. Verbs are allowlisted; the spec goes over stdin for create. No
  shell is built from user input.
- `ryoku/apps/ryovm/quickshell/Singletons/Podman.qml`: state and processes.
  Refresh on engine events (`ryopod events`), not on a timer. Each action has its
  own Process so cancel and status are per action.
- `ryoku/apps/ryovm/quickshell/ContainersPage.qml`: the page. Tabs, list, overview.
- `ryoku/apps/ryovm/quickshell/ContainerNewResource.qml`: volume and pod forms.
- `ryoku/apps/ryovm/quickshell/ContainerCreate.qml`: container form.

## Phases

1. Helper: verbs for list, inspect, act, delete, images, pull (streamed), cancel
   handling, search, volumes, pods, create. Test each verb against the live engine
   with throwaway containers. Never stop `pg-dev`.
2. Singleton: state, events (no timer), a refresh that does not re-select on every
   event (FR-4), per-action status.
3. Page: tabs, list, overview, bottom status line, hold-to-delete component (FR-2,
   FR-3), image rules (FR-7, FR-10), pull panel with cancel (FR-9).
4. Forms: container create routed by kind (FR-5); pod create with port check and
   open-on-failure (FR-6).
5. Registry total: `registry-size` verb for Docker Hub (FR-8).
6. Window run and PR.

## Test layers (runnable)

- Helper: `PATH=$PWD/ryoku/apps/ryovm/bin:$PATH ryopod list`, then each verb
  against a throwaway container named `ryo-probe-*`.
- Shell syntax: `bash -n` on any shell script; `python3 -m py_compile` on ryopod.
- Window: run the dev shell from the checkout (`qs -p ryoku/apps/ryovm/quickshell`),
  drive with ydotool, capture with grim. Record each FR in the PR as a screenshot
  or a note.
- Repo hooks: `git commit` runs them; do not bypass.

## Risks

- Hold component inside a `Flow`: keep the hold state on a stable item so a
  reflow does not reset it (FR-3).
- Events: a restart-loop container emits many events; coalesce them into one
  refresh per burst without a timer, if possible (FR-4). If a timer is needed,
  state the reason and keep it minimal.
- Registry total depends on Docker Hub; other registries show unknown.
- Engine pull has no byte progress; the UI shows the layer line only.

## Commit plan

One commit per phase, each with an impact label (`[ryoku]`, `[docs]`, `[test]`).
