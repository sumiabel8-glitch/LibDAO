LibDAO is a decentralized autonomous organization (DAO) built on the Stacks blockchain that enables token-based book sharing and lending. The system allows users to deposit books, earn governance tokens, and participate in a community-driven digital library ecosystem.

## Features

### Core Functionality
- **Book Registration**: Add books to the library with metadata (title, author, ISBN, category)
- **Token-Based Governance**: Earn LIBDAO tokens for depositing books and participating
- **Book Lending**: Borrow books using tokens with configurable lending periods
- **Membership System**: Track user contributions and voting power
- **Voting Mechanism**: Vote on library policies and book additions using governance tokens

### Token Economics
- **Deposit Rewards**: Earn 100 LIBDAO tokens for each book deposited
- **Lending Cost**: Pay 10 LIBDAO tokens per lending period (7 days default)
- **Return Incentives**: Get partial refunds for timely returns
- **Governance Participation**: Use tokens for voting on library decisions

## Smart Contract Architecture

The LibDAO system consists of a single main contract that handles:

1. **User Management**: Registration and membership tracking
2. **Book Catalog**: Comprehensive book metadata and availability
3. **Token Operations**: Minting, burning, and transfers
4. **Lending Logic**: Borrowing, returning, and late fee calculations
5. **Governance**: Voting mechanisms for community decisions

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing
- Node.js for running tests

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd LibDAO

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
clarinet test
```

### Usage

1. **Register as a Member**
   - Call `register-member` to join the library
   - Provide your wallet address

2. **Deposit Books**
   - Use `add-book` to register new books
   - Earn 100 LIBDAO tokens per book
   - Books become available for lending

3. **Borrow Books**
   - Call `borrow-book` with book ID
   - Pay lending fee (10 tokens for 7 days)
   - Book is marked as borrowed

4. **Return Books**
   - Use `return-book` before due date
   - Avoid late fees and penalties
   - Maintain good borrowing status

5. **Participate in Governance**
   - Vote on library policies
   - Propose new features
   - Help shape the community

## Contract Functions

### Public Functions
- `register-member()` - Register as a library member
- `add-book(title, author, isbn, category)` - Add a new book to the library
- `borrow-book(book-id)` - Borrow an available book
- `return-book(book-id)` - Return a borrowed book
- `vote-on-proposal(proposal-id, vote)` - Vote on governance proposals

### Read-Only Functions
- `get-book-details(book-id)` - Get book information
- `get-user-balance(user)` - Check token balance
- `get-borrowed-books(user)` - List user's borrowed books
- `get-library-stats()` - Get overall library statistics

## Token Distribution

- **Total Supply**: Dynamic (minted based on book deposits)
- **Deposit Rewards**: 100 tokens per book
- **Lending Fees**: 10 tokens per lending period
- **Late Fees**: 5 additional tokens per day late

## Governance

The DAO operates on a token-weighted voting system where:
- 1 LIBDAO token = 1 vote
- Proposals require minimum quorum
- Members can propose policy changes
- Voting periods are configurable

## Development

### Testing
```bash
# Run all tests
clarinet test

# Run specific test file
clarinet test tests/libdao_test.ts
```

### Deployment
```bash
# Deploy to devnet
clarinet deploy --devnet

# Deploy to testnet
clarinet deploy --testnet
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Run tests and ensure they pass
5. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For questions and support:
- Open an issue on GitHub
- Join our Discord community
- Check the documentation at [docs.libdao.org]

## Roadmap

- [ ] Multi-language support
- [ ] NFT integration for rare books
- [ ] Cross-chain compatibility
- [ ] Mobile app development
- [ ] Author royalty system