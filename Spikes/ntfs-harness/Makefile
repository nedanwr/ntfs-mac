# Spike 2 harness — links against the static libntfs-3g built by
# scripts/build-libntfs.sh.
#
#   make            build for the host arch
#   make run IMG=/path/to.ntfs [FILE=/some/file]
#   make clean

REPO_ROOT := $(shell cd ../.. && pwd)
LIBDIR    := $(REPO_ROOT)/Vendor/build/universal/lib
INCDIR    := $(REPO_ROOT)/Vendor/build/universal/include

CC      ?= clang
# The installed ntfs-3g headers gate their system <includes> on HAVE_* macros
# that the consumer is expected to supply (normally via pkg-config/config.h).
FEATURE_DEFS := -DHAVE_TIME_H=1 -DHAVE_SYS_TYPES_H=1 -DHAVE_SYS_STAT_H=1 \
                -DHAVE_STDINT_H=1 -DHAVE_INTTYPES_H=1 -DHAVE_ERRNO_H=1

CFLAGS  += -Wall -Wextra -O2 -I$(INCDIR) $(FEATURE_DEFS)
LDFLAGS += -L$(LIBDIR) -lntfs-3g -framework CoreFoundation

BIN := ntfs_harness

$(BIN): ntfs_harness.c $(LIBDIR)/libntfs-3g.a
	$(CC) $(CFLAGS) -o $@ ntfs_harness.c $(LDFLAGS)

$(LIBDIR)/libntfs-3g.a:
	@echo "libntfs-3g.a not found — run scripts/build-libntfs.sh first" >&2
	@exit 1

run: $(BIN)
	./$(BIN) "$(IMG)" $(FILE)

clean:
	rm -f $(BIN)

.PHONY: run clean
