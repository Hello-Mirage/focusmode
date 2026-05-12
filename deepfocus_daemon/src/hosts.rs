use anyhow::{Context, Result};
use std::path::PathBuf;

const HOSTS_PATH: &str = r"C:\Windows\System32\drivers\etc\hosts";
const DEEPFOCUS_START: &str = "# --- DeepFocus Start ---";
const DEEPFOCUS_END: &str = "# --- DeepFocus End ---";

pub fn add_domain(domain: &str) -> Result<()> {
    let bare = strip_www(domain);
    let entries = format!(
        "\n{start}\n127.0.0.1 {domain}\n127.0.0.1 www.{bare}\n{end}\n",
        start = DEEPFOCUS_START,
        domain = bare,
        end = DEEPFOCUS_END
    );

    let current = std::fs::read_to_string(HOSTS_PATH)
        .context("Failed to read hosts file — run app as Administrator")?;

    // Don't double-add
    if current.contains(&format!("127.0.0.1 {bare}")) {
        return Ok(());
    }

    let new_content = format!("{}{}", current.trim_end(), entries);
    std::fs::write(HOSTS_PATH, new_content)
        .context("Failed to write hosts file — run app as Administrator")?;

    flush_dns();
    Ok(())
}

pub fn remove_domain(domain: &str) -> Result<()> {
    let bare = strip_www(domain);
    let current = std::fs::read_to_string(HOSTS_PATH)
        .context("Failed to read hosts file")?;

    // Remove lines belonging to this domain between markers
    let new_lines: Vec<&str> = current
        .lines()
        .filter(|line| {
            !line.contains(&format!("127.0.0.1 {bare}"))
                && !line.contains(&format!("127.0.0.1 www.{bare}"))
        })
        .collect();

    // Also clean up orphaned marker pairs
    let cleaned = clean_empty_markers(&new_lines.join("\n"));
    std::fs::write(HOSTS_PATH, cleaned)
        .context("Failed to write hosts file")?;

    flush_dns();
    Ok(())
}

pub fn remove_all_deepfocus_entries() -> Result<()> {
    let current = std::fs::read_to_string(HOSTS_PATH)
        .context("Failed to read hosts file")?;

    let mut result = String::new();
    let mut inside_block = false;

    for line in current.lines() {
        if line.trim() == DEEPFOCUS_START {
            inside_block = true;
            continue;
        }
        if line.trim() == DEEPFOCUS_END {
            inside_block = false;
            continue;
        }
        if !inside_block {
            result.push_str(line);
            result.push('\n');
        }
    }

    // Also remove any stray 127.0.0.1 lines that might be outside markers
    let filtered: String = result
        .lines()
        .filter(|l| !l.trim_start().starts_with("127.0.0.1"))
        .collect::<Vec<_>>()
        .join("\n");

    std::fs::write(HOSTS_PATH, filtered + "\n")
        .context("Failed to write hosts file")?;

    flush_dns();
    Ok(())
}

fn strip_www(domain: &str) -> String {
    domain
        .trim()
        .trim_start_matches("https://")
        .trim_start_matches("http://")
        .trim_start_matches("www.")
        .trim_end_matches('/')
        .to_lowercase()
}

fn clean_empty_markers(content: &str) -> String {
    // Remove consecutive start/end markers with nothing useful between them
    content
        .replace(&format!("{}\n{}\n", DEEPFOCUS_START, DEEPFOCUS_END), "")
        .replace(&format!("{}\r\n{}\r\n", DEEPFOCUS_START, DEEPFOCUS_END), "")
}

fn flush_dns() {
    let _ = std::process::Command::new("ipconfig")
        .args(["/flushdns"])
        .output();
}
