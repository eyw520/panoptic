.PHONY: check lint typecheck test fmt hooks dev run snapshot app install preview

SWIFT_FILES := Package.swift Sources Tests

# A toolchain without the full IDE keeps the test macros outside the default plugin search path.
TEST_PLUGINS := $(shell xcode-select -p)/usr/lib/swift/host/plugins/testing
TEST_FLAGS := $(if $(wildcard $(TEST_PLUGINS)),-Xswiftc -plugin-path -Xswiftc $(TEST_PLUGINS))

# The gate: the pre-commit hook runs all of it, cheapest check first.
check: lint typecheck test

# Formatting and the lint rules in `.swift-format`; `make fmt` fixes what can be fixed automatically.
lint:
	swift format lint --strict --recursive $(SWIFT_FILES)

# Compiles every target, tests included, under the strict settings in `Package.swift`: any warning fails.
typecheck:
	swift build --build-tests $(TEST_FLAGS)

test:
	swift test $(TEST_FLAGS)

fmt:
	swift format format --in-place --recursive $(SWIFT_FILES)

hooks:
	git config core.hooksPath .githooks

dev: hooks
	swift build

run:
	swift run Panoptic

# Print one reading of every module as JSON, without starting the menu bar app.
snapshot:
	swift run Panoptic --snapshot

app:
	swift build -c release
	mkdir -p dist/Panoptic.app/Contents/MacOS
	install -m 755 "$$(swift build -c release --show-bin-path)/Panoptic" dist/Panoptic.app/Contents/MacOS/Panoptic
	install -m 644 Support/Info.plist dist/Panoptic.app/Contents/Info.plist
	mkdir -p dist/Panoptic.app/Contents/Resources
	dist/Panoptic.app/Contents/MacOS/Panoptic --icon-set dist/Panoptic.iconset
	iconutil -c icns dist/Panoptic.iconset -o dist/Panoptic.app/Contents/Resources/Panoptic.icns
	codesign --force --sign - dist/Panoptic.app

# Render every pane page and the menu bar image to dist/preview, for checking layout without the screen.
preview:
	swift run Panoptic --render dist/preview

# Replace the installed copy and start it; a running copy is stopped first so the new binary is the one that launches.
install: app
	-pkill -x Panoptic
	ditto dist/Panoptic.app /Applications/Panoptic.app
	open /Applications/Panoptic.app
