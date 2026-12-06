# 🛠️ Developer Documentation (`DEV_DOC.md`)

This guide explains how to set up the **Inception** environment from scratch, build and operate the stack with `make` and Docker Compose, inspect service internals and data persistence, verify hardening, and safely perform live configuration changes.

## 📑 Table of Contents
1. [💻 Environment Setup from Scratch](#-environment-setup-from-scratch)
2. [📂 Repository Structure](#-repository-structure)
3. [🏗️ Building & Launching the Project](#️-building--launching-the-project)
4. [⚙️ Managing Containers, Images & Networks](#️-managing-containers-images--networks)
5. [💾 Data Persistence & Volume Internals](#-data-persistence--volume-internals)
6. [🧠 Key Technical Decisions](#-key-technical-decisions)
7. [🧪 Audit, Persistence & Hardening Tests](#-audit-persistence--hardening-tests)
8. [🔧 Live Configuration Changes & Troubleshooting](#-live-configuration-changes--troubleshooting)
9. [🌍 Portability: Running Outside 42 / Non-Alpine Hosts](#-portability-running-outside-42--non-alpine-hosts)

---

## 💻 Environment Setup from Scratch

### 1. Host Prerequisites
The infrastructure is built and tested inside a headless **Alpine Linux** Virtual Machine (VirtualBox with KVM paravirtualization and 2+ vCPUs). Required host tools and settings:
* **Docker Engine** (`docker`)
* **Docker Compose v2** (`docker compose`)
* **GNU Make** (`make`)
* **`doas`** (used by `make fclean` to clean root/container-owned data under `/home/maaugust/data`)
* **Git**, **curl**, and **OpenSSL** (for cloning and testing)
* **VirtualBox Networking (Headless VM):** Configure Adapter 1 as **NAT** with a port-forwarding rule mapping Host `127.0.0.1:2222` to Guest port `22` for SSH shell and SOCKS5 tunnel access.

Install and enable Docker on Alpine Linux:
```sh
doas apk update
doas apk add docker docker-cli-compose make git curl openssl
doas rc-update add docker default
doas rc-service docker start
doas addgroup "$USER" docker
```
*(Log out and back in so the `docker` group membership takes effect.)*

### 2. Local Domain Resolution (`/etc/hosts`)
Point your configured domain to the VM's loopback address:
```sh
echo "127.0.0.1 maaugust.42.fr" | doas tee -a /etc/hosts
```

### 3. Provision `srcs/.env` from `srcs/.env.dummy`
`srcs/.env` is excluded from Git. Copy the tracked template and populate your values:
```sh
cp srcs/.env.dummy srcs/.env
```

Required variables in `srcs/.env`:
```dotenv
# Domain Setup
DOMAIN_NAME=maaugust.42.fr

# Database Setup (MariaDB)
DB_NAME=maaugust-db
DB_USER=rfs-hybrid

# Wordpress Setup
WP_URL=https://maaugust.42.fr
WP_TITLE=maaugust-wp
WP_ADMIN_USER=maaugust
WP_ADMIN_EMAIL=maaugust@student.42porto.com
WP_USER=rfs-hybrid
WP_USER_EMAIL=rfs-hybrid@github.com

# FTP Server Setup
FTP_USER=rfs-hybrid
```

### 4. Provision Docker Secret Files (`secrets/`)
The `secrets/` directory is excluded from Git. Create all 6 secret files referenced in `srcs/docker-compose.yml` (entrypoint scripts strip `\r\n`, and `printf '%s'` avoids trailing newlines):
```sh
mkdir -p secrets
printf '%s' 'strong_root_pass'     > secrets/db_root_password.txt
printf '%s' 'strong_db_pass'       > secrets/db_password.txt
printf '%s' 'strong_wp_admin_pass' > secrets/wp_admin_password.txt
printf '%s' 'strong_wp_user_pass'  > secrets/wp_user_password.txt
printf '%s' 'strong_redis_pass'    > secrets/redis_password.txt
printf '%s' 'strong_ftp_pass'      > secrets/ftp_password.txt
chmod 600 secrets/*.txt
```

---

## 📂 Repository Structure

```text
Inception/
├── Makefile                        # Lifecycle targets (up, down, start, stop, status, logs, clean, fclean, re)
├── README.md                       # Project overview, architecture, comparisons & references
├── USER_DOC.md                     # User and administrator guide
├── DEV_DOC.md                      # Developer setup & maintenance documentation
├── .gitignore                      # Ignores srcs/.env and secrets/
├── secrets/                        # Untracked Docker secret files (*.txt)
│   ├── db_password.txt
│   ├── db_root_password.txt
│   ├── ftp_password.txt
│   ├── redis_password.txt
│   ├── wp_admin_password.txt
│   └── wp_user_password.txt
└── srcs/
    ├── .env                        # Untracked runtime environment variables
    ├── .env.dummy                  # Tracked template for srcs/.env
    ├── docker-compose.yml          # Orchestration for all 8 services, network, volumes & secrets
    └── requirements/
        ├── mariadb/
        │   ├── Dockerfile          # Alpine 3.24.4 + mariadb & mariadb-client
        │   ├── conf/
        │   │   └── mariadb-server.cnf
        │   └── tools/
        │       └── script.sh       # Idempotent bootstrap + exec mariadbd --console
        ├── nginx/
        │   ├── Dockerfile          # Alpine 3.24.4 + nginx & openssl
        │   ├── conf/
        │   │   └── default.conf    # TLS 1.2/1.3, FastCGI & reverse proxy routes
        │   └── tools/
        │       └── script.sh       # Self-signed cert gen + DOMAIN_NAME substitution
        ├── wordpress/
        │   ├── Dockerfile          # Alpine 3.24.4 + php84-fpm, extensions & WP-CLI
        │   ├── conf/
        │   │   └── www.conf        # PHP-FPM pool (nobody, 0.0.0.0:9000)
        │   └── tools/
        │       └── script.sh       # Idempotent WP-CLI + Redis cache + shared group perms
        └── bonus/
            ├── adminer/
            │   └── Dockerfile      # Alpine 3.24.4 + php84 + Adminer v6.3.1 (USER nobody)
            ├── dozzle/
            │   └── Dockerfile      # Multi-stage Alpine 3.24.4 source build (v8.14.12)
            ├── ftp/
            │   ├── Dockerfile      # Alpine 3.24.4 + vsftpd + PAM config
            │   ├── conf/
            │   │   └── vsftpd.conf # Chrooted passive FTP (21100-21110)
            │   └── tools/
            │       └── script.sh   # User creation, nobody group sharing & userlist
            ├── redis/
            │   ├── Dockerfile      # Alpine 3.24.4 + redis (USER redis)
            │   ├── conf/
            │   │   └── redis.conf  # 256MB allkeys-lru pure memory cache
            │   └── tools/
            │       └── script.sh   # Runtime /tmp/redis.conf with requirepass secret
            └── static/
                ├── Dockerfile      # Alpine 3.24.4 + nginx (zero PHP)
                ├── conf/
                │   └── default.conf
                └── site/           # Personal portfolio & Live Inception Stack Hub
                    ├── avatar.png
                    ├── index.html
                    ├── script.js
                    └── style.css
```

---

## 🏗️ Building & Launching the Project

The root `Makefile` wraps `docker compose -f ./srcs/docker-compose.yml` (`COMPOSE`) and manages `/home/maaugust/data` (`DATA_DIR`):

```sh
# Create /home/maaugust/data/{mariadb,wordpress}, build all 8 images, and start the stack
make

# Equivalent manual commands
mkdir -p /home/maaugust/data/mariadb /home/maaugust/data/wordpress
docker compose -f ./srcs/docker-compose.yml up -d --build
```

### Startup Order & Build Notes
1. **`mariadb` & `redis`** start first and run authenticated healthchecks every `5s`:
   * `mariadb`: `mariadb-admin ping -h 127.0.0.1 -u "$$DB_USER" -p"$$(tr -d "\r\n" < /run/secrets/db_password)" --silent`
   * `redis`: `REDISCLI_AUTH="$$(tr -d "\r\n" < /run/secrets/redis_password)" redis-cli ping | grep PONG`
2. **`wordpress`** waits for both `mariadb` and `redis` (`condition: service_healthy`), runs idempotent WP-CLI installation and Redis cache activation, configures group-writable setgid permissions (`chmod -R g+w` and `chmod g+s`) for FTP interoperability, and starts `php-fpm84 -F`.
3. **`adminer`** waits for `mariadb` (`condition: service_healthy`).
4. **`ftp`** waits for `wordpress`, creates `$FTP_USER`, adds it to group `nobody`, and launches `vsftpd`.
5. **`nginx`** starts once `wordpress`, `adminer`, `static`, and `dozzle` are created, generates its self-signed certificate (`/C=PT/ST=Porto/L=Porto/O=42/OU=42Porto/CN=$DOMAIN_NAME`) if absent, substitutes `$DOMAIN_NAME`, and serves port `443`.
6. **`dozzle`** uses a two-stage `Dockerfile` (`alpine:3.24.4 AS builder` compiling frontend assets via `pnpm` and Go/gRPC binaries with `protoc` + `CGO_ENABLED=0`) before copying only `/usr/local/bin/dozzle` into a clean Alpine runtime image.

---

## ⚙️ Managing Containers, Images & Networks

### `Makefile` Lifecycle Targets
* `make` / `make up` — Ensure host data directories exist, build images, and start the stack.
* `make down` — Stop and remove containers and `inception_network` (keeps images and volumes).
* `make stop` / `make start` — Stop or resume existing containers without recreating them.
* `make status` — Run `docker compose ps`.
* `make logs` — Stream combined logs with `docker compose logs -f`.
* `make clean` — Run `down --rmi all --remove-orphans` (keeps volumes and `/home/maaugust/data`).
* `make fclean` — Run `clean`, remove volumes, run `docker system prune -af --volumes`, and delete `/home/maaugust/data` via `doas rm -rf`.
* `make re` — Full wipe (`fclean`) and fresh rebuild (`all`).

> ⚠️ **Host-Wide Prune Notice:** Because `make fclean` invokes `docker system prune -af --volumes`, it removes all unused Docker resources across the entire Docker daemon—not only containers belonging to `inception`. Use `make clean` or `make down` if you share this host with other Docker projects.

### Useful Direct Docker Commands
```sh
# Rebuild and recreate a single modified service without restarting the whole stack
docker compose -f ./srcs/docker-compose.yml up -d --build nginx

# Open an interactive shell inside a container
docker exec -it wordpress sh
docker exec -it mariadb sh

# Inspect network topology and assigned container IPs
docker network inspect inception_inception_network

# Inspect named volumes and host bind devices
docker volume inspect inception_mariadb-data inception_wordpress-data

# Validate NGINX syntax without restarting
docker exec nginx nginx -t

# Verify Redis authenticated healthcheck log
docker inspect --format='{{.State.Health.Status}}: {{range .State.Health.Log}}[exit={{.ExitCode}}] {{.Output}}{{end}}' redis

# Flush WordPress Redis object cache after manual DB edits
docker exec wordpress wp cache flush --allow-root --path=/var/www/html

# Test automatic crash recovery (bypasses Docker's manual-stop suppression of docker kill)
doas kill -9 "$(docker inspect -f '{{.State.Pid}}' mariadb)"
sleep 8 && docker ps --filter name=mariadb
```

---

## 💾 Data Persistence & Volume Internals

Stateful data is isolated from container lifecycles using two named Docker volumes declared in `srcs/docker-compose.yml` under project name `inception`:

| Compose Volume | Docker Volume Name | Mounted In | Host Bind Device | Stored Data |
| :--- | :--- | :--- | :--- | :--- |
| **`mariadb-data`** | `inception_mariadb-data` | `mariadb:/var/lib/mysql` | `/home/maaugust/data/mariadb` | MariaDB system tables & `maaugust-db` InnoDB database files |
| **`wordpress-data`** | `inception_wordpress-data` | `wordpress:/var/www/html`<br>`nginx:/var/www/html`<br>`ftp:/var/www/html` | `/home/maaugust/data/wordpress` | WordPress PHP core, `wp-config.php`, Redis object-cache drop-in, uploads & FTP files |

### Persistence & Permissions Behavior
* Both volumes use `driver: local` with `type: none` and `o: bind`, providing named-volume management pinned directly to `/home/maaugust/data/`.
* **Surviving Restarts:** `make down && make up` recreates all containers and `inception_network` while leaving `/home/maaugust/data/` intact. MariaDB skips `mariadb-install-db` when `/var/lib/mysql/mysql` exists, and WordPress skips download/install when `wp-config.php` and `wp core is-installed` pass.
* **Read-Only Socket Mount:** `dozzle` mounts `/var/run/docker.sock:/var/run/docker.sock:ro` strictly read-only so it can stream container logs and stats without mutating the Docker daemon.
* **Ephemeral Redis Cache:** `redis.conf` sets `save ""` and `appendonly no`, keeping Redis purely in memory (backed by MariaDB as the source of truth).

---

## 🧠 Key Technical Decisions

* **Shared WordPress + FTP Permissions Without `chmod 777`:** `wordpress/tools/script.sh` assigns `/var/www/html` to `nobody:nobody` with group-write (`g+w`) and setgid directories (`g+s`), `ftp/tools/script.sh` adds `$FTP_USER` to group `nobody`, and `vsftpd.conf` sets `local_umask=002`. Files created via FTP inherit the `nobody` group and remain writable by PHP-FPM and readable by NGINX without world-writable permissions.
* **Why `seccomp_sandbox=NO` Is Set in `vsftpd.conf`:** Docker already confines containers with its own default seccomp profile, which conflicts with `vsftpd`'s internal seccomp filter and causes FTP connections to fail unless disabled.
* **Why Dozzle's NGINX Block Disables Buffering (`3600s` Timeouts):** Dozzle streams real-time logs over Server-Sent Events (SSE) and WebSockets. Setting `proxy_buffering off`, `proxy_cache off`, `chunked_transfer_encoding off`, and `3600s` read/send timeouts prevents NGINX from buffering log chunks or prematurely closing live streams.
* **Why Dozzle Uses a Multi-Stage `Dockerfile`:** Compiling Dozzle `v8.14.12` from source satisfies the no-prebuilt-application-image constraint while the second `alpine:3.24.4` stage discards Go, Node.js, `pnpm`, and `protoc`, shipping only a static `CGO_ENABLED=0` binary.
* **In-Place `$DOMAIN_NAME` Substitution in `nginx/tools/script.sh`:** Substituting `$DOMAIN_NAME` with `sed -i` works cleanly across restarts of the same container, but changing `DOMAIN_NAME` in `srcs/.env` later requires recreating/rebuilding `nginx` (`docker compose -f ./srcs/docker-compose.yml up -d --build nginx`) so `script.sh` starts from a fresh `default.conf` template.

---

## 🧪 Audit, Persistence & Hardening Tests

### 1. PID 1 & Non-Root Process Audit
Verify every container runs its real foreground daemon as PID 1 (no `tail -f` / `sleep infinity` loops) and check process users (`mysql`, `redis`, `nobody`, `nginx`):
```sh
for c in nginx wordpress mariadb redis ftp adminer static dozzle; do
  echo "=== $c ==="
  docker exec "$c" ps -o pid,user,comm
done
```

### 2. Secret Hygiene Audit
Confirm passwords are not injected into container environment variables and do not appear in startup logs:
```sh
docker inspect mariadb wordpress redis ftp --format '{{.Name}}: {{.Config.Env}}'
docker logs wordpress 2>&1 | grep -i password || echo "No password references in logs"
```

### 3. Container Hardening Checks
Verify `static` contains no PHP runtime and `dozzle` mounts the Docker socket strictly read-only:
```sh
# Must print exit=1 (no PHP installed in static container)
docker exec static sh -c 'which php php84 2>&1; echo "exit=$?"'

# Must show RW=false
docker inspect dozzle --format '{{range .Mounts}}{{.Source}} -> {{.Destination}} (RW={{.RW}}){{"\n"}}{{end}}'
```

### 4. Teardown Persistence vs. VM Reboot Persistence
* **Volume survival across container recreation:** Run `make down && make up` and verify WordPress posts, users, and comments remain intact under `/home/maaugust/data/`.
* **Boot recovery & `restart: always`:** Run `doas reboot` inside the VM; once Alpine boots and OpenRC starts the Docker service, all 8 containers come back up automatically with data preserved. *(Re-establish any `ssh -D` SOCKS5 tunnel from the host after the reboot.)*

---

## 🔧 Live Configuration Changes & Troubleshooting

### Modifying Service Ports Live
When changing a port during development or defense, update the listener, its caller(s), and Docker port declarations before running `make down && make up`:

| Service & Example | Exact Files / Directives to Update |
| :--- | :--- |
| **NGINX host port** (`443 → 8443`) | `srcs/docker-compose.yml` (`ports: "8443:443"`). To open WordPress directly on `:8443` without a `301` redirect back to `:443`, also update `home`/`siteurl` via `wp option update` and run `wp cache flush`. |
| **NGINX container port** (`443 → 8443`) | `srcs/requirements/nginx/conf/default.conf` (`listen`), `srcs/requirements/nginx/Dockerfile` (`EXPOSE`), and container side of `ports:` in `srcs/docker-compose.yml`. |
| **WordPress PHP-FPM** (`9000 → 9001`) | `srcs/requirements/wordpress/conf/www.conf` (`listen`), `srcs/requirements/wordpress/Dockerfile` (`EXPOSE`), `srcs/docker-compose.yml` (`expose`), and `srcs/requirements/nginx/conf/default.conf` (`fastcgi_pass`). |
| **MariaDB** (`3306 → 3307`) | `srcs/requirements/mariadb/conf/mariadb-server.cnf` (`port`), `srcs/requirements/mariadb/Dockerfile` (`EXPOSE`), `srcs/docker-compose.yml` (`expose` + healthcheck `-P 3307`), and `wordpress/tools/script.sh` / `wp-config.php` (`dbhost` / `DB_HOST`). |
| **Redis** (`6379 → 6380`) | `srcs/requirements/bonus/redis/conf/redis.conf` (`port`), `redis/Dockerfile` (`EXPOSE`), `srcs/docker-compose.yml` (`expose` + healthcheck `-p 6380`), and `WP_REDIS_PORT` in `wordpress/tools/script.sh` / `wp-config.php`. |
| **Adminer / Static / Dozzle** (`8080 → 8081`) | Service listen port (`adminer/Dockerfile` `php84 -S`, `static/conf/default.conf`, or `DOZZLE_ADDR` env var), corresponding `Dockerfile` `EXPOSE`, `srcs/docker-compose.yml` `expose`, and matching `proxy_pass` in `nginx/conf/default.conf`. |

### Common Operational Notes
* **`wordpress` logs empty after a restart:** Expected when `/home/maaugust/data/wordpress` is already initialized. WP-CLI setup only runs on first boot, and Alpine's default `php-fpm84` writes daemon notices to `/var/log/php84/error.log` inside the container.
* **`docker kill` does not trigger `restart: always`:** Docker treats `docker kill` as an explicit manual stop and suppresses the restart policy. Always verify automatic restart by sending `SIGKILL` directly to the container's host PID (`doas kill -9 "$(docker inspect -f '{{.State.Pid}}' <service>)"`).
* **Secrets safety in logs:** `wordpress/tools/script.sh` passes `--quiet` to `wp config set WP_REDIS_PASSWORD` so the Redis password is never printed into `docker logs` or Dozzle during clean-room provisioning.

---

## 🌍 Portability: Running Outside 42 / Non-Alpine Hosts

If deploying this repository outside a 42 Alpine Linux VM, update three host-specific settings:

| Setting | Current Location | Adjustment for Other Hosts |
| :--- | :--- | :--- |
| **Privilege Escalation (`doas`)** | `Makefile` (`fclean` target) | Replace `doas rm -rf $(DATA_DIR)` with `sudo rm -rf $(DATA_DIR)` on Debian, Ubuntu, Fedora, or macOS. |
| **Host Data Directory** | `Makefile` (`DATA_DIR`) & `srcs/docker-compose.yml` (`volumes.*.driver_opts.device`) | Update `/home/maaugust/data` in both files to match your local user path. |
| **FTP Passive Address** | `srcs/requirements/bonus/ftp/conf/vsftpd.conf` (`pasv_address`) | Currently `127.0.0.1` for local/tunneled access; set to your host's LAN IP if connecting from another machine on the network. |
