.PHONY: build test app full run clean

build:
	swift build

test:
	swift test

app:
	scripts/build-app.sh lite

full:
	scripts/build-app.sh full

# Signs with your own certificate when you have one, so macOS permissions survive rebuilds.
# `app` and `full` stay ad-hoc: a personal certificate would put your name in shared zips.
run:
	SIGN_ID="$${SIGN_ID:-$$(security find-identity -v -p codesigning | awk '/Apple Development|WallE/ {print $$2; exit}')}" scripts/build-app.sh lite
	open dist/WallE.app

clean:
	rm -rf .build dist
