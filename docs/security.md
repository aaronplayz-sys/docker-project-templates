# Container Security

- Run as non-root unless a documented requirement prevents it.
- Do not place secrets in `ARG`, `ENV`, image layers, or build logs.
- Use BuildKit secret mounts for credentials needed during builds.
- Minimize installed packages and remove package-manager metadata.
- Keep base images and dependencies updated.
- Scan images and dependencies in CI.
- Consider a read-only root filesystem; provide explicit writable mounts or paths where needed.
- Drop Linux capabilities the application does not need.
- Consider `no-new-privileges` and resource limits at deployment time.
- Do not expose ports or publish services unless required.
- Treat third-party images and build-context files as supply-chain inputs.

Security controls must be tested against the actual workload. Do not copy hardening flags blindly.

## Applying this in Compose

[`compose/compose.yaml`](../compose/compose.yaml) turns these guidelines into settings:

| Guideline | Compose setting | Default in the template |
|---|---|---|
| Do not expose ports unnecessarily | `ports: ["127.0.0.1:8000:8000"]`, or no `ports` behind a proxy | Active |
| Rotate logs | `logging.options.max-size` / `max-file` | Active |
| Block privilege escalation | `security_opt: [no-new-privileges:true]` | Active |
| Drop unneeded capabilities | `cap_drop: [ALL]` (add back only what is required) | Active |
| Read-only root filesystem | `read_only: true` with `tmpfs` and volumes for writable paths | Commented out |
| Resource limits | `mem_limit`, `cpus`, `pids_limit` | Commented out |

Settings that depend on the workload are commented out. Enable them one at a time and confirm the application still starts and can write what it needs.

### Published ports and host firewalls

Docker manages its own iptables rules, and published ports can bypass host firewalls such as `ufw`. A service published as `"8000:8000"` can be reachable from outside the host even when the firewall denies incoming traffic by default. Bind published ports to `127.0.0.1`, or put services on an internal Docker network and publish only the reverse proxy or tunnel agent.
