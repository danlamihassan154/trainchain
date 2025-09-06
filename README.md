# Trainchain - Apprenticeship Credential NFTs

🎓 **On-chain certifications for professional development and apprenticeship programs**

## Overview

Trainchain is a blockchain-based credentialing system that issues Non-Fungible Tokens (NFTs) representing professional certifications, apprenticeship completions, and skill achievements. Built on the Stacks blockchain using Clarity smart contracts, Trainchain provides immutable, verifiable credentials that can be trusted by employers, educational institutions, and professional organizations.

## Features

### 🏆 Credential NFT System
- **Unique Certificates**: Each credential is a unique NFT with verifiable metadata
- **Skill-Based Tokens**: Different token types for various skills and competencies
- **Authority Verification**: Only authorized issuers can mint credentials
- **Expiration Tracking**: Optional expiration dates for time-sensitive certifications

### 🔐 Security & Trust
- **Immutable Records**: Blockchain-based storage prevents credential forgery
- **Authority Management**: Multi-level authorization for different credential types
- **Transfer Controls**: Credentials are soul-bound or controlled transfer only
- **Verification API**: Easy verification of credential authenticity

### 📊 Credential Management
- **Batch Issuance**: Efficient bulk credential distribution
- **Metadata Storage**: Rich credential information including skills, completion dates, and requirements
- **Revocation System**: Ability to revoke credentials when necessary
- **Upgrade Paths**: Support for credential renewals and upgrades

## Smart Contract Architecture

The system consists of two main smart contracts:

### 1. **Credential Registry (`credential-registry.clar`)**
- Core NFT functionality for apprenticeship credentials
- Authority management and access control
- Credential metadata and verification
- Transfer restrictions and soul-binding

### 2. **Skill Tracker (`skill-tracker.clar`)**
- Skill-based token system for granular competencies
- Achievement tracking and progress monitoring
- Integration with main credential system
- Flexible skill categorization

## Use Cases

### 🏗️ Trade Apprenticeships
- Electrician, plumber, carpenter certifications
- Safety training completions
- Equipment operation licenses

### 💻 Technology Certifications
- Programming language proficiencies
- Cloud platform certifications
- Cybersecurity training completions

### 🏥 Healthcare Credentials
- Medical assistant certifications
- CPR/First Aid completions
- Specialized medical equipment training

### 🎨 Creative Industries
- Design software proficiencies
- Portfolio milestone achievements
- Industry-specific skill certifications

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm
- Git

### Installation
```bash
# Clone the repository
git clone https://github.com/danlamihassan154/trainchain.git
cd trainchain

# Install dependencies
npm install

# Run tests
npm test

# Check contracts
clarinet check
```

### Deployment
```bash
# Deploy to testnet
clarinet publish --testnet

# Deploy to mainnet
clarinet publish --mainnet
```

## Contract Interaction

### Minting a Credential
```clarity
;; Mint a credential NFT
(contract-call? .credential-registry mint-credential 
  u1                    ;; credential-id
  'SP123...ABC          ;; recipient
  u"Electrician Level 1" ;; credential-type
  u1234567890           ;; issue-date
  (some u1577836800))   ;; optional expiration
```

### Verifying a Credential
```clarity
;; Verify credential ownership
(contract-call? .credential-registry get-credential-owner u1)

;; Get credential details
(contract-call? .credential-registry get-credential-metadata u1)
```

## API Reference

### Public Functions
- `mint-credential`: Issue new apprenticeship credential
- `verify-credential`: Verify credential authenticity
- `revoke-credential`: Revoke invalid or expired credential
- `transfer-credential`: Transfer credential (if enabled)
- `add-authority`: Grant minting permissions
- `remove-authority`: Revoke minting permissions

### Read-Only Functions
- `get-credential-owner`: Get current owner of credential
- `get-credential-metadata`: Retrieve credential details
- `is-authorized`: Check if address can mint credentials
- `get-total-supply`: Get total credentials issued

## Security Considerations

- **Authority Management**: Only trusted organizations should be granted minting authority
- **Soul-Binding**: Consider making credentials non-transferable for maximum integrity
- **Expiration Handling**: Implement proper expiration checking for time-sensitive credentials
- **Revocation Process**: Establish clear protocols for credential revocation

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## Testing

```bash
# Run all tests
npm test

# Run specific test file
npx vitest tests/credential-registry.test.ts

# Check contract syntax
clarinet check
```

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Roadmap

- [ ] Integration with professional certification bodies
- [ ] Mobile app for credential display and verification
- [ ] Employer verification portal
- [ ] Multi-chain support
- [ ] Advanced analytics and reporting

## Support

For support and questions:
- Create an issue on GitHub
- Join our Discord community
- Email: support@trainchain.dev

---

**Built with ❤️ on Stacks blockchain**
