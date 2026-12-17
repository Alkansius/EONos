use std::collections::HashSet;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::Stdio;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct AppEntry {
    pub id: String,
    pub name: String,
    pub short_name: String,
    pub generic_name: String,
    pub keywords: String,
    pub search_blob: String,
    pub icon: String,
    pub icon_path: Option<PathBuf>,
    pub exec_raw: String,
    pub terminal: bool,
}

pub fn preferred_lang_tags() -> Vec<String> {
    let mut tags = Vec::new();
    for var in ["LC_ALL", "LC_MESSAGES", "LANG"] {
        if let Ok(raw) = std::env::var(var)
            && !raw.is_empty()
        {
            let clean = raw.split('.').next().unwrap_or(&raw);
            let clean = clean.split('@').next().unwrap_or(clean);
            if !clean.is_empty() {
                tags.push(clean.to_owned());
                if let Some((lang, _)) = clean.split_once('_')
                    && !lang.is_empty()
                {
                    tags.push(lang.to_owned());
                }
            }
            break;
        }
    }
    tags
}

pub fn is_ukrainian_locale() -> bool {
    preferred_lang_tags()
        .iter()
        .any(|t| t.eq_ignore_ascii_case("uk") || t.to_ascii_lowercase().starts_with("uk_"))
}

pub fn load_applications() -> Vec<AppEntry> {
    let langs = preferred_lang_tags();
    let app_dirs = collect_application_dirs();
    let icon_roots = collect_icon_roots();
    let web_app_roots = collect_chromium_webapp_roots();

    let mut apps = load_applications_from_dirs(&app_dirs, &langs);
    for app in &mut apps {
        app.icon_path = resolve_app_icon_path(&app.icon, &icon_roots, &web_app_roots);
    }
    apps
}

pub fn load_applications_from_dirs(dirs: &[PathBuf], langs: &[String]) -> Vec<AppEntry> {
    let mut seen_ids = HashSet::new();
    let mut apps = Vec::new();

    for dir in dirs {
        if !dir.is_dir() {
            continue;
        }
        let mut desktop_files = Vec::new();
        collect_desktop_files_recursive(dir, 0, &mut desktop_files);
        desktop_files.sort();

        for path in desktop_files {
            let Some(stem) = path.file_stem().and_then(|s| s.to_str()) else {
                continue;
            };
            if !seen_ids.insert(stem.to_owned()) {
                continue;
            }
            if let Some(app) = parse_desktop_file(&path, stem, langs) {
                apps.push(app);
            }
        }
    }

    apps.sort_by(|a, b| a.name.to_lowercase().cmp(&b.name.to_lowercase()));
    apps
}

fn collect_desktop_files_recursive(dir: &Path, depth: usize, out: &mut Vec<PathBuf>) {
    let Ok(entries) = fs::read_dir(dir) else {
        return;
    };
    for entry in entries.flatten() {
        let path = entry.path();
        if path.is_dir() {
            if depth < 2 {
                collect_desktop_files_recursive(&path, depth + 1, out);
            }
            continue;
        }
        if path.extension().and_then(|s| s.to_str()) == Some("desktop") {
            out.push(path);
        }
    }
}

fn push_unique_dir(dirs: &mut Vec<PathBuf>, candidate: PathBuf) {
    if !dirs.iter().any(|existing| existing == &candidate) {
        dirs.push(candidate);
    }
}

