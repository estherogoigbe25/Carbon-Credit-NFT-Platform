# 🌍 Carbon Credit NFT Platform

A blockchain-based platform for verified carbon offset credits as NFTs on the Stacks blockchain. Companies can purchase and retire carbon credits to meet their sustainability goals while ensuring transparency and authenticity.

## 🌟 Features

- 🎫 **NFT Carbon Credits**: Verified carbon offset actions minted as unique NFTs
- 🏢 **Company Profiles**: Register companies and track their carbon footprint
- 🛒 **Marketplace**: Buy and sell carbon credits in a transparent marketplace
- 🔒 **Credit Retirement**: Permanently retire credits to claim carbon offset benefits
- ✅ **Verification System**: Only approved verifiers can mint new carbon credits
- 📊 **Analytics**: Track total credits by project, company purchases, and retirements

## 🚀 Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet for testing

### Installation

1. Clone the repository
```bash
git clone https://github.com/estherogoigbe25/Carbon-Credit-NFT-Platform.git
cd Carbon-Credit-NFT-Platform
```

2. Check the contract
```bash
clarinet check
```

3. Run tests
```bash
clarinet test
```

## 📝 Contract Functions

### 🔐 Admin Functions

#### `add-verifier`
Add a new verified carbon credit verifier
```clarity
(add-verifier 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

#### `set-platform-fee`
Set the platform fee percentage (max 10%)
```clarity
(set-platform-fee u250) ;; 2.5%
```

### 🏢 Company Functions

#### `register-company`
Register your company on the platform
```clarity
(register-company "Green Tech Corp")
```

### 🎫 Credit Management

#### `mint-carbon-credit`
Mint new carbon credits (verifiers only)
```clarity
(mint-carbon-credit 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  "Amazon Reforestation"
  "Forest Carbon"
  u1000
  "Brazil, Amazon Basin")
```

#### `retire-credit`
Permanently retire a carbon credit to claim offset
```clarity
(retire-credit u1)
```

#### `batch-retire-credits`
Retire multiple credits at once
```clarity
(batch-retire-credits (list u1 u2 u3))
```

### 🛒 Marketplace Functions

#### `list-for-sale`
List your carbon credit for sale
```clarity
(list-for-sale u1 u500000) ;; 0.5 STX
```

#### `purchase-credit`
Buy a carbon credit from the marketplace
```clarity
(purchase-credit u1)
```

#### `cancel-listing`
Cancel your active listing
```clarity
(cancel-listing u1)
```

### 📊 Read-Only Functions

#### `get-token-metadata`
Get detailed information about a carbon credit
```clarity
(get-token-metadata u1)
```

#### `get-company-profile`
View company carbon statistics
```clarity
(get-company-profile 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

#### `get-project-total`
Get total CO2 credits for a project
```clarity
(get-project-total "Amazon Reforestation")
```

#### `calculate-carbon-footprint`
Calculate remaining carbon footprint for a company
```clarity
(calculate-carbon-footprint 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

## 🔧 Usage Examples

### For Verifiers 🔍
1. Get added as a verified verifier by contract owner
2. Mint carbon credits for verified projects
3. Credits are automatically assigned to recipient

### For Companies 🏭
1. Register your company profile
2. Purchase carbon credits from marketplace
3. Retire credits to offset your carbon footprint
4. Track your sustainability progress

### For Credit Creators 🌱
1. Work with verified verifiers to get your projects certified
2. Receive NFT credits for your carbon offset actions
3. List credits for sale on the marketplace

## 📋 Credit Types

- **Forest Carbon**: Tree planting and forest conservation
- **Renewable Energy**: Solar, wind, and other clean energy projects  
- **Energy Efficiency**: Building and industrial efficiency improvements
- **Methane Capture**: Landfill and agricultural methane reduction
- **Direct Air Capture**: Technology-based CO2 removal

## 🔒 Security Features

- ✅ Only verified verifiers can mint credits
- ✅ Credits cannot be transferred once retired
- ✅ Immutable verification and retirement records
- ✅ Platform fee protection (max 10%)
- ✅ Owner-only admin functions

## 📈 Platform Statistics

Track key metrics:
- Total credits minted
- Total CO2 offset (in tonnes)
- Active marketplace listings
- Company participation
- Project diversity

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📄 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 🌐 Links

- [Stacks Blockchain](https://www.stacks.co/)
- [Clarinet Documentation](https://docs.hiro.so/clarinet)
- [Carbon Credit Standards](https://verra.org/project/vcs-program/)

---

Made with 💚 for a sustainable future 🌱
