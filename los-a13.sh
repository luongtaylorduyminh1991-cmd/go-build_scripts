# start

git clone -b lineage-20 https://github.com/console-ramoops/local_manifests.git .repo/local_manifests

/opt/crave/resync.sh || repo sync -c

. b*/*sh

sudo ln -s /usr/lib/x86_64-linux-gnu/libncurses.so.6 /usr/lib/x86_64-linux-gnu/libncurses.so.5

sudo ln -s /usr/lib/x86_64-linux-gnu/libtinfo.so.6   /usr/lib/x86_64-linux-gnu/libtinfo.so.5

export TZ=Asia/Kolkata

# Build Hacks
export ALLOW_MISSING_DEPENDENCIES=true
export BUILD_BROKEN_DUP_RULES=true
export BUILD_BROKEN_ELF_PREBUILT_PRODUCT_COPY_FILES=true
export BUILD_BROKEN_INCORRECT_PARTITION_IMAGES=true
export BUILD_BROKEN_MISSING_REQUIRED_MODULES=true
export RELAX_USES_LIBRARY_CHECK=true
export SELINUX_IGNORE_NEVERALLOWS=true

lunch lineage_Mi8937_4_19-userdebug

m bacon

# end 
