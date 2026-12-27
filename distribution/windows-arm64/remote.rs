// Standalone, dependency-free launcher and private hc command for Herdr Remote.
// The shortcut supplies the destination. Only the child app inherits it.
use std::{
    env, io,
    path::PathBuf,
    process::{Command, Stdio},
};

fn destination(value: &str) -> Result<&str, String> {
    if value.is_empty()
        || value.starts_with('-')
        || !value
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b"@.-_:".contains(&b))
    {
        return Err(
            "Expected one SSH host alias or user@host. Set ports and keys in SSH config.".into(),
        );
    }
    Ok(value)
}

fn remote_command(args: &[String]) -> String {
    // OpenSSH passes a single command string to the remote login shell.
    let mut command = String::from("exec hc");
    for arg in args {
        command.push_str(" '");
        command.push_str(&arg.replace('\'', "'\\''"));
        command.push('\'');
    }
    command
}

fn ssh(host: &str, args: &[String]) -> Result<Command, String> {
    #[cfg(windows)]
    let exe = PathBuf::from(env::var_os("SystemRoot").ok_or("Missing SystemRoot")?)
        .join(r"System32\OpenSSH\ssh.exe");
    #[cfg(not(windows))]
    let exe = "ssh";
    let mut cmd = Command::new(exe);
    cmd.args([
        "-T",
        "-oBatchMode=yes",
        "-oStrictHostKeyChecking=yes",
        "-oConnectTimeout=12",
        "-oServerAliveInterval=15",
        "-oServerAliveCountMax=3",
    ])
    .arg(destination(host)?)
    .arg(remote_command(args));
    Ok(cmd)
}

fn launch(host: &str) -> Result<(), String> {
    let dir = env::current_exe()
        .map_err(|e| e.to_string())?
        .parent()
        .ok_or("Missing installation directory")?
        .to_owned();
    let home = PathBuf::from(env::var_os("LOCALAPPDATA").ok_or("Missing LOCALAPPDATA")?)
        .join("Herdr Remote");
    println!("Connecting to {} ...", destination(host)?);
    let probe = ssh(host, &["--version".into()])?
        .stdin(Stdio::null())
        .stderr(Stdio::inherit())
        .output()
        .map_err(|e| format!("Cannot start Windows OpenSSH Client: {e}"))?;
    let version = String::from_utf8_lossy(&probe.stdout);
    let version = version.trim();
    if !probe.status.success() || !version.starts_with("hc ") || version.lines().count() != 1 {
        return Err(format!(
            "Check 'ssh {host} hc --version' in PowerShell. Verify the host key, configure key-based login and make hc available to non-interactive SSH sessions."
        ));
    }
    Command::new(dir.join("herdr-app.exe"))
        .env("HERDR_APP_HOME", home)
        .env("HERDR_CORE_DIRS", &dir)
        .env("HERDR_REMOTE_HOST", host)
        .env("HERDR_REMOTE_VERSION", version)
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn()
        .map_err(|e| format!("Cannot start Herdr: {e}"))?;
    Ok(())
}

fn main() {
    let args: Vec<_> = env::args().skip(1).collect();
    if let [flag, host] = args.as_slice()
        && flag == "--herdr-launch"
    {
        if let Err(e) = launch(host) {
            eprintln!("{e}\nPress Enter to close.");
            let _ = io::stdin().read_line(&mut String::new());
            std::process::exit(1);
        }
        return;
    }
    // Avoid a second SSH connection for the app's initial discovery probe.
    if args == ["--version"]
        && let Ok(version) = env::var("HERDR_REMOTE_VERSION")
    {
        println!("{version}");
        return;
    }
    let status = env::var("HERDR_REMOTE_HOST")
        .map_err(|_| "Start Herdr Remote from the Start menu.".to_string())
        .and_then(|host| ssh(&host, &args))
        // Inherit handles directly. Framed terminal data must stay binary.
        .and_then(|mut cmd| cmd.status().map_err(|e| e.to_string()));
    match status {
        Ok(s) => std::process::exit(s.code().unwrap_or(1)),
        Err(e) => {
            eprintln!("{e}");
            std::process::exit(1);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn accepts_only_a_destination() {
        for value in [
            "",
            "-V",
            "-oProxyCommand=foo",
            "host extra",
            "foo;bar",
            "a\nb",
            "a%h",
        ] {
            assert!(destination(value).is_err());
        }
        for value in ["my-host", "me@host.example", "user@2001:db8::1"] {
            assert_eq!(destination(value).unwrap(), value);
        }
    }
    #[test]
    fn preserves_shell_arguments() {
        assert_eq!(remote_command(&["connect".into()]), "exec hc 'connect'");
        assert_eq!(
            remote_command(&["I'm here".into(), "".into(), "$(id)".into()]),
            r"exec hc 'I'\''m here' '' '$(id)'"
        );
    }
}
