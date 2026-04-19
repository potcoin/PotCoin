# PotCoin: A Community Proof-of-Stake Cryptocurrency with Native Solana Bridge

**Version 1.0 — April 2026**

**420M supply. 1% staking. Solana DEX liquidity. Built for the cannabis community.**

---

## Abstract

PotCoin (POT) is a Proof-of-Stake cryptocurrency purpose-built for the cannabis industry. Operating on a Bitcoin-derived codebase (Bitcoin → Peercoin → NovaCoin → MotaCoin → PotCoin), it features 1% annual staking rewards, a 420 million fixed supply, and a bidirectional escrow bridge to Solana for instant DEX liquidity.

The bridge architecture uses pre-funded escrow wallets on both chains — not mint/burn — ensuring the total supply is always verifiable and never exceeds the 420M hard cap. Users buy POT on Solana DEXes and bridge to the mainchain for staking rewards, or bridge back for trading.

PotCoin's staking nodes operate behind Tor for IP privacy, and the daemon includes 28 custom RPC commands for staking management, bridge operations, coin control, and chain analytics — all accessible from the command line.

---

## 1. Chain Parameters

| Parameter | Value |
|-----------|-------|
| **Name / Ticker** | PotCoin / POT |
| **Consensus** | Proof-of-Stake (pure PoS after block 500) |
| **Hashing Algorithm** | X13 (PoW phase), SHA-256d stake kernel |
| **Block Time** | 260 seconds (4 minutes, 20 seconds) |
| **Max Supply** | 420,000,000 POT |
| **Block 1 Premine** | 380,000,000 POT (bridge escrow) |
| **PoS Stake Reward** | 1% APR |
| **Minimum TX Fee** | 0.420 POT |
| **Address Prefix** | P (pubkey version byte 55 / 0x37) |
| **WIF Prefix** | 0xB7 (183) |
| **P2P Port** | 16420 |
| **RPC Port** | 16421 |
| **Message Magic** | 0x4D4F5441 ("MOTA") |
| **Coinbase Maturity** | 10 blocks |
| **Stake Minimum Age** | 15 minutes (900 seconds) |
| **Stake Maximum Age** | 25 days |
| **Last PoW Block** | 500 |
| **Data Directory** | ~/.PotCoin |
| **Genesis Hash** | `000002fe94ee5871d9954e6b441195ad6a2709c33e47fc7ba51914bb0e8109f8` |
| **Genesis Timestamp** | 1774803100 (March 29, 2026) |
| **Genesis Coinbase** | "4/20/2026 PotCoin Rises From The Ashes" |
| **SPL Token Mint** | `PotzPaFGzK3cbu1u3g5HtoZbyTUkyhka8T2aBy8LMEq` |
| **DNS Seed** | seeds.potcoin.com |
| **Domain** | potcoin.com |

---

## 2. Economic Model

### 2.1 Supply Distribution

PotCoin's entire initial supply is minted at block 1 as a 380 million POT premine. This premine serves as the bridge escrow pool — it does not go to the development team. The remaining 40 million exists as the Solana SPL token reserve.

```cpp
// main.cpp — PoW reward (block 1 only)
int64_t GetProofOfWorkReward(int64_t nFees, int nHeight)
{
    int64_t nSubsidy = 0;
    if (nHeight == 1)
        nSubsidy = 380000000 * COIN;  // Bridge escrow premine
    return nSubsidy + nFees;
}
```

### 2.2 Staking Rewards

PotCoin implements a 1% annual Proof-of-Stake reward, calculated proportionally to coin-days staked:

```cpp
// main.cpp — PoS reward (1% APR)
int64_t GetProofOfStakeReward(int64_t nCoinAge, ...)
{
    int64_t nSubsidy = nCoinAge * 1_CENT / 365 / COIN;
    return nSubsidy + nFees;
}
```

This means the escrow pool earns ~1% annually simply by staking, making the bridge self-sustaining — the escrow grows to cover operational costs without any external funding.

### 2.3 Supply Schedule

| Phase | Supply | Source |
|-------|--------|--------|
| Genesis (block 1) | 380,000,000 POT | Premine |
| Year 1 | ~383,800,000 POT | +1% staking |
| Year 5 | ~399,400,000 POT | +1% compound |
| Hard cap | 420,000,000 POT | MAX_MONEY enforced |

The 0.420 POT minimum transaction fee creates mild deflationary pressure as fees are collected from the circulating supply.

---

## 3. Proof-of-Stake Consensus

### 3.1 Stake Kernel

PotCoin uses a HyperStake-derived PoS kernel. The stake hash is:

```
hash = SHA256d(nStakeModifier + blockFrom.nTime + txPrev.offset +
               txPrev.nTime + txPrev.vout.n + nTimeTx)
```

