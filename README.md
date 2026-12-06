*This project has been created as part of the 42 curriculum by maaugust.*

<div align="center">
  <img src="https://raw.githubusercontent.com/rfs-hybrid/42-Common-Core/main/assets/covers/cover-inception-bonus.png" alt="Inception Cover" width="100%" />
</div>

<div align="center">
  <h1>🐳 Inception: System Administration with Docker</h1>
  <img src="https://img.shields.io/badge/Docker-Compose-2496ED" />
  <img src="https://img.shields.io/badge/Base_OS-Alpine_3.24.4-0D597F" />
  <img src="https://img.shields.io/badge/Services-8_Containers-blue" />
  <img src="https://img.shields.io/badge/Grade-125%2F100-success" />
</div>

---

## 💡 Description
**Inception** is a System Administration and DevOps project in the 42 curriculum designed to introduce containerization, service orchestration, and infrastructure isolation using **Docker** and **Docker Compose**.

The goal of this project is to architect and deploy a complete, secure multi-container web infrastructure inside a virtual machine. Every service runs in its own dedicated container built from scratch using custom `Dockerfile`s based on **Alpine Linux `3.24.4`**—with no pre-built application images pulled from Docker Hub, no hardcoded credentials, and a single TLS-encrypted HTTPS entry point through **NGINX**.

---

## 🏗️ Architecture & Design Choices

All 8 containers communicate over a private user-defined bridge network (`inception_network`). **NGINX** acts as the sole HTTPS reverse proxy on port `443` (TLSv1.2 / TLSv1.3), while **vsftpd** provides authenticated FTP access directly into the shared WordPress volume.

```mermaid
graph TD
    Client["🌐 Browser / Client"] -->|HTTPS :443 TLSv1.2/1.3| NGINX["NGINX<br/>Reverse Proxy"]
    Client -.->|FTP :21 + 21100-21110| FTP["FTP (vsftpd)"]

    subgraph inception_network ["Docker Bridge Network: inception_network"]
        NGINX -->|FastCGI :9000| WP["WordPress + PHP-FPM 8.4"]
        NGINX -->|HTTP :8080 /adminer/| Adminer["Adminer v6.3.1"]
        NGINX -->|HTTP :8080 /portfolio/| Static["Static Portfolio (NGINX)"]
        NGINX -->|HTTP :8080 /dozzle/| Dozzle["Dozzle v8.14.12"]

        WP -->|TCP :3306| MariaDB["MariaDB"]
        WP -->|TCP :6379| Redis["Redis Object Cache"]
        Adminer -->|TCP :3306| MariaDB
    end

    WP --- WPV[("wordpress-data<br/>/home/maaugust/data/wordpress")]
    NGINX --- WPV
    FTP --- WPV
    MariaDB --- DBV[("mariadb-data<br/>/home/maaugust/data/mariadb")]
    Dozzle -.->|Read-Only| Sock["/var/run/docker.sock"]
```

### 🔹 Mandatory Services
* **NGINX (`nginx:inception`):** Sole HTTPS gateway on port `443`, enforcing TLSv1.2 and TLSv1.3 with an auto-generated 2048-bit RSA self-signed certificate for `maaugust.42.fr`. Proxies PHP execution to WordPress via FastCGI (`wordpress:9000`) and routes all bonus web services under dedicated prefixes (`/adminer/`, `/portfolio/`, `/dozzle/`).
* **WordPress (`wordpress:inception`):** Runs `php-fpm84` (`256M` memory limit, `nobody` pool user) on internal port `9000`. Uses WP-CLI on first boot to download WordPress, generate `wp-config.php`, provision an administrator (`maaugust`) and an `author`-role user (`rfs-hybrid`), and configure Redis object caching before handing off PID 1 via `exec php-fpm84 -F`.
* **MariaDB (`mariadb:inception`):** Custom-configured relational database listening exclusively on internal port `3306` (`bind-address = 0.0.0.0`). Bootstrapped cleanly on first launch with `mariadb-install-db` and credentials loaded from Docker secrets, then run in the foreground via `exec mariadbd --user=mysql --console`.

