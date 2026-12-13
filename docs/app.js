(() => {
  const TRANSLATIONS = {
    uk: {
      meta_title: "Eon OS — Швидка, мінімалістична Linux-система на Alpine, Linux 7.3 та Eon COSMIC",
      meta_desc: "Eon OS — майбутня легка операційна система в активній розробці на базі Alpine Linux 3.25 (musl), ядра Linux 7.3, OpenRC, Limine та середовища Eon COSMIC.",
      og_desc: "Майбутня швидка та чиста Linux-система в активній розробці на Alpine 3.25, Linux 7.3, OpenRC і Eon COSMIC з власними Rust-віджетами.",
      brand_sub: "Alpine · Eon COSMIC",
      nav_about: "Про систему",
      nav_gallery: "Галерея і стек",
      nav_devices: "Пристрої і Roadmap",
      nav_community: "Спільнота",
      cta_get: "Get Eon OS",
      cta_get_iso: "Get Eon OS · ISO",
      cta_source: "Код на GitHub ★",
      hero_pill: "Майбутня ОС · У розробці · Alpine 3.25 · Eon COSMIC",
      hero_t1: "Швидкий. Мінімалістичний.",
      hero_t2: "Чистий Eon COSMIC.",
      hero_subtitle: "Майбутня операційна система в активній розробці на базі Alpine Linux 3.25 (musl) та OpenRC з ядром Linux 7.3, тихим стартом Limine + Plymouth, графікою AMD/Intel і власними Rust-віджетами панелі в середовищі Eon COSMIC.",
      chip1_v: "Alpine 3.25 · musl",
      chip1_k: "без systemd",
      chip2_v: "Linux 7.3",
      chip2_k: "AMD + Intel VA-API",
      chip3_v: "Eon COSMIC · Rust",
      chip3_k: "libcosmic + iced",
      chip4_v: "від 4 ГБ RAM",
      chip4_k: "8+ ГБ рекомендовано",
      about_kicker: "Про систему",
      about_title: "Модульна легкість без зайвого",
      about_desc: "Побудована з трьох прозорих шарів збірки: без systemd, із миттєвим керуванням службами через OpenRC, апаратним прискоренням та кастомною лівою панеллю на Rust.",
      p1_title: "Alpine Linux 3.25 + OpenRC",
      p1_desc: "Компактний userspace на musl libc, швидкий старт без systemd, підтримка Flatpak (Flathub) та чиста файлова база.",
      p2_title: "Eon COSMIC + Rust-віджети",
      p2_desc: "Власні аплети на libcosmic: верхнє тризонне кільце телеметрії з центром керування та нижнє 4-колонкове меню програм із миттєвим пошуком.",
      p3_title: "Драйвери й живлення з коробки",
      p3_desc: "Повна підтримка AMD і Intel GPU (Vulkan + VA-API), батарея й профілі через upower + power-profiles-daemon та диски udisks2 + gvfs.",
      p4_title: "Фірмовий стиль і інсталятор",
      p4_desc: "Іконпаки Fluent та OneUI4-Icons, шрифт Inter, тихий Limine BIOS/UEFI + Plymouth і нативний GTK4-інсталятор на диск.",
      about_center_badge: "Архітектура Eon-Shell",
      about_center_text: "Ліва панель фіксується біля краю екрана: кільце телеметрії зверху розкриває центр керування, живлення й налаштування, а нижня кнопка відкриває 4-колонкову сітку застосунків без візуального шуму.",
      gallery_cap: "Робоче середовище Eon COSMIC на ноутбуці — ліва прозора панель, іконпак Fluent і швидкі перемикачі.",
      gal_kicker: "Галерея і техніка",
      gal_title: "Усе продумано для щоденної роботи",
      gal_desc: "Перемикай вкладки нижче, щоб переглянути точний стек компонентів, команди локальної збірки ISO або облікові дані Live USB.",
      tab_specs: "Технічний стек",
      tab_build: "Збірка ISO",
      tab_live: "Live USB і доступ",
      s_base_k: "База та Init",
      s_base_v: "Alpine Linux 3.25 · musl · OpenRC",
      s_kern_k: "Ядро Linux",
      s_de_k: "Робоче середовище",
      s_de_v: "Eon COSMIC (Wayland) · cosmic-greeter",
      s_applets_k: "Панельні віджети",
      s_power_k: "Живлення і диски",
      s_ram_k: "Пам'ять (RAM)",
      s_ram_v: "від 4 ГБ RAM (8+ ГБ рекомендовано)",
      s_boot_k: "Завантажувач",
      build_cmd1_lbl: "Клонування і збірка Live ISO",
      build_cmd2_lbl: "Швидкий тест образу в QEMU (UEFI + KVM)",
      copy_btn: "Копіювати",
      copied_btn: "Скопійовано!",
      live_user_k: "Live Login (користувач / пароль)",
      live_root_k: "Відновлення (root)",
      live_note: "При встановленні на диск через нативний GTK4/Libadwaita-інсталятор створюється повноцінний ізольований обліковий запис користувача, налаштовується часовий пояс, розкладка клавіатури (EN + UA) та завантажувач Limine.",
      dev_kicker: "Пристрої та дорожня карта",
      dev_title: "Від ноутбуків сьогодні до єдиної екосистеми завтра",
      dev_desc: "Сьогодні Eon OS працює на x86_64 ПК і ноутбуках (AMD та Intel), а адаптивна концепція Eon-Shell проєктується з прицілом на планшети та мобільні пристрої.",
      rm1_tag: "Етап 1 · Попередня версія (у розробці)",
      rm1_title: "Eon OS (Eon COSMIC)",
      rm1_desc: "Стабільна x86_64-база на Alpine 3.25, musl, OpenRC, Limine, Flatpak і кастомні панельні віджети на Rust (eon-applet-hub та eon-applet-drawer).",
      rm2_tag: "Етап 2 · Найближче оновлення",
      rm2_title: "Оптимізація та периферія",
      rm2_desc: "Тонкий тюнінг під енергоефективні процесори Intel/AMD, автоматичні профілі живлення (power-profiles-daemon) і розширена підтримка зовнішніх пристроїв.",
      rm3_tag: "Етап 3 · Наступне покоління",
      rm3_title: "Мультидевайс Eon-Shell на Rust",
      rm3_desc: "Єдина адаптивна Wayland-оболонка на Rust, що плавно масштабується між ноутбуками, планшетами та смартфонами з мінімальним споживанням ресурсів.",
      cm_kicker: "Відкрита спільнота",
      cm_title: "Приєднатися до розвитку Eon OS",
      cm_desc: "Проєкт відкритий та активно розвивається. Підтримай репозиторій зіркою на GitHub, протестуй Live ISO на своєму залізі або поділись ідеями та відгуками в Issues і Discussions.",
      cm_issues: "Issues",
      cm_discussions: "Discussions",
      fc_os: "Eon OS",
      fc_arch: "Архітектура",
      fc_comm: "Спільнота",
      fc_links: "Корисне",
      fl_home: "Головна",
      fl_stack: "Alpine 3.25 + OpenRC",
      fl_applets: "Rust-віджети (libcosmic)",
      fl_build: "Скрипти збірки",
      fl_installer: "GTK4 Інсталятор",
      fl_repo: "Репозиторій GitHub",
      fl_releases: "Релізи ISO",
      fl_issues: "Повідомити про помилку",
      fl_disc: "Обговорення",
      footer_copy: "© 2026 Eon OS · Створено з любов'ю до мінімалізму та Open Source",
      footer_sub: "Alpine Linux 3.25 · Linux 7.3 · Eon COSMIC · Ліцензія MIT",
      cap_hero: "Робочий стіл Eon OS із кастомним кільцем телеметрії та меню програм",
      cap_about_left: "Фірмові віджети панелі керування та 4-колонковий запуск застосунків",
      cap_about_right: "Чистий робочий простір Eon COSMIC на ноутбуці",
      cap_gallery: "Eon OS на реальному робочому місці з відкритим меню та Fluent-іконками",
      cap_phone_front: "Адаптивна концепція панелі Eon-Shell для смартфона",
      cap_phone_iso: "Концепція 4-колонкового меню застосунків на мобільному екрані",
      cap_ipad: "Багатозадачний інтерфейс Eon-Shell на планшеті",
      cap_bike: "Мобільний форм-фактор концепту Eon-Shell",
    },
    en: {
      meta_title: "Eon OS — Fast, Minimal Linux Built on Alpine 3.25, Linux 7.3 & Eon COSMIC",
      meta_desc: "Eon OS is an upcoming lightweight desktop operating system in active development, powered by Alpine Linux 3.25 (musl), Linux 7.3, OpenRC, Limine, and Eon COSMIC with custom Rust applets.",
      og_desc: "An upcoming fast, bloat-free Linux desktop OS in active development on Alpine 3.25, Linux 7.3, OpenRC, and Eon COSMIC with custom Rust panel applets.",
      brand_sub: "Alpine · Eon COSMIC",
      nav_about: "About",
      nav_gallery: "Gallery & Stack",
      nav_devices: "Devices & Roadmap",
      nav_community: "Community",
      cta_get: "Get Eon OS",
      cta_get_iso: "Get Eon OS · ISO",
      cta_source: "GitHub ★",
      hero_pill: "Upcoming OS · In Development · Alpine 3.25 · Eon COSMIC",
      hero_t1: "Fast. Minimal.",
      hero_t2: "Pure Eon COSMIC.",
      hero_subtitle: "An upcoming operating system in active development, built on Alpine Linux 3.25 (musl) and OpenRC with Linux 7.3, silent Limine + Plymouth boot, out-of-the-box AMD/Intel GPU acceleration, and custom Rust panel applets.",
      chip1_v: "Alpine 3.25 · musl",
      chip1_k: "systemd-free",
      chip2_v: "Linux 7.3",
      chip2_k: "AMD + Intel VA-API",
      chip3_v: "Eon COSMIC · Rust",
      chip3_k: "libcosmic + iced",
      chip4_v: "4 GB RAM min",
      chip4_k: "8+ GB recommended",
      about_kicker: "About the OS",
      about_title: "Modular Speed Without Bloat",
      about_desc: "Built from three transparent layers: no systemd, instant service orchestration via OpenRC, hardware video acceleration, and a custom Rust-powered left dock.",
      p1_title: "Alpine Linux 3.25 + OpenRC",
      p1_desc: "Lean musl libc userspace, rapid OpenRC service startup without systemd overhead, Flatpak (Flathub) integration, and clean rootfs layout.",
      p2_title: "Eon COSMIC + Rust Applets",
      p2_desc: "Purpose-built libcosmic applets: a top 3-zone telemetry ring with quick settings hub and a bottom 4-column app drawer with live search.",
      p3_title: "Drivers & Power Ready",
      p3_desc: "Full AMD & Intel GPU support (Vulkan + VA-API), battery and power profiles via upower + power-profiles-daemon, and external storage with udisks2 + gvfs.",
      p4_title: "Signature Look & Installer",
      p4_desc: "Preinstalled Fluent & OneUI4 icon packs, Inter typography, silent BIOS/UEFI Limine + Plymouth boot, and a native GTK4 disk installer.",
      about_center_badge: "Eon-Shell Architecture",
      about_center_text: "Docked cleanly along the left edge: the top telemetry ring expands into Control Center, power actions, and system toggles, while the bottom trigger opens a crisp 4-column launcher.",
      gallery_cap: "Eon COSMIC desktop on a laptop — translucent left dock, Fluent icon pack, and quick toggles.",
      gal_kicker: "Gallery & Specs",
      gal_title: "Crafted for Everyday Focus",
      gal_desc: "Switch tabs below to inspect the exact system stack, local ISO build commands, or Live USB credentials and installer behavior.",
      tab_specs: "Tech Stack",
      tab_build: "Build ISO",
      tab_live: "Live USB & Access",
      s_base_k: "Base & Init",
      s_base_v: "Alpine Linux 3.25 · musl · OpenRC",
      s_kern_k: "Linux Kernel",
      s_de_k: "Desktop Environment",
      s_de_v: "Eon COSMIC (Wayland) · cosmic-greeter",
      s_applets_k: "Panel Applets",
      s_power_k: "Power & Storage",
      s_ram_k: "Memory (RAM)",
      s_ram_v: "4 GB RAM min (8+ GB recommended)",
      s_boot_k: "Bootloader",
      build_cmd1_lbl: "Clone & Build Live ISO",
      build_cmd2_lbl: "Quick QEMU Preview (UEFI + KVM)",
      copy_btn: "Copy",
      copied_btn: "Copied!",
      live_user_k: "Live Login (user / password)",
      live_root_k: "Recovery (root)",
      live_note: "When installing to disk via the native GTK4/Libadwaita installer, a full isolated user account is created alongside your timezone, EN + UA keyboard layouts, and Limine bootloader configuration.",
      dev_kicker: "Devices & Roadmap",
      dev_title: "Built for Laptops Today, Multi-Device Tomorrow",
      dev_desc: "Today Eon OS targets x86_64 PCs and laptops (AMD & Intel), while the adaptive Eon-Shell visual system is designed to scale seamlessly onto tablets and phones.",
      rm1_tag: "Stage 1 · Early Preview (In Development)",
      rm1_title: "Eon OS (Eon COSMIC)",
      rm1_desc: "Stable x86_64 foundation on Alpine 3.25, musl, OpenRC, Limine, Flatpak, and custom Rust panel applets (eon-applet-hub and eon-applet-drawer).",
      rm2_tag: "Stage 2 · Next Update",
      rm2_title: "Optimization & Peripherals",
      rm2_desc: "Fine-tuned scheduling for low-power Intel/AMD CPUs, seamless power profiles via power-profiles-daemon, and expanded peripheral support.",
      rm3_tag: "Stage 3 · Next Generation",
      rm3_title: "Multi-Device Eon-Shell in Rust",
      rm3_desc: "A unified adaptive Wayland shell built in Rust scaling fluidly across laptops, tablets, and mobile hardware with minimal memory overhead.",
      cm_kicker: "Open Community",
      cm_title: "Join the Eon OS Project",
      cm_desc: "Eon OS is open source and evolving fast. Star the repository on GitHub, test the Live ISO on your own hardware, or share ideas and bug reports in Issues and Discussions.",
      cm_issues: "Issues",
      cm_discussions: "Discussions",
      fc_os: "Eon OS",
      fc_arch: "Architecture",
      fc_comm: "Community",
      fc_links: "Resources",
      fl_home: "Home",
      fl_stack: "Alpine 3.25 + OpenRC",
      fl_applets: "Rust Applets (libcosmic)",
      fl_build: "Build Scripts",
      fl_installer: "GTK4 Installer",
      fl_repo: "GitHub Repository",
      fl_releases: "ISO Releases",
      fl_issues: "Report an Issue",
      fl_disc: "Discussions",
      footer_copy: "© 2026 Eon OS · Built for minimalism & open source",
      footer_sub: "Alpine Linux 3.25 · Linux 7.3 · Eon COSMIC · MIT License",
      cap_hero: "Eon OS desktop featuring custom telemetry ring and app drawer",
      cap_about_left: "Custom Rust panel hub and 4-column application drawer",
      cap_about_right: "Distraction-free Eon COSMIC workspace on a laptop",
      cap_gallery: "Eon OS running on a workstation with Fluent icons",
      cap_phone_front: "Adaptive Eon-Shell smartphone dock concept",
      cap_phone_iso: "Mobile 4-column application launcher concept",
      cap_ipad: "Adaptive Eon-Shell interface in tablet form factor",
      cap_bike: "Eon-Shell mobile companion concept preview",
    },
  };

  function readUrlLang() {
    try {
      const raw = new URLSearchParams(window.location.search).get("lang");
      if (!raw) return null;
      const v = raw.toLowerCase();
      if (v === "en") return "en";
      if (v === "uk" || v === "ua") return "uk";
    } catch {
      // Ignore URL parse errors.
    }
    return null;
  }

  function syncUrlLang(lang) {
    try {
      const url = new URL(window.location.href);
      if (!url.searchParams.has("lang")) return;
      url.searchParams.set("lang", lang);
      window.history.replaceState(null, "", url.toString());
    } catch {
      // Ignore history errors.
    }
  }

  let currentLang = "uk";
  let latestReleaseTag = null;
  let activeLightboxKey = null;

  const urlLang = readUrlLang();
  if (urlLang) {
    currentLang = urlLang;
  } else {
    try {
      const saved = localStorage.getItem("eon-site-lang");
      if (saved === "uk" || saved === "en") currentLang = saved;
    } catch {
      // Ignore storage access errors.
    }
  }

  function updateReleaseBadge() {
    const badge = document.getElementById("releaseBadgeText");
    if (!badge) return;
    const prefix = currentLang === "en" ? "Upcoming OS" : "Майбутня ОС";
    badge.textContent = latestReleaseTag
      ? `${prefix} · Eon OS ${latestReleaseTag} · Alpine 3.25 · Eon COSMIC`
      : TRANSLATIONS[currentLang].hero_pill;
  }

  function applyLanguage(lang) {
    currentLang = lang;
    document.documentElement.lang = lang;
    const dict = TRANSLATIONS[lang];

    document.querySelectorAll("[data-i18n]").forEach((el) => {
      const key = el.dataset.i18n;
      if (dict[key] !== undefined) {
        el.textContent = dict[key];
      }
    });

    updateReleaseBadge();

    if (activeLightboxKey && dict[activeLightboxKey]) {
      const capEl = document.getElementById("lightboxCaption");
      if (capEl) capEl.textContent = dict[activeLightboxKey];
    }

    document.title = dict.meta_title;
    const metaDesc = document.getElementById("metaDesc");
    if (metaDesc) metaDesc.setAttribute("content", dict.meta_desc);
    const ogDesc = document.getElementById("ogDesc");
    if (ogDesc) ogDesc.setAttribute("content", dict.og_desc);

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
    btn.addEventListener("click", () => {
      applyLanguage(btn.dataset.lang);
      syncUrlLang(btn.dataset.lang);
    });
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

  // Interactive Gallery tabs
  const tabBtns = document.querySelectorAll(".tab-btn[data-tab]");
  const tabPanes = document.querySelectorAll(".tab-pane[data-pane]");

  function selectTab(name) {
    tabBtns.forEach((btn) => {
      const active = btn.dataset.tab === name;
      btn.classList.toggle("active", active);
      btn.setAttribute("aria-selected", active ? "true" : "false");
    });
    tabPanes.forEach((pane) => {
      const active = pane.dataset.pane === name;
      pane.classList.toggle("active", active);
      if (active) pane.removeAttribute("hidden");
      else pane.setAttribute("hidden", "");
    });
  }

  tabBtns.forEach((btn) => {
    btn.addEventListener("click", () => selectTab(btn.dataset.tab));
  });

  document.querySelectorAll("[data-tab-link]").forEach((link) => {
    link.addEventListener("click", () => selectTab(link.dataset.tabLink));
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

  // Lightbox zoom modal
  const lightbox = document.getElementById("lightbox");
  const lightboxImg = document.getElementById("lightboxImg");
  const lightboxCaption = document.getElementById("lightboxCaption");
  const lightboxClose = document.getElementById("lightboxClose");
  const lightboxBackdrop = document.getElementById("lightboxBackdrop");

  function openLightbox(src, capKey, alt) {
    if (!lightbox || !lightboxImg || !lightboxCaption) return;
    activeLightboxKey = capKey;
    lightboxImg.src = src;
    lightboxImg.alt = alt || "";
    lightboxCaption.textContent = (capKey && TRANSLATIONS[currentLang][capKey]) || "";
    lightbox.removeAttribute("hidden");
  }

  function closeLightbox() {
    if (!lightbox) return;
    lightbox.setAttribute("hidden", "");
    activeLightboxKey = null;
  }

  document.querySelectorAll("[data-lightbox-src]").forEach((trigger) => {
    trigger.addEventListener("click", () => {
      const img = trigger.querySelector("img");
      openLightbox(
        trigger.dataset.lightboxSrc,
        trigger.dataset.lightboxKey,
        img ? img.alt : ""
      );
    });
  });

  if (lightboxClose) lightboxClose.addEventListener("click", closeLightbox);
  if (lightboxBackdrop) lightboxBackdrop.addEventListener("click", closeLightbox);
  document.addEventListener("keydown", (e) => {
    if (e.key === "Escape") closeLightbox();
  });

  // Smooth reveal on scroll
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

  // Fetch latest GitHub release tag & ISO download link dynamically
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
        ["navDownloadBtn", "mobileDownloadBtn", "heroDownloadBtn", "footerDownloadBtn"].forEach((id) => {
          const el = document.getElementById(id);
          if (el) el.href = downloadUrl;
        });
      }
    })
    .catch(() => {
      // Keep releases/latest link silently on offline/rate-limited requests.
    });

  applyLanguage(currentLang);
})();