The hash must satisfy: `hash < bnTargetPerCoinDay × nCoinDayWeight`

Where `nCoinDayWeight = nValueIn × nTimeWeight / COIN / 86400`

### 3.2 Staking Parameters

| Parameter | Value |
|-----------|-------|
| Minimum Stake Age | 15 minutes |
| Maximum Stake Age | 25 days |
| Coinbase Maturity | 10 blocks |
| Target Block Time | 260 seconds |
| Combine Threshold | 250 POT |
| Max Combine | 2,500 POT |
| Hash Drift | 45 seconds |
| Clock Drift Allowance | 60 seconds |

### 3.3 Stake Split and Combine

The daemon automatically manages UTXO sizes for optimal staking:
- UTXOs above the split threshold are divided when they stake
- UTXOs below the combine threshold are merged
- `setstakesplitthreshold` and `getstakesplitthreshold` RPCs control this behavior

### 3.4 Stake For Charity

A built-in feature allows stakers to automatically donate a percentage of stake rewards to up to 5 addresses:

```bash
$ PotCoind stakeforcharity add "PcharityAddress..." 10
# Automatically sends 10% of every stake reward to the charity address
```

---

## 4. Solana Bridge

### 4.1 Architecture: Static Supply Escrow

The bridge uses pre-funded escrow wallets — **not** mint/burn. The total supply across both chains always equals 420M POT. No new tokens are created; they simply move between the Solana and PotCoin escrow pools.

```
┌──────────────┐                              ┌──────────────┐
│   Solana      │  ◄── OP_RETURN bridge ──►   │   PotCoin    │
│   Blockchain  │      (on-chain data)        │  Blockchain  │
└──────────────┘                              └──────────────┘
```

**Key design property:** The bridge is chain-native. All routing data is embedded directly in the blockchain using **OP_RETURN** outputs. The bridge reads on-chain data only — no external APIs, no centralized servers in the transaction path. Bridge instructions live permanently on both blockchains.

### 4.2 Solana → PotCoin

1. User sends SPL POT tokens to the bridge escrow ATA on Solana
2. User includes a Memo instruction with their PotCoin address (must start with 'P')
3. Solana watcher detects the transfer after 30 confirmations
4. Executor selects a best-fit UTXO from the escrow wallet (three-tier strategy)
5. Bridge sends equivalent native POT to the user's mainchain address
6. Change goes to a fresh escrow address

### 4.3 PotCoin → Solana

Users can bridge directly from the daemon:

```bash
$ PotCoind bridgetosol 1000 "7xKXtg2CW87d97TXJSDpbD5jBkheTqA83TZRuJosgAsU"
{
    "txid": "abc123...",
    "amount": 1000.00000000,
    "escrow_address": "PSoLrqxK...",
    "solana_address": "7xKXtg2CW87d97TXJSDpbD5jBkheTqA83TZRuJosgAsU"
}
```

The `bridgetosol` RPC:
1. Validates the Solana address (base58, 32-44 characters)
2. Sends the amount to the bridge escrow address
3. Embeds the Solana destination as an **OP_RETURN** output directly on the PotCoin blockchain
4. After 10 on-chain confirmations, the corresponding SPL tokens are released to the Solana address
5. All bridge data is permanently recorded on-chain — fully auditable and verifiable

Check bridge transaction history:
```bash
$ PotCoind bridgestatus
[
    {"txid": "abc...", "solana_address": "7xKX...", "amount": 1000.0, "confirmations": 45}
]
```

### 4.4 UTXO Escrow Distribution

The 380M premine is distributed across 1,374 escrow addresses in graduated tiers:

| Tier | UTXO Size | Purpose |
|------|-----------|---------|
| Large | 100,000+ POT | Whale orders |
| Medium | 10,000-100,000 POT | Standard orders |
| Small | 1,000-10,000 POT | Small orders |

Best-fit UTXO selection minimizes change outputs and maintains distribution health.

### 4.5 Bridge Security

- Rate limiting: 100 req/min global, 5/min deposit endpoint
- CORS restricted to potcoin.com domains
- API key authentication on admin endpoints
- Encrypted private keys (Fernet/AES, PBKDF2 480k iterations)
- Atomic UTXO locking in SQLite transactions
- 3 retry attempts before marking failed
- Stale lock cleanup after 5 minutes

### 4.6 Bridge Statistics

| Metric | Value |
|--------|-------|
| Completed transactions | 8 |
| Failed transactions | 0 |
| Success rate | 100% |
| Bridge fee | 0% |
| Escrow available | 377,614,749 POT |
| UTXO count | 4,230 |

---

## 5. Tor Integration