### 🚀 Bonus Services
* **Redis (`redis:inception`):** Runs as non-root `USER redis` on internal port `6379` as a pure in-memory LRU cache (`maxmemory 256mb`, `allkeys-lru`, disk persistence disabled) protected by a runtime `requirepass` secret and authenticated `PONG` healthcheck.
* **FTP Server (`ftp:inception`):** Chrooted `vsftpd` server (`anonymous_enable=NO`, userlist whitelist, passive ports `21100–21110`) sharing `/var/www/html` with WordPress via `nobody` group permissions (`umask 002` + `g+s`).
* **Static Website (`static:inception`):** Dedicated PHP-free NGINX container on port `8080` serving an interactive personal portfolio and live same-origin Inception Stack Hub at `https://maaugust.42.fr/portfolio/`.
* **Adminer (`adminer:inception`):** Minimal database UI (`v6.3.1`) running as non-root `USER nobody` on `php84 -S 0.0.0.0:8080`, gated behind MariaDB's healthcheck and proxied at `https://maaugust.42.fr/adminer/`.
* **Dozzle (`dozzle:inception`):** Real-time Docker container log viewer and resource monitor compiled from source (`v8.14.12`) via a multi-stage Alpine build (`pnpm` + `protoc` + static Go binary), mounted read-only to `/var/run/docker.sock` and proxied with SSE/WebSocket support at `https://maaugust.42.fr/dozzle/`.

### ⚙️ Engineering Highlights
* **Uniform Minimal Base (`alpine:3.24.4`):** Keeps image sizes small, rebuilds fast, and reduces the package surface area across all 8 services.
* **Proper PID 1 & Crash Recovery:** Every container launches its foreground daemon directly via `exec` or `ENTRYPOINT` exec-form and uses `restart: always` for automatic recovery after unexpected crashes.
* **Healthcheck-Gated Orchestration:** Both `mariadb` and `redis` run authenticated healthchecks (`mariadb-admin ping` and `REDISCLI_AUTH=... redis-cli ping | grep PONG`) so `wordpress` and `adminer` start only once backing stores are ready.
* **Streamed Observability & Secret Hygiene:** NGINX, Static NGINX, and Adminer stream request logs directly to `stdout`/`stderr` for Dozzle, while sensitive `wp config set` operations use `--quiet` so secrets do not leak into container logs.

