# Decentralized Clinical Trials Platform

A blockchain-powered platform for conducting transparent, secure, and patient-centric clinical trials, leveraging Clarity smart contracts on the Stacks blockchain to ensure data privacy, verifiable consent, and automated processes.

---

## Overview

The Decentralized Clinical Trials Platform consists of five main smart contracts that together create a secure, transparent, and efficient ecosystem for managing clinical trials:

1. **PatientRegistry Contract** – Manages patient registration and consent for trials.
2. **TrialManagement Contract** – Handles trial creation, milestones, and data submission.
3. **DataAccess Contract** – Controls patient data sharing and access permissions.
4. **PaymentEscrow Contract** – Automates participant payments upon milestone completion.
5. **OracleIntegration Contract** – Connects to off-chain data for trial verification and updates.

---

## Features

- **Patient-Controlled Data**: Patients own their medical data and grant/revoke access via private keys.
- **Transparent Trial Tracking**: Immutable records of trial milestones, consents, and data submissions.
- **Automated Payments**: Participants receive tokenized payments automatically upon completing trial requirements.
- **Secure Data Sharing**: Granular access control for researchers, ensuring patient privacy.
- **Global Accessibility**: Enables participation from diverse populations, reducing barriers for underserved communities.
- **Verifiable Compliance**: On-chain audit trails for regulatory oversight and trust.

---

## Smart Contracts

### PatientRegistry Contract
- Registers patients with unique blockchain identities.
- Manages consent for specific trials (grant/revoke).
- Emits events for registration and consent updates.

### TrialManagement Contract
- Creates and manages clinical trials with defined milestones.
- Tracks participant enrollment and data submissions.
- Ensures trial compliance with predefined protocols.

### DataAccess Contract
- Enables patients to grant/revoke data access to researchers.
- Encrypts sensitive data with patient-controlled keys.
- Logs all access requests and permissions on-chain.

### PaymentEscrow Contract
- Locks funds for participant payments in escrow.
- Automatically releases payments upon verified milestone completion.
- Supports refunds or reallocation if trials are canceled.

### OracleIntegration Contract
- Connects to off-chain data sources (e.g., health records, trial results).
- Verifies participant activity (e.g., data submission, visit attendance).
- Ensures secure and reliable data feeds for trial updates.

---

## Installation

1. Install [Clarinet CLI](https://docs.hiro.so/clarinet/getting-started):
   ```bash
   npm install -g @hirosystems/clarinet
   ```
2. Clone this repository:
   ```bash
   git clone https://github.com/yourusername/decentralized-clinical-trials.git
   ```
3. Navigate to the project directory:
   ```bash
   cd decentralized-clinical-trials
   ```
4. Run tests:
   ```bash
   clarinet test
   ```
5. Deploy contracts to a Stacks testnet:
   ```bash
   clarinet deploy
   ```

## Usage

Each smart contract is designed to operate independently but integrates seamlessly to form a complete decentralized clinical trials ecosystem. Refer to individual contract documentation in the `contracts/` directory for detailed function calls, parameters, and usage examples.

- **For Patients**: Register via the `PatientRegistry` contract, manage consents, and control data access.
- **For Researchers**: Use the `TrialManagement` contract to create trials and the `DataAccess` contract to request patient data.
- **For Sponsors**: Fund trials through the `PaymentEscrow` contract, with automated payouts.
- **For Auditors**: Query on-chain records for transparent trial data and compliance.

## License

MIT License