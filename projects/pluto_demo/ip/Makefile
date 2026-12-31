# Build every IP in the subdirectories. Each subdirectory has its own Makefile.
# Targets: all (default), clean

SUBDIRS := $(patsubst %/,%,$(dir $(wildcard */Makefile)))

.PHONY: all clean $(SUBDIRS)

all: $(SUBDIRS)

$(SUBDIRS):
	$(MAKE) -C $@

clean:
	@for d in $(SUBDIRS); do $(MAKE) -C $$d clean || exit 1; done