fn collect_application_dirs() -> Vec<PathBuf> {
    let mut dirs = Vec::new();
    let home = std::env::var("HOME").ok().map(PathBuf::from);
    let data_home = std::env::var("XDG_DATA_HOME")
        .ok()
        .filter(|s| !s.is_empty())
        .map(PathBuf::from)
        .or_else(|| home.as_ref().map(|h| h.join(".local/share")));

    if let Some(ref dh) = data_home {
        push_unique_dir(&mut dirs, dh.join("applications"));
        push_unique_dir(&mut dirs, dh.join("flatpak/exports/share/applications"));
    }
    if let Some(ref h) = home {
        push_unique_dir(&mut dirs, h.join(".local/share/applications"));
        push_unique_dir(&mut dirs, h.join(".local/share/flatpak/exports/share/applications"));
        let var_app = h.join(".var/app");
        if let Ok(entries) = fs::read_dir(&var_app) {
            let mut flatpak_app_dirs: Vec<PathBuf> = entries
                .flatten()
                .map(|e| e.path().join("data/applications"))
                .collect();
            flatpak_app_dirs.sort();
            for p in flatpak_app_dirs {
                push_unique_dir(&mut dirs, p);
            }
        }
    }
    if let Ok(xdg_dirs) = std::env::var("XDG_DATA_DIRS") {
        for raw in xdg_dirs.split(':').filter(|s| !s.is_empty()) {
            push_unique_dir(&mut dirs, PathBuf::from(raw).join("applications"));
        }
    }

    for sys in [
        "/usr/local/share/applications",
        "/usr/share/applications",
        "/var/lib/flatpak/exports/share/applications",
        "/var/lib/snapd/desktop/applications",
    ] {
        push_unique_dir(&mut dirs, PathBuf::from(sys));
    }
    dirs
}

fn collect_icon_roots() -> Vec<PathBuf> {
    let mut roots = Vec::new();
    let home = std::env::var("HOME").ok().map(PathBuf::from);
    let data_home = std::env::var("XDG_DATA_HOME")
        .ok()
        .filter(|s| !s.is_empty())
        .map(PathBuf::from)
        .or_else(|| home.as_ref().map(|h| h.join(".local/share")));

    if let Some(ref dh) = data_home {
        push_unique_dir(&mut roots, dh.join("icons"));
        push_unique_dir(&mut roots, dh.join("pixmaps"));
        push_unique_dir(&mut roots, dh.join("flatpak/exports/share/icons"));
    }
    if let Some(ref h) = home {
        push_unique_dir(&mut roots, h.join(".local/share/icons"));
        push_unique_dir(&mut roots, h.join(".icons"));
        push_unique_dir(&mut roots, h.join(".local/share/flatpak/exports/share/icons"));
        let var_app = h.join(".var/app");
        if let Ok(entries) = fs::read_dir(&var_app) {
            let mut app_icons: Vec<PathBuf> = entries
                .flatten()
                .flat_map(|e| {
                    let base = e.path().join("data");
                    [base.join("icons"), base.join("pixmaps")]
                })
                .collect();
            app_icons.sort();
            for p in app_icons {
                push_unique_dir(&mut roots, p);
            }
        }
    }
    if let Ok(xdg_dirs) = std::env::var("XDG_DATA_DIRS") {
        for raw in xdg_dirs.split(':').filter(|s| !s.is_empty()) {
            let p = PathBuf::from(raw);
            push_unique_dir(&mut roots, p.join("icons"));
            push_unique_dir(&mut roots, p.join("pixmaps"));
        }
    }
    for sys in [
        "/var/lib/flatpak/exports/share/icons",
        "/usr/local/share/icons",
        "/usr/share/icons",
        "/usr/share/pixmaps",
    ] {
        push_unique_dir(&mut roots, PathBuf::from(sys));
    }
    roots
}

