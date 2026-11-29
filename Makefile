# Single entry point for building, testing and installing. Run `make help` for the list.
SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c

PROJECT   := ArmenianKeyboard.xcodeproj
SCHEME    := ArmenianKeyboard
SIM       ?= iPhone 18 Pro
DERIVED   := .build/DerivedData
LOGS      := .build/logs
XCB       := xcodebuild -project $(PROJECT) -scheme $(SCHEME) -derivedDataPath $(DERIVED)
DEVICE_APP = $(DERIVED)/Build/Products/Debug-iphoneos/ArmenianKeyboard.app
SWIFT_FILES = $(shell find ArmenianKeyboard KeyboardExtension KeyboardExtensionTests Packages/KeyboardCore \
	-name '*.swift' -not -name EmojiData.swift -not -path '*/.build/*')

.PHONY: help generate test test-core test-sim build device l10n lint format check-bundle snapshots sim-run hooks-test profile walkthrough-shots

help: ## List the targets
	@grep -E "^[a-z0-9-]+:.*##" $(MAKEFILE_LIST) | sed -E "s/:.*## /\t/"

generate: ## Regenerate the Xcode project from project.yml
	@xcodegen generate --quiet

test: test-core test-sim ## All tests: core package, then the simulator tests

test-core: ## KeyboardCore tests (swift test)
	@mkdir -p $(LOGS)
	@swift test --package-path Packages/KeyboardCore > $(LOGS)/test-core.log 2>&1 || { grep -E "error:|✘" $(LOGS)/test-core.log | head -20; exit 1; }
	@grep -E "Test run with" $(LOGS)/test-core.log | tail -1

test-sim: generate ## Extension tests on the iOS simulator ($(SIM))
	@mkdir -p $(LOGS)
	@$(XCB) test -destination "platform=iOS Simulator,name=$(SIM)" -only-testing:KeyboardExtensionTests \
		> $(LOGS)/test-sim.log 2>&1 || { grep -E "error:|✘" $(LOGS)/test-sim.log | head -20; exit 1; }
	@grep -E "Test run with|TEST SUCCEEDED" $(LOGS)/test-sim.log | tail -2

build: generate ## Build app, extension and tests for the simulator; fails on warnings from our sources
	@mkdir -p $(LOGS)
	@$(XCB) build-for-testing -destination "generic/platform=iOS Simulator" > $(LOGS)/build.log 2>&1 || { grep -E "error:" $(LOGS)/build.log | head -20; exit 1; }
	@! grep -E "^$(CURDIR)/.*warning:" $(LOGS)/build.log | sort -u | grep . || { echo "warnings above"; exit 1; }
	@grep -E "BUILD SUCCEEDED" $(LOGS)/build.log | tail -1

device: generate ## Build and install on the paired iPhone (cable or Wi-Fi); DEVICE=<udid> to choose
	@mkdir -p $(LOGS)
	@device="$${DEVICE:-$$(python3 -I scripts/device-udid.py)}"; \
	$(XCB) build -destination "id=$$device" -allowProvisioningUpdates > $(LOGS)/device.log 2>&1 || { grep -E "error:" $(LOGS)/device.log | head -20; exit 1; }; \
	xcrun devicectl device install app --device "$$device" $(DEVICE_APP) > $(LOGS)/device-install.log 2>&1 || { tail -5 $(LOGS)/device-install.log; exit 1; }
	@echo "Installed. Switch keyboards with the globe key to load the new build."

snapshots: generate ## Render the keyboard at every real size into .build/snapshots/ for review
	@rm -rf .build/snapshots
	@mkdir -p .build/snapshots $(LOGS)
	@TEST_RUNNER_SNAPSHOT_DIR=$(CURDIR)/.build/snapshots $(XCB) test -destination "platform=iOS Simulator,name=$(SIM)" \
		-only-testing:KeyboardExtensionTests > $(LOGS)/snapshots.log 2>&1 || { grep -E "error:|✘" $(LOGS)/snapshots.log | head; exit 1; }
	@echo "$$(ls .build/snapshots | wc -l | tr -d ' ') images in .build/snapshots/"

