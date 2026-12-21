REPO_DIR := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
KERNEL_SRC ?= $(REPO_DIR)/artifacts/sources/linux-v7.1_rc3
KDIR ?= /home/user/kbuild
# Expected SHA-512 of the generated 1304-byte ACF (identical to the stock blob).
ACF_SHA512 := 8d18fbc6a6378b5e98bb4538d791cc9d19e00ef6acf1a7361f0331664e2850cbd3056fa8447ad8d300b8f540fac2c46588cdb7bfbe14e30dbc670fc603bb299e

.PHONY: help check-patches apply-patches build-modules install-modules install-configs acf check-acf check-packaging test test-mic test-top-mic

help:
	@echo "Targets:"
	@echo "  check-patches   - verify patches apply to clean KERNEL_SRC (v7.1-rc3)"
	@echo "  apply-patches   - apply patches/linux/* to KERNEL_SRC"
	@echo "  build-modules   - build audio modules, kernel image and DTB on the phone in KDIR"
	@echo "  install-modules - install built modules, kernel and DTB on the phone (sudo)"
	@echo "  install-configs - install UCM config and generated ACF firmware (sudo)"
	@echo "  acf             - build AW88263S ACF binary from firmware/acf/ text source"
	@echo "  check-acf       - verify the ACF text source (and compare with vendor blob if present)"
	@echo "  check-packaging - verify packaging/ copies match patches/linux, ucm/ and firmware/acf/"
	@echo "  test            - run the standard 4-tone speaker check on the phone"
	@echo "  test-mic        - run the microphone loopback check (PipeWire) on the phone"
	@echo "  test-top-mic    - run the top/upper microphone (AMIC3/ADC2) loopback check on the phone"

check-patches:
	@test -d "$(KERNEL_SRC)/sound/soc/codecs" || { echo "KERNEL_SRC not found: $(KERNEL_SRC)" >&2; exit 1; }
	@set -e; tmp=$$(mktemp); trap 'rm -f "$$tmp"' EXIT; \
	cd "$(KERNEL_SRC)"; \
	GIT_INDEX_FILE="$$tmp" git read-tree HEAD; \
	while IFS= read -r f; do \
		case "$$f" in ''|'#'*) continue;; esac; \
		echo "Checking $$f"; \
		GIT_INDEX_FILE="$$tmp" git apply --cached "$(REPO_DIR)/patches/linux/$$f" || exit 1; \
	done < "$(REPO_DIR)/patches/linux/series"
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
	for p in "$(REPO_DIR)"/patches/linux/*.patch; do \
		f=$$(basename "$$p"); \
		cmp -s "$$p" \
			"$(REPO_DIR)/packaging/pmaports/device/community/linux-postmarketos-qcom-sm7150/$$f" || { \
			echo "Out of sync: patches/linux/$$f" >&2; exit 1; }; \
	done; \
	cmp -s "$(REPO_DIR)/ucm/Xiaomi/sweet/HiFi.conf" \
		"$(REPO_DIR)/packaging/pmaports/device/community/xiaomi-sweet-audio/HiFi.conf" || { \
		echo "Out of sync: packaging UCM HiFi.conf" >&2; exit 1; }; \
	cmp -s "$(REPO_DIR)/ucm/Xiaomi/sweet/VoiceCall.conf" \
		"$(REPO_DIR)/packaging/pmaports/device/community/xiaomi-sweet-audio/VoiceCall.conf" || { \
		echo "Out of sync: packaging UCM VoiceCall.conf" >&2; exit 1; }; \
	cmp -s "$(REPO_DIR)/ucm/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf" \
		"$(REPO_DIR)/packaging/pmaports/device/community/xiaomi-sweet-audio/xiaomi-XiaomiRedmiNote10Pro.conf" || { \
		echo "Out of sync: packaging UCM card conf" >&2; exit 1; }; \
	cmp -s "$(REPO_DIR)/voice/q6voiced" \
		"$(REPO_DIR)/packaging/pmaports/device/community/xiaomi-sweet-audio/q6voiced" || { \
		echo "Out of sync: packaging q6voiced config" >&2; exit 1; }; \
	cmp -s "$(REPO_DIR)/ucm/Xiaomi/sweet/HiFi.conf" \
		"$(REPO_DIR)/packaging/upstream/alsa-ucm-conf/ucm2/Xiaomi/sweet/HiFi.conf" || { \
		echo "Out of sync: upstream UCM HiFi.conf" >&2; exit 1; }; \
	cmp -s "$(REPO_DIR)/ucm/Xiaomi/sweet/VoiceCall.conf" \
		"$(REPO_DIR)/packaging/upstream/alsa-ucm-conf/ucm2/Xiaomi/sweet/VoiceCall.conf" || { \
		echo "Out of sync: upstream UCM VoiceCall.conf" >&2; exit 1; }; \
	cmp -s "$(REPO_DIR)/ucm/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf" \
		"$(REPO_DIR)/packaging/upstream/alsa-ucm-conf/ucm2/conf.d/sm8250/xiaomi-XiaomiRedmiNote10Pro.conf" || { \
		echo "Out of sync: upstream UCM card conf" >&2; exit 1; }; \
	cmp -s "$(REPO_DIR)/firmware/acf/aw882xx_pid_2032_acf.txt" \
		"$(REPO_DIR)/packaging/pmaports/device/community/xiaomi-sweet-audio/aw882xx_pid_2032_acf.txt" || { \
		echo "Out of sync: packaging ACF source" >&2; exit 1; }; \
	cmp -s "$(REPO_DIR)/scripts/mk-acf.py" \
		"$(REPO_DIR)/packaging/pmaports/device/community/xiaomi-sweet-audio/mk-acf.py" || { \
		echo "Out of sync: packaging mk-acf.py" >&2; exit 1; }; \
	cmp -s "$(REPO_DIR)/suspend/91-bt-uart-no-wakeup.rules" \
		"$(REPO_DIR)/packaging/pmaports/device/community/xiaomi-sweet-audio/91-bt-uart-no-wakeup.rules" || { \
		echo "Out of sync: packaging BT UART wake udev rule" >&2; exit 1; }; \
	cmp -s "$(REPO_DIR)/suspend/50-adsp-sensorspd.sh" \
		"$(REPO_DIR)/packaging/pmaports/device/community/xiaomi-sweet-audio/50-adsp-sensorspd.sh" || { \
		echo "Out of sync: packaging ADSP sensorspd sleep hook" >&2; exit 1; }; \
	echo "Packaging copies are in sync."

test:
	"$(REPO_DIR)/scripts/test-four-tone.sh"

test-mic:
	"$(REPO_DIR)/scripts/test-microphone.sh"

test-top-mic:
	"$(REPO_DIR)/scripts/test-top-mic.sh"