fn collect_chromium_webapp_roots() -> Vec<PathBuf> {
    let mut out = Vec::new();
    let Some(home) = std::env::var("HOME").ok().map(PathBuf::from) else {
        return out;
    };
    let config_home = std::env::var("XDG_CONFIG_HOME")
        .ok()
        .filter(|s| !s.is_empty())
        .map(PathBuf::from)
        .unwrap_or_else(|| home.join(".config"));

    let mut config_bases = vec![config_home];
    if let Ok(entries) = fs::read_dir(home.join(".var/app")) {
        let mut flatpak_cfgs: Vec<PathBuf> = entries
            .flatten()
            .map(|e| e.path().join("config"))
            .collect();
        flatpak_cfgs.sort();
        config_bases.extend(flatpak_cfgs);
    }

    let browser_subpaths = [
        "chromium",
        "google-chrome",
        "google-chrome-beta",
        "google-chrome-unstable",
        "BraveSoftware/Brave-Browser",
        "microsoft-edge",
        "vivaldi",
        "thorium",
    ];
    for base in config_bases {
        for browser in browser_subpaths {
            let browser_dir = base.join(browser);
            let Ok(profiles) = fs::read_dir(&browser_dir) else {
                continue;
            };
            for prof in profiles.flatten() {
                let web_apps = prof.path().join("Web Applications");
                if web_apps.is_dir() {
                    push_unique_dir(&mut out, web_apps);
                }
            }
        }
    }
    out
}

fn expand_home_prefix(raw: &str) -> PathBuf {
    if let Some(rest) = raw.strip_prefix("~/")
        && let Ok(home) = std::env::var("HOME")
    {
        return PathBuf::from(home).join(rest);
    }
    PathBuf::from(raw)
}

fn is_supported_icon_file(path: &Path) -> bool {
    path.is_file()
        && path
            .extension()
            .and_then(|s| s.to_str())
            .is_some_and(|ext| {
                matches!(
                    ext.to_ascii_lowercase().as_str(),
                    "png" | "svg" | "jpg" | "jpeg"
                )
            })
}

pub fn resolve_app_icon_path(
    icon_value: &str,
    icon_roots: &[PathBuf],
    web_app_roots: &[PathBuf],
) -> Option<PathBuf> {
    let trimmed = icon_value.trim();
    if trimmed.is_empty() {
        return None;
    }

    if trimmed.contains('/') || trimmed.starts_with("~/") {
        let direct = expand_home_prefix(trimmed);
        if is_supported_icon_file(&direct) {
            return Some(direct);
        }
        return None;
    }

    // Preserve active system theme (e.g. Fluent) when libcosmic's theme lookup finds the icon.
    if cosmic::widget::icon::from_name(trimmed).size(40).path().is_some() {
        return None;
    }

    resolve_icon_from_roots(trimmed, icon_roots, web_app_roots)
}

pub fn resolve_icon_from_roots(
    icon_name: &str,
    icon_roots: &[PathBuf],
    web_app_roots: &[PathBuf],
) -> Option<PathBuf> {
    let bare_stem = strip_known_icon_ext(icon_name);
    let extensions = ["png", "svg", "jpg", "jpeg"];

    for root in icon_roots {
        if !root.is_dir() {
            continue;
        }

        // Direct flat lookup (e.g. /usr/share/pixmaps/<name>.png or icon file with extension).
        let exact = root.join(icon_name);
        if is_supported_icon_file(&exact) {
            return Some(exact);
        }
        for ext in extensions {
            let flat = root.join(format!("{bare_stem}.{ext}"));
            if flat.is_file() {
                return Some(flat);
            }
        }

        // Theme lookup bypassing freedesktop-icons' startup LazyLock cache (prefers hicolor).
        let mut themes = Vec::new();
        let hicolor = root.join("hicolor");
        if hicolor.is_dir() {
            themes.push(hicolor);
        }
        if let Ok(entries) = fs::read_dir(root) {
            let mut others: Vec<PathBuf> = entries
                .flatten()
                .map(|e| e.path())
                .filter(|p| {
                    p.is_dir()
                        && p.file_name().and_then(|n| n.to_str()) != Some("hicolor")
                })
                .collect();
            others.sort();
            themes.extend(others);
        }

        for theme_dir in themes {
            if let Some(found) = find_icon_in_theme(&theme_dir, bare_stem) {
                return Some(found);
            }
        }
    }

    if let Some(app_id) = extract_chromium_pwa_id(bare_stem) {
        for web_apps_dir in web_app_roots {
            if let Some(found) = find_chromium_webapp_icon(web_apps_dir, app_id) {
                return Some(found);
            }
        }
    }

    None
}