check-bundle: build ## The built app carries the keyboard extension with the right identifiers
	@python3 -I scripts/check-bundle.py $(DERIVED)/Build/Products/Debug-iphonesimulator/ArmenianKeyboard.app \
		$(DERIVED)/Build/Intermediates.noindex/ArmenianKeyboard.build/Debug-iphonesimulator

l10n: build ## Every app string has an Armenian translation
	@python3 -I scripts/check-localization.py

lint: ## Formatting and style check (swift-format, .swift-format); generated EmojiData.swift is skipped
	@swift format lint --strict --configuration .swift-format $(SWIFT_FILES)

format: ## Apply swift-format to every Swift source
	@swift format format --in-place --configuration .swift-format $(SWIFT_FILES)

profile: ## Record 30 s of Time Profiler on the iPhone while the owner types, then summarise (OUT=dir)
	@out="$${OUT:-.build/profile}"; xml="$$(.claude/skills/profile-keyboard/scripts/record.sh "$$out")"; \
	python3 -I .claude/skills/profile-keyboard/scripts/bursts.py "$$xml"; \
	python3 -I .claude/skills/profile-keyboard/scripts/hotspots.py "$$xml" 15

walkthrough-shots: generate ## Tap through the walkthrough on a fresh install and save a screenshot per step (WALKTHROUGH_LANG=hy APPEARANCE=dark TEXT=accessibility-extra-large SIM=...)
	@mkdir -p $(LOGS) .build/walkthrough-shots
	@xcrun simctl boot "$(SIM)" 2>/dev/null || true
	@xcrun simctl uninstall "$(SIM)" "$$(awk -F' = ' '/^BUNDLE_ID_PREFIX/ {print $$2}' Config/Identifiers.xcconfig)" 2>/dev/null || true
	@xcrun simctl ui "$(SIM)" appearance "$${APPEARANCE:-light}"
	@xcrun simctl ui "$(SIM)" content_size "$${TEXT:-large}"
	@rm -rf .build/walkthrough.xcresult
	@TEST_RUNNER_WALKTHROUGH_LANG="$${WALKTHROUGH_LANG:-en}" $(XCB) test -destination "platform=iOS Simulator,name=$(SIM)" \
		-only-testing:ArmenianKeyboardUITests -resultBundlePath .build/walkthrough.xcresult \
		> $(LOGS)/walkthrough.log 2>&1 || { grep -E "error:|✘|XCTAssert|failed" $(LOGS)/walkthrough.log | head -20; status=1; }; \
	python3 -I scripts/export-shots.py .build/walkthrough.xcresult .build/walkthrough-shots \
		"$$(echo '$(SIM)' | tr ' ' '-')-$${WALKTHROUGH_LANG:-en}-$${APPEARANCE:-light}-$${TEXT:-large}-"; \
	xcrun simctl ui "$(SIM)" content_size large; exit $${status:-0}

hooks-test: ## Tests for the Claude Code hooks in .claude/hooks/
	@python3 -I scripts/test-hooks.py

sim-run: generate ## Build, install and launch the app on the simulator ($(SIM))
	@mkdir -p $(LOGS)
	@xcrun simctl boot "$(SIM)" 2>/dev/null || true
	@$(XCB) build -destination "platform=iOS Simulator,name=$(SIM)" > $(LOGS)/sim-run.log 2>&1 || { grep -E "error:" $(LOGS)/sim-run.log | head; exit 1; }
	@xcrun simctl install "$(SIM)" $(DERIVED)/Build/Products/Debug-iphonesimulator/ArmenianKeyboard.app
	@xcrun simctl launch "$(SIM)" $$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" $(DERIVED)/Build/Products/Debug-iphonesimulator/ArmenianKeyboard.app/Info.plist)
