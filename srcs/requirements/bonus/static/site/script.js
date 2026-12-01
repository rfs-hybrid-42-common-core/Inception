document.addEventListener("DOMContentLoaded", () => {
  // 1. HUD Overdrive / Stealth toggle
  const htmlEl = document.documentElement;
  const hudBtn = document.getElementById("hud-toggle");
  const hudLabel = document.getElementById("hud-label");
  const savedHud = localStorage.getItem("maaugust_hud");

  if (savedHud === "stealth") {
    htmlEl.setAttribute("data-hud", "stealth");
    hudLabel.textContent = "ARC: OFF";
  }

  hudBtn.addEventListener("click", () => {
    const isStealth = htmlEl.getAttribute("data-hud") === "stealth";
    const next = isStealth ? "overdrive" : "stealth";
    htmlEl.setAttribute("data-hud", next);
    hudLabel.textContent = next === "overdrive" ? "ARC: ON" : "ARC: OFF";
    localStorage.setItem("maaugust_hud", next);
  });

  // 2. Terminal command cycle
  const commands = [
    "whoami --systems --embedded",
    "docker ps --format '{{.Names}}: {{.Status}}'",
    "gcc -Wall -Wextra -Werror -pthread miniRT.c",
    "cat /etc/alpine-release # 3.24.4"
  ];
  const typedEl = document.getElementById("typed-cmd");
  let cmdIdx = 0;

  setInterval(() => {
    cmdIdx = (cmdIdx + 1) % commands.length;
    typedEl.textContent = commands[cmdIdx];
  }, 4200);

  // 3. 42 Common Core repository filter
  const filterBtns = document.querySelectorAll(".filter-btn");
  const repoCards = document.querySelectorAll(".repo-card");
  const countPill = document.getElementById("repo-count");

  filterBtns.forEach((btn) => {
    btn.addEventListener("click", () => {
      const cat = btn.dataset.filter;
      filterBtns.forEach((b) => b.classList.remove("active"));
      btn.classList.add("active");

      let visible = 0;
      repoCards.forEach((card) => {
        const match = cat === "all" || card.dataset.cat === cat;
        card.classList.toggle("hidden", !match);
        if (match) visible++;
      });
      countPill.textContent = `${visible} ${visible === 1 ? "REPO" : "REPOS"}`;
    });
  });

  // 4. Live same-origin Inception Stack Hub probes
  const hubCards = document.querySelectorAll(".hub-card[data-probe]");
  hubCards.forEach(async (card) => {
    const badge = card.querySelector(".probe-badge");
    const target = card.dataset.probe;
    try {
      const res = await fetch(target, { method: "HEAD", redirect: "manual" });
      const live =
        res.type === "opaqueredirect" ||
        (res.status >= 200 && res.status < 400) ||
        res.status === 401 ||
        res.status === 403;
      badge.textContent = live ? "ONLINE" : "STANDBY";
      badge.classList.add(live ? "online" : "standby");
    } catch {
      badge.textContent = "STANDBY";
      badge.classList.add("standby");
    }
  });
});
