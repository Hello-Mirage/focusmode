use anyhow::{Context, Result};

const RULE_PREFIX: &str = "DeepFocus_";

pub fn block_domain(domain: &str) -> Result<()> {
    let bare = strip_bare(domain);
    let rule_name = format!("{RULE_PREFIX}{bare}");

    // Resolve IPs
    let ips = resolve_ips(&bare);

    for ip in &ips {
        let _ = add_firewall_rule(&rule_name, ip, "out");
        // Also block inbound just in case
        let _ = add_firewall_rule(&format!("{rule_name}_in"), ip, "in");
    }

    // Block port 443 outbound by domain name in hosts is enough, but also
    // add a named rule for the domain so we can clean it up
    if ips.is_empty() {
        // If we can't resolve, add a placeholder rule that we'll clean later
        tracing::warn!("Could not resolve IPs for {bare}, hosts-only block applied");
    }

    Ok(())
}

pub fn unblock_domain(domain: &str) -> Result<()> {
    let bare = strip_bare(domain);
    let rule_name = format!("{RULE_PREFIX}{bare}");

    delete_firewall_rule(&rule_name);
    delete_firewall_rule(&format!("{rule_name}_in"));

    Ok(())
}

pub fn remove_all_deepfocus_rules() -> Result<()> {
    // Delete all rules matching our prefix
    let output = std::process::Command::new("netsh")
        .args([
            "advfirewall", "firewall", "delete", "rule",
            &format!("name={RULE_PREFIX}*"),
        ])
        .output()
        .context("Failed to run netsh")?;

    // netsh may error if no rules match — that's fine
    tracing::info!("Removed all DeepFocus firewall rules");
    Ok(())
}

fn add_firewall_rule(name: &str, remote_ip: &str, direction: &str) -> Result<()> {
    let output = std::process::Command::new("netsh")
        .args([
            "advfirewall", "firewall", "add", "rule",
            &format!("name={name}"),
            &format!("dir={direction}"),
            "action=block",
            "protocol=any",
            &format!("remoteip={remote_ip}"),
            "enable=yes",
            "profile=any",
        ])
        .output()
        .context("Failed to run netsh add rule")?;

    if !output.status.success() {
        let msg = String::from_utf8_lossy(&output.stdout);
        tracing::warn!("netsh add rule output: {msg}");
    }

    Ok(())
}

fn delete_firewall_rule(name: &str) {
    let _ = std::process::Command::new("netsh")
        .args([
            "advfirewall", "firewall", "delete", "rule",
            &format!("name={name}"),
        ])
        .output();
}

fn resolve_ips(domain: &str) -> Vec<String> {
    match dns_lookup::lookup_host(domain) {
        Ok(addrs) => addrs.iter().map(|a| a.to_string()).collect(),
        Err(e) => {
            tracing::warn!("DNS lookup failed for {domain}: {e}");
            vec![]
        }
    }
}

fn strip_bare(domain: &str) -> String {
    domain
        .trim()
        .trim_start_matches("https://")
        .trim_start_matches("http://")
        .trim_start_matches("www.")
        .trim_end_matches('/')
        .to_lowercase()
}
