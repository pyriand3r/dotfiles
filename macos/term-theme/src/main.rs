//! Switches the macOS Terminal.app profile when the system appearance changes.
//!
//! Dependency-free: polls `defaults read -g AppleInterfaceStyle` and drives
//! Terminal.app through `osascript` (running) or `defaults write` (not running,
//! so that Terminal is never launched just to change its profile).

use std::process::{Command, ExitCode};
use std::thread::sleep;
use std::time::Duration;

const USAGE: &str = "\
usage: term-theme --light <PROFILE> --dark <PROFILE> [--interval SECS] [--once] [--dry-run]

  --light PROFILE   Terminal profile for light mode
  --dark PROFILE    Terminal profile for dark mode
  --interval SECS   poll interval in seconds (default 2)
  --once            apply the profile for the current mode and exit
  --dry-run         print what would be done, change nothing";

/// Retry delay after a failed switch (e.g. Automation permission pending).
const RETRY_DELAY: Duration = Duration::from_secs(30);

/// Receives the profile name as `argv`, so it never needs shell/AppleScript quoting.
const APPLY_SCRIPT: &[&str] = &[
    "on run argv",
    "set n to item 1 of argv",
    "tell application \"Terminal\"",
    "set s to settings set n",
    "set default settings to s",
    "set startup settings to s",
    "repeat with w in windows",
    "repeat with t in tabs of w",
    "set current settings of t to s",
    "end repeat",
    "end repeat",
    "end tell",
    "end run",
];

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum Mode {
    Light,
    Dark,
}

#[derive(Debug, PartialEq)]
struct Config {
    light: String,
    dark: String,
    interval: Duration,
    once: bool,
    dry_run: bool,
}

impl Config {
    fn profile(&self, mode: Mode) -> &str {
        match mode {
            Mode::Light => &self.light,
            Mode::Dark => &self.dark,
        }
    }
}

fn parse_args(args: impl IntoIterator<Item = String>) -> Result<Config, String> {
    let mut light = None;
    let mut dark = None;
    let mut interval = Duration::from_secs(2);
    let mut once = false;
    let mut dry_run = false;

    let mut args = args.into_iter();
    while let Some(arg) = args.next() {
        match arg.as_str() {
            "--light" => light = Some(args.next().ok_or("--light needs a value")?),
            "--dark" => dark = Some(args.next().ok_or("--dark needs a value")?),
            "--interval" => {
                let v = args.next().ok_or("--interval needs a value")?;
                let secs: u64 = v.parse().map_err(|_| format!("invalid --interval: {v}"))?;
                if secs == 0 {
                    return Err("--interval must be at least 1".into());
                }
                interval = Duration::from_secs(secs);
            }
            "--once" => once = true,
            "--dry-run" => dry_run = true,
            other => return Err(format!("unknown argument: {other}")),
        }
    }

    Ok(Config {
        light: light.ok_or("--light is required")?,
        dark: dark.ok_or("--dark is required")?,
        interval,
        once,
        dry_run,
    })
}

fn run(cmd: &mut Command) -> Result<std::process::Output, String> {
    let name = cmd.get_program().to_string_lossy().into_owned();
    cmd.output().map_err(|e| format!("cannot run {name}: {e}"))
}

/// Interprets the result of `defaults read -g AppleInterfaceStyle`.
fn mode_from_defaults(success: bool, stdout: &str, stderr: &str) -> Result<Mode, String> {
    if success {
        return Ok(if stdout.trim() == "Dark" { Mode::Dark } else { Mode::Light });
    }
    // The key only exists in dark mode; its absence means light. The wording of
    // the error depends on the macOS version.
    if stderr.contains("Could not find key") || stderr.contains("does not exist") {
        Ok(Mode::Light)
    } else {
        Err(format!("defaults read failed: {}", stderr.trim()))
    }
}

fn current_mode() -> Result<Mode, String> {
    let out = run(Command::new("/usr/bin/defaults").args(["read", "-g", "AppleInterfaceStyle"]))?;
    mode_from_defaults(
        out.status.success(),
        &String::from_utf8_lossy(&out.stdout),
        &String::from_utf8_lossy(&out.stderr),
    )
}

fn terminal_running() -> Result<bool, String> {
    Ok(run(Command::new("/usr/bin/pgrep").args(["-x", "Terminal"]))?.status.success())
}

/// True if `listing` (output of `defaults read com.apple.Terminal "Window Settings"`)
/// has a top-level profile called `name`.
fn profile_exists(listing: &str, name: &str) -> bool {
    listing.lines().any(|line| {
        // Top-level keys are indented by exactly four spaces.
        line.starts_with("    ")
            && !line.starts_with("     ")
            && line.trim().split(" =").next().map(|k| k.trim_matches('"')) == Some(name)
    })
}

