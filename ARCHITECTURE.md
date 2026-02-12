# System Architecture Diagram

## High-Level Overview

```
┌─────────────────────────────────────────────────────────────────────┐
│                        INVOICE AUTOMATION SYSTEM                     │
└─────────────────────────────────────────────────────────────────────┘

┌──────────────┐
│   Email      │  
│   Inbox      │  ← Incoming invoices (PDF, JPG, PNG)
│              │
└──────┬───────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────┐
│  WORKFLOW 1: Invoice Email Intake & AI Processing                    │
├──────────────────────────────────────────────────────────────────────┤
│                                                                       │
│  1. Email Trigger  →  2. Filter Attachments  →  3. Validate Sender   │
│                                                                       │
│  4. Check Document Type  →  5. OCR (if scanned)                      │
│                                                                       │
│  6. AI Extraction (Mistral/OpenAI)  →  7. Validate JSON              │
│                                                                       │
│  8. Generate Filename  →  9. Save to Cloud  →  10. Save to DB        │
│                                                                       │
└────────────────────────────┬─────────────────────────────────────────┘
                             │
                             ▼
              ┌──────────────────────────┐
              │   PostgreSQL Database    │
              │   invoice_staging table  │
              │   Status: awaiting_payment│
              └──────────┬───────────────┘
                         │
                         │ Hourly Check
                         ▼
┌──────────────────────────────────────────────────────────────────────┐
│  WORKFLOW 2: Payment Verification & Auto-Posting                     │
├──────────────────────────────────────────────────────────────────────┤
│                                                                       │
│  1. Get Pending Invoices  ←──────────┐                               │
│                                      │                               │
│  2. Get Bank Transactions  ←─────────┼── rows.com / Bank API         │
│     (rows.com, Plaid, etc.)          │                               │
│                                      │                               │
│  3. Match Payments (fuzzy matching)  │                               │
│     - Amount ±€0.50                  │                               │
│     - Supplier name                  │                               │
│     - Invoice number                 │                               │
│                                      │                               │
│  4. Mark as Paid  →  5. Map GL Account  →  6. Post to Accounting     │
│                                                                       │
│  7. Update Status: "booked"  →  8. Send Notifications                │
│                                                                       │
└────────────────────────────┬─────────────────────────────────────────┘
                             │
                             ▼
              ┌──────────────────────────┐
              │   Accounting System      │
              │   (WeFact/QB/Xero)       │
              │   Purchase Invoices      │
              └──────────────────────────┘


┌──────────────────────────────────────────────────────────────────────┐
│  WORKFLOW 3: Weekly Bank Reconciliation                              │
├──────────────────────────────────────────────────────────────────────┤
│                                                                       │
│  TRIGGER: Every Monday 08:00                                          │
│                                                                       │
│  1. Get Bank Withdrawals (last 30 days)                              │
│                                                                       │
│  2. Get All Invoices (staging + accounting system)                   │
│                                                                       │
│  3. Find Unmatched Transactions                                      │
│     - Exclude whitelisted vendors                                    │
│     - Skip small transactions                                        │
│     - Identify reasons                                               │
│                                                                       │
│  4. Generate Excel Report  →  5. Save to Cloud                       │
│                                                                       │
│  6. Send Notifications (Slack/Teams/Email)                           │
│                                                                       │
└──────────────────────────────────────────────────────────────────────┘
```

## Data Flow Diagram

```
INPUT                   PROCESSING                   OUTPUT
─────                   ──────────                   ──────

Email                   
  ↓
PDF/JPG ──────────→  Text Extraction  ──────────→  Structured Data
                     (OCR if needed)
                            ↓
                     AI Analysis
                     (Mistral AI)
                            ↓
                     JSON Schema                    
                            ↓
                     Validation                     Cloud Storage
                            ↓                             ↓
                     Database Insert               File: YYYY-MM-DD__
                            ↓                       Supplier__INV__Amt.pdf
                            │
                            └──────→ Status: awaiting_payment


Bank Feed
  ↓
Transactions ───────→  Payment Matching  ────────→  Verified Payments
                       (hourly check)
                            ↓
                     GL Categorization            Accounting System
                            ↓                             ↓
                     API Post                      Purchase Invoice
                            ↓
                     Status Update                 
                            ↓
                     Status: booked               Notifications
                                                   (Slack/Teams)


Weekly Trigger
  ↓
All Data  ──────────→  Reconciliation  ──────────→  Excel Report
Sources                Analysis                          ↓
  │                         ↓                      Cloud Storage
  ├─ Bank                Mismatch                        ↓
  ├─ Staging            Detection                   Email/Slack
  └─ Accounting              ↓                       Notification
                      Categorization
                            ↓
                      Report Generation
```

## Database Schema

