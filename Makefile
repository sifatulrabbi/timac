CLT := /Library/Developer/CommandLineTools
TESTING_PLUGINS := $(CLT)/usr/lib/swift/host/plugins/testing

ifeq ($(shell xcode-select -p),$(CLT))
TEST_FLAGS := -Xswiftc -plugin-path -Xswiftc $(TESTING_PLUGINS)
endif

.PHONY: build test app run e2e clean

build:
	swift build

test:
	swift test $(TEST_FLAGS)

app:
	./scripts/bundle.sh

run: app
	open build/Stint.app

e2e: app
	./scripts/e2e.sh

clean:
	rm -rf .build build