fn check_profile(name: &str) -> Result<(), String> {
    let out = run(Command::new("/usr/bin/defaults").args(["read", "com.apple.Terminal", "Window Settings"]))?;
    if !out.status.success() {
        return Err(format!(
            "cannot read Terminal profiles: {}",
            String::from_utf8_lossy(&out.stderr).trim()
        ));
    }
    if profile_exists(&String::from_utf8_lossy(&out.stdout), name) {
        Ok(())
    } else {
        Err(format!("Terminal profile not found: {name:?}"))
    }
}

fn apply(profile: &str, dry_run: bool) -> Result<(), String> {
    if terminal_running()? {
        if dry_run {
            println!("dry-run: osascript <set default/startup/open tabs to {profile:?}>");
            return Ok(());
        }
        let mut cmd = Command::new("/usr/bin/osascript");
        for line in APPLY_SCRIPT {
            cmd.arg("-e").arg(line);
        }
        let out = run(cmd.arg(profile))?;
        if !out.status.success() {
            return Err(format!("osascript failed: {}", String::from_utf8_lossy(&out.stderr).trim()));
        }
    } else {
        for key in ["Default Window Settings", "Startup Window Settings"] {
            if dry_run {
                println!("dry-run: defaults write com.apple.Terminal {key:?} -string {profile:?}");
                continue;
            }
            let out = run(Command::new("/usr/bin/defaults")
                .args(["write", "com.apple.Terminal", key, "-string", profile]))?;
            if !out.status.success() {
                return Err(format!("defaults write failed: {}", String::from_utf8_lossy(&out.stderr).trim()));
            }
        }
    }
    Ok(())
}

fn real_main() -> Result<(), String> {
    let cfg = parse_args(std::env::args().skip(1)).map_err(|e| format!("{e}\n{USAGE}"))?;
    check_profile(&cfg.light)?;
    check_profile(&cfg.dark)?;

    let mut last = None;
    loop {
        let mut delay = cfg.interval;
        match current_mode() {
            Ok(mode) if Some(mode) != last => {
                let profile = cfg.profile(mode);
                match apply(profile, cfg.dry_run) {
                    Ok(()) => {
                        println!("{mode:?}: profile {profile:?}");
                        last = Some(mode);
                    }
                    Err(e) => {
                        eprintln!("error: {e}");
                        delay = RETRY_DELAY;
                        if cfg.once {
                            return Err(e);
                        }
                    }
                }
            }
            Ok(_) => {}
            Err(e) => {
                if cfg.once {
                    return Err(e);
                }
                eprintln!("error: {e}");
            }
        }
        if cfg.once {
            return Ok(());
        }
        sleep(delay);
    }
}

fn main() -> ExitCode {
    match real_main() {
        Ok(()) => ExitCode::SUCCESS,
        Err(e) => {
            eprintln!("term-theme: {e}");
            ExitCode::FAILURE
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn args(s: &str) -> Vec<String> {
        s.split_whitespace().map(String::from).collect()
    }

    #[test]
    fn parses_required_and_defaults() {
        let c = parse_args(args("--light a --dark b")).unwrap();
        assert_eq!((c.light.as_str(), c.dark.as_str()), ("a", "b"));
        assert_eq!(c.interval, Duration::from_secs(2));
        assert!(!c.once && !c.dry_run);
    }

    #[test]
    fn rejects_bad_input() {
        assert!(parse_args(args("--light a")).is_err());
        assert!(parse_args(args("--light a --dark")).is_err());
        assert!(parse_args(args("--light a --dark b --interval 0")).is_err());
        assert!(parse_args(args("--light a --dark b --interval x")).is_err());
        assert!(parse_args(args("--light a --dark b --nope")).is_err());
    }

    #[test]
    fn missing_key_means_light_on_any_macos_wording() {
        let new = "Error: Could not find key 'AppleInterfaceStyle' in domain 'kCFPreferencesAnyApplication'.\n";
        let old = "The domain/default pair of (kCFPreferencesAnyApplication, AppleInterfaceStyle) does not exist\n";
        assert_eq!(mode_from_defaults(false, "", new), Ok(Mode::Light));
        assert_eq!(mode_from_defaults(false, "", old), Ok(Mode::Light));
        assert_eq!(mode_from_defaults(true, "Dark\n", ""), Ok(Mode::Dark));
        assert!(mode_from_defaults(false, "", "permission denied").is_err());
    }

    #[test]
    fn finds_only_top_level_profiles() {
        let listing = "{\n    Basic =     {\n        name = Basic;\n        Font = \"x\";\n    };\n    \"catppuccin-latte\" =     {\n        name = \"catppuccin-latte\";\n    };\n}";
        assert!(profile_exists(listing, "Basic"));
        assert!(profile_exists(listing, "catppuccin-latte"));
        assert!(!profile_exists(listing, "catppuccin"));
        assert!(!profile_exists(listing, "name"));
        assert!(!profile_exists(listing, "Font"));
    }
}
