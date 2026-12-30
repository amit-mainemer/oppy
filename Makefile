.PHONY: build app full run clean

build:
	swift build

app:
	scripts/build-app.sh lite

full:
	scripts/build-app.sh full

run: app
	open dist/WallE.app

clean:
	rm -rf .build dist
