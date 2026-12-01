{% set prettylog_version = '0.11.4' %}
{% set prettylog_hash = '5b9d6ddf967f449c1ab8bd0bce9a8406986490614c81363da44db1ecafdfe186' %}

# Keeping logging information for at least 6 months. This assumes Ubuntu 24.04.

# Ubuntu rotates wtmp and btmp with "rotate 1", which keeps only between one and two months, so 12 monthly rotations are kept instead.
# Rotated copies are read with "last -f /var/log/wtmp.1" and "lastb -f /var/log/btmp.1". minsize prevents a small wtmp from being
# rotated at all, which only ever extends how far back the current file reaches, so it is kept as Ubuntu has it.
/etc/logrotate.d/wtmp:
  file.managed:
    - contents: |
        # ------------------------------------------------------------------------
        # THIS FILE HAS BEEN AUTOMATICALLY GENERATED VIA SALT-BASED CONFIGURATION.
        # ANY MANUAL CHANGES WILL BE OVERWRITTEN!
        # ------------------------------------------------------------------------
        /var/log/wtmp {
            missingok
            monthly
            create 0664 root utmp
            minsize 1M
            rotate 12
        }
    - user: root
    - group: root
    - mode: 644

/etc/logrotate.d/btmp:
  file.managed:
    - contents: |
        # ------------------------------------------------------------------------
        # THIS FILE HAS BEEN AUTOMATICALLY GENERATED VIA SALT-BASED CONFIGURATION.
        # ANY MANUAL CHANGES WILL BE OVERWRITTEN!
        # ------------------------------------------------------------------------
        /var/log/btmp {
            missingok
            monthly
            create 0660 root utmp
            rotate 12
        }
    - user: root
    - group: root
    - mode: 644

# sshd logs the details of every login attempt (source address, user, authentication method) into /var/log/auth.log through rsyslog, where Ubuntu keeps 4 weekly
# rotations. 30 of them are about 7 months. This one stanza covers syslog, mail.log, kern.log, auth.log, user.log and cron.log together.
auth-log-retention:
  file.replace:
    - name: /etc/logrotate.d/rsyslog
    - pattern: '^([ \t]+)rotate[ \t]+[0-9]+$'
    - repl: '\g<1>rotate 30'
    - backup: false

# systemd-journald keeps its own copy of login records (systemd-logind sessions and sshd messages) and discards them by size, not by age, so the journal is made
# persistent across reboots and gets the same space as the built-in cap. SystemKeepFree (15% of the filesystem by default) still keeps it from filling the disk.
# MaxRetentionSec is deliberately not set: it is an upper bound on age and would only delete entries earlier.
/etc/systemd/journald.conf.d/retention.conf:
  file.managed:
    - contents: |
        # ------------------------------------------------------------------------
        # THIS FILE HAS BEEN AUTOMATICALLY GENERATED VIA SALT-BASED CONFIGURATION.
        # ANY MANUAL CHANGES WILL BE OVERWRITTEN!
        # ------------------------------------------------------------------------
        [Journal]
        Storage=persistent
        SystemMaxUse=4G
    - user: root
    - group: root
    - mode: 644
    - makedirs: true
    - dir_mode: 755

systemd-journald-service:
  service.running:
    - name: systemd-journald
    - watch:
      - file: /etc/systemd/journald.conf.d/retention.conf

# auditd records every program started inside a login session: commands run over ssh, interactively or as "ssh host command", every program those start in
# turn, and cron jobs, because sshd and cron both set the login UID through pam_loginuid. Processes of system services and of Docker containers have no login
# UID and are not recorded, while the "docker exec" command itself is. Records are read with "ausearch -k exec -i", for a rotated file with an additional
# "-if /var/log/audit/audit.log.N", and summarized with "aureport -x". The arguments of every command are recorded in full, so a secret passed on a command line
# ends up in these logs too, which only root and the adm group can read. Kernel audit messages which went to kern.log before, like AppArmor denials, go to
# /var/log/audit/audit.log once auditd runs.
auditd:
  pkg.latest:
    - refresh: true
    - cache_valid_time: 600

/etc/audit/rules.d/50-exec.rules:
  file.managed:
    - contents: |
        # ------------------------------------------------------------------------
        # THIS FILE HAS BEEN AUTOMATICALLY GENERATED VIA SALT-BASED CONFIGURATION.
        # ANY MANUAL CHANGES WILL BE OVERWRITTEN!
        # ------------------------------------------------------------------------
        -a always,exit -F arch=b64 -S execve,execveat -F auid!=unset -k exec
        -a always,exit -F arch=b32 -S execve,execveat -F auid!=unset -k exec
    - user: root
    - group: root
    - mode: 640
    - require:
      - pkg: auditd

# The logs are rotated once a week by the cron job below and not by size, so that how far back they reach does not depend on how busy the machine is. 28 files,
# the current one and 27 rotated ones of a week each (189 days), reach back at least 6 months. With max_log_file_action set to IGNORE auditd never rotates on
# its own, but a rotation requested with "auditctl --signal rotate" still keeps num_logs files and removes the oldest one. The rotated files are not compressed.
auditd-max-log-file-action:
  file.replace:
    - name: /etc/audit/auditd.conf
    - pattern: '^max_log_file_action[ \t]*=.*$'
    - repl: 'max_log_file_action = IGNORE'
    - backup: false
    - require:
      - pkg: auditd

auditd-num-logs:
  file.replace:
    - name: /etc/audit/auditd.conf
    - pattern: '^num_logs[ \t]*=.*$'
    - repl: 'num_logs = 28'
    - backup: false
    - require:
      - pkg: auditd

/etc/cron.d/auditd-rotate:
  file.managed:
    - contents: |
        # ------------------------------------------------------------------------
        # THIS FILE HAS BEEN AUTOMATICALLY GENERATED VIA SALT-BASED CONFIGURATION.
        # ANY MANUAL CHANGES WILL BE OVERWRITTEN!
        # ------------------------------------------------------------------------

        0 0 * * 1	root	/usr/sbin/auditctl --signal rotate
    - user: root
    - group: root
    - mode: 644
    - require:
      - pkg: auditd

# Every start of auditd loads the rules from /etc/audit/rules.d through "augenrules --load" (ExecStartPost of auditd.service), so a restart applies changed rules
# and a changed configuration together.
auditd-service:
  service.running:
    - name: auditd
    - enable: true
    - watch:
      - pkg: auditd
      - file: /etc/audit/rules.d/50-exec.rules
      - file: auditd-max-log-file-action
      - file: auditd-num-logs

/usr/local/bin/prettylog:
  file.managed:
    - source: https://gitlab.com/tozd/go/zerolog/-/releases/v{{ prettylog_version }}/downloads/linux-amd64/prettylog
    - source_hash: sha256={{ prettylog_hash }}
    - user: root
    - group: root
    - mode: 755
