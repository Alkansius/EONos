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
    pub icon: String,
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
    let mut dirs = Vec::new();
    if let Ok(home) = std::env::var("HOME") {
        let h = PathBuf::from(home);
        dirs.push(h.join(".local/share/applications"));
        dirs.push(h.join(".local/share/flatpak/exports/share/applications"));
    }
    dirs.push(PathBuf::from("/usr/local/share/applications"));
    dirs.push(PathBuf::from("/usr/share/applications"));
    dirs.push(PathBuf::from("/var/lib/flatpak/exports/share/applications"));

    let mut seen_ids = HashSet::new();
    let mut apps = Vec::new();

    for dir in dirs {
        if !dir.is_dir() {
            continue;
        }
        let Ok(entries) = fs::read_dir(&dir) else {
            continue;
        };
        for entry in entries.flatten() {
            let path = entry.path();
            if path.extension().and_then(|s| s.to_str()) != Some("desktop") {
                continue;
            }
            let Some(stem) = path.file_stem().and_then(|s| s.to_str()) else {
                continue;
            };
            if !seen_ids.insert(stem.to_owned()) {
                continue;
            }
            if let Some(app) = parse_desktop_file(&path, stem, &langs) {
                apps.push(app);
            }
        }
    }

    apps.sort_by(|a, b| a.name.to_lowercase().cmp(&b.name.to_lowercase()));
    apps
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
    let mut icon = String::new();
    let mut exec_raw = String::new();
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
            "Name" => name_default = val.to_owned(),
            "GenericName" => generic_default = val.to_owned(),
            "Keywords" => keywords = val.to_owned(),
            "Icon" => icon = val.to_owned(),
            "Exec" => exec_raw = val.to_owned(),
            "OnlyShowIn" => only_show_in = val.to_owned(),
            "NotShowIn" => not_show_in = val.to_owned(),
            _ if key.starts_with("Name[") && key.ends_with(']') => {
                let tag = &key[5..key.len() - 1];
                localized_names.push((tag.to_owned(), val.to_owned()));
            }
            _ if key.starts_with("GenericName[") && key.ends_with(']') => {
                let tag = &key[12..key.len() - 1];
                localized_generic.push((tag.to_owned(), val.to_owned()));
            }
            _ => {}
        }
    }

    if entry_type != "Application" || no_display || hidden || exec_raw.is_empty() {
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
    let short_name = truncate_label(&name, 14);
    if icon.is_empty() {
        icon = "application-x-executable".to_owned();
    }

    Some(AppEntry {
        id: stem.to_owned(),
        name,
        short_name,
        generic_name,
        keywords,
        icon,
        exec_raw,
        terminal,
    })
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

    let mut prefix = Vec::new();
    let mut contains = Vec::new();

    for app in apps {
        let name_l = app.name.to_lowercase();
        if name_l.starts_with(&q) {
            prefix.push(app);
        } else if name_l.contains(&q)
            || app.generic_name.to_lowercase().contains(&q)
            || app.keywords.to_lowercase().contains(&q)
            || app.exec_raw.to_lowercase().contains(&q)
        {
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
    let Some((bin, args)) = argv.split_first() else {
        return;
    };

    if app.terminal {
        let mut term_args = vec!["-e", bin.as_str()];
        for a in args {
            term_args.push(a.as_str());
        }
        let _ = std::process::Command::new("cosmic-term")
            .args(&term_args)
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .spawn();
    } else {
        let _ = std::process::Command::new(bin)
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
                icon: String::new(),
                exec_raw: "cosmic-monitor".into(),
                terminal: false,
            },
            AppEntry {
                id: "a".into(),
                name: "Music".into(),
                short_name: "Music".into(),
                generic_name: String::new(),
                keywords: String::new(),
                icon: String::new(),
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
}
