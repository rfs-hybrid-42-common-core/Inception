# 🛡️ Inception Defense Guide

> **Command Tags:**
> * **`[HOST]`** — Run on the 42 cluster workstation terminal.
> * **`[VM]`** — Run inside your Alpine Linux VM SSH session (`~/Inception`).

---

## Phase 0: Pre-Defense Launch (2 Minutes Before Start)

Run these on the **42 workstation (`[HOST]`)** after starting your Alpine VM in VirtualBox.

| Goal | Command (`[HOST]`) | What It Does |
| :--- | :--- | :--- |
| **SSH + SOCKS5 tunnel** | `ssh -D 1080 -p 2222 maaugust@127.0.0.1` | Opens your VM shell **and** starts a SOCKS5 proxy on host port `1080` so Chrome resolves `maaugust.42.fr` using the VM's `/etc/hosts`. |
| **Chrome (Admin window)** | `google-chrome --proxy-server="socks5://127.0.0.1:1080" --user-data-dir=/tmp/inception-admin --no-first-run https://maaugust.42.fr/ &` | Launches a clean, extension-free browser routed into the VM. *(Swap `google-chrome` for `chromium` if needed.)* |
| **Chrome (2nd User window)** | `google-chrome --proxy-server="socks5://127.0.0.1:1080" --user-data-dir=/tmp/inception-user --no-first-run https://maaugust.42.fr/wp-login.php &` | Opens an isolated cookie jar so you can stay logged in as `maaugust` and `rfs-hybrid` side by side. |
| **Preview `.md` docs** | `mkdir -p /tmp/eval-docs && scp -P 2222 maaugust@127.0.0.1:~/Inception/{README,USER_DOC,DEV_DOC}.md /tmp/eval-docs/ && code /tmp/eval-docs/*.md` | Copies your docs off the VM into VS Code (`Ctrl+Shift+V` for rendered preview). *(Or read directly in the VM with `less README.md`.)* |

* **Firefox fallback (`[HOST]`):** Open **Settings → Network Settings → Manual proxy configuration**, set **SOCKS Host** to `127.0.0.1`, **Port** to `1080`, select **SOCKS v5**, and check **Proxy DNS when using SOCKS v5**.

---

## Phase 1: Repo Hygiene & Forbidden-Patterns Audit (`[VM]`)

Run inside `~/Inception` to prove your repository follows Inception rules before or after starting containers.

```sh
# 1. Confirm clean Git state and verify srcs/.env & secrets/ are NOT tracked
git status
git ls-files | grep -E "(\.env$|secrets/)" || echo "Clean: no secrets or .env tracked"
```
* **What it shows:** Only `srcs/.env.dummy` is tracked; real secrets and `.env` stay local.

```sh
# 2. Scan Dockerfiles & Compose for forbidden directives (should print NOTHING)
grep -rnE "(:latest|network_mode|links:|tail -f|sleep infinity|while true)" srcs/
```
* **What it shows:** No `:latest` tags, no host networking, no legacy `--link`, and no infinite-loop hacks.

```sh
# 3. Verify credentials are NOT exposed in container environment variables
docker inspect mariadb wordpress redis ftp --format '{{.Name}}: {{.Config.Env}}'
```
* **What it shows:** Passwords live in `/run/secrets/*` (tmpfs), not in `ENV`.

---

## Phase 2: Build, Containers, Network, Volumes & PID 1 (`[VM]`)

### `Makefile` Quick Reference
* `make` / `make up` — Creates `/home/maaugust/data/{mariadb,wordpress}`, builds all 8 images, starts containers.
* `make status` — Runs `docker compose ps` (shows `Up` and `(healthy)` states).
* `make down` — Stops and removes containers + network (**keeps data**).
* `make fclean` — Wipes containers, images, volumes, and `/home/maaugust/data` (**full clean-room reset**).

### Core Infrastructure Inspection Commands
```sh
# Show all 8 running containers, ports, and healthcheck status
make status
```
* **Expected:** All 8 `Up`; `mariadb` and `redis` show `(healthy)`; only `nginx` (`443`) and `ftp` (`21`, `21100-21110`) publish host ports.