### 🛡️ Lab Scope vs. Production Hardening
This stack is engineered for an isolated local 42 virtual machine. Adapting the same architecture for an internet-facing production deployment would typically involve three upgrades:
* **CA-Signed TLS Certificates:** Replace the self-signed OpenSSL certificate with automated ACME certificates (e.g., Let's Encrypt via Certbot or an ACME-native proxy).
* **Encrypted File Transfer:** Replace plaintext FTP (`vsftpd`) with SFTP over SSH or explicit FTPS with TLS enforced on both control and data channels.
* **Docker Socket Isolation:** Place a restricted read-only Docker socket proxy (filtering to `/containers` and `/events`) in front of `/var/run/docker.sock` rather than mounting the host daemon socket directly into Dozzle.

---

## 📸 Visual Showcase

<table align="center">
  <tr>
    <th align="center" colspan="2">Static Portfolio & Live Inception Stack Hub (<code>/portfolio/</code>)</th>
  </tr>
  <tr>
    <td align="center" colspan="2">
      <img src="https://raw.githubusercontent.com/rfs-hybrid-42-common-core/Inception/main/assets/portfolio.png" alt="Static Portfolio and Live Inception Stack Hub" width="800"/>
    </td>
  </tr>
  <tr>
    <th align="center">WordPress Site (<code>/</code>)</th>
    <th align="center">WP-Admin & Redis Object Cache (<code>/wp-admin/</code>)</th>
  </tr>
  <tr>
    <td align="center">
      <img src="https://raw.githubusercontent.com/rfs-hybrid-42-common-core/Inception/main/assets/wordpress.png" alt="WordPress Public Site" width="500"/>
    </td>
    <td align="center">
      <img src="https://raw.githubusercontent.com/rfs-hybrid-42-common-core/Inception/main/assets/wp-redis.png" alt="WordPress Admin Redis Object Cache Connected" width="500"/>
    </td>
  </tr>
  <tr>
    <th align="center">Dozzle Live Log Monitor (<code>/dozzle/</code>)</th>
    <th align="center">Adminer Database UI (<code>/adminer/</code>)</th>
  </tr>
  <tr>
    <td align="center">
      <img src="https://raw.githubusercontent.com/rfs-hybrid-42-common-core/Inception/main/assets/dozzle.png" alt="Dozzle Real-Time Container Logs" width="500"/>
    </td>
    <td align="center">
      <img src="https://raw.githubusercontent.com/rfs-hybrid-42-common-core/Inception/main/assets/adminer.png" alt="Adminer MariaDB Interface" width="500"/>
    </td>
  </tr>
</table>

---

## ⚖️ Theoretical Comparisons (Mandatory)
*As required by the subject, below are the architectural trade-offs and design justifications for the core technologies used in this project.*

### 1. Virtual Machines vs. Docker
While both technologies isolate workloads, they operate at different layers of the stack.

| Feature | Virtual Machines (VMs) | Docker Containers |
| :--- | :--- | :--- |
| **Virtualization Layer** | Hardware-level via a Hypervisor (VirtualBox / KVM) | OS-level (shares the host Linux kernel) |
| **Guest OS** | Complete, independent OS and kernel per VM | Isolated userspace only; no separate kernel |
| **Resource Footprint** | Heavy (gigabytes of RAM and disk per instance) | Lightweight (megabytes per container) |
| **Startup Time** | Seconds to minutes (full OS boot sequence) | Milliseconds to seconds (starts a single process) |
| **Isolation Mechanism** | Hardware virtualization (VT-x / AMD-V) | Linux Kernel **Namespaces** and **cgroups** |
| **Best Use Case** | Running different OS kernels or strict multi-tenant sandboxes | Microservices, reproducible deployments, and CI/CD pipelines |

**Design Choice:** Inception combines both—a headless **Alpine Linux VM** provides a clean, portable host environment, while **Docker** isolates all 8 services inside that VM with low memory overhead and rapid rebuilds.

### 2. Secrets vs. Environment Variables
Both mechanisms inject configuration at runtime, but they offer very different security properties.

| Feature | Environment Variables (`srcs/.env`) | Docker Secrets (`/run/secrets/*`) |
| :--- | :--- | :--- |
| **Storage Mechanism** | Injected into process environment (`ENV`) | Mounted as temporary in-memory files (`tmpfs`) |
| **Exposure Risk** | Visible via `docker inspect`, `printenv`, crash dumps, and child processes | Readable only inside containers explicitly granted that secret |
| **Version Control** | Risk of accidental credential leaks if passwords are stored in `.env` | Cleanly separated into untracked `secrets/*.txt` files |
| **Intended Data** | Non-sensitive config (`DOMAIN_NAME`, `DB_NAME`, usernames, emails) | Sensitive credentials (DB, WordPress, Redis, and FTP passwords) |

**Design Choice:** Non-sensitive topology settings live in `srcs/.env` (templated via `srcs/.env.dummy`), while all 6 passwords (`db_root_password`, `db_password`, `wp_admin_password`, `wp_user_password`, `redis_password`, `ftp_password`) are mounted as **Docker Secrets** under `/run/secrets/` and read only by the services that need them.

### 3. Docker Network vs. Host Network
Docker's networking drivers determine how containers discover one another and what gets exposed on the host.

| Feature | Docker Bridge Network (`inception_network`) | Host Network (`network_mode: host`) |
| :--- | :--- | :--- |
| **Network Isolation** | Dedicated network namespace and virtual interface per container | Container shares the host's network stack directly |
| **Service Discovery** | Built-in Docker DNS resolves peers by service name (`mariadb`, `redis`, `wordpress`) | No automatic container DNS; services talk over `localhost` |
| **Port Exposure** | Only explicitly published `ports:` are reachable from outside | Every listening container port binds directly to the host |
| **Port Conflicts** | Multiple containers can share internal port `8080` (`adminer`, `static`, `dozzle`) | Collisions occur whenever two services listen on the same port |

**Design Choice:** `network_mode: host` removes network isolation and is forbidden by the subject. Using the custom bridge network `inception_network` provides internal DNS resolution, lets `adminer`, `static`, and `dozzle` all bind internal port `8080` cleanly, and keeps `mariadb`, `redis`, and `wordpress` inaccessible from the host.

### 4. Docker Volumes vs. Bind Mounts
Container layers are ephemeral; stateful data must be persisted outside the container filesystem.

| Feature | Docker Named Volumes | Standard Bind Mounts |
| :--- | :--- | :--- |
| **Management** | Managed by the Docker daemon (`docker volume ls`) | Managed directly via raw host paths (`./dir:/container/dir`) |
| **Portability & Tooling** | Referenced by logical name across multiple containers | Tightly coupled to the host's directory layout |
| **Initialization** | Docker can seed an empty volume from image contents | Overlays and hides pre-existing container directory files |
| **Host Location** | Default `/var/lib/docker/volumes/` (or pinned via `driver_opts`) | Arbitrary host path |

**Design Choice:** To satisfy both named Docker volumes and the mandatory `/home/maaugust/data/` host storage requirement, `mariadb-data` and `wordpress-data` are declared as **named volumes using the `local` driver with `type: none` and `o: bind`**, binding directly to `/home/maaugust/data/mariadb` and `/home/maaugust/data/wordpress`.

---

## 🛠️ Instructions & Documentation

### 📖 Dedicated Manuals
Detailed operational and developer guides live at the root of this repository:

* [**👉 USER_DOC.md — User & Administrator Guide**](./USER_DOC.md): Overview of provided services, starting/stopping the stack, accessing web/admin/FTP interfaces, managing credentials, and verifying service health.
* [**👉 DEV_DOC.md — Developer & Architecture Guide**](./DEV_DOC.md): Setting up the environment from scratch, configuring `srcs/.env` and `secrets/`, `Makefile` & Compose workflows, volume persistence internals, key technical decisions, audits, and live configuration changes.

### ⚡ Quick Start
Make sure Docker, Docker Compose v2, `make`, `srcs/.env` (copied from `srcs/.env.dummy`), and the 6 `secrets/*.txt` files are prepared (see [`DEV_DOC.md`](./DEV_DOC.md)), and that `127.0.0.1 maaugust.42.fr` is configured in `/etc/hosts`.

```bash
# Clone the repository
git clone https://github.com/rfs-hybrid-42-common-core/Inception.git
cd Inception

# Create host data directories, build all images, and start the stack
make

# Inspect running containers or follow live logs
make status
make logs

# Stop and remove containers & network (preserves persistent data)
make down

# Full wipe (removes containers, images, volumes, and /home/maaugust/data)
make fclean
```

Once started, access the stack through NGINX at **`https://maaugust.42.fr/`**.

---

## 📚 Resources & References

**Guides & Video Tutorials:**
* **[How to Install and Configure Alpine Linux (2027 Edition) — tony (YouTube)](https://www.youtube.com/watch?v=NKggFBdee94):** Walkthrough of installing Alpine Linux from ISO (`setup-alpine`), configuring `doas` and `apk`, and understanding `musl` vs. `glibc` and OpenRC vs. systemd.

**Official Documentation:**
* **[Docker Engine & Dockerfile Reference](https://docs.docker.com/reference/dockerfile/):** Multi-stage builds, layer caching, non-root `USER`, and PID 1 signal handling.
* **[Docker Compose Specification](https://docs.docker.com/reference/compose-file/):** Bridge networks, Docker `secrets`, `healthcheck`, `depends_on` conditions, and bind-backed `local` named volumes.
* **[NGINX Documentation](https://nginx.org/en/docs/):** TLSv1.2/TLSv1.3 configuration, FastCGI (`fastcgi_pass`), and WebSocket/SSE reverse proxying.
* **[WP-CLI Handbook](https://make.wordpress.org/cli/handbook/):** Automated headless WordPress provisioning, role management, and Redis object cache setup.
* **[MariaDB Knowledge Base](https://mariadb.com/kb/en/documentation/):** `mariadb-install-db`, `--bootstrap` initialization, and `mariadb-admin` healthchecks.
* **[Alpine Linux Wiki](https://wiki.alpinelinux.org/):** `apk` package management, OpenRC, PHP 8.4, and `vsftpd` PAM setup.
* **[Redis](https://redis.io/docs/) / [Adminer](https://www.adminer.org/) / [Dozzle](https://dozzle.dev/guide/getting-started):** Official documentation for the bonus caching, database administration, and container log-monitoring services.

---

### 🤖 AI Usage & Transparency
In alignment with the pedagogical guidelines of the 42 curriculum, AI tools were used strictly as a technical sounding board and documentation assistant rather than a substitute for hands-on systems engineering:

* **Troubleshooting & Diagnostics:** Used to reason through virtualization and networking edge cases (such as VirtualBox KVM/vCPU tuning, SSH SOCKS5 tunneling on unprivileged 42 cluster workstations, NGINX SSE headers for Dozzle, and WordPress canonical URL redirects during live port changes).
* **Documentation & Structuring:** Assisted in organizing and formatting `README.md`, `USER_DOC.md`, and `DEV_DOC.md` to align cleanly with the project rubric and repository conventions.
* **Hands-On Ownership:** Every Dockerfile, entrypoint script, configuration file, and Compose rule was built, debugged, rebuilt from scratch, and verified directly inside the Alpine VM to ensure complete technical mastery for peer evaluation.
