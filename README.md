# 🎓 Crypto Tuition Payment Gateway
A decentralized smart contract built on the Stacks blockchain that enables students to pay their tuition fees directly using STX or BTC cryptocurrencies.

## 🚀 Features

- **💰 Multi-Currency Support**: Accept payments in STX and BTC
- **🏫 Student Management**: Register and manage student accounts
- **📊 Fee Structure**: Flexible fee configuration per program and semester
- **📅 Late Fee Handling**: Automatic late fee calculation based on due dates
- **💳 Partial Payments**: Support for installment payments
- **🔒 Secure Withdrawals**: Contract owner can withdraw collected funds
- **📈 Analytics**: Track payment totals and semester statistics
- **⏸️ Emergency Controls**: Contract pause functionality

## 🛠️ Smart Contract Functions

### 👨‍💼 Owner Functions

- `register-student`: Register a new student with their details
- `add-student`: Add student with specific wallet address
- `deactivate-student`: Deactivate a student account
- `set-fee-structure`: Configure fees for programs and semesters
- `record-btc-payment`: Record manual BTC payment
- `withdraw-funds`: Withdraw specific amount from contract
- `withdraw-all-funds`: Withdraw all collected funds
- `toggle-contract-pause`: Pause/unpause contract operations
- `set-current-semester`: Set the current active semester

### 🎓 Student Functions

- `pay-tuition-stx`: Pay full tuition fee in STX
- `make-partial-payment-stx`: Make partial payment in STX

### 📊 Read-Only Functions

- `get-student-info`: Get student details by ID
- `get-student-by-address`: Get student info by wallet address
- `get-fee-structure`: Get fee structure for program/semester
- `get-student-payment`: Get payment status for student/semester
- `calculate-total-fee`: Calculate total fee including late charges
- `is-payment-overdue`: Check if payment is overdue
- `get-student-outstanding-balance`: Get remaining balance
- `get-student-payment-status`: Get payment status (PAID/PARTIAL/UNPAID)
- `get-contract-balance`: Get total contract balance
- `get-total-students`: Get total number of students
- `get-total-fees-collected`: Get total fees collected
- `get-semester-totals`: Get totals for specific semester

## 📋 Usage Instructions

### 1. Deploy Contract
```bash
clarinet deploy
```

### 2. Register Students
```javascript
// Register a student (owner only)
await contractCall({
  contractName: "crypto-tuition-payment-gateway",
  functionName: "add-student",
  functionArgs: [
    principalCV("SP1STUDENT123..."),
    stringAsciiCV("John Doe"),
    stringAsciiCV("john.doe@university.edu"),
    stringAsciiCV("Computer Science")
  ]
});
```

### 3. Set Fee Structure
```javascript
// Set fees for a program and semester
await contractCall({
  contractName: "crypto-tuition-payment-gateway",
  functionName: "set-fee-structure",
  functionArgs: [
    stringAsciiCV("Computer Science"),
    uintCV(1), // Semester 1
    uintCV(5000000), // 5 STX fee
    uintCV(1000000), // Due date (block height)
    uintCV(500000) // Late fee (0.5 STX)
  ]
});
```

### 4. Pay Tuition
```javascript
// Student pays full tuition in STX
await contractCall({
  contractName: "crypto-tuition-payment-gateway",
  functionName: "pay-tuition-stx",
  functionArgs: [
    uintCV(1) // Semester 1
  ]
});

// Or make partial payment
await contractCall({
  contractName: "crypto-tuition-payment-gateway",
  functionName: "make-partial-payment-stx",
  functionArgs: [
    uintCV(1), // Semester 1
    uintCV(2000000) // 2 STX partial payment
  ]
});
```

### 5. Record BTC Payment
```javascript
// Owner records BTC payment manually
await contractCall({
  contractName: "crypto-tuition-payment-gateway",
  functionName: "record-btc-payment",
  functionArgs: [
    uintCV(1), // Student ID
    uintCV(1), // Semester
    uintCV(5000000), // Amount in microSTX equivalent
    stringAsciiCV("1A1zP1eP5QGefi2DMPTfTL5SLmv7DivfNa") // BTC transaction ID
  ]
});
```


## 💎 Error Codes

- `u100`: Owner only function
- `u101`: Not found
- `u102`: Already exists
- `u103`: Insufficient funds
- `u104`: Invalid amount
- `u105`: Payment failed
- `u106`: Already paid
- `u107`: Invalid semester
- `u108`: Withdrawal failed

## 🔒 Security Features

- **Owner Access Control**: Critical functions restricted to contract owner
- **Input Validation**: All inputs are validated before processing
- **Overflow Protection**: Safe arithmetic operations
- **Emergency Pause**: Contract can be paused in emergencies
- **Withdrawal Controls**: Secure fund withdrawal mechanisms

## 🌟 Benefits

- **🚀 Fast Transactions**: Quick payment processing on Stacks
- **💸 Low Fees**: Minimal transaction costs
- **🔗 Transparent**: All transactions recorded on blockchain
- **🛡️ Secure**: Built-in security features and access controls
- **🌍 Global**: Accept payments from anywhere in the world
- **📱 Easy Integration**: Simple API for educational platforms

## 📊 Analytics & Reporting

Track important metrics:
- Total students enrolled
- Total fees collected
- Semester-wise totals
- Payment history
- Outstanding balances
- Payment status tracking

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📄 License

This project is licensed under the MIT License - see the LICENSE file for details.
