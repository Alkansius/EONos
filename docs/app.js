(() => {
  const TRANSLATIONS = {
    uk: {
      nav_desktop: "Інтерфейс",
      nav_features: "Особливості",
      nav_arch: "Архітектура",
      nav_install: "Збірка та запуск",
      nav_download: "Завантажити",
      hero_pill: "Eon OS One 1.0 · Alpine 3.25 · Linux 7.3 · GNOME 51",
      hero_t1: "Швидкий. Мінімалістичний.",
      hero_t2: "Чистий GNOME без зайвого.",
      hero_subtitle: "Операційна система на базі Alpine Linux 3.25 (musl) та OpenRC з ядром Linux 7.3, тихим запуском Limine + Plymouth, апаратним прискоренням AMD/Intel та налаштованим GNOME 51 Wayland.",
      hero_cta_download: "Завантажити ISO",
      hero_cta_github: "Репозиторій GitHub",
      desk_kicker: "Живі фото з реального заліза",
      desk_title: "Eon OS One у реальній роботі",
      desk_desc: "Нативний скріншот робочого столу та реальні знімки з ноутбуків на базі Intel та AMD: легке споживання у GNOME 51.2, GTK4-інсталятор і напівпрозоре скло Blur my Shell.",
      zoom_btn: "На весь екран",
      shot_0_badge: "Lenovo IdeaPad 320 · 949 МБ RAM",
      shot_0_title: "Робочий стіл GNOME 51.2 · fastfetch + htop",
      shot_0_thumb: "Робочий стіл · fastfetch",
      shot_0_sub: "Celeron N3350 · 949 МБ RAM · OpenRC",
      shot_0_desc: "Нативний скріншот Eon OS One 1.0 на Intel Celeron N3350: Linux 7.3 LTS, GNOME 51.2, прозора панель Dash to Panel та ~949 МБ RAM у htop.",
      shot_1_badge: "GTK4 + Libadwaita · Живий режим",
      shot_1_title: "Графічний інсталятор Eon OS",
      shot_1_thumb: "Інсталятор · GTK4",
      shot_1_sub: "Libadwaita · 15 мов · Limine",
      shot_1_desc: "6-кроковий майстер встановлення українською та англійською: вибір регіону з 15 мов, повне очищення диска, GPT-розмітка й Limine BIOS/UEFI.",
      shot_2_badge: "Lenovo · Blur my Shell + Logo.svg",
      shot_2_title: "Параметри системи · Про систему",
      shot_2_thumb: "Про систему · Blur my Shell",
      shot_2_sub: "Lenovo · Logo.svg · Wayland",
      shot_2_desc: "Напівпрозоре матове вікно налаштувань GNOME 51.2 із векторним логотипом Eon OS та прозорою лівою панеллю Dash to Panel.",
      feat_kicker: "Ключові можливості",
      feat_title: "Створена для швидкості, тиші й контролю",
      feat_desc: "Жодного зайвого софту чи фонових трекерів — лише перевірені системні компоненти та продуманий десктоп.",
      f1_title: "Alpine 3.25 + OpenRC без systemd",
      f1_desc: "Полегшений корінь на musl libc із паралельним стартом служб OpenRC, швидким elogind та мінімалістичним doas.",
      f2_title: "Ядро Linux 7.3 + GPU / VA-API",
      f2_desc: "Вбудовані відкриті драйвери для AMD та Intel із підтримкою Mesa, Vulkan, апаратного декодування VA-API й ZRAM (zstd).",
      f3_title: "Тихий старт Limine + Plymouth",
      f3_desc: "Гібридний завантажувач BIOS та UEFI, рання ініціалізація KMS-заставки Plymouth і миттєве вимкнення без хибних діалогів.",
      f4_title: "Чистий GNOME 51 Wayland",
      f4_desc: "Відібрані утиліти (Nautilus, Console, Papers, Resources, Tweaks), вимкнений Tracker/Evolution-індексатор і PipeWire-аудіо.",
      f5_title: "Інтегрована візуальна естетика",
      f5_desc: "Готові системні пресети Dash to Panel та Blur my Shell, шрифт Inter, іконки Fluent і OneUI4-Icons + 7 шпалер.",
      f6_title: "GTK4 Інсталятор + Flathub",
      f6_desc: "Створений на Libadwaita інсталятор із зачисткою старих сигнатур диска, 15 мовами та передналаштованим Flathub для програм.",
      arch_kicker: "Технічний стек",
      arch_title: "Модульна архітектура збірки",
      s_base: "Базова система",
      s_kernel: "Ядро та пам'ять",
      s_init: "Ініціалізація",
      s_boot: "Завантажувач",
      s_de: "Робочий стіл",
      s_gpu: "Графіка і медіа",
      s_icons: "Теми і шрифт",
      s_req: "Вимоги (x86_64)",
      s_req_val: "2 ГБ RAM · від 4 ГБ диска",
      inst_kicker: "Для розробників та тестування",
      inst_sec_title: "Збери власний ISO за 3 кроки",
      cmd_build_title: "Збірка образу на Ubuntu / Debian",
      cmd_qemu_title: "Швидкий тест у QEMU (UEFI)",
      copy_btn: "Копіювати",
      copied_btn: "Скопійовано!",
      cred_user_prefix: "Стандартний користувач Live-сесії:",
      cred_pw: "пароль",
      cred_enabled: "увімкнено",
      cred_root: "аварійний",
      footer_tag: "Модульний дистрибутив на Alpine Linux 3.25 та GNOME 51.",
      footer_releases: "Релізи ISO"
    },
    en: {
      nav_desktop: "Desktop",
      nav_features: "Features",
      nav_arch: "Architecture",
      nav_install: "Build & Run",
      nav_download: "Download",
      hero_pill: "Eon OS One 1.0 · Alpine 3.25 · Linux 7.3 · GNOME 51",
      hero_t1: "Fast. Minimal.",
      hero_t2: "Clean GNOME without bloat.",
      hero_subtitle: "Powered by Alpine Linux 3.25 (musl), OpenRC, and Linux 7.3 LTS — featuring silent Limine + Plymouth boot, AMD/Intel VA-API acceleration, and pre-tuned GNOME 51 Wayland.",
      hero_cta_download: "Download ISO",
      hero_cta_github: "GitHub Repository",
      desk_kicker: "Real Hardware Gallery",
      desk_title: "Eon OS One on Real Laptops",
      desk_desc: "Native desktop screenshot and real laptop photos on Intel & AMD hardware: low GNOME 51.2 footprint, native GTK4 installer, and translucent Blur my Shell styling.",
      zoom_btn: "Fullscreen",
      shot_0_badge: "Lenovo IdeaPad 320 · 949 MB RAM",
      shot_0_title: "GNOME 51.2 Desktop · fastfetch + htop",
      shot_0_thumb: "Desktop · fastfetch",
      shot_0_sub: "Celeron N3350 · 949 MB RAM · OpenRC",
      shot_0_desc: "Native screenshot of Eon OS One 1.0 on Intel Celeron N3350: Linux 7.3 LTS, GNOME 51.2, transparent left Dash to Panel, and ~949 MB RAM in htop.",
      shot_1_badge: "GTK4 + Libadwaita · Live Session",
      shot_1_title: "Eon OS Graphical Installer",
      shot_1_thumb: "Installer · GTK4",
      shot_1_sub: "Libadwaita · 15 Locales · Limine",
      shot_1_desc: "6-step guided installer supporting 15 European & Eurasian languages, full disk superblock wipe, GPT layout, and hybrid Limine bootloader.",
      shot_2_badge: "Lenovo · Blur my Shell + Logo.svg",
      shot_2_title: "System Settings · About Eon OS One",
      shot_2_thumb: "About · Blur my Shell",
      shot_2_sub: "Lenovo · Logo.svg · Wayland",
      shot_2_desc: "Frosted Blur my Shell GNOME 51.2 Settings window displaying the custom vector Logo.svg and left transparent Dash to Panel.",
      feat_kicker: "Core Highlights",
      feat_title: "Engineered for speed, silence, and clarity",
      feat_desc: "No bloated apps or background indexers — just curated core utilities and deterministic OpenRC responsiveness.",
      f1_title: "Alpine 3.25 + OpenRC (No systemd)",
      f1_desc: "Lean musl libc userland with parallel OpenRC boot, elogind session management, and hardened doas privilege escalation.",
      f2_title: "Linux 7.3 Kernel + GPU / VA-API",
      f2_desc: "Out-of-the-box Mesa, Vulkan, and VA-API hardware video decoding for AMD and Intel GPUs, backed by zstd ZRAM.",
      f3_title: "Silent Limine + Plymouth Boot",
      f3_desc: "Hybrid BIOS & UEFI Limine bootloader with early KMS Plymouth splash and clean instant GNOME shutdown.",
      f4_title: "Pure GNOME 51 Wayland",
      f4_desc: "Essential desktop apps only (Nautilus, Console, Papers, Resources, Tweaks), Tracker/Evolution masked, and PipeWire audio.",
      f5_title: "System-Wide Visual Presets",
      f5_desc: "Bundled Dash to Panel & Blur my Shell presets, Inter font, Fluent + OneUI4-Icons themes, and 7 custom wallpapers.",
      f6_title: "GTK4 Installer + Flathub",
      f6_desc: "Libadwaita installer with full superblock wipe, 15 locales/keyboards, and preconfigured Flathub for Flatpak apps.",
      arch_kicker: "Technical Stack",
      arch_title: "Modular Build Architecture",
      s_base: "Base System",
      s_kernel: "Kernel & Memory",
      s_init: "Init & Login",
      s_boot: "Bootloader",
      s_de: "Desktop Session",
      s_gpu: "Graphics & Audio",
      s_icons: "Themes & Font",
      s_req: "Requirements (x86_64)",
      s_req_val: "2 GB RAM · 4 GB+ storage",
      inst_kicker: "Developers & Testing",
      inst_sec_title: "Build your own ISO in 3 commands",
      cmd_build_title: "Build ISO on Ubuntu / Debian host",
      cmd_qemu_title: "Quick Test in QEMU (UEFI)",
      copy_btn: "Copy",
      copied_btn: "Copied!",
      cred_user_prefix: "Default Live user:",
      cred_pw: "password",
      cred_enabled: "enabled",
      cred_root: "recovery",
      footer_tag: "Modular desktop distribution built on Alpine Linux 3.25 and GNOME 51.",
      footer_releases: "ISO Releases"
    }
  };

  const GALLERY_SHOTS = [
    { src: "assets/shot-desktop.jpg", prefix: "shot_0" },
    { src: "assets/shot-installer.jpg", prefix: "shot_1" },
    { src: "assets/shot-about.jpg", prefix: "shot_2" },
  ];

  let currentLang = "uk";
  let currentShot = 0;
  let latestReleaseTag = null;
  try {
    const saved = localStorage.getItem("eon-site-lang");
    if (saved === "uk" || saved === "en") currentLang = saved;
  } catch {
    // Ignore storage access errors.
  }

  function updateReleaseBadge() {
    const badge = document.getElementById("releaseBadgeText");
    if (!badge) return;
    badge.textContent = latestReleaseTag
      ? `Eon OS ${latestReleaseTag} · Alpine 3.25 · Linux 7.3 · GNOME 51`
      : TRANSLATIONS[currentLang].hero_pill;
  }

  const stagePhoto = document.getElementById("stagePhoto");
  const stageBadge = document.getElementById("stageBadge");
  const stageTitle = document.getElementById("stageTitle");
  const stageDesc = document.getElementById("stageDesc");
  const thumbCards = document.querySelectorAll(".thumb-card[data-shot]");
  const lightbox = document.getElementById("photoLightbox");
  const lbImg = document.getElementById("lbImg");
  const lbBadge = document.getElementById("lbBadge");
  const lbTitle = document.getElementById("lbTitle");
  const lbDesc = document.getElementById("lbDesc");

  function renderShot(index, animate = false) {
    currentShot = (index + GALLERY_SHOTS.length) % GALLERY_SHOTS.length;
    const shot = GALLERY_SHOTS[currentShot];
    const dict = TRANSLATIONS[currentLang];
    const badgeText = dict[`${shot.prefix}_badge`];
    const titleText = dict[`${shot.prefix}_title`];
    const descText = dict[`${shot.prefix}_desc`];

    if (stagePhoto) {
      if (animate) {
        stagePhoto.classList.add("is-switching");
        setTimeout(() => {
          stagePhoto.src = shot.src;
          stagePhoto.alt = titleText;
          stagePhoto.classList.remove("is-switching");
        }, 120);
      } else {
        stagePhoto.src = shot.src;
        stagePhoto.alt = titleText;
      }
    }
    if (stageBadge) {
      stageBadge.dataset.i18n = `${shot.prefix}_badge`;
      stageBadge.textContent = badgeText;
    }
    if (stageTitle) {
      stageTitle.dataset.i18n = `${shot.prefix}_title`;
      stageTitle.textContent = titleText;
    }
    if (stageDesc) {
      stageDesc.dataset.i18n = `${shot.prefix}_desc`;
      stageDesc.textContent = descText;
    }

    if (lbImg) {
      lbImg.src = shot.src;
      lbImg.alt = titleText;
    }
    if (lbBadge) lbBadge.textContent = badgeText;
    if (lbTitle) lbTitle.textContent = titleText;
    if (lbDesc) lbDesc.textContent = descText;

    thumbCards.forEach((card) => {
      const active = Number(card.dataset.shot) === currentShot;
      card.classList.toggle("active", active);
      card.setAttribute("aria-selected", active ? "true" : "false");
    });
  }

  function openLightbox() {
    if (!lightbox) return;
    renderShot(currentShot, false);
    lightbox.removeAttribute("hidden");
  }

  function closeLightbox() {
    if (!lightbox) return;
    lightbox.setAttribute("hidden", "");
  }

  function applyLanguage(lang) {
    currentLang = lang;
    document.documentElement.lang = lang;
    const dict = TRANSLATIONS[lang];

    document.querySelectorAll("[data-i18n]").forEach((el) => {
      const key = el.dataset.i18n;
      if (dict[key] === undefined) return;
      el.textContent = dict[key];
    });
    updateReleaseBadge();
    renderShot(currentShot, false);

    document.querySelectorAll(".lang-btn").forEach((btn) => {
      btn.classList.toggle("active", btn.dataset.lang === lang);
    });

    try {
      localStorage.setItem("eon-site-lang", lang);
    } catch {
      // Ignore storage errors.
    }
  }

  document.querySelectorAll(".lang-btn").forEach((btn) => {
    btn.addEventListener("click", () => applyLanguage(btn.dataset.lang));
  });

  // Gallery navigation & Lightbox events
  thumbCards.forEach((card) => {
    card.addEventListener("click", () => renderShot(Number(card.dataset.shot), true));
  });

  const prevBtn = document.getElementById("prevShot");
  const nextBtn = document.getElementById("nextShot");
  const expandBtn = document.getElementById("expandShot");
  const stageViewport = document.querySelector(".stage-viewport");
  const lbClose = document.getElementById("lbClose");
  const lbBackdrop = document.getElementById("lbBackdrop");
  const lbPrev = document.getElementById("lbPrev");
  const lbNext = document.getElementById("lbNext");

  if (prevBtn) prevBtn.addEventListener("click", (e) => { e.stopPropagation(); renderShot(currentShot - 1, true); });
  if (nextBtn) nextBtn.addEventListener("click", (e) => { e.stopPropagation(); renderShot(currentShot + 1, true); });
  if (expandBtn) expandBtn.addEventListener("click", (e) => { e.stopPropagation(); openLightbox(); });
  if (stageViewport) stageViewport.addEventListener("click", openLightbox);
  if (lbClose) lbClose.addEventListener("click", closeLightbox);
  if (lbBackdrop) lbBackdrop.addEventListener("click", closeLightbox);
  if (lbPrev) lbPrev.addEventListener("click", () => renderShot(currentShot - 1, false));
  if (lbNext) lbNext.addEventListener("click", () => renderShot(currentShot + 1, false));

  document.addEventListener("keydown", (e) => {
    if (!lightbox || lightbox.hasAttribute("hidden")) return;
    if (e.key === "Escape") closeLightbox();
    else if (e.key === "ArrowLeft") renderShot(currentShot - 1, false);
    else if (e.key === "ArrowRight") renderShot(currentShot + 1, false);
  });

  // Mobile navigation drawer
  const menuToggle = document.getElementById("menuToggle");
  const mobileDrawer = document.getElementById("mobileDrawer");
  if (menuToggle && mobileDrawer) {
    menuToggle.addEventListener("click", () => {
      const isHidden = mobileDrawer.hasAttribute("hidden");
      if (isHidden) {
        mobileDrawer.removeAttribute("hidden");
        menuToggle.setAttribute("aria-expanded", "true");
      } else {
        mobileDrawer.setAttribute("hidden", "");
        menuToggle.setAttribute("aria-expanded", "false");
      }
    });

    mobileDrawer.querySelectorAll("a").forEach((link) => {
      link.addEventListener("click", () => {
        mobileDrawer.setAttribute("hidden", "");
        menuToggle.setAttribute("aria-expanded", "false");
      });
    });
  }

  // Clipboard copy buttons
  document.querySelectorAll(".copy-btn[data-copy-target]").forEach((btn) => {
    btn.addEventListener("click", async () => {
      const target = document.getElementById(btn.dataset.copyTarget);
      if (!target) return;
      const text = target.innerText.trim();
      try {
        await navigator.clipboard.writeText(text);
      } catch {
        const ta = document.createElement("textarea");
        ta.value = text;
        ta.style.position = "fixed";
        ta.style.opacity = "0";
        document.body.appendChild(ta);
        ta.select();
        document.execCommand("copy");
        document.body.removeChild(ta);
      }
      btn.textContent = TRANSLATIONS[currentLang].copied_btn;
      setTimeout(() => {
        btn.textContent = TRANSLATIONS[currentLang].copy_btn;
      }, 1800);
    });
  });

  // Reveal animations
  document.documentElement.classList.add("js-ready");
  const reveals = document.querySelectorAll(".reveal");
  if ("IntersectionObserver" in window) {
    const io = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (entry.isIntersecting) {
            entry.target.classList.add("is-visible");
            io.unobserve(entry.target);
          }
        });
      },
      { threshold: 0.08 }
    );
    reveals.forEach((el) => io.observe(el));
  } else {
    reveals.forEach((el) => el.classList.add("is-visible"));
  }

  // Enhance Download link with latest GitHub release tag/ISO if available
  fetch("https://api.github.com/repos/Alkansius/EONos/releases/latest")
    .then((r) => (r.ok ? r.json() : null))
    .then((rel) => {
      if (!rel || !rel.tag_name) return;
      latestReleaseTag = rel.tag_name;
      updateReleaseBadge();
      const isoAsset = Array.isArray(rel.assets)
        ? rel.assets.find((a) => typeof a.name === "string" && a.name.toLowerCase().endsWith(".iso"))
        : null;
      const downloadUrl = (isoAsset && isoAsset.browser_download_url) || rel.html_url;
      if (downloadUrl) {
        const heroBtn = document.getElementById("heroDownloadBtn");
        const navBtn = document.getElementById("navDownloadBtn");
        if (heroBtn) heroBtn.href = downloadUrl;
        if (navBtn) navBtn.href = downloadUrl;
      }
    })
    .catch(() => {
      // Keep default releases/latest fallback silently.
    });

  applyLanguage(currentLang);
})();
