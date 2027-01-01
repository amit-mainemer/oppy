.PHONY: build test app full dmg run site clean

build:
	swift build

test:
	swift test

app:
	scripts/build-app.sh lite

full:
	scripts/build-app.sh full

# The disk image people download. Releases are built by .github/workflows/release.yml.
dmg: full
	scripts/build-dmg.sh

# Signs with your own certificate when you have one, so macOS permissions survive rebuilds.
# `app` and `full` stay ad-hoc: a personal certificate would put your name in shared zips.
run:
	SIGN_ID="$${SIGN_ID:-$$(security find-identity -v -p codesigning | awk '/Apple Development|Oppy/ {print $$2; exit}')}" scripts/build-app.sh lite
	open dist/Oppy.app

# The website and its game; GitHub Pages serves the same folder.
site:
	python3 -m http.server 8123 --directory docs

clean:
	rm -rf .build dist
