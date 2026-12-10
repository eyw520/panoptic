.PHONY: check lint test fmt hooks dev run snapshot app install preview

SWIFT_FILES := Package.swift Sources Tests

# A toolchain without the full IDE keeps the test macros outside the default plugin search path.
TEST_PLUGINS := $(shell xcode-select -p)/usr/lib/swift/host/plugins/testing
TEST_FLAGS := $(if $(wildcard $(TEST_PLUGINS)),-Xswiftc -plugin-path -Xswiftc $(TEST_PLUGINS))

# The gate: the pre-commit hook runs all of it. The test build compiles every target, so it is the typecheck too.
check: lint test

lint:
	swift format lint --strict --recursive $(SWIFT_FILES)

test:
	swift test $(TEST_FLAGS)

fmt:
	swift format format --in-place --recursive $(SWIFT_FILES)

hooks:
	git config core.hooksPath .githooks

dev: hooks
	swift build

run:
	swift run StatMenu

# Print one reading of every module as JSON, without starting the menu bar app.
snapshot:
	swift run StatMenu --snapshot

app:
	swift build -c release
	mkdir -p dist/StatMenu.app/Contents/MacOS
	install -m 755 "$$(swift build -c release --show-bin-path)/StatMenu" dist/StatMenu.app/Contents/MacOS/StatMenu
	install -m 644 Support/Info.plist dist/StatMenu.app/Contents/Info.plist
	mkdir -p dist/StatMenu.app/Contents/Resources
	dist/StatMenu.app/Contents/MacOS/StatMenu --icon-set dist/StatMenu.iconset
	iconutil -c icns dist/StatMenu.iconset -o dist/StatMenu.app/Contents/Resources/StatMenu.icns
	codesign --force --sign - dist/StatMenu.app

# Render every pane page and the menu bar image to dist/preview, for checking layout without the screen.
preview:
	swift run StatMenu --render dist/preview

# Replace the installed copy and start it; a running copy is stopped first so the new binary is the one that launches.
install: app
	-pkill -x StatMenu
	ditto dist/StatMenu.app /Applications/StatMenu.app
	open /Applications/StatMenu.app
