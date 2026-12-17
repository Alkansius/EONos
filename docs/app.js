(() => {
  const TRANSLATIONS = {
    uk: {
      meta_title: "Eon OS — Швидка, мінімалістична Linux-система на Alpine, Linux 7.3 та Eon COSMIC",
      meta_desc: "Eon OS — майбутня легка операційна система в активній розробці на базі Alpine Linux 3.25 (musl), ядра Linux 7.3, OpenRC, Limine та середовища Eon COSMIC.",
      og_desc: "Майбутня швидка та чиста Linux-система в активній розробці на Alpine 3.25, Linux 7.3, OpenRC і Eon COSMIC з власними Rust-віджетами.",
      brand_sub: "Alpine · Eon COSMIC",
      nav_about: "Про систему",
      nav_flatpak: "Flatpak",
      nav_gallery: "Галерея і стек",
      nav_devices: "Пристрої і Roadmap",
      nav_support: "Підтримати",
      nav_community: "Спільнота",
      cta_get: "Get Eon OS",
      cta_get_iso: "Get Eon OS · ISO",
      cta_source: "Код на GitHub ★",
      cta_support_short: "Підтримати",
      hero_pill: "У розробці · Alpine 3.25 · Eon COSMIC",
      hero_t1: "Швидкий. Мінімалістичний.",
      hero_t2: "Чистий Eon COSMIC.",
      hero_subtitle: "Легка модульна Linux-система на базі Alpine Linux 3.25 (musl) та OpenRC з ядром Linux 7.3, кастомним екраном входу й блокування eon-greeter, плавними анімаціями та власними Rust-віджетами панелі.",
      chip1_v: "Alpine 3.25 · musl",
      chip1_k: "без systemd",
      chip1_m: "~908 МБ RAM у роботі",
      chip2_v: "Linux 7.3",
      chip2_k: "AMD + Intel VA-API",
      chip2_m: "Vulkan і драйвери з коробки",
      chip3_v: "Eon COSMIC · Rust",
      chip3_k: "libcosmic + iced",
      chip3_m: "60fps анімації та плавний драг",
      chip4_v: "від 4 ГБ RAM",
      chip4_k: "8+ ГБ рекомендовано",
      chip4_m: "OTA-оновлення через eon-update",
      about_kicker: "Про систему",
      about_title: "Модульна легкість у кожній деталі",
      about_desc: "Побудована з прозорих шарів без systemd: миттєвий OpenRC, власні Rust-аплети, кастомний екран входу й блокування та плавні анімації композитора.",
      p1_title: "Alpine Linux 3.25 + OpenRC",
      p1_desc: "Компактний userspace на musl libc, швидкий старт без systemd, підтримка Flatpak (Flathub), PWA-вебдодатків і чиста файлова база.",
      p2_title: "Eon COSMIC + Rust-віджети",
      p2_desc: "Власні аплети на libcosmic: тризонне кільце телеметрії з анімованим центром керування та 4-колонкове меню програм із живим пошуком.",
      p3_title: "Драйвери й живлення з коробки",
      p3_desc: "Повна підтримка AMD і Intel GPU, профілі живлення через upower + power-profiles-daemon, ZRAM та автопідключення дисків udisks2 + gvfs.",
      p4_title: "Фірмовий Greeter і інсталятор",
      p4_desc: "Стилізований GTK4-екран входу й блокування eon-greeter, іконки Fluent + OneUI4, шрифт Inter, тихий Limine + Plymouth та GTK4-інсталятор.",
      p5_title: "Плавність рівня GNOME",
      p5_desc: "Плавна поява й масштабування вікон, демпфоване перетягування без ривків у cosmic-comp та 60fps-анімації контрольної панелі й меню програм.",
      about_card1_t: "Мультизадачність і робочі простори",
      about_card1_s: "Тайлінг, швидкий огляд по Super та чисті нативні вікна",
      about_card2_t: "Мінімальне споживання ресурсів",
      about_card2_s: "Комфортна робота навіть на 4 ГБ RAM і базових ноутбуках",
      fp_kicker: "Flatpak і безпека",
      fp_title: "Застосунки в ізольованій пісочниці",
      fp_desc: "Базова система Eon OS лишається чистою та легкою, а щоденні програми встановлюються через Flatpak (Flathub) із жорсткою ізоляцією та контролем дозволів.",
      fp_badge: "Bubblewrap · XDG Portals",
      fp_sec_h: "Безпека та чистота системи",
      fp_p1_t: "Ізольована пісочниця",
      fp_p1_d: "Кожен застосунок працює у власному контейнері й не має прямого доступу до системних файлів або інших програм.",
      fp_p2_t: "Контроль дозволів",
      fp_p2_d: "Доступ до файлів, камери, мікрофона та мережі проходить через XDG Portals і легко обмежується в будь-який момент.",
      fp_p3_t: "Незалежність від бази Alpine",
      fp_p3_d: "Система на musl залишається надлегкою, а тисячі програм із Flathub (зокрема популярні браузери й плеєри) оновлюються окремо.",
      fp_flathub_btn: "Відкрити Flathub",
      fp_wiki_btn: "Flatpak на Вікіпедії ↗",
      fp_wiki_url: "https://uk.wikipedia.org/wiki/Flatpak",
      fp_apps_badge: "Fluent Icon Theme · Eon OS",
      fp_apps_count: "10 застосунків",
      fp_apps_h: "Знайомі програми у фірмовому стилі Fluent",
      fp_apps_p: "Браузери, медіаплеєри, галерея та інструменти — усе має єдиний охайний вигляд і працює без втручання в системні пакети.",
      fp_app_gallery: "Галерея",
      fp_app_music: "Музичний плеєр",
      fp_app_video: "Відеоплеєр",
      fp_app_terminal: "Термінал",
      fp_foot_note: "Встановлення в один клік із вбудованої Крамниці застосунків або командою flatpak install.",
      dev_lbl_phone: "Мобільний концепт Eon-Shell",
      dev_lbl_tablet: "Планшетний форм-фактор",
      dev_lbl_companion: "Єдина екосистема в дорозі",
      sup_kicker: "Підтримка та зв'язок",
      sup_title: "Підтримати проєкт Eon OS",
      sup_desc: "Eon OS створюється незалежно й відкрито. Будь-яка підтримка допомагає розвивати систему швидше, тестувати нове залізо та випускати регулярні оновлення.",
      sup_badge_mono: "Monobank · Пряма підтримка",
      sup_donate_h: "Підтримати розробку на Монобанку",
      sup_donate_p: "Можна закинути будь-яку суму напряму в банку Monobank або переказати за номером картки нижче. Дякую кожному, хто допомагає проєкту жити й рости!",
      sup_mono_btn: "Відкрити Монобанку",
      sup_card_lbl: "Картка Monobank",
      sup_iban_lbl: "IBAN · Отримувач:",
      sup_badge_contact: "Прямий зв'язок",
      sup_contact_h: "Зв’язатися зі мною",
      sup_contact_p: "Є ідеї, пропозиції щодо співпраці, баги або питання по збірці Eon OS? Пиши напряму на пошту або в Telegram.",
      sup_open_btn: "Написати",
      sup_join_btn: "Перейти",
      sup_tg_author: "Telegram (автор)",
      sup_tg_support: "Telegram · Підтримка Eon OS",
      cm_tg_support: "Telegram Підтримка",
      fl_mono: "Монобанка (Донат)",
      hero_v1: "Центр керування",
      hero_v2: "fastfetch + htop",
      hero_v3: "Простори й крамниця",
      about_center_badge: "Архітектура Eon-Shell",
      about_center_text: "Ліва панель фіксується біля краю екрана: кільце телеметрії зверху розкриває центр керування, живлення й налаштування, а нижня кнопка відкриває 4-колонкову сітку застосунків без візуального шуму.",
      gal_f_all: "Усі (10)",
      gal_f_mockups: "Мокапи (3)",
      gal_f_screens: "Скріншоти (7)",
      gal_cap_1: "Мокап · Eon OS на робочому ноутбуці з розкритим центром керування eon-applet-hub та кільцем телеметрії.",
      gal_cap_2: "Мокап · Концепт на слані з відкритим 4-колонковим меню програм eon-applet-drawer та живим пошуком.",
      gal_cap_3: "Мокап · Ноутбук із оглядом робочих просторів, Крамницею застосунків та іконпаком Fluent.",
      gal_cap_4: "Скріншот · Верхній Rust-віджет eon-applet-hub: живий заряд 80%, яскравість, звук, Wi-Fi, Bluetooth і швидке меню налаштувань.",
      gal_cap_5: "Скріншот · Нижній Rust-віджет eon-applet-drawer із 4-колонковою сіткою, чистими назвами без брендування COSMIC і рядком пошуку.",
      gal_cap_6: "Скріншот · Lenovo Ideapad 320 (Celeron N3350): Eon OS x86_64, ядро Linux 7.3.8, Eon COSMIC, 908 МБ у htop і 2.8 GiB на диску.",
      gal_cap_7: "Скріншот · Перемикач робочих просторів по клавіші Super та вікно Крамниці застосунків (Flatpak) із рамкою в кольорі акценту.",
      gal_cap_8: "Скріншот · Одночасна робота кількох вікон: fastfetch, htop, Файли, Текстовий редактор та вбудована утиліта знімків екрана.",
      gal_cap_9: "Скріншот · Напівпрозорий термінал з фірмовим ASCII-лого EON OS, стеком Alpine apk, Fluent-іконками та лівою панеллю.",
      gal_cap_10: "Скріншот · Чистий робочий стіл Eon OS без візуального шуму з фірмовими хвилястими шпалерами та компактним кільцем угорі зліва.",
      gal_kicker: "Галерея і техніка",
      gal_title: "Усе продумано для щоденної роботи",
      gal_desc: "Перемикай вкладки нижче, щоб переглянути точний стек компонентів, команди локальної збірки ISO або облікові дані Live USB.",
      tab_specs: "Технічний стек",
      tab_build: "Збірка ISO",
      tab_live: "Live USB і доступ",
      s_base_k: "База та Init",
      s_base_v: "Alpine Linux 3.25 · musl · OpenRC",
      s_kern_k: "Ядро Linux",
      s_de_k: "Середовище та вхід",
      s_de_v: "Eon COSMIC (Wayland) · eon-greeter",
      s_applets_k: "Панельні віджети",
      s_power_k: "Живлення і диски",
      s_ram_k: "Пам'ять (RAM)",
      s_ram_v: "від 4 ГБ RAM (8+ ГБ рекомендовано)",
      s_boot_k: "Завантажувач і OTA",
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
      cap_hero_hub: "Верхній Rust-віджет eon-applet-hub: час, живий заряд батареї (80%), швидкі перемикачі та меню параметрів",
      cap_hero_sys: "Системний моніторинг на Lenovo Ideapad 320 (Celeron N3350): ядро Linux 7.3.8, 908 МБ у htop та Eon COSMIC",
      cap_hero_ws: "Огляд робочих просторів по Super, Крамниця застосунків (Flatpak) та ліва панель Eon OS",
      cap_ring_diagram: "Анатомія тризонного кільця телеметрії eon-applet-hub: батарея (зелений), мережа (бірюзовий) та підключення пристроїв (оливковий)",
      cap_about_left: "Мультизадачність у Eon COSMIC: fastfetch, htop, Файли та Текстовий редактор",
      cap_about_right: "Огляд системи через fastfetch на Alpine Linux 3.25 та ядрі 7.3.8",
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
      nav_flatpak: "Flatpak",
      nav_gallery: "Gallery & Stack",
      nav_devices: "Devices & Roadmap",
      nav_support: "Support",
      nav_community: "Community",
      cta_get: "Get Eon OS",
      cta_get_iso: "Get Eon OS · ISO",
      cta_source: "GitHub ★",
      cta_support_short: "Support",
      hero_pill: "In Development · Alpine 3.25 · Eon COSMIC",
      hero_t1: "Fast. Minimal.",
      hero_t2: "Pure Eon COSMIC.",
      hero_subtitle: "A lightweight, modular Linux OS built on Alpine Linux 3.25 (musl) and OpenRC with Linux 7.3, custom GTK4 eon-greeter login & lock screen, smooth animations, and custom Rust panel applets.",
      chip1_v: "Alpine 3.25 · musl",
      chip1_k: "systemd-free",
      chip1_m: "~908 MB RAM in use",
      chip2_v: "Linux 7.3",
      chip2_k: "AMD + Intel VA-API",
      chip2_m: "Vulkan & drivers out of the box",
      chip3_v: "Eon COSMIC · Rust",
      chip3_k: "libcosmic + iced",
      chip3_m: "60fps animations & smooth drag",
      chip4_v: "4 GB RAM min",
      chip4_k: "8+ GB recommended",
      chip4_m: "OTA updates via eon-update",
      about_kicker: "About the OS",
      about_title: "Modular Speed in Every Detail",
      about_desc: "Built from transparent layers without systemd: instant OpenRC, custom Rust applets, a bespoke login & lock screen, and fluid compositor animations.",
      p1_title: "Alpine Linux 3.25 + OpenRC",
      p1_desc: "Lean musl libc userspace, rapid OpenRC startup without systemd overhead, Flatpak (Flathub), PWA web apps, and a clean rootfs.",
      p2_title: "Eon COSMIC + Rust Applets",
      p2_desc: "Purpose-built libcosmic applets: a 3-zone telemetry ring with an animated Control Center and a 4-column app drawer with live search.",
      p3_title: "Drivers & Power Ready",
      p3_desc: "Full AMD & Intel GPU support, power profiles via upower + power-profiles-daemon, ZRAM, and external storage with udisks2 + gvfs.",
      p4_title: "Custom Greeter & Installer",
      p4_desc: "Custom GTK4 eon-greeter for login and lock screen, Fluent & OneUI4 icons, Inter typography, silent Limine + Plymouth, and a native GTK4 installer.",
      p5_title: "GNOME-Level Smoothness",
      p5_desc: "Smooth window open fade & scale, damped zero-jitter window dragging in cosmic-comp, and 60fps Control Center & App Drawer animations.",
      about_card1_t: "Multitasking & Workspaces",
      about_card1_s: "Tiling, instant Super overview, and clean native windows",
      about_card2_t: "Minimal Resource Footprint",
      about_card2_s: "Snappy everyday performance even on 4 GB RAM laptops",
      fp_kicker: "Flatpak & Security",
      fp_title: "Sandboxed Apps, Zero System Bloat",
      fp_desc: "The Alpine core of Eon OS stays lean and untouched, while everyday apps run via Flatpak (Flathub) with strict sandboxing and permission control.",
      fp_badge: "Bubblewrap · XDG Portals",
      fp_sec_h: "App Isolation & System Integrity",
      fp_p1_t: "Process Sandboxing",
      fp_p1_d: "Every app runs inside its own isolated container without direct access to core system files or other applications.",
      fp_p2_t: "Granular Permissions",
      fp_p2_d: "Access to files, camera, microphone, and network is mediated by XDG Portals and can be restricted at any time.",
      fp_p3_t: "Untouched Alpine Core",
      fp_p3_d: "Your musl base stays razor-lean while thousands of Flathub apps—including major browsers and media players—update independently.",
      fp_flathub_btn: "Explore Flathub",
      fp_wiki_btn: "Flatpak on Wikipedia ↗",
      fp_wiki_url: "https://en.wikipedia.org/wiki/Flatpak",
      fp_apps_badge: "Fluent Icon Theme · Eon OS",
      fp_apps_count: "10 featured apps",
      fp_apps_h: "Everyday Apps in Fluent Style",
      fp_apps_p: "Browsers, media players, gallery, and core tools share a cohesive Fluent look while staying completely isolated from base OS packages.",
      fp_app_gallery: "Gallery",
      fp_app_music: "Music Player",
      fp_app_video: "Video Player",
      fp_app_terminal: "Terminal",
      fp_foot_note: "Install in one click from the built-in App Store or via flatpak install.",
      dev_lbl_phone: "Eon-Shell Mobile Concept",
      dev_lbl_tablet: "Tablet Form Factor",
      dev_lbl_companion: "Unified Ecosystem on the Go",
      sup_kicker: "Support & Contact",
      sup_title: "Support the Eon OS Project",
      sup_desc: "Eon OS is built independently in the open. Any contribution helps fund test hardware, accelerate development, and ship regular updates.",
      sup_badge_mono: "Monobank · Direct Support",
      sup_donate_h: "Support Development via Monobank",
      sup_donate_p: "You can donate any amount directly to the Monobank jar or transfer using the card number below. Thank you for helping Eon OS grow!",
      sup_mono_btn: "Open Monobank Jar",
      sup_card_lbl: "Monobank Card",
      sup_iban_lbl: "IBAN · Recipient:",
      sup_badge_contact: "Direct Contact",
      sup_contact_h: "Get in Touch",
      sup_contact_p: "Have ideas, partnership inquiries, bug reports, or questions about Eon OS? Reach out directly via Gmail or Telegram.",
      sup_open_btn: "Message",
      sup_join_btn: "Join",
      sup_tg_author: "Telegram (Author)",
      sup_tg_support: "Telegram · Eon OS Support",
      cm_tg_support: "Telegram Support",
      fl_mono: "Monobank (Donate)",
      hero_v1: "Control Center",
      hero_v2: "fastfetch + htop",
      hero_v3: "Workspaces & Store",
      about_center_badge: "Eon-Shell Architecture",
      about_center_text: "Docked cleanly along the left edge: the top telemetry ring expands into Control Center, power actions, and system toggles, while the bottom trigger opens a crisp 4-column launcher.",
      gal_f_all: "All (10)",
      gal_f_mockups: "Mockups (3)",
      gal_f_screens: "Screenshots (7)",
      gal_cap_1: "Mockup · Eon OS on a workstation laptop showcasing the expanded eon-applet-hub Control Center and telemetry ring.",
      gal_cap_2: "Mockup · Dark-slate concept showcasing the 4-column eon-applet-drawer launcher and live search bar.",
      gal_cap_3: "Mockup · Laptop displaying Workspace Overview, App Store (Flatpak), and the Fluent icon theme.",
      gal_cap_4: "Screenshot · Top Rust applet eon-applet-hub: live 80% battery indicator, brightness/volume sliders, Wi-Fi, Bluetooth, and quick settings.",
      gal_cap_5: "Screenshot · Bottom Rust applet eon-applet-drawer with a 4-column grid, clean app names, and bordered search bar.",
      gal_cap_6: "Screenshot · Lenovo Ideapad 320 (Celeron N3350): Eon OS x86_64, Linux 7.3.8, Eon COSMIC, 908 MB RAM in htop, and 2.8 GiB disk usage.",
      gal_cap_7: "Screenshot · Super-key workspace overview alongside the Flatpak App Store in Eon COSMIC.",
      gal_cap_8: "Screenshot · Multi-window workflow with fastfetch, htop, Files, Text Editor, and the built-in screenshot tool.",
      gal_cap_9: "Screenshot · Translucent terminal showing the custom EON OS ASCII banner, Alpine apk stack, Fluent icons, and left dock.",
      gal_cap_10: "Screenshot · Distraction-free Eon OS desktop featuring custom cyan-blue waves and the top-left telemetry ring.",
      gal_kicker: "Gallery & Specs",
      gal_title: "Crafted for Everyday Focus",
      gal_desc: "Switch tabs below to inspect the exact system stack, local ISO build commands, or Live USB credentials and installer behavior.",
      tab_specs: "Tech Stack",
      tab_build: "Build ISO",
      tab_live: "Live USB & Access",
      s_base_k: "Base & Init",
      s_base_v: "Alpine Linux 3.25 · musl · OpenRC",
      s_kern_k: "Linux Kernel",
      s_de_k: "Desktop & Login",
      s_de_v: "Eon COSMIC (Wayland) · eon-greeter",
      s_applets_k: "Panel Applets",
      s_power_k: "Power & Storage",
      s_ram_k: "Memory (RAM)",
      s_ram_v: "4 GB RAM min (8+ GB recommended)",
      s_boot_k: "Bootloader & OTA",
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
      cap_hero_hub: "Top Rust applet eon-applet-hub: clock, live battery readout (80%), quick toggles, and settings menu",
      cap_hero_sys: "System monitor on Lenovo Ideapad 320 (Celeron N3350): Linux 7.3.8, 908 MB in htop, and Eon COSMIC",
      cap_hero_ws: "Workspace overview via Super, App Store (Flatpak), and the Eon OS left dock",
      cap_ring_diagram: "Anatomy of the eon-applet-hub 3-zone telemetry ring: battery (green), network (cyan), and devices/connections (olive)",
      cap_about_left: "Multitasking in Eon COSMIC: fastfetch, htop, Files, and Text Editor",
      cap_about_right: "System overview via fastfetch on Alpine Linux 3.25 and kernel 7.3.8",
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
  let currentTheme = document.documentElement.dataset.theme === "light" ? "light" : "dark";
  let latestReleaseTag = null;
  let activeLightboxKey = null;
  let lightboxGalleryMode = false;

  const HERO_VIEWS = [
    {
      src: "assets/showcase/screen-control-center.jpg",
      capKey: "cap_hero_hub",
      alt: "Eon OS running Eon COSMIC with custom Rust Control Center hub",
    },
    {
      src: "assets/showcase/screen-fastfetch-htop.png",
      capKey: "cap_hero_sys",
      alt: "Eon OS running fastfetch and htop on Lenovo Ideapad 320",
    },
    {
      src: "assets/showcase/screen-workspaces-store.jpg",
      capKey: "cap_hero_ws",
      alt: "Eon OS workspace overview and App Store in Eon COSMIC",
    },
  ];

  const GALLERY_ITEMS = [
    {
      type: "mockup",
      src: "assets/showcase/mockup-office-hub.jpg",
      capKey: "gal_cap_1",
      alt: "Eon OS Control Center hub on workstation laptop mockup",
      portrait: false,
    },
    {
      type: "mockup",
      src: "assets/showcase/mockup-rock-drawer.jpg",
      capKey: "gal_cap_2",
      alt: "Eon OS 4-column application drawer concept mockup",
      portrait: false,
    },
    {
      type: "mockup",
      src: "assets/showcase/mockup-table-workspaces.jpg",
      capKey: "gal_cap_3",
      alt: "Eon OS workspaces and store on wooden desk mockup",
      portrait: true,
    },
    {
      type: "screen",
      src: "assets/showcase/screen-control-center.jpg",
      capKey: "gal_cap_4",
      alt: "Screenshot of eon-applet-hub Control Center and telemetry ring",
      portrait: false,
    },
    {
      type: "screen",
      src: "assets/showcase/screen-drawer.jpg",
      capKey: "gal_cap_5",
      alt: "Screenshot of eon-applet-drawer 4-column launcher",
      portrait: false,
    },
    {
      type: "screen",
      src: "assets/showcase/screen-fastfetch-htop.png",
      capKey: "gal_cap_6",
      alt: "Screenshot of fastfetch and htop on Lenovo Ideapad 320",
      portrait: false,
    },
    {
      type: "screen",
      src: "assets/showcase/screen-workspaces-store.jpg",
      capKey: "gal_cap_7",
      alt: "Screenshot of workspace overview and Flatpak store",
      portrait: false,
    },
    {
      type: "screen",
      src: "assets/showcase/screen-multitask.jpg",
      capKey: "gal_cap_8",
      alt: "Screenshot of multi-window session with Files, Editor, and Terminal",
      portrait: false,
    },
    {
      type: "screen",
      src: "assets/showcase/screen-fastfetch.png",
      capKey: "gal_cap_9",
      alt: "Screenshot of terminal running fastfetch on Eon OS",
      portrait: false,
    },
    {
      type: "screen",
      src: "assets/showcase/screen-desktop.jpg",
      capKey: "gal_cap_10",
      alt: "Screenshot of clean Eon OS desktop",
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
  const lightboxPrev = document.getElementById("lightboxPrev");
  const lightboxNext = document.getElementById("lightboxNext");

  function openLightbox(src, capKey, alt, isGallery = false) {
    if (!lightbox || !lightboxImg || !lightboxCaption) return;
    lightboxGalleryMode = isGallery;
    activeLightboxKey = capKey;
    lightboxImg.src = src;
    lightboxImg.alt = alt || "";
    lightboxCaption.textContent = (capKey && TRANSLATIONS[currentLang][capKey]) || "";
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

  // Interactive Showcase Gallery (3 mockups + 7 screenshots)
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

    galleryMainImg.src = item.src;
    galleryMainImg.alt = item.alt;
    galleryZoomBtn.classList.toggle("is-portrait", Boolean(item.portrait));
    if (galleryCounter) galleryCounter.textContent = `${galIndex + 1} / ${items.length}`;
    if (galleryCaption && TRANSLATIONS[currentLang][item.capKey]) {
      galleryCaption.textContent = TRANSLATIONS[currentLang][item.capKey];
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

    const fpWikiLink = document.getElementById("flatpakWikiLink");
    if (fpWikiLink && dict.fp_wiki_url) {
      fpWikiLink.href = dict.fp_wiki_url;
    }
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
