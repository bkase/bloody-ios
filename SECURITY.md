# Security Policy

## Execution Trust Model

`bloody-ios` executes the target iOS app's arm64 machine code directly on the
host CPU in the simulator process with the caller's privileges. **It is not a
sandbox or security boundary.** Running an `.app` bundle under `bloody-ios`
carries the same trust assumptions as running any native executable on your
host machine.

## Running Untrusted `.app` Bundles

If you run untrusted, third-party, or user-submitted `.app` bundles, always
place `bloody-ios` inside an explicit isolation boundary:

- **Linux namespaces / Bubblewrap:** run under `bwrap --unshare-all` with a
  read-only root filesystem, an isolated writable temp directory, no network
  access, and only the target `.app` bundle mounted read-only.
- **Hardened containers:** run as an unprivileged user with `--network=none`,
  dropped Linux capabilities (`--cap-drop=ALL`), a strict `seccomp` profile,
  a read-only root filesystem, and resource limits (CPU, memory, PIDs).
- **Hardware virtualization / microVMs:** for multi-tenant CI or adversarial
  workloads, run each execution inside a dedicated VM or microVM boundary
  (such as Firecracker).

## Reporting a Vulnerability

Please **do not** report security vulnerabilities through public GitHub issues.

Instead, open a private **GitHub Security Advisory** via the repository's
**Security** tab (*Report a vulnerability*). Please include:

- A description of the vulnerability and its potential impact.
- Minimal steps to reproduce (or a proof-of-concept).
- The affected commit SHA or version and host environment details.
