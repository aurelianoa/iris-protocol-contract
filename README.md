# Iris Protocol 🌈

The Iris Protocol is a decentralized communication system that enables smart contracts to create channels and broadcast events to multiple listener contracts. It provides a flexible, subscription-based architecture for cross-contract communication on the Ethereum blockchain.

## 🏗️ Architecture

The Iris Protocol consists of two main components:

### Core Contracts

- **Iris.sol** - The main protocol contract that manages channels, listeners, and event broadcasting
- **Gateway.sol** - Subscription and payment gateway that manages access to the Iris network

### Key Features

- **Channel-based Communication**: Create channels between emitter and listener contracts
- **Multi-listener Broadcasting**: Send events to multiple listeners simultaneously  
- **Subscription Management**: Pay-per-use model with flexible pricing plans
- **Lazy Execution**: Optional error handling for listener failures
- **Access Control**: Role-based permissions for operators and administrators

## 🚀 How It Works

1. **Channel Registration**: Contracts register as channels with designated listeners
2. **Subscription**: Users subscribe to plans that allow channel creation and usage
3. **Event Broadcasting**: Emitter contracts broadcast events to all registered listeners
4. **Listener Processing**: Listener contracts receive and process events from channels

```mermaid
graph TD
    A[Emitter Contract] --> B[Iris Protocol]
    B --> C[Listener 1]
    B --> D[Listener 2]
    B --> E[Listener N]
    F[Gateway] --> B
    G[User] --> F
```

## 📋 Prerequisites

- Node.js (v16 or later)
- npm or yarn
- Git

## 🛠️ Installation

1. **Clone the repository**
   ```bash
   git clone https://github.com/aurelianoa/iris-protocol-contract.git
   cd iris-protocol-contract
   ```

2. **Install dependencies**
   ```bash
   npm install
   # or
   yarn install
   ```

3. **Create environment file**
   ```bash
   cp .env.example .env
   ```

4. **Configure environment variables**
   ```bash
   # .env
   PRIVATE_KEY=your_private_key_here
   GOERLI_URL=https://goerli.infura.io/v3/your_project_id
   SEPOLIA_URL=https://sepolia.infura.io/v3/your_project_id
   MAINNET_URL=https://mainnet.infura.io/v3/your_project_id
   ETHERSCAN_API_KEY=your_etherscan_api_key
   REPORT_GAS=true
   ```

## 🔧 Development

### Compile Contracts
```bash
npx hardhat compile
```

### Run Tests
```bash
# Run all tests
npx hardhat test

# Run tests with gas reporting
REPORT_GAS=true npx hardhat test

# Run specific test file
npx hardhat test test/Iris.ts
```

### Deploy Contracts

**Local deployment:**
```bash
# Start local Hardhat node
npx hardhat node

# Deploy to local network (in another terminal)
npx hardhat run scripts/deploy.ts --network localhost
```

**Testnet deployment:**
```bash
# Deploy to Goerli
npx hardhat run scripts/deploy.ts --network goerli

# Deploy to Sepolia  
npx hardhat run scripts/deploy.ts --network sepolia
```

**Mainnet deployment:**
```bash
npx hardhat run scripts/deploy.ts --network mainnet
```

### Verify Contracts
```bash
npx hardhat verify --network goerli DEPLOYED_CONTRACT_ADDRESS
```

## 📖 Usage Example

### 1. Creating a Channel

```solidity
// Register your contract as a channel with listeners
address[] memory listeners = [listener1Address, listener2Address];
iris.setChannel(emitterAddress, listeners);

// Activate the channel
iris.setChannelStatus(emitterAddress, true);
```

### 2. Broadcasting Events

```solidity
// From your emitter contract
function broadcastEvent(address irisAddress, string memory eventName, bytes memory data) external {
    INetwork(irisAddress).broadcast(eventName, data);
}
```

### 3. Listening to Events

```solidity
// Implement IListener in your contract
contract MyListener is IListener {
    function listen(address channel, string memory eventIndex, bytes memory data) external override {
        // Process the received event
        // Your custom logic here
    }
}
```

## 🧪 Testing

The project includes comprehensive tests covering:

- Channel creation and management
- Event broadcasting and listening
- Subscription management
- Error handling and lazy execution
- Access control

Key test files:
- `test/Iris.ts` - Core protocol functionality
- `test/Subscriptions.ts` - Gateway and subscription tests
- `test/MintChain.ts` - Integration tests

## 📁 Project Structure

```
contracts/
├── Iris.sol                 # Main protocol contract
├── Gateway.sol              # Subscription gateway
├── Helpers/
│   └── ArrayManager.sol     # Array utility functions
└── Mocks/                   # Test contracts
    ├── DefiTest/
    └── NFTTest/

scripts/
├── deploy.ts                # Main deployment script
├── deployDev.ts            # Development deployment
└── fundContracts.ts        # Contract funding utilities

test/
├── Iris.ts                 # Core protocol tests
├── Subscriptions.ts        # Gateway tests
└── MintChain.ts           # Integration tests
```

## 🔗 Dependencies

### Production Dependencies
- `@aurelianoa/iris-channels` - Core channel interfaces
- `@privylabs/authorized` - Access control utilities
- `erc721a` - Optimized ERC-721 implementation

### Development Dependencies
- `hardhat` - Ethereum development environment
- `@nomicfoundation/hardhat-toolbox` - Essential Hardhat plugins
- `typechain` - TypeScript bindings for contracts
- `chai` & `mocha` - Testing framework

## 🌐 Networks

The project is configured for deployment on:

- **Local** - Hardhat local network
- **Goerli** - Ethereum testnet
- **Sepolia** - Ethereum testnet  
- **Mainnet** - Ethereum mainnet

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 👨‍💻 Author

**Aureliano Alarcon Smith**
- GitHub: [@aurelianoa](https://github.com/aurelianoa)
- Email: aureliano.alarcon@me.com

## 🆘 Support

If you encounter any issues or have questions:

1. Check the [Issues](https://github.com/aurelianoa/iris-protocol-contract/issues) page
2. Create a new issue with detailed description
3. Join our community discussions

---

*Built with ❤️ using Hardhat and Solidity*
