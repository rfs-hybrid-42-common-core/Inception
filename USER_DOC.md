# 📘 User Documentation (`USER_DOC.md`)

This guide explains how to operate, access, and verify the **Inception** infrastructure as an end user or administrator.

## 📑 Table of Contents
1. [🧩 Provided Services](#-provided-services)
2. [▶️ Starting & Stopping the Stack](#️-starting--stopping-the-stack)
3. [🌐 Accessing Websites & Admin Panels](#-accessing-websites--admin-panels)
4. [🔑 Locating & Managing Credentials](#-locating--managing-credentials)
5. [✅ Checking Service Health & Status](#-checking-service-health--status)

---

## 🧩 Provided Services

Once launched, the stack runs **8 containerized services** behind a single HTTPS reverse proxy (`https://maaugust.42.fr/`):

| Service | Purpose | Access Point |
| :--- | :--- | :--- |
| **WordPress** | Dynamic CMS website (`maaugust-wp`) accelerated by Redis | `https://maaugust.42.fr/` |
| **WordPress Admin** | Site administration dashboard (posts, comments, users, plugins) | `https://maaugust.42.fr/wp-admin` |
| **Adminer (`v6.3.1`)** | Web-based database administration UI for MariaDB | `https://maaugust.42.fr/adminer/` |
| **Static Portfolio** | Static personal portfolio & Live Inception Stack Hub (zero PHP) | `https://maaugust.42.fr/portfolio/` |
| **Dozzle (`v8.14.12`)** | Real-time container log streaming & CPU/RAM monitor | `https://maaugust.42.fr/dozzle/` |
| **FTP (`vsftpd`)** | Authenticated file transfer directly into the WordPress volume | `ftp://maaugust.42.fr:21` (passive `21100–21110`) |
| **MariaDB** | Relational database storing all WordPress data (`maaugust-db`) | Internal network only (`mariadb:3306`) |
| **Redis** | Authenticated in-memory LRU object cache for WordPress | Internal network only (`redis:6379`) |

---

## ▶️ Starting & Stopping the Stack

Run all lifecycle commands from the repository root (`~/Inception`):

| Command | Action | Data Impact |
| :--- | :--- | :--- |
| `make` (or `make up`) | Creates `/home/maaugust/data/{mariadb,wordpress}`, builds images, and starts all 8 containers in detached mode. | Preserves existing data |
| `make down` | Stops and removes all containers and `inception_network`. | Preserves persistent data |
| `make stop` | Stops running containers without removing them. | Preserves persistent data |
| `make start` | Starts previously stopped containers. | Preserves persistent data |
| `make status` | Displays the status, ports, and health of all project containers (`docker compose ps`). | Read-only |
| `make logs` | Follows live combined logs across all containers (`docker compose logs -f`). | Read-only |
| `make clean` | Stops containers and removes all built images and orphaned containers. | Preserves persistent data |
| `make fclean` | Runs `clean`, removes volumes, prunes unused Docker resources, and deletes `/home/maaugust/data`. | **Destructive wipe** |
| `make re` | Runs `fclean` followed by `all` for a clean rebuild from scratch. | **Destructive wipe** |

> ⚠️ **Warning (`make fclean` / `make re`):** `make fclean` executes `docker system prune -af --volumes` and deletes `/home/maaugust/data`. Avoid running it on a shared host machine that has unrelated stopped containers, unused images, or volumes you want to keep.

---

## 🌐 Accessing Websites & Admin Panels

### Self-Signed TLS Certificate Notice
NGINX serves HTTPS using a self-signed 2048-bit RSA certificate generated for `maaugust.42.fr`. On first visit, accept the browser's security prompt (**Advanced → Proceed to maaugust.42.fr**) to continue over encrypted TLSv1.2 / TLSv1.3.

### Headless VM Browser Access (No Extensions Required)
If accessing the stack from a host workstation without root privileges to edit `/etc/hosts` or bind port `443`, tunnel a browser directly into the Alpine VM over SSH so `maaugust.42.fr` resolves via the VM's `/etc/hosts` and reaches NGINX on port `443`:

1. **Start the SSH SOCKS5 tunnel** from the host machine (keep open, or add `-f -N` to run in the background):
   ```sh
   ssh -D 1080 -p 2222 maaugust@127.0.0.1
   ```
2. **Launch an isolated Chrome/Chromium window** using its built-in proxy flag (replace `google-chrome` with `chromium` if applicable):
   ```sh
   google-chrome --proxy-server="socks5://127.0.0.1:1080" \
     --user-data-dir=/tmp/inception-admin --no-first-run https://maaugust.42.fr
   ```
   *(To sign into the secondary `rfs-hybrid` WordPress account side by side without sharing cookies, launch a second window with a separate `--user-data-dir`, such as `/tmp/inception-user`.)*
3. **Firefox alternative:** Open **Settings → Network Settings → Manual proxy configuration**, set **SOCKS Host** to `127.0.0.1` and **Port** to `1080`, select **SOCKS v5**, and check **Proxy DNS when using SOCKS v5**.

> **VM Reboot Note:** Rebooting the VM (`doas reboot`) terminates active SSH sessions and drops the `1080` SOCKS5 tunnel. After Alpine boots back up, re-run the `ssh -D 1080` command before reloading browser tabs.

### 1. WordPress Site & Admin Panel
* **Public Site:** Open `https://maaugust.42.fr/` to browse posts and submit comments.
* **Administrator Dashboard:** Open `https://maaugust.42.fr/wp-admin` and sign in with:
  * **Username:** `maaugust` *(from `WP_ADMIN_USER` in `srcs/.env`)*
  * **Password:** Stored in `secrets/wp_admin_password.txt`
* **Secondary User Account (`author` role):** Open `https://maaugust.42.fr/wp-login.php` in an Incognito or separate browser profile and sign in with:
  * **Username:** `rfs-hybrid` *(from `WP_USER` in `srcs/.env`)*
  * **Password:** Stored in `secrets/wp_user_password.txt`

### 2. Adminer (Database UI)
1. Open `https://maaugust.42.fr/adminer/`.
2. Sign in with:
   * **System:** `MySQL`
   * **Server:** `mariadb`
   * **Username:** `rfs-hybrid` *(from `DB_USER` in `srcs/.env`)*
   * **Password:** Stored in `secrets/db_password.txt`
   * **Database:** `maaugust-db` *(from `DB_NAME` in `srcs/.env`)*
3. Inspect WordPress tables such as `wp_users`, `wp_posts`, and `wp_comments`.

### 3. Static Portfolio & Dozzle Monitoring
* **Static Portfolio:** Open `https://maaugust.42.fr/portfolio/`. The **Live Inception Stack Hub** section automatically probes WordPress, WP-Admin, Adminer, and Dozzle over the same origin and displays their live `ONLINE` status.
* **Dozzle Live Logs:** Open `https://maaugust.42.fr/dozzle/` and select any container in the sidebar to inspect live logs, memory usage, and CPU load.
  * `nginx`, `static`, and `adminer` stream live HTTP request logs.
  * `mariadb` and `redis` log startup notices, warnings, and authentication errors by design rather than every query/cache hit.

### 4. FTP Access (WordPress Files)
Connect using any passive-mode FTP client (e.g., FileZilla or `curl`):
* **Host:** `maaugust.42.fr` *(or `127.0.0.1` inside the VM)*
* **Port:** `21` *(passive range `21100–21110`)*
* **Username:** `rfs-hybrid` *(from `FTP_USER` in `srcs/.env`)*
* **Password:** Stored in `secrets/ftp_password.txt`
* **Root Directory:** Chrooted directly to `/var/www/html` (`wordpress-data`) with anonymous access disabled.

End-to-end verification from inside the VM (confirms anonymous rejection `530`, authenticated upload into `wordpress-data`, immediate delivery over HTTPS by NGINX, and cleanup):
```sh
FTP_PASS=$(tr -d '\r\n' < secrets/ftp_password.txt)
curl -s -o /dev/null -w "anon_status=%{http_code}\n" ftp://127.0.0.1/
echo "ftp-volume-check" > /tmp/ftp_test.txt
curl -s -T /tmp/ftp_test.txt -u "rfs-hybrid:$FTP_PASS" ftp://127.0.0.1/
curl -sk [https://maaugust.42.fr/ftp_test.txt](https://maaugust.42.fr/ftp_test.txt)
curl -s -u "rfs-hybrid:$FTP_PASS" ftp://127.0.0.1/ -Q "DELE ftp_test.txt" >/dev/null
rm -f /tmp/ftp_test.txt
```

---

## 🔑 Locating & Managing Credentials

Passwords are never hardcoded in Dockerfiles, scripts, or `docker-compose.yml`. Credentials are separated into two untracked locations:

### 1. Secret Files (`./secrets/`)
Each file holds a single password mounted read-only into authorized containers at `/run/secrets/<secret_name>`:

| File Path | Purpose | Mounted In |
| :--- | :--- | :--- |
| `secrets/db_root_password.txt` | MariaDB `root` password | `mariadb` |
| `secrets/db_password.txt` | MariaDB application user (`rfs-hybrid`) password | `mariadb`, `wordpress` |
| `secrets/wp_admin_password.txt` | WordPress administrator (`maaugust`) password | `wordpress` |
| `secrets/wp_user_password.txt` | WordPress author (`rfs-hybrid`) password | `wordpress` |
| `secrets/redis_password.txt` | Redis `requirepass` authentication secret | `redis`, `wordpress` |
| `secrets/ftp_password.txt` | FTP account (`rfs-hybrid`) password | `ftp` |

### 2. Environment File (`srcs/.env`)
Stores non-sensitive configuration (`DOMAIN_NAME`, `DB_NAME`, `DB_USER`, `WP_URL`, `WP_TITLE`, `WP_ADMIN_USER`, `WP_ADMIN_EMAIL`, `WP_USER`, `WP_USER_EMAIL`, and `FTP_USER`). A safe template is tracked in `srcs/.env.dummy`.

### Updating Passwords
* **Before initialization (or after `make fclean`):** Update the relevant `secrets/*.txt` file and start the stack with `make`.
* **On an already-initialized stack:** Because MariaDB and WordPress store user records persistently under `/home/maaugust/data/`, update both the running service (e.g., `ALTER USER` in MariaDB or `wp user update` in WordPress) and the matching `secrets/*.txt` file, then restart affected containers.

---

## ✅ Checking Service Health & Status

Run these checks inside the VM to confirm the entire infrastructure is healthy and hardened:

### 1. Container & Healthcheck Status
```sh
make status
```
All 8 containers (`nginx`, `wordpress`, `mariadb`, `redis`, `ftp`, `adminer`, `static`, `dozzle`) should show `Up`, with `mariadb` and `redis` reporting `(healthy)`.

### 2. HTTPS Routes, Plain HTTP Blocking & TLS Verification
```sh
# Plain HTTP on port 80 must be refused
curl -I http://maaugust.42.fr/

# All HTTPS routes must respond cleanly
curl -Ik https://maaugust.42.fr/
curl -Ik https://maaugust.42.fr/adminer/
curl -Ik https://maaugust.42.fr/portfolio/
curl -Ik https://maaugust.42.fr/dozzle/

# Confirm TLSv1.2 / TLSv1.3 handshake and certificate CN=maaugust.42.fr
openssl s_client -connect maaugust.42.fr:443 -servername maaugust.42.fr </dev/null 2>/dev/null \
  | grep -E "Protocol|Cipher"
openssl s_client -connect maaugust.42.fr:443 -servername maaugust.42.fr </dev/null 2>/dev/null \
  | openssl x509 -noout -subject -dates

# Negative test: legacy TLSv1.1 handshake must be rejected
openssl s_client -connect maaugust.42.fr:443 -tls1_1 </dev/null
```

### 3. Redis Cache & MariaDB Database Integrity
```sh
# Confirm WordPress Redis Object Cache is connected and serving keys
docker exec wordpress wp redis status --allow-root --path=/var/www/html
docker exec redis sh -c \
  'REDISCLI_AUTH="$(tr -d "\r\n" < /run/secrets/redis_password)" redis-cli info stats | grep -E "keyspace_hits|keyspace_misses"'

# Log into MariaDB interactively and confirm tables and WordPress users exist
docker exec -it mariadb mariadb -h 127.0.0.1 -u rfs-hybrid -p \
  -e "USE \`maaugust-db\`; SHOW TABLES; SELECT ID, user_login, user_email FROM wp_users;"
```

### 4. Live Logs
Run `make logs` in the terminal or open **Dozzle** at `https://maaugust.42.fr/dozzle/` to monitor live container output and resource utilization.
