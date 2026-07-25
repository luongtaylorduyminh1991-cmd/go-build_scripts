#
repo init -u https://github.com/crdroid-13-fork/android.git -b 13.0 --depth=1 --git-lfs

git clone -b mith/cr/t https://github.com/console-ramoops/local_manifests.git .repo/local_manifests

/opt/crave/resync.sh || repo sync -c

git clone -b 16.0 https://github.com/console-ramoops/build-sign-script && cd build-sign-script && bash *.sh && cd .. || echo "Signing failed"

. b*/*sh

sudo ln -s /usr/lib/x86_64-linux-gnu/libncurses.so.6 /usr/lib/x86_64-linux-gnu/libncurses.so.5

sudo ln -s /usr/lib/x86_64-linux-gnu/libtinfo.so.6   /usr/lib/x86_64-linux-gnu/libtinfo.so.5

export BUILD_USERNAME=alpha

export BUILD_HOSTNAME=crave

export KBUILD_BUILD_USER=alpha

export KBUILD_BUILD_HOST=crave

export TZ=Asia/Kolkata

export BUILD_BROKEN_MISSING_REQUIRED_MODULES=true

lunch lineage_Mi8937_4_19-user

m bacon
