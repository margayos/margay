# Using MargayOS

## First things to know

- `SUPER + F1` lists every shortcut. `SUPER + I` opens Settings. *Settings > Shortcuts* changes them or adds your own.
- `SUPER + S`: screenshots, recording, reading text from the screen, colour picker. A recording contains the microphone only
  if you choose it.
- Don't like windows side by side? *Easy mode* has overlapping windows and a taskbar: *Settings > Desktop*, used from
  the next login.
- *Settings > Look*: ten accent colours, light or dark, wallpaper. Any other colour: `margay-look accent "#D09040"`.
- *Settings > Screens*: resolution, the size of everything, and where a second screen stands. If you see nothing after a
  change, wait 15 seconds: it goes back by itself.
- *Settings > Keyboard*: the layout, also for the login screen, a second one, and how fast a held key repeats.

## Updating, and going back

`margay-update` makes an undo point, updates everything and cleans up. A reminder comes every week; Settings changes
that.

Something broke? Pick an earlier snapshot in the start menu. To keep it, run `sudo margay-rollback` and restart. Your
files in `/home` are not touched.

Computers accept only packages with a trusted signature. Settings files you never changed follow the updates; files you
changed are left alone.

## Coding agents

```sh
margay-tools add claude        # install a coding tool for you only, without root
cd ~/my-project
margay-agent claude            # start it in the box
margay-agent --allow ~/lib t3  # one more folder it may change
margay-agent --open codex      # without the box
```

In the box, an agent can change the project folder you started it in, its own settings and login, and download caches. It
can read installed programs, system settings and your Git name and e-mail address. It can't see your SSH and GPG keys,
password stores, browser data, other projects or the logins of other agents. T3 Code is the exception: it starts the
other agents, so it sees their logins too.

Any other command works as well, and sees no agent's login: `margay-agent npm install`.

The internet stays on, because agents need it. So anything secret inside the project folder can still leave your
computer.

`margay-tools` also knows t3, pi, qwen, copilot, crush, cline, kilo, aider, vibe and hermes.

## Apps

`margay-app list` shows the installer's list, `margay-app add "KDE Connect"` adds one, with its services and firewall
opening. *Settings > Apps and coding* does the same. Apps that aren't fully open source say so.

## Privacy and security

- **Private DNS** goes to Quad9, encrypted. If a network blocks that, websites don't load there, and a message asks whether
  the network's own DNS may look up names, without encryption. A hotel's login page needs that. Your yes counts for this
  network only, and only while the private DNS is blocked. *Settings > Privacy and security* takes it back, and
  *Only encrypted lookups* switches the question off.
- **AdGuard** is another private DNS to choose in Settings. It blocks ads and trackers in every app. It keeps the names that
  were looked up in the last 24 hours, without noting who asked.
- **Next to a VPN,** private DNS stays on. To let only the VPN answer, remove the `Domains=~.` line in
  `/etc/systemd/resolved.conf.d/` and restart `systemd-resolved`. This hasn't been tested with a paid VPN account.
- **Docker's published ports go around the firewall.** That is how Docker works, not a MargayOS setting.
- **Encrypted disk on an SSD:** freed space is reported to the SSD, which keeps it fast. The price: someone who takes the
  disk out can see how full it is, not what is on it. *Settings > Privacy and security* switches it off.
- **Secure Boot:** each install makes its own key, and new kernels are signed automatically. `sudo margay-secureboot
  status` shows what is signed.