```sh
# Prove every image was built locally with the right name from Alpine 3.24.4
docker images
```
* **Expected:** `nginx:inception`, `wordpress:inception`, `mariadb:inception`, `redis:inception`, `ftp:inception`, `adminer:inception`, `static:inception`, `dozzle:inception`.

```sh
# Prove a dedicated custom bridge network exists (not default bridge or host)
docker network ls
docker network inspect inception_inception_network --format '{{range .Containers}}{{.Name}} -> {{.IPv4Address}}{{"\n"}}{{end}}'
```
* **Expected:** All 8 containers attached to `inception_inception_network` with internal bridge IPs.

```sh
# Prove named Docker volumes are bound to /home/maaugust/data/
docker volume ls
docker volume inspect inception_mariadb-data inception_wordpress-data --format '{{.Name}} -> {{.Options.device}}'
```
* **Expected:** `inception_mariadb-data -> /home/maaugust/data/mariadb` and `inception_wordpress-data -> /home/maaugust/data/wordpress`.

```sh
# PID 1 & non-root daemon audit across all 8 containers
for c in nginx wordpress mariadb redis ftp adminer static dozzle; do
  echo "=== $c ==="
  docker exec "$c" ps -o pid,user,comm
done
```
* **What it shows:** Each container runs its actual foreground daemon as PID 1 (`nginx`, `php-fpm84`, `mariadbd`, `redis-server`, `vsftpd`, `php84`, `dozzle`)—no shell wrappers or `sleep`/`tail` loops.

---

## Phase 3: NGINX & TLSv1.2 / TLSv1.3 Security (`[VM]`)

```sh
# 1. Confirm plain HTTP (port 80) is CLOSED (should fail with Connection refused)
curl -I http://maaugust.42.fr/

# 2. Confirm HTTPS (port 443) responds cleanly on all routes
curl -Ik https://maaugust.42.fr/
curl -Ik https://maaugust.42.fr/adminer/
curl -Ik https://maaugust.42.fr/portfolio/
curl -sk -D - -o /dev/null https://maaugust.42.fr/dozzle/

# 3. Confirm TLSv1.2 / TLSv1.3 is negotiated and certificate CN=maaugust.42.fr
openssl s_client -connect maaugust.42.fr:443 -servername maaugust.42.fr </dev/null 2>/dev/null \
  | grep -E "Protocol|Cipher"
openssl s_client -connect maaugust.42.fr:443 -servername maaugust.42.fr </dev/null 2>/dev/null \
  | openssl x509 -noout -subject -dates

# 4. Negative test: confirm insecure TLSv1.1 is REJECTED (should fail handshake)
openssl s_client -connect maaugust.42.fr:443 -tls1_1 </dev/null
```

---

## Phase 4: WordPress & MariaDB Checks

### 1. WordPress Dual-User Demo (Browser + `[VM]`)
* **Verify accounts via CLI (`[VM]`):**
  ```sh
  docker exec wordpress wp user list --allow-root --path=/var/www/html
  ```
  * **Expected:** `maaugust` (`administrator`, avoids forbidden `admin` name) and `rfs-hybrid` (`author`).
* **Browser demo:**
  * **Window 1** (`https://maaugust.42.fr/wp-admin`): Log in as `maaugust` (`secrets/wp_admin_password.txt`), edit a post/page, and show it live on `https://maaugust.42.fr/`.
  * **Window 2** (`https://maaugust.42.fr/wp-login.php`): Log in as `rfs-hybrid` (`secrets/wp_user_password.txt`), open a post, and submit a comment (confirming *"Logged in as rfs-hybrid"*).

### 2. MariaDB CLI Login & Non-Empty Verification (`[VM]`)
```sh
# Check the DB password first if needed
cat secrets/db_password.txt; echo

# Connect interactively inside the mariadb container
docker exec -it mariadb mariadb -h 127.0.0.1 -u rfs-hybrid -p
```
*(Use `-h 127.0.0.1` so MariaDB connects over TCP, matching `'rfs-hybrid'@'%'`.)*

