REPO_DIR := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
KERNEL_SRC ?= $(REPO_DIR)/artifacts/sources/linux-v7.1_rc3
KDIR ?= /home/user/kbuild
# Expected SHA-512 of the generated 1304-byte ACF (identical to the stock blob).
ACF_SHA512 := 8d18fbc6a6378b5e98bb4538d791cc9d19e00ef6acf1a7361f0331664e2850cbd3056fa8447ad8d300b8f540fac2c46588cdb7bfbe14e30dbc670fc603bb299e

.PHONY: help check-patches apply-patches build-modules install-modules install-configs acf check-acf check-packaging test

help:
	@echo "Targets:"
	@echo "  check-patches   - verify patches apply to clean KERNEL_SRC (v7.1-rc3)"
	@echo "  apply-patches   - apply patches/linux/* to KERNEL_SRC"
	@echo "  build-modules   - build audio modules and DTB on the phone in KDIR"
	@echo "  install-modules - install built modules and DTB on the phone (sudo)"
	@echo "  install-configs - install UCM config and generated ACF firmware (sudo)"
	@echo "  acf             - build AW88263S ACF binary from firmware/acf/ text source"
	@echo "  check-acf       - verify the ACF text source (and compare with vendor blob if present)"
	@echo "  check-packaging - verify packaging/ copies match patches/linux, ucm/ and firmware/acf/"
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

acf:
	@mkdir -p "$(REPO_DIR)/artifacts/firmware"
	python3 "$(REPO_DIR)/scripts/mk-acf.py" \
		"$(REPO_DIR)/firmware/acf/aw882xx_pid_2032_acf.txt" \
		-o "$(REPO_DIR)/artifacts/firmware/aw882xx_pid_2032_acf.bin"
	@echo "Built $(REPO_DIR)/artifacts/firmware/aw882xx_pid_2032_acf.bin"

check-acf:
	@tmp=$$(mktemp /tmp/aw882xx_pid_2032_acf.XXXXXX); \
	if ! python3 "$(REPO_DIR)/scripts/mk-acf.py" \
		"$(REPO_DIR)/firmware/acf/aw882xx_pid_2032_acf.txt" -o "$$tmp"; then \
		rm -f "$$tmp"; exit 1; \
	fi; \
	if ! printf '%s  %s\n' "$(ACF_SHA512)" "$$tmp" | sha512sum -c - >/dev/null; then \
		echo "Generated ACF SHA-512 mismatch" >&2; rm -f "$$tmp"; exit 1; \
	fi; \
	if [ -f "$(REPO_DIR)/artifacts/firmware/aw882xx_pid_2032_acf.bin" ]; then \
		if ! cmp -s "$$tmp" "$(REPO_DIR)/artifacts/firmware/aw882xx_pid_2032_acf.bin"; then \
			echo "Generated ACF differs from local stock blob" >&2; rm -f "$$tmp"; exit 1; \
		fi; \
		echo "Generated ACF matches expected SHA-512 and local stock blob."; \
	else \
		echo "Generated ACF matches expected SHA-512 (1304 bytes)."; \
	fi; \
	rm -f "$$tmp"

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
	cmp -s "$(REPO_DIR)/firmware/acf/aw882xx_pid_2032_acf.txt" \
		"$(REPO_DIR)/packaging/pmaports/device/community/xiaomi-sweet-audio/aw882xx_pid_2032_acf.txt" || { \
		echo "Out of sync: packaging ACF source" >&2; exit 1; }; \
	cmp -s "$(REPO_DIR)/scripts/mk-acf.py" \
		"$(REPO_DIR)/packaging/pmaports/device/community/xiaomi-sweet-audio/mk-acf.py" || { \
		echo "Out of sync: packaging mk-acf.py" >&2; exit 1; }; \
	echo "Packaging copies are in sync."

test:
	"$(REPO_DIR)/scripts/test-four-tone.sh"
