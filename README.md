# 🏛️ Auction Platform Smart Contract

A decentralized auction platform built on Stacks blockchain using Clarity smart contracts. Create auctions, place bids, and manage your sales in a trustless environment! 

## ✨ Features

- 🎯 **Create Auctions**: Set up timed auctions with custom start prices
- 💰 **Dynamic Bidding**: Real-time bid tracking with automatic price updates  
- 🛡️ **Reserve Pricing**: Set minimum prices to protect seller interests
- 🚫 **Anti-Sniping**: Automatic auction extensions prevent last-second bidding
- ⏰ **Time-based Endings**: Auctions automatically end after specified duration
- 🔒 **Secure Funds**: Automatic escrow and withdrawal system
- 📊 **Multi-auction Support**: Bid on multiple auctions simultaneously
- 🚨 **Owner Controls**: Emergency auction termination for creators

## 🚀 Quick Start

### Creating an Auction

```clarity
(contract-call? .auction-platform create-auction 
    "Vintage NFT Collection" 
    "Rare digital art from 2021" 
    u1000000  ;; 1 STX starting price
    u2000000  ;; 2 STX reserve price (minimum to complete sale)
    u1440)    ;; 1440 blocks (~1 day)
```

### Placing a Bid

```clarity
(contract-call? .auction-platform place-bid 
    u1         ;; auction ID
    u1500000)  ;; 1.5 STX bid amount
```

### Ending an Auction

```clarity
(contract-call? .auction-platform end-auction u1)
```

### Withdrawing Funds

```clarity
(contract-call? .auction-platform withdraw-funds)
```

## 📋 Contract Functions

### 🔍 Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-auction(auction-id)` | Get auction details |
| `get-auction-status(auction-id)` | Get current auction status with reserve info |
| `get-active-auctions()` | List all active auctions |
| `get-my-auctions()` | Get auctions created by caller |
| `get-bidder-balance(bidder)` | Check withdrawable balance |
| `is-auction-active(auction-id)` | Check if auction is still running |
| `is-reserve-met(auction-id)` | Check if reserve price has been reached |
| `needs-extension(auction-id)` | Check if auction will extend on next bid |
| `get-extension-info(auction-id)` | Get extension settings and status |

### ✍️ Public Functions

| Function | Description |
|----------|-------------|
| `create-auction(title, description, start-price, reserve-price, duration)` | Create new auction with reserve |
| `place-bid(auction-id, bid-amount)` | Place bid on auction |
| `end-auction(auction-id)` | End finished auction (pays seller if reserve met) |
| `withdraw-funds()` | Withdraw available funds |
| `emergency-end-auction(auction-id)` | Creator emergency stop |
| `bid-on-multiple(auction-ids, bid-amounts)` | Batch bidding |

## 💡 Usage Examples

### 📱 Frontend Integration

```javascript
// Create auction
const createAuction = async () => {
  await openContractCall({
    contractAddress: 'SP2PABAF9FTAJYNFZH93XENAJ8FVY99RRM50D2JG9',
    contractName: 'auction-platform',
    functionName: 'create-auction',
    functionArgs: [
      stringAsciiCV("My Awesome Item"),
      stringAsciiCV("Description here"),
      uintCV(1000000),  // 1 STX start price
      uintCV(1500000),  // 1.5 STX reserve price
      uintCV(1440)      // 1 day
    ]
  });
};

// Place bid
const placeBid = async (auctionId, amount) => {
  await openContractCall({
    contractAddress: 'SP2PABAF9FTAJYNFZH93XENAJ8FVY99RRM50D2JG9',
    contractName: 'auction-platform',
    functionName: 'place-bid',
    functionArgs: [
      uintCV(auctionId),
      uintCV(amount)
    ]
  });
};
```

### 🧪 Testing with Clarinet

```bash
# Run tests
clarinet test

# Check contract
clarinet check

# Start local devnet
clarinet integrate
```

## 🔧 Development Setup

1. **Install Clarinet**
   ```bash
   npm install -g @stacks/clarinet
   ```

2. **Clone and Setup**
   ```bash
   git clone <repository>
   cd auction-platform
   clarinet check
   ```

3. **Deploy Locally**
   ```bash
   clarinet console
   ```

## 📊 Contract Architecture

```
Auction Platform
├── 🏪 Auctions Map
│   ├── creator
│   ├── title & description
│   ├── pricing info
│   └── timing data
├── 💰 Bidding System
│   ├── bid tracking
│   ├── balance management
│   ├── automatic refunds
│   └── anti-sniping extensions
└── 🛡️ Security Features
    ├── authorization checks
    ├── state validation
    └── emergency controls
```

## ⚠️ Error Codes

| Code | Description |
|------|-------------|
| `100` | Not authorized |
| `101` | Auction not found |
| `102` | Auction already ended |
| `103` | Auction still active |
| `104` | Bid too low |
| `105` | Cannot bid on own auction |
| `106` | Insufficient funds |
| `107` | Withdrawal failed |
| `108` | Invalid duration |
| `109` | Invalid start price |
| `110` | Reserve price not met |

## 🤝 Contributing

1. Fork the repository
2. Create feature branch (`git checkout -b feature/amazing-feature`)
3. Commit changes (`git commit -m 'Add amazing feature'`)
4. Push to branch (`git push origin feature/amazing-feature`)
5. Open Pull Request

## 📄 License

This project is licensed under the MIT License.

## 🔗 Links

- [Stacks Documentation](https://docs.stacks.co/)
- [Clarity Language Reference](https://docs.stacks.co/clarity/)
- [Clarinet Documentation](https://docs.hiro.so/clarinet/)

---

Built with ❤️ on Stacks blockchain
