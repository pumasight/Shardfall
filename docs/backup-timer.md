# Optional nightly backup (systemd user timer)

Not installed by the project. Tim: choose a private remote or a NAS for the
copies before relying on this (nothing is pushed by the script).

Save as `~/.config/systemd/user/shardfall-backup.service`:

    [Unit]
    Description=Shardfall backup

    [Service]
    Type=oneshot
    ExecStart=%h/Projects/shardfall/scripts/backup.sh

Save as `~/.config/systemd/user/shardfall-backup.timer`:

    [Unit]
    Description=Nightly Shardfall backup

    [Timer]
    OnCalendar=daily
    Persistent=true

    [Install]
    WantedBy=timers.target

Enable with `systemctl --user enable --now shardfall-backup.timer`.
Adjust `%h/Projects/shardfall` if the repo lives elsewhere.
