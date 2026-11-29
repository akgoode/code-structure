.PHONY: build build-go build-dotnet build-swift test test-go test-swift test-policies clean

build: build-go build-dotnet build-swift

build-go:
	go build -o code-structure ./cmd/code-structure

build-dotnet:
	dotnet publish tools/dotnet-scanner -c Release -o ./bin/dotnet-scanner

build-swift:
	swift build --package-path tools/swift-scanner -c release
	mkdir -p bin && cp tools/swift-scanner/.build/release/swift-scanner bin/swift-scanner

test: test-go test-swift test-policies

test-go:
	go test ./...

test-swift:
	swift test --package-path tools/swift-scanner

test-policies:
	conftest verify -p policy/go
	conftest verify -p policy/dotnet
	conftest verify -p policy/swift
	conftest verify -p policy/backstage

clean:
	rm -f code-structure
	rm -rf bin/dotnet-scanner
	rm -rf tools/dotnet-scanner/bin tools/dotnet-scanner/obj
	rm -rf tools/dotnet-scanner/testdata/*/bin tools/dotnet-scanner/testdata/*/obj
	rm -rf bin/swift-scanner tools/swift-scanner/.build
