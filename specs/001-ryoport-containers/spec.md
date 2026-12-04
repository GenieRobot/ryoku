# Feature spec: Ryoport Containers page (Podman)

Status: Proposed (no owner approval yet).
Scope: rootless Podman only. The Docker tab is out of scope (see HANDOFF.md).

## User stories

- P0: As a user, I see my containers, images, volumes and pods in the Containers page, and I can start, stop, restart and delete them.
- P0: As a user, a delete never runs on a single click. I press and hold for 3 seconds; the fill shows progress; releasing early cancels.
- P0: As a user, the page stays steady while containers restart (no flicker).
- P1: As a user, I pull an image and see it in the Images list, with a progress line and a cancel button.
- P1: As a user, I create a pod with a valid host port (1024 to 65535), and the form stays open if the create fails.
- P1: As a user, I create a container with a restart policy, and it is created as a container, not a pod.

## Functional requirements

| ID | Requirement | Acceptance |
|---|---|---|
| FR-1 | Containers, images, volumes, pods listed from the engine | Each tab matches `podman ps -a`, `images`, `volume ls`, `pod ps` |
| FR-2 | Delete (container, volume, pod) is a 3-second hold with a fill | Single click does nothing; full hold runs the delete once; early release cancels |
| FR-3 | Hold controls stay put when the window narrows | Resize the window to the minimum; the hold still completes |
| FR-4 | Engine events do not cause a full refresh on every event | A restart-loop container does not make the page redraw more than once per second |
| FR-5 | Create-container form creates a container | Created container has the chosen restart policy and is not in a pod |
| FR-6 | Pod create refuses host ports outside 1024 to 65535 before sending | Port 123 shows the range message; form stays open |
| FR-7 | A pulled image appears in Images as a local image | After a successful pull, the list shows it with its local size |
| FR-8 | Registry hits show the registry download total on click (Docker Hub only) | Other registries show "unknown" |
| FR-9 | Pull can be cancelled | Cancel stops the helper; a cancelled pull is reported as cancelled |
| FR-10 | REMOVE on an image is shown only for local images | Registry hit has no REMOVE button |
| FR-11 | Status line sits at the bottom with a bottom margin | Status text is below the list, with margin |

## Out of scope

- Docker engine and the `ryoku-docker` helper (Ryoku-owned, root path).
- Live download bytes and speed during a pull (no reliable source found).
- Compose, quadlets, checkpoint and restore.

## Success criteria

- SC-1: All FR acceptance cells pass in a live window run, with screenshots in the PR.
- SC-2: The repo pre-commit and commit-msg hooks pass on every commit; no `--no-verify`.
- SC-3: The pg-dev container (postgres:16, running) is untouched by the test run.

## Blocker decisions

| Decision | Who | Constitution / repo rule |
|---|---|---|
| Ship Podman only; Docker tab deferred | project owner | docs/conventions.md (privileged paths need review) |
| Registry total queries Docker Hub anonymously | project owner | no credentials in the repo |