fn strip_known_icon_ext(name: &str) -> &str {
    for ext in [".png", ".svg", ".jpg", ".jpeg", ".xpm", ".ico"] {
        if let Some(stripped) = name.strip_suffix(ext) {
            return stripped;
        }
    }
    name
}

fn parse_size_bucket(dir_name: &str) -> Option<(u8, u32)> {
    if dir_name.eq_ignore_ascii_case("scalable") {
        return Some((1, 256));
    }
    let clean = dir_name.split('@').next().unwrap_or(dir_name);
    let (w_str, h_str) = clean.split_once('x')?;
    let w: u32 = w_str.parse().ok()?;
    let h: u32 = h_str.parse().ok()?;
    if w == 0 || h == 0 {
        return None;
    }
    let tier = if w >= 40 { 2 } else { 0 };
    Some((tier, w.min(h)))
}

fn find_icon_in_theme(theme_dir: &Path, stem: &str) -> Option<PathBuf> {
    let Ok(entries) = fs::read_dir(theme_dir) else {
        return None;
    };
    let mut size_dirs: Vec<((u8, u32), PathBuf)> = entries
        .flatten()
        .filter_map(|e| {
            let p = e.path();
            if !p.is_dir() {
                return None;
            }
            let name = p.file_name()?.to_str()?;
            let score = parse_size_bucket(name)?;
            Some((score, p))
        })
        .collect();

    // Prefer raster icons >= 40px (closest large icon or 128px+ PWA icons), then scalable SVG, then smaller.
    size_dirs.sort_by(|a, b| b.0.cmp(&a.0).then_with(|| a.1.cmp(&b.1)));

    let contexts = ["apps", "webapps", "categories", "mimetypes"];
    let extensions = ["png", "svg", "jpg", "jpeg"];

    for (_, size_dir) in size_dirs {
        for ctx in contexts {
            let ctx_dir = size_dir.join(ctx);
            if !ctx_dir.is_dir() {
                continue;
            }
            for ext in extensions {
                let candidate = ctx_dir.join(format!("{stem}.{ext}"));
                if candidate.is_file() {
                    return Some(candidate);
                }
            }
        }
    }
    None
}

fn extract_chromium_pwa_id(icon_stem: &str) -> Option<&str> {
    for prefix in ["chrome-", "brave-", "msedge-", "vivaldi-", "thorium-"] {
        if let Some(rest) = icon_stem.strip_prefix(prefix) {
            let app_id = rest.split('-').next().unwrap_or(rest);
            if app_id.len() >= 16 && app_id.chars().all(|c| c.is_ascii_alphanumeric()) {
                return Some(app_id);
            }
        }
    }
    None
}

fn find_chromium_webapp_icon(web_apps_dir: &Path, app_id: &str) -> Option<PathBuf> {
    for folder_name in [format!("_crx_{app_id}"), app_id.to_owned()] {
        let app_dir = web_apps_dir.join(folder_name);
        if !app_dir.is_dir() {
            continue;
        }
        for sub in ["Icons", "Icons Monochrome", "."] {
            let icon_dir = if sub == "." {
                app_dir.clone()
            } else {
                app_dir.join(sub)
            };
            let Ok(entries) = fs::read_dir(&icon_dir) else {
                continue;
            };
            let mut files: Vec<(u32, PathBuf)> = entries
                .flatten()
                .filter_map(|e| {
                    let p = e.path();
                    if !is_supported_icon_file(&p) {
                        return None;
                    }
                    let px = p
                        .file_stem()
                        .and_then(|s| s.to_str())
                        .and_then(|s| s.trim_start_matches(|c: char| !c.is_ascii_digit()).parse::<u32>().ok())
                        .unwrap_or(64);
                    Some((px, p))
                })
                .collect();
            files.sort_by(|a, b| b.0.cmp(&a.0).then_with(|| a.1.cmp(&b.1)));
            if let Some((_, best)) = files.into_iter().next() {
                return Some(best);
            }
        }
    }
    None
}

