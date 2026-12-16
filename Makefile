CLT := /Library/Developer/CommandLineTools
TESTING_PLUGINS := $(CLT)/usr/lib/swift/host/plugins/testing

ifeq ($(shell xcode-select -p),$(CLT))
TEST_FLAGS := -Xswiftc -plugin-path -Xswiftc $(TESTING_PLUGINS)
endif

.PHONY: build test app run install e2e snapshots icon clean

build:
	swift build

test:
	swift test $(TEST_FLAGS)

app:
	./scripts/bundle.sh

run: app
	open build/Stint.app

INSTALL_DIR ?= /Applications

install: app
	rm -rf "$(INSTALL_DIR)/Stint.app"
	cp -R build/Stint.app "$(INSTALL_DIR)/Stint.app"

e2e: app
	./scripts/e2e.sh

SNAPSHOTS_DIR ?= build/snapshots

snapshots:
	swift build --product StintSnapshots
	"$$(swift build --show-bin-path)/StintSnapshots" "$(SNAPSHOTS_DIR)"

clean:
	rm -rf .build build

icon:
	swift scripts/make-icon.swift build/AppIcon.iconset
	iconutil -c icns build/AppIcon.iconset -o Support/Resources/AppIcon.icns