Once at the `MariaDB [(none)]>` prompt, run these queries one by one:
```sql
SHOW DATABASES;
USE `maaugust-db`;
SHOW TABLES;
SELECT ID, user_login, user_email FROM wp_users;
SELECT comment_ID, comment_author, comment_content FROM wp_comments;
EXIT;
```
* **What it shows:** The `maaugust-db` database (wrapped in backticks because of the hyphen) contains all `wp_*` tables, both WordPress accounts, and the test comment.

---

## Phase 5: Persistence, Crash Recovery & VM Reboot

### 1. Container Teardown Persistence (`[VM]`)
```sh
make down && make up
```
* **What it shows:** Containers and `inception_network` are destroyed and recreated, yet WordPress posts and comments survive because `/home/maaugust/data/` is preserved.

### 2. Automatic Crash Recovery (`restart: always`) (`[VM]`)
```sh
# Kill MariaDB's real process from the host (do NOT use 'docker kill', which suppresses restart policies)
doas kill -9 "$(docker inspect -f '{{.State.Pid}}' mariadb)"
sleep 8
docker ps --filter name=mariadb
```
* **What it shows:** `mariadb` restarts automatically and returns to `Up ... (healthy)`.

### 3. Full VM Reboot Test (`[VM]` -> `[HOST]`)
1. **`[VM]`** Run `doas reboot` (this drops your SSH session and closes the `1080` SOCKS5 tunnel).
2. Wait ~15–20 seconds for Alpine to finish booting.
3. **`[HOST]`** Re-open your SSH + SOCKS5 tunnel:
   ```sh
   ssh -D 1080 -p 2222 maaugust@127.0.0.1
   ```
4. **`[VM]`** Run `docker ps` to show OpenRC started Docker and all 8 containers recovered automatically.
5. Refresh Chrome to show your earlier WordPress changes are still intact.

---

## Phase 6: Live Configuration / Port Modification (`[VM]`)

If asked to change a port live and rebuild, update the matching row and run `make down && make up`:

| Requested Change | Files & Settings to Update |
| :--- | :--- |
| **NGINX host port** (`443 -> 8443`) | `srcs/docker-compose.yml` (`ports: "8443:443"`). To open **WordPress** on `:8443` without a `301` redirect to `:443`, also run the 3 WP-CLI commands below. |
| **NGINX container port** (`443 -> 8443`) | `nginx/conf/default.conf` (`listen`), `nginx/Dockerfile` (`EXPOSE`), `docker-compose.yml` (`ports: "443:8443"` or `"8443:8443"`). |
| **WordPress PHP-FPM** (`9000 -> 9001`) | `wordpress/conf/www.conf` (`listen`), `wordpress/Dockerfile` (`EXPOSE`), `docker-compose.yml` (`expose`), `nginx/conf/default.conf` (`fastcgi_pass`). |
| **MariaDB** (`3306 -> 3307`) | `mariadb/conf/mariadb-server.cnf` (`port`), `mariadb/Dockerfile` (`EXPOSE`), `docker-compose.yml` (`expose` + healthcheck `-P 3307`), `wordpress/tools/script.sh` & `/home/maaugust/data/wordpress/wp-config.php` (`DB_HOST`). |
| **Redis** (`6379 -> 6380`) | `redis/conf/redis.conf` (`port`), `redis/Dockerfile` (`EXPOSE`), `docker-compose.yml` (`expose` + healthcheck `-p 6380`), `WP_REDIS_PORT` in `wp-config.php`. |
| **Adminer / Static / Dozzle** (`8080 -> 8081`) | Service listen port + `Dockerfile` (`EXPOSE`), `docker-compose.yml` (`expose`), and matching `proxy_pass` in `nginx/conf/default.conf`. |

**If moving NGINX's external port to `8443` for WordPress (`[VM]`):**
```sh
# Update WordPress canonical URL + flush Redis so it doesn't 301-redirect back to :443
docker exec wordpress wp option update home 'https://maaugust.42.fr:8443' --allow-root --path=/var/www/html
docker exec wordpress wp option update siteurl 'https://maaugust.42.fr:8443' --allow-root --path=/var/www/html
docker exec wordpress wp cache flush --allow-root --path=/var/www/html
curl -Ik https://maaugust.42.fr:8443/
```
*(Because Chrome uses `ssh -D 1080`, `https://maaugust.42.fr:8443/` works in Chrome immediately without changing VirtualBox port forwarding. Revert `home`/`siteurl` back to `https://maaugust.42.fr` and flush Redis when restoring port `443`.)*