fn parse_desktop_file(path: &Path, stem: &str, langs: &[String]) -> Option<AppEntry> {
    let content = fs::read_to_string(path).ok()?;
    parse_desktop_str(&content, stem, langs)
}

pub fn parse_desktop_str(content: &str, stem: &str, langs: &[String]) -> Option<AppEntry> {
    let mut in_entry = false;
    let mut entry_type = String::new();
    let mut no_display = false;
    let mut hidden = false;
    let mut terminal = false;
    let mut name_default = String::new();
    let mut localized_names: Vec<(String, String)> = Vec::new();
    let mut generic_default = String::new();
    let mut localized_generic: Vec<(String, String)> = Vec::new();
    let mut keywords = String::new();
    let mut localized_keywords: Vec<(String, String)> = Vec::new();
    let mut comment_default = String::new();
    let mut localized_comments: Vec<(String, String)> = Vec::new();
    let mut icon = String::new();
    let mut exec_raw = String::new();
    let mut url_raw = String::new();
    let mut only_show_in = String::new();
    let mut not_show_in = String::new();

    for raw in content.lines() {
        let line = raw.trim();
        if line.is_empty() || line.starts_with('#') {
            continue;
        }
        if line.starts_with('[') && line.ends_with(']') {
            in_entry = line == "[Desktop Entry]";
            continue;
        }
        if !in_entry {
            continue;
        }
        let Some((k, v)) = line.split_once('=') else {
            continue;
        };
        let key = k.trim();
        let val = v.trim();
        match key {
            "Type" => entry_type = val.to_owned(),
            "NoDisplay" => no_display = val.eq_ignore_ascii_case("true"),
            "Hidden" => hidden = val.eq_ignore_ascii_case("true"),
            "Terminal" => terminal = val.eq_ignore_ascii_case("true"),
            "Name" => name_default = unescape_desktop_value(val),
            "GenericName" => generic_default = unescape_desktop_value(val),
            "Keywords" => keywords = unescape_desktop_value(val),
            "Comment" => comment_default = unescape_desktop_value(val),
            "Icon" => icon = unescape_desktop_value(val),
            "Exec" => exec_raw = val.to_owned(),
            "URL" => url_raw = unescape_desktop_value(val),
            "OnlyShowIn" => only_show_in = val.to_owned(),
            "NotShowIn" => not_show_in = val.to_owned(),
            _ if key.starts_with("Name[") && key.ends_with(']') => {
                let tag = &key[5..key.len() - 1];
                localized_names.push((tag.to_owned(), unescape_desktop_value(val)));
            }
            _ if key.starts_with("GenericName[") && key.ends_with(']') => {
                let tag = &key[12..key.len() - 1];
                localized_generic.push((tag.to_owned(), unescape_desktop_value(val)));
            }
            _ if key.starts_with("Keywords[") && key.ends_with(']') => {
                let tag = &key[9..key.len() - 1];
                localized_keywords.push((tag.to_owned(), unescape_desktop_value(val)));
            }
            _ if key.starts_with("Comment[") && key.ends_with(']') => {
                let tag = &key[8..key.len() - 1];
                localized_comments.push((tag.to_owned(), unescape_desktop_value(val)));
            }
            _ => {}
        }
    }

    if entry_type == "Link" && exec_raw.is_empty() && !url_raw.is_empty() {
        let escaped_url = url_raw.replace('\\', "\\\\").replace('"', "\\\"");
        exec_raw = format!("xdg-open \"{escaped_url}\"");
    } else if entry_type != "Application" {
        return None;
    }

    if no_display || hidden || exec_raw.is_empty() {
        return None;
    }

    if !only_show_in.is_empty()
        && !only_show_in
            .split(';')
            .any(|d| d.trim().eq_ignore_ascii_case("COSMIC"))
    {
        return None;
    }
    if not_show_in
        .split(';')
        .any(|d| d.trim().eq_ignore_ascii_case("COSMIC"))
    {
        return None;
    }

    let name = pick_localized(langs, &localized_names, &name_default);
    if name.is_empty() {
        return None;
    }
    let generic_name = pick_localized(langs, &localized_generic, &generic_default);
    let localized_kw = pick_localized(langs, &localized_keywords, "");
    let localized_comment = pick_localized(langs, &localized_comments, &comment_default);
    let short_name = truncate_label(&name, 14);
    if icon.is_empty() {
        icon = "application-x-executable".to_owned();
    }

    let search_blob = [
        name.as_str(),
        name_default.as_str(),
        generic_name.as_str(),
        generic_default.as_str(),
        keywords.as_str(),
        localized_kw.as_str(),
        localized_comment.as_str(),
        comment_default.as_str(),
        stem,
        exec_raw.as_str(),
    ]
    .join(" ")
    .to_lowercase();

    Some(AppEntry {
        id: stem.to_owned(),
        name,
        short_name,
        generic_name,
        keywords,
        search_blob,
        icon,
        icon_path: None,
        exec_raw,
        terminal,
    })
}

