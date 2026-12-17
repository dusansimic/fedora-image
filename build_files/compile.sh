#!/usr/bin/bash
# Runs in the "builder" stage. Only the files in /out go to the image.
set -euxo pipefail

VAGRANT_LIBVIRT_VERSION="0.12.2"
KERNEL="$(rpm -q kernel-core --qf '%{version}-%{release}.%{arch}')"

cp -av /ctx/system_files/etc/yum.repos.d/. /etc/yum.repos.d/
mkdir -p /out/vagrant

### VirtualBox kernel modules, for the exact kernel of the base image
dnf5 -y install --setopt=install_weak_deps=False akmods "kernel-devel-${KERNEL}"
# The install script of akmod-VirtualBox starts a build that cannot run as
# root. Skip it, and start the build with akmods.
dnf5 -y install --enablerepo=rpmfusion-free,rpmfusion-free-updates \
    --setopt=install_weak_deps=False --setopt=tsflags=noscripts akmod-VirtualBox
akmods --force --kernels "$KERNEL" --kmod VirtualBox
cp -v /var/cache/akmods/VirtualBox/kmod-VirtualBox-"$KERNEL"-*.rpm /out/

### vagrant-libvirt, compiled with the Ruby that is part of Vagrant
dnf5 -y install --enablerepo=hashicorp vagrant
dnf5 -y install --setopt=install_weak_deps=False gcc make libvirt-devel
export VAGRANT_HOME=/tmp/vagrant
vagrant plugin install vagrant-libvirt --plugin-version "$VAGRANT_LIBVIRT_VERSION"
rm -rf "$VAGRANT_HOME"/gems/*/cache
cp -a "$VAGRANT_HOME"/gems/*/. /out/vagrant/gems
cp "$VAGRANT_HOME/plugins.json" /out/vagrant/
