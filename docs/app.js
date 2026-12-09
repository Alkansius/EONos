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
      desk_kicker: "Живий перегляд інтерфейсу",
      desk_title: "Фірмовий стиль Eon OS One",
      desk_desc: "Прозора вертикальна панель зліва через Dash to Panel, матове скло Blur my Shell (opacity 180), графічний GTK4-інсталятор та вибір між Fluent і One UI 4.",
      tab_term: "Terminal · fastfetch",
      tab_installer: "Інсталятор · GTK4",
      tab_about: "Про систему",
      tab_themes: "Теми іконок",
      inst_s1: "1. Вітання",
      inst_s2: "2. Регіон",
      inst_s3: "3. Диск",
      inst_s4: "4. Профіль",
      inst_s5: "5. Інсталяція",
      inst_welcome: "Вітаємо в Eon OS 1.0",
      inst_sub: "GTK4 + Libadwaita інсталятор: 15 європейських і євразійських локалей, автоматична розмітка GPT (BIOS + FAT32 ESP + ext4) та завантажувач Limine.",
      about_os: "Операційна система",
      about_de: "Середовище GNOME",
      about_kernel: "Ядро Linux",
      about_init: "Ініціалізація",
      themes_lead: "Попередньо встановлені пакети іконок та GNOME Tweaks для миттєвого перемикання:",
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
      desk_kicker: "Interactive UI Showcase",
      desk_title: "Signature Eon OS One Aesthetic",
      desk_desc: "Transparent vertical left Dash to Panel dock, Blur my Shell frosted glass (opacity 180), native GTK4/Libadwaita installer, plus switchable Fluent and One UI 4 icon packs.",
      tab_term: "Terminal · fastfetch",
      tab_installer: "Installer · GTK4",
      tab_about: "System About",
      tab_themes: "Icon Themes",
      inst_s1: "1. Welcome",
      inst_s2: "2. Region",
      inst_s3: "3. Disk",
      inst_s4: "4. Account",
      inst_s5: "5. Install",
      inst_welcome: "Welcome to Eon OS 1.0",
      inst_sub: "GTK4 + Libadwaita graphical installer with 15 European & Eurasian locales, automated GPT partitioning (BIOS + FAT32 ESP + ext4), and Limine bootloader setup.",
      about_os: "Operating System",
      about_de: "GNOME Desktop",
      about_kernel: "Linux Kernel",
      about_init: "Init & Session",
      themes_lead: "Preinstalled icon themes paired with GNOME Tweaks for one-click customization:",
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

  let currentLang = "uk";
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

  // Interactive desktop preview tabs & dock sync
  const previewTabs = document.querySelectorAll(".win-tab");
  const previewPanes = document.querySelectorAll(".preview-pane");
  const dockButtons = document.querySelectorAll(".dock-app[data-tab-jump]");

  function selectPreviewTab(name) {
    previewTabs.forEach((tab) => {
      const active = tab.dataset.preview === name;
      tab.classList.toggle("active", active);
      tab.setAttribute("aria-selected", active ? "true" : "false");
    });

    previewPanes.forEach((pane) => {
      const active = pane.dataset.pane === name;
      pane.classList.toggle("active", active);
      if (active) pane.removeAttribute("hidden");
      else pane.setAttribute("hidden", "");
    });

    dockButtons.forEach((btn) => {
      const active = btn.dataset.tabJump === name;
      btn.classList.toggle("active", active);
    });
  }

  previewTabs.forEach((tab) => {
    tab.addEventListener("click", () => selectPreviewTab(tab.dataset.preview));
  });

  dockButtons.forEach((btn) => {
    btn.addEventListener("click", () => selectPreviewTab(btn.dataset.tabJump));
  });

  // Icon theme switcher preview
  const themeGrid = document.getElementById("themePreviewGrid");
  const themePills = document.querySelectorAll(".theme-pill[data-theme-style]");
  themePills.forEach((pill) => {
    pill.addEventListener("click", () => {
      const style = pill.dataset.themeStyle;
      themePills.forEach((p) => p.classList.toggle("active", p === pill));
      if (themeGrid) {
        themeGrid.className = `theme-preview-grid style-${style}`;
      }
    });
  });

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
