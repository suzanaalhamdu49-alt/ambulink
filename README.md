# 🚑 Ambulink - On-Chain Ambulance Tracker

**Transparent Emergency Response Allocation System**

Ambulink is a blockchain-based emergency response system that provides transparent allocation of ambulances to emergency requests. Built on the Stacks blockchain using Clarity smart contracts, it ensures accountability and efficiency in emergency medical services.

## 🎯 Mission Statement

To revolutionize emergency medical response by creating a transparent, efficient, and accountable system for ambulance allocation that saves lives through better resource management.

## 🏗️ Architecture Overview

```
┌─────────────────────┐    ┌─────────────────────┐
│  Emergency Caller   │    │  Ambulance Operator │
└─────────┬───────────┘    └─────────┬───────────┘
          │                          │
          ▼                          ▼
┌─────────────────────────────────────────────────┐
│            Stacks Blockchain                    │
├─────────────────────────────────────────────────┤
│  📋 ambulance-registry.clar                     │
│  • Register ambulances & operators              │
│  • Track availability status                    │
│  • Location & equipment management              │
│                                                 │
│  🚨 emergency-response.clar                     │
│  • Log emergency requests                       │
│  • Automated ambulance allocation               │
│  • Response time tracking                       │
│  • Cost calculation & billing                   │
└─────────────────────────────────────────────────┘
```

## 📝 Smart Contract Responsibilities

### 🚗 Ambulance Registry Contract (`ambulance-registry.clar`)
- **Ambulance Registration**: Register new ambulances with equipment details
- **Operator Management**: Link ambulances to certified operators
- **Status Tracking**: Monitor real-time availability (available/busy/maintenance)
- **Location Updates**: Track current positions for optimal dispatch
- **Equipment Inventory**: Medical equipment levels and capabilities

### 🚨 Emergency Response Contract (`emergency-response.clar`)
- **Emergency Logging**: Record all emergency requests with priority levels
- **Smart Allocation**: Automatically assign nearest available ambulance
- **Response Tracking**: Monitor dispatch and arrival times
- **Cost Management**: Calculate and track service costs
- **Performance Metrics**: Generate response time statistics

## 🛠️ Local Development Setup

### Prerequisites
- [Clarinet](https://docs.hiro.so/clarinet) v1.0+
- [Node.js](https://nodejs.org/) v16+
- [Git](https://git-scm.com/)

### Quick Start

1. **Clone the Repository**
   ```bash
   git clone https://github.com/suzanaalhamdu49-alt/ambulink.git
   cd ambulink
   ```

2. **Install Dependencies**
   ```bash
   npm install
   ```

3. **Verify Contract Syntax**
   ```bash
   clarinet check
   ```

4. **Run Tests**
   ```bash
   npm test
   ```

5. **Start Local Development Console**
   ```bash
   clarinet console
   ```

## 🧪 Testing Commands

- **Syntax Check**: `clarinet check`
- **Unit Tests**: `npm test`
- **Integration Tests**: `clarinet integrate`
- **Test Coverage**: `npm run coverage`

## 🔧 Development Workflow

### Adding New Features
1. **Create Feature Branch**
   ```bash
   git checkout -b feature/your-feature-name
   ```

2. **Make Changes** to contracts in `contracts/`

3. **Test Your Changes**
   ```bash
   clarinet check
   npm test
   ```

4. **Commit & Push**
   ```bash
   git add .
   git commit -m "feat: describe your feature"
   git push origin feature/your-feature-name
   ```

5. **Create Pull Request** to merge into `main`

## 📊 Key Features

✅ **Transparent Operations**: All ambulance allocations recorded on-chain  
✅ **Real-time Status**: Live tracking of ambulance availability  
✅ **Smart Allocation**: Distance-based automatic dispatch  
✅ **Response Metrics**: Performance tracking and analytics  
✅ **Cost Transparency**: Clear billing and cost allocation  
✅ **Operator Management**: Certified operator registration system  

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'feat: add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

### Code Style Guidelines
- Use consistent indentation (2 spaces)
- Add comments for complex functions
- Follow Clarity naming conventions
- Write comprehensive tests

## 📋 Project Structure

```
ambulink/
├── contracts/              # Clarity smart contracts
│   ├── ambulance-registry.clar
│   └── emergency-response.clar
├── tests/                  # Contract tests
├── settings/               # Network configurations
├── .vscode/               # VS Code settings
├── Clarinet.toml          # Project configuration
├── package.json           # Node.js dependencies
├── vitest.config.js       # Test configuration
└── README.md              # This file
```

## 🚀 Deployment

The contracts are designed to deploy on:
- **Devnet**: Local development
- **Testnet**: Testing and staging
- **Mainnet**: Production deployment

Deployment configurations are in `settings/` directory.

## ⚖️ License

This project is open source and available under the MIT License.

## 📞 Support & Contact

- **Issues**: [GitHub Issues](https://github.com/suzanaalhamdu49-alt/ambulink/issues)
- **Discussions**: [GitHub Discussions](https://github.com/suzanaalhamdu49-alt/ambulink/discussions)
- **Documentation**: [Clarinet Docs](https://docs.hiro.so/clarinet)

---

**🚑 Ambulink - Saving lives through transparent emergency response allocation**