---

## Phase 7: Bonus Services Verification (`[VM]` + Browser)

### 1. Redis Object Cache (`[VM]`)
```sh
# 1. Confirm WordPress plugin is connected to Redis
docker exec wordpress wp redis status --allow-root --path=/var/www/html

# 2. Confirm authenticated healthcheck returns PONG
docker inspect --format='{{.State.Health.Status}}: {{range .State.Health.Log}}[exit={{.ExitCode}}] {{.Output}}{{end}}' redis

# 3. Confirm active cache hits/misses
docker exec redis sh -c \
  'REDISCLI_AUTH="$(tr -d "\r\n" < /run/secrets/redis_password)" redis-cli info stats | grep -E "keyspace_hits|keyspace_misses"'
```

### 2. FTP Server (`vsftpd`) End-to-End Test (`[VM]`)
```sh
FTP_PASS=$(tr -d '\r\n' < secrets/ftp_password.txt)

# 1. Anonymous login must fail (anon=530)
curl -s -o /dev/null -w "anon=%{http_code}\n" ftp://127.0.0.1/

# 2. Upload file via FTP into wordpress-data, fetch it over HTTPS via NGINX, then delete it
echo "eval-ftp-ok" > /tmp/eval_ftp.txt
curl -s -T /tmp/eval_ftp.txt -u "rfs-hybrid:$FTP_PASS" ftp://127.0.0.1/
curl -sk https://maaugust.42.fr/eval_ftp.txt
curl -s -u "rfs-hybrid:$FTP_PASS" ftp://127.0.0.1/ -Q "DELE eval_ftp.txt" >/dev/null
rm -f /tmp/eval_ftp.txt
```
* **What it shows:** Anonymous FTP is blocked, authenticated `rfs-hybrid` writes directly into the shared `wordpress-data` volume with `nobody` group permissions, and NGINX immediately serves the file.

### 3. Static Portfolio (`[VM]` + Browser)
* Open `https://maaugust.42.fr/portfolio/` in Chrome—confirm the page loads and the **Live Inception Stack Hub** cards probe **`ONLINE`**.
* Prove zero PHP is installed in `static`:
  ```sh
  docker exec static sh -c 'which php php84 2>&1; echo "exit=$?"'
  ```
  * **Expected:** `exit=1`.

### 4. Adminer (Browser)
* Open `https://maaugust.42.fr/adminer/`.
* Log in with:
  * **System:** `MySQL`
  * **Server:** `mariadb`
  * **Username:** `rfs-hybrid`
  * **Password:** Value from `secrets/db_password.txt`
  * **Database:** `maaugust-db`
* Click **`wp_users`** or **`wp_comments`** to show live database access.

### 5. Dozzle Monitoring (`[VM]` + Browser)
* Open `https://maaugust.42.fr/dozzle/`, select **`nginx`** or **`adminer`**, and refresh WordPress or Adminer in another tab to watch live logs stream in real time.
* Prove Docker socket is mounted read-only:
  ```sh
  docker inspect dozzle --format '{{range .Mounts}}{{.Source}} -> {{.Destination}} (RW={{.RW}}){{"\n"}}{{end}}'
  ```
  * **Expected:** `/var/run/docker.sock -> /var/run/docker.sock (RW=false)`.

---

## Phase 8: Oral Defense Quick-Hits

### Core Docker & Project Structure Questions

* **Pertinence of the required directory structure (`Makefile`, `secrets/`, `srcs/requirements/<service>/`):**
  * **Scoped build contexts (security & speed):** Each service sits in its own folder (`srcs/requirements/<service>/`) containing its `Dockerfile`, static configs (`conf/`), and runtime scripts (`tools/`). Setting `build.context` to that service's folder guarantees Docker only sends that service's files to the daemon—preventing other configs, `srcs/.env`, or `secrets/` from leaking into image layers or invalidating unrelated build caches.
  * **Secret isolation:** Keeping `secrets/` outside `srcs/` (and untracked in `.gitignore`) cleanly separates sensitive runtime passwords from buildable source code and non-sensitive variables (`srcs/.env`).
  * **Modularity & standardized operations:** Placing `Makefile` at the root provides a single operational entry point (`make`, `make down`, `make fclean`), while `srcs/requirements/bonus/` cleanly separates optional services from mandatory ones.
