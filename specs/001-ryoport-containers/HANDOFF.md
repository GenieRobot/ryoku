# Handoff: Ryoport Containers page (rootless Podman)

Status: Proposed. Written before any code, so a fresh conversation can rebuild.
Base: `Ryoku-dev/ryoku` main at `0bf11741b` (release 1.1.0).
Branch: `GenieRobot/ryoku` `feat/ryoport-containers`.

## What was built earlier, and what was lost

Earlier work lived in a scratch checkout on a local branch `feat/ryoport-containers`
(HEAD `5793718`, 11 commits, based on an older ryoku tree). The scratch directory
was pruned on Dec 4, and nothing was pushed to GitHub. The work is not recoverable
from this machine or the remote. This rebuild starts from upstream main.

What the earlier work covered (to rebuild, not to copy blindly):
- A Containers page in the ryovm app (FLEET section): tabs for containers, images,
  volumes, pods. Overview pane with live stats, actions, logs, shell and files.
- `ryopod`: a Python helper that speaks the rootless Podman REST API over
  `$XDG_RUNTIME_DIR/podman/podman.sock`. Verbs for list, inspect, start, stop,
  restart, delete, images, pull, image-remove, search, volumes, pods, create.
  Input is validated by an allowlist; the spec goes over stdin, never argv.
- A `Podman` singleton (state, streams via `ryopod events`, no timers for refresh).
- Create-container form with validation; ports bind to 127.0.0.1.

## What was found in testing (the bugs to fix in the rebuild)

1. Delete with a hold did nothing after the hold. Cause: the hold reset its own
   progress before firing the action, and the button sat inside a `Flow` that
   re-created it on reflow.
2. Narrow window: the `Flow` reflow moved buttons to the next row and lost focus,
   so the action never completed.
3. Events flicker: a container with restart-on-failure emits an event on each
   restart; each event triggered a full refresh and re-select. The page redrew
   several times a second.
4. Adding a container created a pod instead. Route the create form by its own
   kind, not the pod tab.
5. Clicking a pod flashed its info too fast to read. Same refresh loop as (3).
6. Pod create: a bad host port (123) was refused by the helper with a clear
   error. The page then showed a confusing message and did not let the user
   retry with a valid port. The form must stay open and state the valid range
   (1024 to 65535) before sending.
7. Pull did not show in the list (search results stayed on screen). Fixed by
   clearing search and selecting the pulled image.
8. Pull progress: the engine's pull stream sends no byte counts and no per-layer
   completion lines. The progress bar never moved. Registry total is available
   for Docker Hub images by manifest (token + manifest GET), so a total can be
   shown on click. Live bytes were NOT found reliably; deferred.
9. Pull cancel: wired to SIGTERM on the helper process. Verified at helper level.
10. REMOVE on an image that is not pulled must be hidden. Only show it for local
    images.
11. Status messages belong at the bottom of the page, with a bottom margin.

## Not done (decided)

- Docker tab: NOT in scope. The system's `ryoku-docker` helper is Ryoku-owned,
  scoped to one container (ryoku-cobalt), and polkit-gated. Adding arbitrary
  Docker verbs means changing a privileged package-owned script. Needs a separate
  decision. The user's group membership is `wheel`; the `docker` group is not
  used (it is passwordless root).
- Live download bytes and speed: deferred. No reliable source found. Revisit if a
  byte source is found without polling.

## Ground rules that apply here

- Repo rules (AGENTS.md, CONTRIBUTING.md): the repo is the source of truth; never
  edit a live machine and copy back. Git hooks must pass; never `--no-verify`.
- Hooks reject em-dashes in text files and filler phrases in added comments.
  Use commas, colons, periods, or parentheses.
- Events over timers. The ryovm code should not poll. Refresh on engine events.
- Only ryopod's allowlisted verbs may reach the engine. The UI never builds shell
  strings from user input.
- Secrets: never print or commit a password. Pod and container create must not
  echo secrets.

## Verification plan (to run before the PR)

1. Helper: `ryopod` verbs against a live rootless engine (pg-dev must stay
   running; use throwaway containers for delete tests).
2. Window: run the dev shell (`qs -p`) and drive the page; capture with grim.
   Check: hold-to-delete works, wide and narrow windows, no flicker with a
   restart-loop container, pods and containers create, pull shows in the list.
3. Repo gates: pre-commit hook passes; `bash -n` on new scripts; the ryovm
   checks in `tests/` still pass.

## Open decisions for the owner

- Docker tab: drop, or a separate PR with a reviewed root path.
- Whether the PR ships Podman only (recommended).