fn unescape_desktop_value(val: &str) -> String {
    let mut out = String::with_capacity(val.len());
    let mut chars = val.chars();
    while let Some(ch) = chars.next() {
        if ch != '\\' {
            out.push(ch);
            continue;
        }
        match chars.next() {
            Some('s') => out.push(' '),
            Some('n') => out.push('\n'),
            Some('t') => out.push('\t'),
            Some('r') => out.push('\r'),
            Some('\\') => out.push('\\'),
            Some(other) => {
                out.push('\\');
                out.push(other);
            }
            None => out.push('\\'),
        }
    }
    out
}

fn pick_localized(langs: &[String], localized: &[(String, String)], default_val: &str) -> String {
    for lang in langs {
        if let Some((_, v)) = localized.iter().find(|(t, _)| t == lang)
            && !v.is_empty()
        {
            return v.clone();
        }
    }
    default_val.to_owned()
}

fn truncate_label(text: &str, max_chars: usize) -> String {
    let count = text.chars().count();
    if count <= max_chars {
        return text.to_owned();
    }
    let mut s: String = text.chars().take(max_chars.saturating_sub(1)).collect();
    s.push('…');
    s
}

pub fn filter_and_rank<'a>(apps: &'a [AppEntry], query: &str) -> Vec<&'a AppEntry> {
    let q = query.trim().to_lowercase();
    if q.is_empty() {
        return apps.iter().collect();
    }
    let terms: Vec<&str> = q.split_whitespace().collect();

    let mut prefix = Vec::new();
    let mut contains = Vec::new();

    for app in apps {
        let name_l = app.name.to_lowercase();
        if name_l.starts_with(&q) {
            prefix.push(app);
        } else if terms.iter().all(|term| app.search_blob.contains(term)) {
            contains.push(app);
        }
    }

    prefix.extend(contains);
    prefix
}

pub fn parse_exec_argv(exec_raw: &str) -> Vec<String> {
    let mut tokens = Vec::new();
    let mut cur = String::new();
    let mut quote: Option<char> = None;
    let mut escaped = false;

    for ch in exec_raw.chars() {
        if escaped {
            cur.push(ch);
            escaped = false;
            continue;
        }
        match (quote, ch) {
            (None, '\\') => escaped = true,
            (Some('"'), '\\') => escaped = true,
            (None, '"') | (None, '\'') => quote = Some(ch),
            (Some(q), c) if q == c => quote = None,
            (None, c) if c.is_whitespace() => {
                if !cur.is_empty() {
                    tokens.push(std::mem::take(&mut cur));
                }
            }
            _ => cur.push(ch),
        }
    }
    if !cur.is_empty() {
        tokens.push(cur);
    }

    tokens
        .into_iter()
        .filter(|tok| {
            !matches!(
                tok.as_str(),
                "%u" | "%U" | "%f" | "%F" | "%i" | "%c" | "%k" | "%d" | "%D" | "%n" | "%N" | "%v" | "%m"
            )
        })
        .collect()
}

