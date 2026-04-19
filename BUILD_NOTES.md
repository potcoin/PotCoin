# PotCoin Guix Build Notes

Last verified full multi-platform build: 2026-04-17 (commit `a3bc0bf`).

All 6 platforms build cleanly with `./contrib/guix/guix-build` and ship both `potcoind` and `potcoin-qt`.

## Known gotcha: pkgconfig stale paths after project rename

If you rename the project (change `AC_INIT` `PACKAGE_TARNAME` in `configure.ac`), the Guix container bind-mount path changes (e.g. `/motacoin` → `/potcoin`). Previously-built `depends/<host>/lib/pkgconfig/*.pc` files have the old prefix baked in as absolute paths.

For cross-compile targets this is irrelevant — they always rebuild depends from scratch. But for the **native-arch target** (e.g. `x86_64-linux-gnu` on an x86_64 build host), `make -C depends` reuses the cached built artifacts, so the `.pc` files keep the old prefix, and configure's Qt plugin probes (`-lqminimal`, `-lqxcb`) fail with include paths pointing at the old mount (`fatal error: QtPlugin: No such file or directory`).

**Symptom:** configure summary shows `with gui / qt = no` for ONLY the native-arch target; cross-compile targets all get Qt. The native tarball is daemon-only.

**Fix:** nuke depends for the affected native-arch host and let Guix rebuild it with the new prefix:

```bash
rm -rf depends/x86_64-linux-gnu depends/built/x86_64-linux-gnu
# Keep depends/sources/ — no need to re-download
HOSTS="x86_64-linux-gnu" ./contrib/guix/guix-build
```

Wall-clock ~1.5-2 hours for a full Qt5+xcb stack rebuild. After that, subsequent builds reuse the new correctly-prefixed pkgconfig files and native Qt builds work normally.

## Bridge RPC

Two RPCs added for Solana bridging (commit `9ff98a2` for registration, `b45d512` for CLI polish):

- `bridgetosol <amount> <solana_address>` — sends POT to `bridgeescrow=` with OP_RETURN memo containing the Solana destination. Bridge watcher mints SPL POT. Validator: `-3` zero amount, `-5` invalid escrow, `-6` insufficient funds, `-8` invalid Solana address (32-44 base58, excludes 0/O/I/l per Solana alphabet).
- `bridgestatus [txid]` — lists this wallet's bridge transactions.

Required conf:
```
bridgeescrow=<valid P-prefix address>
bridgeminamount=1.0   # optional, default 1.0 POT
```

Both RPCs compile into `libpotcoin_server.a` (daemon) and `libpotcoinqt_server.a` (Qt) via `rpcwallet.cpp:bridgetosol`/`bridgestatus`.

## CLI model

Pre-Core era codebase — ships `potcoind` and `potcoin-qt` only. No separate `potcoin-cli`. Invoke RPCs via `potcoind <command>` (PPCoin-style).
