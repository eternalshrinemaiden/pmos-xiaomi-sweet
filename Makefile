REPO_DIR := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
KERNEL_SRC ?= $(REPO_DIR)/artifacts/sources/linux-v7.1_rc3
KDIR ?= /home/user/kbuild

.PHONY: help check-patches apply-patches build-modules install-modules install-configs check-packaging test

help:
	@echo "Targets:"
	@echo "  check-patches   - verify patches apply to clean KERNEL_SRC (v7.1-rc3)"
	@echo "  apply-patches   - apply patches/linux/* to KERNEL_SRC"
	@echo "  build-modules   - build audio modules and DTB on the phone in KDIR"
	@echo "  install-modules - install built modules and DTB on the phone (sudo)"
	@echo "  install-configs - install UCM config and ACF firmware (sudo)"
	@echo "  check-packaging - verify packaging/ copies match patches/linux and ucm/"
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

check-packaging:
	@set -e; \
	for f in 0001-asoc-aw88261-aw88263s-and-fixes.patch \
		 0002-asoc-q6asm-reset-and-wrap.patch \
		 0003-asoc-sm8250-set-fmt-all-codecs.patch \
		 0004-arm64-dts-qcom-sm7150-xiaomi-sweet-audio.patch; do \
		cmp -s "$(REPO_DIR)/patches/linux/$$f" \
			"$(REPO_DIR)/packaging/pmaports/device/community/linux-postmarketos-qcom-sm7150/$$f" || { \
			echo "Out of sync: patches/linux/$$f" >&2; exit 1; }; \
	done; \
	cmp -s "$(REPO_DIR)/ucm/Xiaomi/sweet/HiFi.conf" \
		"$(REPO_DIR)/packaging/pmaports/device/community/xiaomi-sweet-audio/HiFi.conf" || { \
		echo "Out of sync: packaging UCM HiFi.conf" >&2; exit 1; }; \
	cmp -s "$(REPO_DIR)/ucm/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf" \
		"$(REPO_DIR)/packaging/pmaports/device/community/xiaomi-sweet-audio/xiaomi-XiaomiRedmiNote10Pro.conf" || { \
		echo "Out of sync: packaging UCM card conf" >&2; exit 1; }; \
	cmp -s "$(REPO_DIR)/ucm/Xiaomi/sweet/HiFi.conf" \
		"$(REPO_DIR)/packaging/upstream/alsa-ucm-conf/ucm2/Xiaomi/sweet/HiFi.conf" || { \
		echo "Out of sync: upstream UCM HiFi.conf" >&2; exit 1; }; \
	cmp -s "$(REPO_DIR)/ucm/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf" \
		"$(REPO_DIR)/packaging/upstream/alsa-ucm-conf/ucm2/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf" || { \
		echo "Out of sync: upstream UCM card conf" >&2; exit 1; }; \
	echo "Packaging copies are in sync."

test:
	"$(REPO_DIR)/scripts/test-four-tone.sh"