pub fn launch_app(app: &AppEntry) {
    let argv = parse_exec_argv(&app.exec_raw);
    let mut env_pairs = Vec::new();
    let mut cmd_start = 0;
    while cmd_start < argv.len() {
        let tok = &argv[cmd_start];
        if let Some((k, v)) = tok.split_once('=')
            && !k.is_empty()
            && !k.contains('/')
            && k.chars().all(|c| c.is_ascii_alphanumeric() || c == '_')
        {
            env_pairs.push((k, v));
            cmd_start += 1;
            continue;
        }
        break;
    }

    let Some((bin, args)) = argv[cmd_start..].split_first() else {
        return;
    };

    if app.terminal {
        let mut term_args = vec!["-e", bin.as_str()];
        for a in args {
            term_args.push(a.as_str());
        }
        let mut cmd = std::process::Command::new("cosmic-term");
        for (k, v) in env_pairs {
            cmd.env(k, v);
        }
        let _ = cmd
            .args(&term_args)
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .spawn();
    } else {
        let mut cmd = std::process::Command::new(bin);
        for (k, v) in env_pairs {
            cmd.env(k, v);
        }
        let _ = cmd
            .args(args)
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .spawn();
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_desktop_with_localization_and_filters_hidden() {
        let visible = "\
[Desktop Entry]
Type=Application
Name=Terminal
Name[uk]=Термінал
GenericName=Terminal Emulator
Exec=cosmic-term %F
Icon=com.system76.CosmicTerm
Keywords=shell;prompt;
";
        let hidden = "\
[Desktop Entry]
Type=Application
Name=Internal
Exec=foo
NoDisplay=true
";
        let langs = vec!["uk_UA".to_owned(), "uk".to_owned()];
        let parsed = parse_desktop_str(visible, "com.system76.CosmicTerm", &langs).unwrap();
        assert_eq!(parsed.name, "Термінал");
        assert_eq!(parse_exec_argv(&parsed.exec_raw), vec!["cosmic-term"]);
        assert!(parse_desktop_str(hidden, "hidden", &langs).is_none());
    }

    #[test]
    fn search_ranks_prefix_matches_first() {
        let apps = vec![
            AppEntry {
                id: "b".into(),
                name: "System Monitor".into(),
                short_name: "System Monitor".into(),
                generic_name: String::new(),
                keywords: String::new(),
                search_blob: "system monitor cosmic-monitor".into(),
                icon: String::new(),
                icon_path: None,
                exec_raw: "cosmic-monitor".into(),
                terminal: false,
            },
            AppEntry {
                id: "a".into(),
                name: "Music".into(),
                short_name: "Music".into(),
                generic_name: String::new(),
                keywords: String::new(),
                search_blob: "music".into(),
                icon: String::new(),
                icon_path: None,
                exec_raw: "music".into(),
                terminal: false,
            },
        ];
        let matched = filter_and_rank(&apps, "m");
        assert_eq!(matched[0].name, "Music");
        assert_eq!(matched[1].name, "System Monitor");
    }

    #[test]
    fn parses_quoted_exec_and_strips_field_codes() {
        assert_eq!(
            parse_exec_argv(r#""/usr/bin/my app" --flag="1 2" %U"#),
            vec!["/usr/bin/my app", "--flag=1 2"]
        );
    }

    #[test]
    fn loads_pwa_desktop_files_from_subdirs_and_link_entries() {
        let base = std::env::temp_dir().join(format!("eon-pwa-test-{}", std::process::id()));
        let _ = fs::remove_dir_all(&base);
        let sub = base.join("apps/chrome");
        fs::create_dir_all(&sub).unwrap();

        fs::write(
            sub.join("chrome-abcdef1234567890-Default.desktop"),
            "[Desktop Entry]\n\
             Type=Application\n\
             Name=YouTube\\sMusic\n\
             Exec=/usr/bin/flatpak run com.google.Chrome --app-id=abcdef1234567890\n\
             Icon=chrome-abcdef1234567890-Default\n\
             StartupWMClass=crx_abcdef1234567890\n",
        )
        .unwrap();

        fs::write(
            base.join("apps/web-link.desktop"),
            "[Desktop Entry]\n\
             Type=Link\n\
             Name=Eon Docs\n\
             URL=https://example.com/docs\n\
             Icon=web-browser\n",
        )
        .unwrap();

        let loaded = load_applications_from_dirs(&[base.join("apps")], &[]);
        assert_eq!(loaded.len(), 2);
        let link = loaded.iter().find(|a| a.id == "web-link").unwrap();
        assert_eq!(
            parse_exec_argv(&link.exec_raw),
            vec!["xdg-open", "https://example.com/docs"]
        );
        let pwa = loaded
            .iter()
            .find(|a| a.id == "chrome-abcdef1234567890-Default")
            .unwrap();
        assert_eq!(pwa.name, "YouTube Music");
        assert_eq!(
            parse_exec_argv(&pwa.exec_raw),
            vec![
                "/usr/bin/flatpak",
                "run",
                "com.google.Chrome",
                "--app-id=abcdef1234567890"
            ]
        );
        let _ = fs::remove_dir_all(&base);
    }

    #[test]
    fn resolves_pwa_icons_from_hicolor_direct_path_and_chromium_cache() {
        let base = std::env::temp_dir().join(format!("eon-pwa-icon-{}", std::process::id()));
        let _ = fs::remove_dir_all(&base);

        let icon_root = base.join("var_icons");
        let hi_128 = icon_root.join("hicolor/128x128/apps");
        let hi_48 = icon_root.join("hicolor/48x48/apps");
        fs::create_dir_all(&hi_128).unwrap();
        fs::create_dir_all(&hi_48).unwrap();
        let best_png = hi_128.join("chrome-aaaaaaaaaaaaaaaa-Default.png");
        fs::write(&best_png, b"png128").unwrap();
        fs::write(hi_48.join("chrome-aaaaaaaaaaaaaaaa-Default.png"), b"png48").unwrap();

        let found_hi = resolve_icon_from_roots(
            "chrome-aaaaaaaaaaaaaaaa-Default",
            &[icon_root.clone()],
            &[],
        );
        assert_eq!(found_hi.as_deref(), Some(best_png.as_path()));

        // Direct path icon
        let direct_png = base.join("custom-pwa.png");
        fs::write(&direct_png, b"direct").unwrap();
        assert_eq!(
            resolve_app_icon_path(direct_png.to_str().unwrap(), &[], &[]).as_deref(),
            Some(direct_png.as_path())
        );

        // Chromium Web Applications profile icon fallback
        let crx_icons = base.join("Web Applications/_crx_bbbbbbbbbbbbbbbb/Icons");
        fs::create_dir_all(&crx_icons).unwrap();
        let crx_128 = crx_icons.join("128.png");
        fs::write(&crx_128, b"crx128").unwrap();
        let found_crx = resolve_icon_from_roots(
            "chrome-bbbbbbbbbbbbbbbb-Default",
            &[icon_root],
            &[base.join("Web Applications")],
        );
        assert_eq!(found_crx.as_deref(), Some(crx_128.as_path()));

        let _ = fs::remove_dir_all(&base);
    }
}