```
┌─────────────────────────────────────────────────────────┐
│  invoice_staging                                        │
├─────────────────────────────────────────────────────────┤
│  id (PK)                                                │
│  supplier_name          VARCHAR(255)                    │
│  invoice_number         VARCHAR(100)                    │
│  invoice_date           DATE                            │
│  total_incl_vat         DECIMAL(10,2)                   │
│  total_excl_vat         DECIMAL(10,2)                   │
│  vat_amount             DECIMAL(10,2)                   │
│  currency               VARCHAR(3)                      │
│  iban                   VARCHAR(50)                     │
│  payment_reference      VARCHAR(255)                    │
│  confidence             DECIMAL(3,2)                    │
│  is_scanned             BOOLEAN                         │
│  status                 VARCHAR(50)                     │
│    • awaiting_payment                                   │
│    • paid                                               │
│    • booked                                             │
│    • error                                              │
│    • manual_review                                      │
│  payment_verified       BOOLEAN                         │
│  payment_date           DATE                            │
│  bank_transaction_id    VARCHAR(100)                    │
│  storage_path           TEXT                            │
│  wefact_id              VARCHAR(100)                    │
│  gl_account             VARCHAR(50)                     │
│  created_at             TIMESTAMP                       │
│  updated_at             TIMESTAMP                       │
└─────────────────────────────────────────────────────────┘
                            │
                            │ Foreign Key
                            ▼
┌─────────────────────────────────────────────────────────┐
│  supplier_gl_mapping                                    │
├─────────────────────────────────────────────────────────┤
│  id (PK)                                                │
│  supplier_name          VARCHAR(255)                    │
│  supplier_pattern       VARCHAR(255)                    │
│  gl_account             VARCHAR(50)                     │
│  account_description    VARCHAR(255)                    │
│  auto_approve           BOOLEAN                         │
└─────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────┐
│  invoice_audit_log                                      │
├─────────────────────────────────────────────────────────┤
│  id (PK)                                                │
│  invoice_id (FK)        → invoice_staging               │
│  action                 VARCHAR(100)                    │
│  old_status             VARCHAR(50)                     │
│  new_status             VARCHAR(50)                     │
│  performed_by           VARCHAR(100)                    │
│  notes                  TEXT                            │
│  created_at             TIMESTAMP                       │
└─────────────────────────────────────────────────────────┘
```

## Integration Points

```
┌──────────────────────┐
│   EXTERNAL SERVICES  │
└──────────────────────┘

Email Provider          AI Services          Bank Integration
  ↓                       ↓                      ↓
Gmail/O365          Mistral AI              rows.com
  │                 or OpenAI                or Plaid
  │                     │                        │
  ├─ IMAP Access        ├─ Chat API              ├─ Transaction API
  └─ App Password       └─ JSON Mode             └─ OAuth2


Cloud Storage        Accounting System    Notifications
  ↓                       ↓                      ↓
NextCloud           WeFact/QuickBooks     Slack/Teams
Google Drive        or Xero                 or Email
OneDrive                │                        │
S3                      ├─ REST API              ├─ Webhooks
  │                     └─ OAuth2                 └─ SMTP
  └─ WebDAV/API
```

## Security Architecture

```
┌──────────────────────────────────────────────────────┐
│  SECURITY LAYERS                                     │
├──────────────────────────────────────────────────────┤
│                                                      │
│  1. Authentication                                   │
│     • n8n: Basic Auth / OAuth2                       │
│     • Database: Encrypted connections (SSL/TLS)      │
│     • APIs: Bearer tokens / API keys                 │
│                                                      │
│  2. Data Protection                                  │
│     • Email: App-specific passwords                  │
│     • Credentials: n8n encrypted storage             │
│     • Database: Encrypted at rest                    │
│     • Cloud: EU region storage (GDPR)                │
│                                                      │
│  3. Access Control                                   │
│     • Database roles: Limited permissions            │
│     • API scopes: Minimum required access            │
│     • File permissions: Restricted directories       │
│                                                      │
│  4. Audit Trail                                      │
│     • All actions logged with timestamps             │
│     • User identification                            │
│     • Change history                                 │
│                                                      │
│  5. Compliance                                       │
│     • GDPR: EU storage, right to deletion            │
│     • Data retention: Configurable policies          │
│     • Backup: Regular encrypted backups              │
│                                                      │
└──────────────────────────────────────────────────────┘
```

## Performance Metrics

```
TARGET KPIs
═══════════

Processing Speed
────────────────
• Email to staging:        < 30 seconds
• Payment verification:    < 5 minutes
• Reconciliation report:   < 2 minutes

Accuracy
────────
• AI extraction:           ≥ 95%
• Payment matching:        ≥ 95%
• GL categorization:       ≥ 90%

Automation
──────────
• Auto-processed:          ≥ 90%
• Manual review:           < 10%
• Errors:                  < 5%

Throughput
──────────
• Invoices/day:            1000+
• Storage/month:           10 GB
• Database size:           Growing ~100 MB/month
```
