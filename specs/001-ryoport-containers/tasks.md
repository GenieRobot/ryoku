# Tasks: Ryoport Containers page

Owner: unassigned. Blockers: see spec.md "Blocker decisions".
Format: `[ ] Txxx path - description (depends on: ...)`

- [ ] T001 ryoku/apps/ryovm/bin/ryopod - list, inspect, act (start/stop/restart), delete with allowlist (depends on: none)
- [ ] T002 ryoku/apps/ryovm/bin/ryopod - images, image, image-remove, search, pull (streamed), cancel on SIGTERM (depends on: T001)
- [ ] T003 ryoku/apps/ryovm/bin/ryopod - volumes, pods, pod-create with port range check, pod actions (depends on: T001)
- [ ] T004 ryoku/apps/ryovm/bin/ryopod - create (spec on stdin, allowlist) (depends on: T001)
- [ ] T005 ryoku/apps/ryovm/bin/ryopod - registry-size for Docker Hub (depends on: T002)
- [ ] T006 ryoku/apps/ryovm/quickshell/Singletons/Podman.qml - state, events with no timer, coalesced refresh (FR-4) (depends on: T001-T005)
- [ ] T007 ryoku/apps/ryovm/quickshell/ContainersPage.qml - tabs, list, overview, bottom status line (FR-11) (depends on: T006)
- [ ] T008 ryoku/apps/ryovm/quickshell/ContainersPage.qml - hold-to-delete (FR-2, FR-3) (depends on: T007)
- [ ] T009 ryoku/apps/ryovm/quickshell/ContainersPage.qml - image rules: REMOVE only when local (FR-10), pull panel with cancel (FR-9) (depends on: T007)
- [ ] T010 ryoku/apps/ryovm/quickshell/ContainerNewResource.qml - pod form: port range, stay open on failure (FR-6) (depends on: T003)
- [ ] T011 ryoku/apps/ryovm/quickshell/ContainerCreate.qml - create routes to container, not pod (FR-5) (depends on: T004)
- [ ] T012 tests/ryopod-checks.sh - helper checks for T001 to T005 (depends on: T005)
- [ ] T013 window run - FR-1 to FR-11 checked in a live window, screenshots in the PR (depends on: T008-T011)
- [ ] T014 PR - open against Ryoku-dev/ryoku main, after repo hooks pass (depends on: T013)
