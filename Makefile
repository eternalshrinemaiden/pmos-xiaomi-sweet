REPO_DIR := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
KERNEL_SRC ?= $(REPO_DIR)/artifacts/sources/linux-v7.1_rc3
KDIR ?= /home/user/kbuild

.PHONY: help check-patches apply-patches build-modules install-modules install-configs test

help:
	@echo "Targets:"
	@echo "  check-patches   - verify patches apply to clean KERNEL_SRC (v7.1-rc3)"
	@echo "  apply-patches   - apply patches/linux/* to KERNEL_SRC"
	@echo "  build-modules   - build audio modules and DTB on the phone in KDIR"
	@echo "  install-modules - install built modules and DTB on the phone (sudo)"
	@echo "  install-configs - install UCM config and ACF firmware (sudo)"
	@echo "  test            - run the standard 4-tone check on the phone"

check-patches:
	@test -d "$(KERNEL_SRC)/sound/soc/codecs" || { echo "KERNEL_SRC not found: $(KERNEL_SRC)" >&2; exit 1; }
	@for p in $(REPO_DIR)/patches/linux/*.patch; do \
		echo "Checking $$(basename $$p)"; \
		git -C "$(KERNEL_SRC)" apply --check "$$p" || exit 1; \
	done
	@echo "All patches apply cleanly."

apply-patches:
	@test -d "$(KERNEL_SRC)/sound/soc/codecs" || { echo "KERNEL_SRC not found: $(KERNEL_SRC)" >&2; exit 1; }
	@for p in $(REPO_DIR)/patches/linux/*.patch; do \
		echo "Applying $$(basename $$p)"; \
		git -C "$(KERNEL_SRC)" apply "$$p" || exit 1; \
	done
	@echo "Patches applied."

build-modules:
	KDIR="$(KDIR)" "$(REPO_DIR)/scripts/build-modules.sh"

install-modules:
	KDIR="$(KDIR)" sudo "$(REPO_DIR)/scripts/install-modules.sh"

install-configs:
	sudo "$(REPO_DIR)/scripts/install-configs.sh"

test:
	"$(REPO_DIR)/scripts/test-four-tone.sh"
