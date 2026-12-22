# fedora-image

This is my personal Fedora Silverblue image. It is a bootc image.

- Base: `ghcr.io/ublue-os/silverblue-main:45` (Universal Blue, GNOME, Fedora 45).
- Image: `ghcr.io/dusansimic/fedora-image`.
- The build signs each image with cosign. The key is `cosign.pub`.

The published tag is currently `testing`. The tag `latest` still has the old Fedora 42 image. It moves to the new image in a later step.

## Added packages

Packages from Fedora:

- `fish`, `git-lfs`, `mosh`, `conda`
- `gnome-console`, `sushi`, `fira-code-fonts`, `NetworkManager-sstp-gnome`
- `vim-default-editor` (replaces `nano-default-editor`)
- `qemu-kvm`, `libvirt-daemon-kvm`, `libvirt-daemon-config-network`, `virt-install`, `virt-manager`, `virt-viewer`

Packages from other repositories:

- Ardia: `ardia`
- Docker: `docker-ce`, `docker-ce-cli`, `containerd.io`, `docker-buildx-plugin`, `docker-compose-plugin`
- Terra: `keyd`, `mise`
- COPR (aquacash5): `adwaita-mono-nerd-fonts`, `cascadia-code-nerd-fonts`, `fira-code-nerd-fonts`
- RPM Fusion: `VirtualBox`. The build compiles the kernel modules for the kernel of the image.
- HashiCorp: `vagrant`, with the `vagrant-libvirt` plugin for all users.

Command-line tools (`uv`, `gh`, `eza`, and others) come from mise. See "Command-line tools" below.

## Flatpak apps

The image installs these apps from Flathub:

- Zen browser: `app.zen_browser.zen`
- Junction: `re.sonny.Junction`. It is the default app for web links. It lets you choose a browser (Ardia or Zen) for each link. The file `/etc/xdg/mimeapps.list` sets this.

A Flatpak app cannot be installed when the image is built. So the image has one file for each app in `/usr/share/flatpak/preinstall.d`. The service `flatpak-preinstall.service` runs `flatpak preinstall` at each boot. It needs a network. At the first boot the apps can take some minutes to appear.

`flatpak preinstall` keeps the apps equal to the files. If a later image does not have a `.preinstall` file, the app is uninstalled at the next boot. If you uninstall an app yourself, it is not installed again.

## Install on a machine

Shut down all VirtualBox machines first. Do not save their state.

Run these commands:

```sh
# 1. Keep the current system as a boot entry
sudo ostree admin pin 0

# 2. Look for packages that you added on the machine
rpm-ostree status # if it shows LayeredPackages: sudo rpm-ostree reset

# 3. Switch and restart
sudo bootc switch ghcr.io/dusansimic/fedora-image:testing
sudo systemctl reboot
```

After the restart, run these commands:

```sh
# 4. Make sure that the new version is active. It must show Fedora 45.
grep ^VERSION= /etc/os-release

# 5. Get access to Docker and the virtual machine tools, then log out and log in
sudo usermod -aG docker,libvirt,vboxusers $USER

# 6. Find out if the ostree bug can occur on this machine
findmnt --fstab /boot
```

If command 6 shows nothing, updates can be lost at the restart. This is a bug in ostree 2026.4. Run this command one time:

```sh
sudo systemctl mask --now boot.automount
```

If command 6 shows a line, do nothing.

Then do these steps:

```sh
# 7. Wait until the list shows Zen and Junction (first boot, network needed)
flatpak list --app
```

8. If your own `~/.config/mimeapps.list` has an old browser, set Junction as the default: GNOME Settings › Apps › Default Apps › Web › Junction.
9. To import your Firefox profile into Zen, run these commands. Open Zen, import from Firefox, and close Zen. Then run the reset command:

```sh
flatpak override --user --filesystem=~/.mozilla:ro app.zen_browser.zen
# open Zen, import from Firefox, close Zen
flatpak override --user --reset app.zen_browser.zen
```

10. In Ardia, turn off the update check: Settings › General › Updates. The image build gives the updates.

## Update, roll back, status

```sh
sudo bootc upgrade    # update
sudo bootc rollback   # go back to the old system, then restart
sudo bootc status     # see the state
```

You can also select the old entry in the boot menu.

## Command-line tools

Install the tools of your user with mise:

```sh
mise use -g uv gh eza yq opentofu aws-cli ansible java@21 \
    pypi:s3cmd github:gittower/git-flow-next
```

If fish does not find the tools, add `mise activate fish | source` to `~/.config/fish/config.fish`.

## Add a package

1. Edit `build_files/build.sh`.
2. Run `mise run check`.
3. Run `mise run build`.
4. Open a pull request.

Do not use `rpm-ostree install` on the machine.

An external repository file in `system_files/etc/yum.repos.d` must have `enabled=0`. The script enables the repository only for its own `dnf5` command. The `ardia` package has its own `ardia.repo` with `enabled=1`. Our file stays, and the script deletes the `ardia.repo.rpmnew` file of the package.

## Move to a new Fedora release

1. Change the number in the `FROM` line of the `Containerfile`.
2. Check that RPM Fusion and HashiCorp have packages for the new release.
3. Publish with the tag `testing` first. Use the tag `latest` only after a test on a real machine.

## Virtual machines

Use `virt-manager` for KVM guests.

Use Vagrant for scripted machines. Name the provider:

```sh
vagrant up --provider=libvirt
vagrant up --provider=virtualbox
```

For a shared folder with libvirt, use virtiofs. The default is NFS, and it asks for your sudo password. Shared folders with VirtualBox work without a change. Example `Vagrantfile`:

```ruby
Vagrant.configure("2") do |config|
  config.vm.box = "generic/alpine319"
  config.vm.provider :libvirt do |l|
    l.memorybacking :access, mode: "shared"
  end
  config.vm.synced_folder ".", "/vagrant", disabled: false, type: "virtiofs"
end
```

If Vagrant shows an error about old plugins, run `vagrant plugin repair`.

Limits:

- The image has no signature key for the VirtualBox kernel modules. With Secure Boot on, the modules do not load. KVM, libvirt and Vagrant still work. Check with `mokutil --sb-state`.
- The image does not include the VirtualBox Extension Pack.

## Build and test locally

```sh
mise run check     # shellcheck, shfmt and Justfile syntax
mise run build     # build the image with Podman and rechunk it
mise run vm-disk   # install the image on a virtual disk (bcvk)
mise run vm        # start the virtual disk
```

Commit the changes before `mise run build`. The Justfile reads git information.