* **Docker Image vs. Container:** *"An image is a static, read-only template of stacked filesystem layers built from a `Dockerfile`. A container is a live, isolated runtime instance of that image with a thin writable top layer and a running PID 1 process—just like a binary on disk versus an active process."*
* **How Docker and Docker Compose work:** *"Docker uses a client-daemon architecture (`docker` CLI talking to `dockerd` over `/var/run/docker.sock`) that relies on Linux kernel namespaces for isolation and cgroups for resource limits. Docker Compose reads a declarative `docker-compose.yml` file and issues coordinated API calls to `dockerd` to build images and provision networks, volumes, secrets, and multi-container dependencies automatically."*
* **Docker image used with Docker Compose vs. without Docker Compose:** *"The underlying Docker image itself is identical—the difference is how it is instantiated and wired up. Without Compose, you build and launch each image imperatively with manual `docker network`/`docker volume` commands and long `docker run` flags, handling startup order yourself. With Compose, the entire stack's build contexts, custom bridge DNS, named volumes, Docker secrets, restart policies, and `depends_on` healthchecks are declared and reproduced in one file."*
* **VM vs. Docker:** *"A VM virtualizes hardware and boots a full separate OS kernel via a hypervisor; Docker shares the host Linux kernel and isolates userspace processes with namespaces and cgroups, making containers much lighter and faster to start."*

### Networking, Storage & Security Questions

* **Bridge network vs. `host` network:** *"A custom bridge network (`inception_network`) isolates containers, provides built-in DNS by service name (such as `mariadb:3306`), and lets `adminer`, `static`, and `dozzle` all bind internal port `8080` without port collisions or host exposure."*
* **Secrets vs. `.env`:** *"`srcs/.env` holds only non-sensitive configuration like domain names and usernames, whereas all 6 passwords are mounted in memory via Docker Secrets under `/run/secrets/` so they stay out of `docker inspect`, image layers, and Git."*
* **Named volumes vs. bind mounts:** *"I used named Docker volumes with the `local` driver and `o: bind` so Docker manages their lifecycle while pinning persistent storage to `/home/maaugust/data/{mariadb,wordpress}` as required."*
* **Why `exec` at the end of `script.sh`?** *"Replacing the shell with `exec` makes the actual service daemon PID 1 inside the container so it receives `SIGTERM` cleanly on `docker stop` and exits properly on crash to trigger `restart: always`."*

### Stack-Specific Implementation Questions

* **Why headless Alpine + `ssh -D` tunnel?** *"My VM runs headless Alpine and we don't have root on the 42 workstation to edit `/etc/hosts` or bind port `443`, so I tunnel a clean Chrome window over `ssh -D` directly into the VM—no browser extensions needed."*
* **Why are `mariadb`, `redis`, and `wordpress` quiet in Dozzle?** *"`mariadb` and `redis` intentionally log only startup notices, warnings, and errors to avoid I/O overhead; `wordpress` skips WP-CLI init once the persistent volume is already populated, and NGINX already streams every HTTP request live."*
* **Why `seccomp_sandbox=NO` in `vsftpd.conf`?** *"Docker already enforces its own container seccomp profile, which conflicts with `vsftpd`'s internal seccomp filter unless disabled."*
* **How do WordPress and FTP share files safely?** *"`wordpress` sets `/var/www/html` to `nobody:nobody` with `g+w` and directory `g+s`, `ftp` adds `rfs-hybrid` to group `nobody`, and `vsftpd` uses `local_umask=002`—full sharing with zero `chmod 777`."*

---

## Post-Evaluation Cleanup (`[HOST]`)

```sh
rm -rf /tmp/inception-admin /tmp/inception-user /tmp/eval-docs
```
