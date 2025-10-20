# Kindle – Transparent Charity Donation Platform

## Overview

**Kindle** is a **Clarity-based charity donation smart contract** that ensures transparent fundraising, milestone verification, and secure disbursement of funds. The contract enables donors, organizers, and administrators to interact in a trustless, auditable environment—automating donation collection, milestone progress tracking, and conditional withdrawals.

Each charity campaign progresses through **milestones** verified by the platform admin, and funds can only be withdrawn upon verification. The system also deducts a small **platform fee** to sustain the platform.

---

## Key Features

* **Charity Registration:** Organizers can register verified charity campaigns with a fundraising target and duration.
* **Donations:** Users can donate STX to any active charity campaign, anonymously or publicly.
* **Milestone Tracking:** Organizers define milestones tied to specific funding goals; these are verified before fund release.
* **Verification System:** Admin verifies both charities and milestones before withdrawals are permitted.
* **Withdrawals with Fees:** Organizers can withdraw verified milestone funds; the contract auto-deducts a platform fee.
* **Transparency Tools:** Donors can view detailed donation histories, milestone statuses, and campaign progress.

---

## Data Structures

### Maps

| Map                   | Description                                                                     |
| --------------------- | ------------------------------------------------------------------------------- |
| `charities`           | Stores information about each charity campaign.                                 |
| `donations`           | Tracks donor contributions to specific campaigns.                               |
| `donation-history`    | Records individual donation transactions with timestamps and optional messages. |
| `charity-milestones`  | Holds milestone details including target amounts and verification evidence.     |
| `milestone-votes`     | Placeholder for future decentralized milestone voting support.                  |
| `charity-withdrawals` | Tracks withdrawal amounts and timestamps for each charity.                      |
| `donation-counters`   | Maintains the total number of donations per charity.                            |

### Variables

* `charity-counter`: Tracks the total number of charities created.
* `admin`: Contract administrator (set to deployer).
* `platform-fee`: Default 2.5% fee on withdrawals.

### Constants

Defines charity statuses (`ACTIVE`, `PAUSED`, `COMPLETED`, `SUSPENDED`) and milestone states (`PENDING`, `VERIFIED`, `DISPUTED`).

---

## Core Functions

### Charity Lifecycle

* **`register-charity`**
  Registers a new charity campaign with a target amount, description, and duration.

* **`update-charity-status`**
  Allows the organizer or admin to pause, resume, or complete a campaign.

* **`verify-charity`** *(Admin only)*
  Marks a charity as verified, confirming its legitimacy.

---

### Donations

* **`donate`**
  Enables anyone to donate STX to an active campaign. Supports anonymous donations and donor messages.
  Each donation updates:

  * `charities.raised-amount`
  * `donations` map
  * `donation-history` map
  * `donation-counters`

---

### Milestones

* **`add-milestone`**
  Organizers can define milestones with funding thresholds.

* **`submit-milestone-evidence`**
  Organizer uploads evidence (e.g., progress reports, receipts) for milestone review.

* **`verify-milestone`** *(Admin only)*
  Admin verifies milestones after reviewing evidence.

---

### Withdrawals

* **`withdraw-funds`**
  Organizer withdraws funds only after milestone verification.
  Automatically splits:

  * **Charity amount:** Sent to organizer
  * **Platform fee:** Sent to admin

---

## Read-Only Functions

| Function                  | Description                                                                         |
| ------------------------- | ----------------------------------------------------------------------------------- |
| `get-charity`             | Fetches all stored details about a charity campaign.                                |
| `get-donation`            | Retrieves a donor’s contribution details for a specific campaign.                   |
| `get-donation-history`    | Returns individual donation record details.                                         |
| `get-milestone`           | Displays milestone information including verification status and evidence.          |
| `get-charity-withdrawals` | Shows total withdrawn funds and last withdrawal block height.                       |
| `get-charity-count`       | Returns the total number of registered charities.                                   |
| `get-platform-fee`        | Returns the current platform fee percentage.                                        |
| `get-charity-progress`    | Calculates progress metrics like percentage raised, remaining funds, and time left. |
| `can-withdraw-funds`      | Checks if a milestone’s conditions are met for withdrawal.                          |

---

## Error Codes

| Code    | Description         |
| ------- | ------------------- |
| `u1700` | Charity not found   |
| `u1701` | Unauthorized access |
| `u1702` | Insufficient funds  |
| `u1703` | Campaign has ended  |
| `u1704` | Invalid amount      |
| `u1705` | Milestone not found |
| `u1706` | Already verified    |
| `u1707` | Funds locked        |

---

## Contract Summary

| Parameter         | Value                                               |
| ----------------- | --------------------------------------------------- |
| **Contract Name** | Kindle                                              |
| **Language**      | Clarity                                             |
| **Version**       | 1.0.0                                               |
| **Purpose**       | Transparent charity donation and milestone tracking |
| **Fee**           | 2.5% of withdrawn funds                             |
| **Admin Role**    | Contract deployer (platform controller)             |

---

## Example Workflow

1. **Organizer:** Registers charity with a fundraising target and milestones.
2. **Donors:** Contribute STX to the campaign.
3. **Organizer:** Submits evidence when a milestone goal is reached.
4. **Admin:** Reviews and verifies the milestone.
5. **Organizer:** Withdraws milestone funds (minus platform fee).
6. **Public:** Views donations, progress, and transparency metrics on-chain.

---

## Security and Integrity

* All transactions are **on-chain and verifiable**.
* Withdrawals are **restricted to verified milestones**.
* Admin-controlled verification prevents misuse.
* Platform fee ensures sustainable operation.
