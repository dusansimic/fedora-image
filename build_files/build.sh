#!/usr/bin/bash
set -euxo pipefail

IMAGE="ghcr.io/dusansimic/fedora-image"
KEY="/etc/pki/containers/dusansimic_fedora-image.pub"

### Files
cp -avf /ctx/system_files/. /

### Fedora packages
FEDORA_PACKAGES=(
    NetworkManager-sstp-gnome
    conda
    fira-code-fonts
    firefox
    fish
    git-lfs
    gnome-console
    mosh
    sushi
)
dnf5 -y install "${FEDORA_PACKAGES[@]}"

# KVM and libvirt: the packages of the Fedora group "virtualization"
dnf5 -y install \
    libvirt-daemon-config-network libvirt-daemon-kvm qemu-kvm \
    virt-install virt-manager virt-viewer

dnf5 -y swap nano-default-editor vim-default-editor
dnf5 -y remove gnome-tour

### Packages from external repos
# Each repo file has enabled=0. A repo is active only for its own command,
# so it cannot replace a Fedora package.
dnf5 -y install --enablerepo=docker-ce-stable \
    containerd.io docker-ce docker-ce-cli \
    docker-buildx-plugin docker-compose-plugin
dnf5 -y install --enablerepo=terra keyd mise
dnf5 -y install --enablerepo="copr:copr.fedorainfracloud.org:aquacash5:nerd-fonts" \
    adwaita-mono-nerd-fonts cascadia-code-nerd-fonts fira-code-nerd-fonts

### VirtualBox and Vagrant
# The kernel modules come from the "builder" stage. If their version is not
# equal to the VirtualBox version, dnf5 stops the build. Without --exclude,
# dnf5 tries to install a package that compiles the modules again.
dnf5 -y install --enablerepo=rpmfusion-free,rpmfusion-free-updates \
    --exclude=akmod-VirtualBox \
    VirtualBox /compiled/kmod-VirtualBox-*.rpm
dnf5 -y install --enablerepo=hashicorp vagrant
# Add vagrant-libvirt as a system plugin, for all users
cp -a /compiled/vagrant/. /opt/vagrant/embedded/

### Services
systemctl enable docker.service keyd.service

### Accept this image only with a valid signature
jq --arg image "$IMAGE" --arg key "$KEY" \
    '.transports.docker[$image] = [{
        type: "sigstoreSigned",
        keyPath: $key,
        signedIdentity: {type: "matchRepository"}
    }]' /etc/containers/policy.json >/tmp/policy.json
install -m 0644 /tmp/policy.json /etc/containers/policy.json

### Cleanup
dnf5 clean all
rm -rf /var/lib/{dnf,rpm-state}

### Checks
# No external repo that we add can stay enabled.
if grep -l '^enabled=1' /etc/yum.repos.d/{docker-ce,terra,_copr_aquacash5_nerd-fonts,rpmfusion-free,hashicorp}.repo; then
    echo "ERROR: an external repo is enabled" >&2
    exit 1
fi
systemctl is-enabled docker.service keyd.service vboxdrv.service virtqemud.socket virtnetworkd.socket
# The VirtualBox modules must be for the kernel in this image.
KERNEL="$(rpm -q kernel-core --qf '%{version}-%{release}.%{arch}')"
modinfo -k "$KERNEL" vboxdrv vboxnetflt vboxnetadp >/dev/null
VAGRANT_HOME=/tmp/vagrant vagrant plugin list | grep '^vagrant-libvirt .*system'
jq -e --arg image "$IMAGE" '.transports.docker[$image][0].type == "sigstoreSigned"' \
    /etc/containers/policy.json
