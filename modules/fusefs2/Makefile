# fusefs(4) with two changes for unionfs-fuse (see fusefs2.diff):
#  - accept a hard link whose inode differs from the source's. unionfs
#    copies a read-only file to the writable branch before linking it.
#  - wait ten times longer for the daemon, for slow USB drives.
#
# The prepare script copies the sources from sys/fs/fuse and applies the
# patch before the build.
KMOD=	fusefs2
SRCS=	vnode_if.h \
	fuse_node.c fuse_io.c fuse_device.c fuse_ipc.c fuse_file.c \
	fuse_vfsops.c fuse_vnops.c fuse_internal.c fuse_main.c

.include <bsd.kmod.mk>
