.PHONY: build release run clean assemble help

# Default target
build: ## Build in debug mode
	swift build

# Workaround: Swift 6.2.4 compiler crashes (signal 11) in the SIL PerfInliner
# pass on PassThroughHostingView<Content>.deinit. Disabling this pass keeps all
# other optimizations while avoiding the compiler bug.
release: ## Build in release mode
	swift build -c release -Xswiftc -Xllvm -Xswiftc -sil-disable-pass=PerfInliner

assemble: release ## Build release and assemble .app bundle
	./scripts/assemble-app.sh release

run: assemble ## Build, assemble, and launch the app
	open "build/Claude Island.app"

clean: ## Remove all build artifacts
	rm -rf .build/ build/

help: ## Show this help message
	@echo "Claude Island - Build Targets"
	@echo ""
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-15s\033[0m %s\n", $$1, $$2}'
	@echo ""
	@echo "Environment variables:"
	@echo "  CODESIGN_IDENTITY  Override the code signing identity"