PotCoin supports routing all P2P traffic through the Tor anonymity network, hiding node IP addresses from the peer-to-peer network:

```ini
# PotCoin.conf
proxy=127.0.0.1:9050
```

Staking nodes operate behind Tor by default. Seed nodes remain non-Tor for network discoverability.

---

## 6. Infrastructure

### 6.1 Live Services

| Service | URL | Stack |
|---------|-----|-------|
| Block Explorer | https://explorer.potcoin.com | Iquidus (Node.js), nginx + SSL |
| Bridge Dashboard | https://bridge.potcoin.com | Static SPA (Bluehost) |
| Paper Wallet | https://paper.potcoin.com | HTML/JS, nginx + SSL |
| Retro Paper Wallet | https://retropaper.potcoin.com | CRT-themed renderer, nginx + SSL |
| Seed Node | seeds.potcoin.com:16420 | PotCoind P2P |
| ElectrumX | seeds.potcoin.com:50001/50002 | SPV wallet server |

---

## 7. RPC Command Reference

PotCoin includes **28 custom RPC commands** beyond the standard Bitcoin RPC set.

### Staking Management

| Command | Parameters | Description |
|---------|-----------|-------------|
| `getstakinginfo` | none | Staking status, difficulty, weight, expected time |
| `getweight` | none | Total stake weight for confirmed outputs |
| `getstaketx` | `<txid>` | Detailed stake TX: days to stake, amount, weight, reward % |
| `setstakesplitthreshold` | `<1-999999>` | Set minimum output size after stake split |
| `getstakesplitthreshold` | none | Show current split threshold |
| `reservebalance` | `[reserve] [amount]` | Set balance excluded from staking |
| `hashsettings` | `<drift/interval> [seconds]` | Configure hash drift (max 60s) and interval |
| `stakeforcharity` | `<command>` | Auto-donate % of stake rewards to addresses |
| `multisend` | `<command>` | Auto-send % of matured stakes to multiple addresses |

### Bridge Operations

| Command | Parameters | Description |
|---------|-----------|-------------|
| `bridgetosol` | `<amount> <solana_addr>` | Bridge POT to Solana with OP_RETURN memo |
| `bridgestatus` | `[txid]` | List bridge transactions with Solana destinations |

### Coin Control

| Command | Parameters | Description |
|---------|-----------|-------------|
| `cclistcoins` | none | List spendable UTXOs with value, age, weight, potential reward |
| `ccselect` | `<hash> <index>` | Select specific UTXO for spending |
| `cclistselected` | none | List currently selected UTXOs |
| `ccreturnchange` | `<true/false>` | Control change return behavior |
| `cccustomchange` | `<address>` | Set custom change address |
| `ccreset` | none | Clear coin control selections |
| `ccsend` | `<addr> <amount>` | Send using selected UTXOs |

### Chain Analytics

| Command | Parameters | Description |
|---------|-----------|-------------|
| `getmoneysupply` | `[height]` | Money supply at a given height |
| `moneysupply` | none | Detailed supply with 1/7/30-day inflation rates |
| `getconfs` | `<txid>` | Confirmation count for a transaction |
| `getsubsidy` | `[target]` | Current PoW subsidy |
| `getcheckpoint` | none | Synchronized checkpoint info |
| `createbootstrap` | none | Create clean bootstrap.dat from best chain |

### Wallet Utilities

| Command | Parameters | Description |
|---------|-----------|-------------|
| `checkwallet` | none | Check wallet integrity |
| `repairwallet` | none | Repair wallet if checkwallet reports problems |
| `deleteaddress` | `<address>` | Permanently delete address from wallet |
| `rescanfromblock` | `<height>` | Rescan wallet from specific block |

---

## 8. Lineage

```
Bitcoin → Peercoin → NovaCoin → MotaCoin → PotCoin
                                              ↑ YOU ARE HERE
```

Each fork added:
- **Peercoin**: Proof-of-Stake consensus
- **NovaCoin**: Scrypt PoW + PoS hybrid
- **MotaCoin**: X13 hashing, custom parameters, Guix builds
- **PotCoin**: 420M supply, Solana bridge, paper wallets, cannabis branding

---

## 9. Conclusion

PotCoin provides the cannabis community with a dedicated Proof-of-Stake blockchain backed by Solana DEX liquidity. The bridge architecture enables seamless movement between Solana's trading ecosystem and PotCoin's secure staking chain. With 1% annual staking rewards, Tor-routed nodes, 28 custom RPC commands, and a proven bridge with 100% transaction success rate, PotCoin is built for long-term community utility.

**Your stake. Your community. Your PotCoin.**

---

*PotCoin is open source software released under the MIT license.*
*Genesis: March 29, 2026 — "4/20/2026 PotCoin Rises From The Ashes"*
