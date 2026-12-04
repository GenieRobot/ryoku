# Research: decisions and findings

| Finding | Evidence | Decision | Consequence |
|---|---|---|---|
| Engine pull stream has no byte counts or per-layer completion | `POST libpod/images/pull` stream, captured in this session | Show the layer line; no byte bar | FR-9 shows the log line only |
| Live download bytes: no reliable source | Store and `/var/tmp/container_images_storage*` did not track the download; `du` too slow for 500 ms | Deferred (out of scope) | Revisit with a byte source that needs no polling |
| Registry layer sizes are in the manifest | Docker Hub token + manifest GET for busybox, nginx, postgres | Show a total on click for Docker Hub | FR-8; other registries show unknown |
| Pod host port 123 is refused by the helper | `ryopod pod-create` returns "host port must be between 1024 and 65535" | Check the range in the form too | FR-6 |
| Events stream restarts on each container restart | `ryopod events` shows init/start/died/restart per crash of a restart-loop container | Coalesce refreshes (FR-4) | No per-event full refresh |
| Docker helper is Ryoku-owned and scoped to ryoku-cobalt | `/usr/sbin/ryoku-docker` (package ryoku-desktop); five verbs; polkit rule 46-ryoku-docker.rules | Docker tab out of scope | Blocker for owner |
| Upstream main has no containers code | `git ls-tree` of Ryoku-dev/ryoku main at 0bf11741b | Build from main | Earlier work not recoverable |
| Repo commit hooks | `.githooks/commit-msg` requires an impact label; `pre-commit` rejects em-dashes and filler | Follow both | Labels: `[ryoku]`, `[docs]`, `[test]` |
| License | Ryoku repo LICENSE; no vendored Podman code used | Re-implement against the Podman REST API docs | No copyleft code copied |

## Docker root actions (decided)

| Decision | Choice | Why |
|---|---|---|
| Root prompt | System polkit dialog, via `pkexec` | The password never passes through the container app or any pipe |
| Helper | `ryoku/apps/ryovm/bin/ryodocker`, allowlisted verbs only | Same pattern as `ryopod`; no caller flags reach docker |
| Polkit action | `org.ryoku.ryovm.docker`, `auth_admin_keep` (one prompt, cached by polkit) | One dialog per session, as requested |
| Install of the policy | Ryoku package file, owned by the package; not edited in this checkout | Privileged file needs the package owner's review |

## Docker group membership (resolved)

The user was in the `docker` group, which is root-equivalent (any process run as
the user can reach the Docker socket). It was removed with `gpasswd -d` through the
system polkit prompt. A new login cannot reach `/var/run/docker.sock`
(`root:docker`, mode 0660). Docker actions must now go through
`pkexec /usr/bin/ryodocker`, and that needs the polkit policy and the helper
installed by the package (not done here).
