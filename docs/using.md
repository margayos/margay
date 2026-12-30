# Using MargayOS

## First things to know

- `SUPER + F1` lists every shortcut. `SUPER + I` opens Settings. *Settings > Shortcuts* changes them or adds your own.
- `SUPER + N`, or the bell in the bar: messages that came, volume, brightness and quick switches. The bell with a line through
  it means *Do not disturb*. *Settings > Notifications* can switch that on by itself at night, or silence one app.
- `SUPER + S`: screenshots, recording, reading text from the screen, colour picker. A recording contains the microphone only
  if you choose it.
- Don't like windows side by side? *Easy mode* has overlapping windows and a taskbar: *Settings > Desktop*, used from
  the next login.
- *Settings > Look*: ten accent colours or one of your own, light or dark (also by itself in the evening), text size, wallpaper,
  slideshow and the picture of the lock screen. The same in the terminal: `margay-look`.
- *Settings > Bar*: what the bar shows, in which order, and at which edge of the screen.
- The cat in the bar sleeps when all is well. It is curious when updates are waiting, and worried when the battery is low,
  the disk is full or your last backup is old. Hold the pointer over it to see why. A right click takes you there.
- Projector or television: plug it in and press `SUPER + P`. *Same picture on every screen* shows there what you see; *Separate screens*
  gives you a second desktop.
- *Settings > Screens*: resolution, the size of everything, and where a second screen stands. If you see nothing after a
  change, wait 15 seconds: it goes back by itself.
- *Settings > Power*: when the screen locks, goes dark, and the computer sleeps; what the lid and the power button do. Sleep
  is off at first. It waits while sound plays or something is at work in a terminal, such as a coding agent.
- *Settings > Time and language*: time zone, 12 or 24 hours, the date in the bar, and the language of the computer.
- *Settings > Apps and coding*: more apps, and which app opens what (*Default apps*).
- *Settings > Keyboard*: the layout, also for the login screen, a second one, and how fast a held key repeats.

## Updating, and going back

`margay-update` makes an undo point, updates everything and cleans up. A reminder comes every week. *Settings > Updates and
undo* changes that and shows whether something new is there: it looks when you open the page, unless reminders are off.

Something broke? Pick an earlier snapshot in the start menu. To keep it, run `sudo margay-rollback` and restart. Your
files in `/home` are not touched.

Programs come from Arch Linux. MargayOS's own fixes come from GitHub, which sees your internet address then, as every Arch
server does. *Settings > Updates and undo > MargayOS updates* switches them off, or gives you *Test versions*: they come
earlier and may contain mistakes. If our part can't be reached, or something there isn't signed by us, `margay-update` says so
and installs everything else.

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

**Undo:** each start keeps a copy of the project from before. `margay-agent changes` shows what is different since then,
`margay-agent changes FILE` line by line, and `margay-agent undo` brings everything back, deleted files too. The last five
copies stay for 30 days, out of the agents' reach. *Settings > Apps and coding* switches this off.

The internet stays on, because agents need it. So anything secret inside the project folder can still leave your
computer.

`margay-tools` also knows t3, pi, qwen, copilot, crush, cline, kilo, aider, vibe and hermes.

## Apps

`margay-app list` shows the installer's list, `margay-app add "KDE Connect"` adds one, with its services and firewall
opening. *Settings > Apps and coding* does the same. Apps that aren't fully open source say so.

## Old or slow computers

*Settings > Desktop > Old computer mode* is for 4 GB of memory or less. You get the lightest tiling desktop, no animations
and more packed memory, and browsers put tabs you don't look at to sleep sooner. On a computer with little
memory, the installer suggests it on the page *Privacy and speed*.

## Your setup as a file

*Settings > Updates and undo > Your setup as a file* saves your look, shortcuts, bar, privacy settings, the list of your
apps and the settings files you changed. Use it on another computer in the same place, or put it on a USB stick: the
installer finds it and starts with your choices.

There are no passwords, logins, Wi-Fi networks or documents in it, and lines that look like passwords are left out. It is
plain text, so you can read it before you pass it on. Only use files from people you trust: shortcuts can start programs.

In a terminal: `margay-setup save my-setup.margay`, `margay-setup show`, `margay-setup load`.

## Privacy and security

- **Files from strangers:** right-click, *Open safely*. The file opens in a box without internet, where it can't see your
  other files, your screen or the clipboard, and can't change itself. Programs aren't started, and archives only show
  their list. When you close the window, the box is gone.
- **The red sign in the bar** means that a program is using the microphone, a camera or the screen. Click it to see which one,
  and to switch the microphone or camera off. *Settings > Privacy and security* does the same, also for after a restart.
- **USB lock:** while the screen is locked, a USB device this computer has never seen has to wait. After you unlock, a message
  asks whether to let it in. Keyboards and sticks you have used before keep working.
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
