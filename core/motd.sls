# Login messages show the standard header, system information, available updates and whether a restart is required (sshd adds the last login).
# News from Canonical and notices about new Ubuntu releases are disabled.

landscape-common:
  pkg.latest:
    - refresh: true
    - cache_valid_time: 600

update-notifier-common:
  pkg.latest:
    - refresh: true
    - cache_valid_time: 600

# Adds the uptime, usage of /srv and the number of Docker containers below the system information from landscape-common.
/etc/update-motd.d/51-sysinfo:
  file.managed:
    - source: salt://core/motd-sysinfo
    - user: root
    - group: root
    - mode: 755
    - require:
      - pkg: landscape-common

/etc/default/motd-news:
  file.managed:
    - source: salt://core/motd-news
    - user: root
    - group: root
    - mode: 644

# With Prompt=never, do-release-upgrade refuses to run, so the prompt has to be set back to lts in this file for a release upgrade.
/etc/update-manager/release-upgrades:
  file.managed:
    - source: salt://core/release-upgrades
    - user: root
    - group: root
    - mode: 644
    - makedirs: true

# The login messages show a cached notice about a new release for up to a day. Without the cache, the next login of root creates it again,
# and with Prompt=never it stays empty.
release-upgrade-notice-cache:
  file.absent:
    - name: /var/lib/ubuntu-release-upgrader/release-upgrade-available
    - onchanges:
      - file: /etc/update-manager/release-upgrades
