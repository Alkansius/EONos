(() => {
  const TRANSLATIONS = window.EON_TRANSLATIONS || {};
  const SUPPORTED_LANGS = Object.keys(TRANSLATIONS);

  function normalizeLang(raw) {
    if (!raw || typeof raw !== "string") return null;
    const clean = raw.trim().replace("-", "_");
    if (TRANSLATIONS[clean]) return clean;
    const lower = clean.toLowerCase();
    if (lower === "ua" || lower.startsWith("uk")) return "uk";
    if (lower.startsWith("pt")) return "pt_BR";
    if (lower.startsWith("cz") || lower.startsWith("cs")) return "cs";
    if (lower.startsWith("no") || lower.startsWith("nb") || lower.startsWith("nn")) return "nb";
    if (lower.startsWith("md") || lower.startsWith("ro")) return "ro";
    const base = lower.split("_")[0];
    if (TRANSLATIONS[base]) return base;
    return null;
  }

  function readUrlLang() {
    try {
      return normalizeLang(new URLSearchParams(window.location.search).get("lang"));
    } catch {
      return null;
    }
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

  function getDict(lang) {
    return Object.assign({}, TRANSLATIONS.en || {}, TRANSLATIONS[lang] || {});
  }

  let currentLang = "uk";
  const urlLang = readUrlLang();
  if (urlLang) {
    currentLang = urlLang;
  } else {
    let saved = null;
    try {
      saved = normalizeLang(localStorage.getItem("eon-site-lang"));
    } catch {
      // Ignore storage access errors.
    }
    if (saved) {
      currentLang = saved;
    } else if (navigator.language) {
      const browserLang = normalizeLang(navigator.language);
      if (browserLang) currentLang = browserLang;
    }
  }
  if (!TRANSLATIONS[currentLang]) currentLang = SUPPORTED_LANGS[0] || "uk";

  let currentTheme = document.documentElement.dataset.theme === "light" ? "light" : "dark";
  let latestReleaseTag = null;
  let activeLightboxKey = null;
  let lightboxGalleryMode = false;

  const HERO_VIEWS = [
    {
      src: "assets/showcase/screen-eon-hero-music.jpg",
      capKey: "cap_hero_hub",
      alt: "EON OS running EON Shell with Sailfish Ambience Control Center and EON Music",
    },
    {
      src: "assets/showcase/photo-elitebook-connect.jpg",
      capKey: "cap_hero_sys",
      alt: "HP EliteBook running EON OS fastfetch and EON Connect paired with Sony Xperia XA2 on Sailfish OS",
    },
    {
      src: "assets/showcase/screen-eon-drawer.png",
      capKey: "cap_hero_ws",
      alt: "EON Shell 4-column App Drawer with Fluent icons and pill search bar",
    },
  ];

  const GALLERY_ITEMS = [
    {
      type: "mockup",
      src: "assets/showcase/mockup-eon-control.jpg",
      capKey: "gal_cap_1",
      alt: "EON OS EON Shell Control Center and Xperia notifications on workstation laptop mockup",
      portrait: false,
    },
    {
      type: "mockup",
      src: "assets/showcase/mockup-eon-drawer.jpg",
      capKey: "gal_cap_2",
      alt: "EON OS 4-column EON Shell application drawer on slate laptop mockup",
      portrait: false,
    },
    {
      type: "mockup",
      src: "assets/showcase/laptop-eon-music.png",
      capKey: "gal_cap_3",
      alt: "EON Music full-bleed artist backdrop player on ultrabook mockup",
      portrait: false,
    },
    {
      type: "mockup",
      src: "assets/showcase/photo-elitebook-connect.jpg",
      capKey: "gal_cap_4",
      alt: "HP EliteBook running EON OS with fastfetch and EON Connect alongside Sony Xperia XA2",
      portrait: false,
    },
    {
      type: "mockup",
      src: "assets/showcase/photo-elitebook-desktop.jpg",
      capKey: "gal_cap_5",
      alt: "HP EliteBook clean EON Shell desktop paired with Sony Xperia XA2",
      portrait: false,
    },
    {
      type: "screen",
      src: "assets/showcase/screen-eon-hero-music.jpg",
      capKey: "gal_cap_6",
      alt: "Screenshot of EON Control with 3-button media widget and EON Music floating window",
      portrait: false,
    },
    {
      type: "screen",
      src: "assets/showcase/screen-eon-control.jpg",
      capKey: "gal_cap_7",
      alt: "Screenshot of EON Control Sailfish Ambience notifications from Sony Xperia XA2",
      portrait: false,
    },
    {
      type: "screen",
      src: "assets/showcase/screen-eon-drawer-live.jpg",
      capKey: "gal_cap_11",
      alt: "Live screenshot of EON Shell 4-column application drawer with Telegram, LibreOffice, EON Phone, and online telemetry ring",
      portrait: true,
    },
    {
      type: "screen",
      src: "assets/showcase/screen-eon-drawer.png",
      capKey: "gal_cap_8",
      alt: "Screenshot of EON Shell 4-column app launcher with pill search bar",
      portrait: false,
    },
    {
      type: "screen",
      src: "assets/showcase/screen-eon-settings.png",
      capKey: "gal_cap_9",
      alt: "Screenshot of native EON Settings System and OTA updates page",
      portrait: false,
    },
    {
      type: "screen",
      src: "assets/showcase/screen-eon-phone.png",
      capKey: "gal_cap_10",
      alt: "Screenshot of native EON Phone dialer app styled after Sailfish OS Silica",
      portrait: false,
    },
  ];

  let galFilter = "all";
  let galIndex = 0;

  function getFilteredGallery() {
    return galFilter === "all"
      ? GALLERY_ITEMS
      : GALLERY_ITEMS.filter((item) => item.type === galFilter);
  }

  function updateReleaseBadge() {
    const badge = document.getElementById("releaseBadgeText");
    if (!badge) return;
    const dict = getDict(currentLang);
    badge.textContent = latestReleaseTag
      ? `EON OS-Edge ${latestReleaseTag} · Alpine 3.25 · EON Shell`
      : dict.hero_pill;
  }

  const langSelects = [
    document.getElementById("headerLangSelect"),
    document.getElementById("footerLangSelect"),
  ].filter(Boolean);

  function applyLanguage(lang) {
    const resolved = normalizeLang(lang) || "uk";
    currentLang = resolved;
    document.documentElement.lang = resolved.replace("_", "-");
    const dict = getDict(resolved);

    document.querySelectorAll("[data-i18n]").forEach((el) => {
      const key = el.dataset.i18n;
      if (dict[key] !== undefined) {
        el.textContent = dict[key];
      }
    });

    updateReleaseBadge();

    const fpWikiLink = document.getElementById("flatpakWikiLink");
    if (fpWikiLink && dict.fp_wiki_url) {
      fpWikiLink.href = dict.fp_wiki_url;
    }

    const galList = getFilteredGallery();
    const activeGal = galList[galIndex];
    const galCapEl = document.getElementById("galleryCaption");
    if (galCapEl && activeGal && dict[activeGal.capKey]) {
      galCapEl.textContent = dict[activeGal.capKey];
    }

    if (activeLightboxKey && dict[activeLightboxKey]) {
      const capEl = document.getElementById("lightboxCaption");
      if (capEl) capEl.textContent = dict[activeLightboxKey];
    }

    if (dict.meta_title) document.title = dict.meta_title;
    const metaDesc = document.getElementById("metaDesc");
    if (metaDesc && dict.meta_desc) metaDesc.setAttribute("content", dict.meta_desc);
    const ogDesc = document.getElementById("ogDesc");
    if (ogDesc && dict.og_desc) ogDesc.setAttribute("content", dict.og_desc);

    langSelects.forEach((sel) => {
      if (sel.value !== resolved) sel.value = resolved;
    });

    try {
      localStorage.setItem("eon-site-lang", resolved);
    } catch {
      // Ignore storage errors.
    }
  }

  langSelects.forEach((sel) => {
    sel.addEventListener("change", () => {
      applyLanguage(sel.value);
      syncUrlLang(sel.value);
    });
  });

  // Dark / Light theme toggle
  function applyTheme(theme) {
    currentTheme = theme === "light" ? "light" : "dark";
    document.documentElement.dataset.theme = currentTheme;
    document.querySelectorAll(".theme-toggle").forEach((btn) => {
      btn.setAttribute("aria-pressed", currentTheme === "light" ? "true" : "false");
    });
    try {
      localStorage.setItem("eon-site-theme", currentTheme);
    } catch {
      // Ignore storage errors.
    }
  }

  document.querySelectorAll(".theme-toggle").forEach((btn) => {
    btn.addEventListener("click", () => {
      applyTheme(currentTheme === "light" ? "dark" : "light");
    });
  });
  applyTheme(currentTheme);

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
      const dict = getDict(currentLang);
      btn.textContent = dict.copied_btn || "Copied!";
      setTimeout(() => {
        btn.textContent = getDict(currentLang).copy_btn || "Copy";
      }, 1800);
    });
  });

  // Lightbox zoom modal
  const lightbox = document.getElementById("lightbox");
  const lightboxImg = document.getElementById("lightboxImg");
  const lightboxCaption = document.getElementById("lightboxCaption");
  const lightboxClose = document.getElementById("lightboxClose");
  const lightboxBackdrop = document.getElementById("lightboxBackdrop");
  const lightboxPrev = document.getElementById("lightboxPrev");
  const lightboxNext = document.getElementById("lightboxNext");

  function openLightbox(src, capKey, alt, isGallery = false) {
    if (!lightbox || !lightboxImg || !lightboxCaption) return;
    lightboxGalleryMode = isGallery;
    activeLightboxKey = capKey;
    lightboxImg.src = src;
    lightboxImg.alt = alt || "";
    const dict = getDict(currentLang);
    lightboxCaption.textContent = (capKey && dict[capKey]) || "";
    const showNav = isGallery && getFilteredGallery().length > 1;
    if (lightboxPrev) lightboxPrev.hidden = !showNav;
    if (lightboxNext) lightboxNext.hidden = !showNav;
    lightbox.removeAttribute("hidden");
  }

  function closeLightbox() {
    if (!lightbox) return;
    lightbox.setAttribute("hidden", "");
    activeLightboxKey = null;
    lightboxGalleryMode = false;
  }

  // Hero view switcher
  const heroDisplayImg = document.getElementById("heroDisplayImg");
  const heroLightboxTrigger = document.getElementById("heroLightboxTrigger");
  const heroSwitchBtns = document.querySelectorAll(".hero-switch-btn[data-hero-idx]");

  heroSwitchBtns.forEach((btn) => {
    btn.addEventListener("click", () => {
      const idx = Number(btn.dataset.heroIdx);
      const view = HERO_VIEWS[idx];
      if (!view || !heroDisplayImg || !heroLightboxTrigger) return;
      heroDisplayImg.src = view.src;
      heroDisplayImg.alt = view.alt;
      heroLightboxTrigger.dataset.lightboxSrc = view.src;
      heroLightboxTrigger.dataset.lightboxKey = view.capKey;
      heroSwitchBtns.forEach((b) => {
        const active = b === btn;
        b.classList.toggle("active", active);
        b.setAttribute("aria-selected", active ? "true" : "false");
      });
    });
  });

  // Interactive Showcase Gallery (5 mockups/photos + 5 screenshots)
  const galleryZoomBtn = document.getElementById("galleryZoomBtn");
  const galleryMainImg = document.getElementById("galleryMainImg");
  const galleryCounter = document.getElementById("galleryCounter");
  const galleryCaption = document.getElementById("galleryCaption");
  const galleryThumbs = document.getElementById("galleryThumbs");
  const galleryPrev = document.getElementById("galleryPrev");
  const galleryNext = document.getElementById("galleryNext");
  const galleryFilterBtns = document.querySelectorAll(".gal-filter-btn[data-gal-filter]");

  function renderGallery() {
    const items = getFilteredGallery();
    if (!items.length || !galleryMainImg || !galleryZoomBtn) return;
    if (galIndex >= items.length) galIndex = 0;
    if (galIndex < 0) galIndex = items.length - 1;
    const item = items[galIndex];
    const dict = getDict(currentLang);

    galleryMainImg.src = item.src;
    galleryMainImg.alt = item.alt;
    galleryZoomBtn.classList.toggle("is-portrait", Boolean(item.portrait));
    if (galleryCounter) galleryCounter.textContent = `${galIndex + 1} / ${items.length}`;
    if (galleryCaption && dict[item.capKey]) {
      galleryCaption.textContent = dict[item.capKey];
    }

    if (galleryThumbs) {
      galleryThumbs.innerHTML = "";
      items.forEach((entry, idx) => {
        const thumbBtn = document.createElement("button");
        thumbBtn.type = "button";
        thumbBtn.className = "gal-thumb" + (idx === galIndex ? " active" : "") + (entry.portrait ? " is-portrait" : "");
        thumbBtn.setAttribute("role", "option");
        thumbBtn.setAttribute("aria-selected", idx === galIndex ? "true" : "false");
        thumbBtn.setAttribute("aria-label", entry.alt);
        const img = document.createElement("img");
        img.src = entry.src;
        img.alt = entry.alt;
        img.loading = "lazy";
        thumbBtn.appendChild(img);
        thumbBtn.addEventListener("click", () => {
          galIndex = idx;
          renderGallery();
        });
        galleryThumbs.appendChild(thumbBtn);
      });
    }

    if (lightboxGalleryMode && lightbox && !lightbox.hasAttribute("hidden")) {
      openLightbox(item.src, item.capKey, item.alt, true);
    }
  }

  function stepGallery(delta) {
    const items = getFilteredGallery();
    if (!items.length) return;
    galIndex = (galIndex + delta + items.length) % items.length;
    renderGallery();
  }

  galleryFilterBtns.forEach((btn) => {
    btn.addEventListener("click", () => {
      galFilter = btn.dataset.galFilter || "all";
      galIndex = 0;
      galleryFilterBtns.forEach((b) => b.classList.toggle("active", b === btn));
      renderGallery();
    });
  });

  if (galleryPrev) galleryPrev.addEventListener("click", () => stepGallery(-1));
  if (galleryNext) galleryNext.addEventListener("click", () => stepGallery(1));
  if (galleryZoomBtn) {
    galleryZoomBtn.addEventListener("click", () => {
      const item = getFilteredGallery()[galIndex];
      if (item) openLightbox(item.src, item.capKey, item.alt, true);
    });
  }

  document.querySelectorAll("[data-lightbox-src]").forEach((trigger) => {
    trigger.addEventListener("click", () => {
      const img = trigger.querySelector("img");
      openLightbox(
        trigger.dataset.lightboxSrc,
        trigger.dataset.lightboxKey,
        img ? img.alt : "",
        false
      );
    });
  });

  if (lightboxPrev) lightboxPrev.addEventListener("click", () => stepGallery(-1));
  if (lightboxNext) lightboxNext.addEventListener("click", () => stepGallery(1));
  if (lightboxClose) lightboxClose.addEventListener("click", closeLightbox);
  if (lightboxBackdrop) lightboxBackdrop.addEventListener("click", closeLightbox);
  document.addEventListener("keydown", (e) => {
    if (e.key === "Escape") closeLightbox();
    if (lightboxGalleryMode && lightbox && !lightbox.hasAttribute("hidden")) {
      if (e.key === "ArrowLeft") stepGallery(-1);
      if (e.key === "ArrowRight") stepGallery(1);
    }
  });

  renderGallery();

  // Subtle cursor spotlight tracking on Bento tiles
  document.querySelectorAll(".bento-tile").forEach((tile) => {
    tile.addEventListener("pointermove", (e) => {
      const rect = tile.getBoundingClientRect();
      tile.style.setProperty("--mx", `${e.clientX - rect.left}px`);
      tile.style.setProperty("--my", `${e.clientY - rect.top}px`);
    });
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
