# Continuous integration

moonass is pure MoonBit with zero FFI and zero external dependencies,
so CI needs only the official toolchain. The intended workflow runs
on every push to `main` and every pull request:

1. Install MoonBit via the official install script.
2. `moon fmt --check`
3. `moon test --target native`
4. `moon test --target wasm-gc`
5. `moon run cmd/main --target native` (demo smoke test)

Both backends are tested because the library promises wasm-gc / js /
native parity; a backend-specific regression (e.g. integer or string
semantics) should fail CI, not a user's browser demo.

## Workflow file

Save as `.github/workflows/test.yml` in the repository (GitHub
requires the repository owner to add workflow files; automation
tokens without the `workflows` permission cannot):

```yaml
name: test

on:
  push:
    branches: [main]
  pull_request:

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Install MoonBit toolchain
        run: |
          curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash
          echo "$HOME/.moon/bin" >> "$GITHUB_PATH"

      - name: Toolchain version
        run: moon version

      - name: Format check
        run: moon fmt --check

      - name: Test (native)
        run: moon test --target native

      - name: Test (wasm-gc)
        run: moon test --target wasm-gc

      - name: Demo CLI smoke test
        run: moon run cmd/main --target native
```

## Local equivalent

```sh
export PATH="$HOME/.moon/bin:$PATH"
moon fmt --check
moon test --target native
moon test --target wasm-gc
moon run cmd/main --target native
```

Current status at time of writing: 43 tests passing on both native
and wasm-gc, verified locally before this document was committed.
