## Overview

This PR introduces two core smart contracts that form the foundation of the Technical Debt Cryptocurrency platform - a blockchain-based system for tokenizing and trading technical debt.

## Changes

### 1. Legacy Code Mining Contract (`legacy-code-mining.clar`)

A fungible token contract that generates Technical Debt Tokens (TDT) based on code complexity analysis.

**Key Features:**
- Debt token minting based on complexity scores (0-100)
- Mining difficulty adjustment as total debt increases
- Cooldown period between mining operations (144 blocks)
- Reputation system for miners
- Complete tracking of debt sources with repository and file path metadata

**Core Functions:**
- `mine-debt-tokens`: Mines new tokens based on code complexity
- `transfer-tokens`: Transfer TDT between principals
- `burn-tokens`: Remove tokens from circulation
- `get-balance`: Query token balance for any account
- `get-miner-stats`: Retrieve mining statistics and reputation

**Token Economics:**
- Base reward: 1000 tokens
- Complexity multiplier: 10x
- Dynamic difficulty adjustment at 100,000 total mined tokens
- Mining interval: ~1 day (144 blocks)

### 2. Refactor Futures Market Contract (`refactor-futures-market.clar`)

A prediction market contract enabling betting on technical debt resolution outcomes.

**Key Features:**
- Create futures contracts for specific technical debt items
- Binary betting: will refactor vs. won't refactor
- Flexible contract duration (1 week to 1 year)
- Proportional payout system based on winning pool
- Platform fees (2%) to sustain operations
- Comprehensive user statistics tracking

**Core Functions:**
- `create-futures-contract`: Create new prediction market
- `place-bet`: Stake tokens on outcome prediction
- `resolve-contract`: Settle contract after expiration
- `claim-winnings`: Claim payouts for winning positions
- `get-contract`: Query contract details
- `get-user-stats`: View user betting history and performance

**Market Mechanics:**
- Minimum stake: 100 tokens
- Payout calculation: (user_stake / winning_pool) × total_pool
- Platform fee: 2% on winnings
- Win/loss tracking for reputation

## Technical Implementation

Both contracts follow Clarity best practices:
- Proper error handling with descriptive error codes
- Read-only functions for queries
- Private helper functions for internal logic
- Comprehensive data maps for state management
- Input validation on all public functions

**Contract Stats:**
- `legacy-code-mining.clar`: 198 lines
- `refactor-futures-market.clar`: 286 lines
- Total: 484 lines of Clarity code

## Testing

All contracts pass `clarinet check` validation with only standard warnings about unchecked user input (expected for user-provided metadata).

## Use Cases

**For Developers:**
- Mine tokens by documenting technical debt
- Earn rewards based on code complexity scores
- Build reputation through consistent mining

**For Teams:**
- Create prediction markets for refactoring commitments
- Incentivize debt resolution through market mechanisms
- Track team performance via betting statistics

**For Stakeholders:**
- Quantify technical debt in token terms
- Monitor debt accumulation trends
- Assess project health through market sentiment

## Configuration Files

Updated `Clarinet.toml` to include both contracts with proper deployment configuration.

## Next Steps

Future enhancements could include:
- Integration with GitHub for automated code analysis
- Cross-contract token staking mechanisms
- Governance features for platform parameters
- Advanced analytics and reporting

---

**Co-Authored-By:** Oz <oz-agent@warp.dev>
