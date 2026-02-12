# 🤖 Automated Invoice Processing & Bank Reconciliation

An intelligent n8n workflow system that automates invoice processing, payment verification, and bank reconciliation using AI and OCR technology.

![License](https://img.shields.io/badge/license-MIT-blue.svg)
![n8n](https://img.shields.io/badge/n8n-1.0+-orange.svg)
![AI](https://img.shields.io/badge/AI-Mistral-purple.svg)

## 📋 Overview

This project provides a complete automation solution for finance departments to:

- ✉️ Automatically detect and process invoices from email
- 🔍 Extract data using AI (Mistral.ai) and OCR
- 💾 Store invoices with smart naming and metadata
- 💰 Verify payments against bank transactions
- 📊 Generate weekly reconciliation reports
- 🔄 Auto-post to accounting systems (WeFact/QuickBooks/Xero)

### Key Features

- **90%+ automation rate** - Minimal manual intervention
- **95%+ AI accuracy** - Reliable data extraction
- **Smart payment matching** - Fuzzy matching with ±€0.50 tolerance
- **Complete audit trail** - Every step logged
- **GDPR compliant** - EU data storage
- **Multi-format support** - PDF, JPG, PNG, XML

## 🏗️ Architecture

```
┌─────────────┐      ┌──────────────┐      ┌───────────────┐
│   Email     │─────▶│  AI/OCR      │─────▶│   Staging     │
│   Trigger   │      │  Extraction  │      │   Database    │
└─────────────┘      └──────────────┘      └───────────────┘
                                                    │
                                                    ▼
┌─────────────┐      ┌──────────────┐      ┌───────────────┐
│  Weekly     │◀─────│   Payment    │◀─────│  Bank Feed    │
│  Reports    │      │  Verification│      │  (rows.com)   │
└─────────────┘      └──────────────┘      └───────────────┘
                            │
                            ▼
                    ┌──────────────┐
                    │  Accounting  │
                    │  System API  │
                    └──────────────┘
```

## 🚀 Quick Start

### Prerequisites

- **n8n** (self-hosted or cloud) - version 1.0+
- **PostgreSQL** or **MySQL** database
- **Email account** (IMAP enabled)
- **AI API key** (Mistral.ai or OpenAI)
- **Cloud storage** (optional - NextCloud/Google Drive/OneDrive)
- **Bank integration** (rows.com or similar)

### Installation

1. **Clone this repository**
```bash
git clone https://github.com/yourusername/invoice-automation.git
cd invoice-automation
```

2. **Set up the database**
```bash
psql -U your_user -d your_database -f database/schema.sql
```

3. **Import n8n workflows**

In n8n UI:
- Settings → Import Workflow
- Import each JSON file from `/workflows/` directory:
  - `1-invoice-email-intake.json`
  - `2-payment-verification.json`
  - `3-weekly-reconciliation.json`

4. **Configure credentials in n8n**

You'll need to set up:
- Email (IMAP) credentials
- Database connection
- Mistral.ai API key (or OpenAI)
- Cloud storage credentials
- Accounting system API credentials
- Slack/Teams webhook (for notifications)

5. **Activate workflows**

Enable each workflow in n8n interface.

## ⚙️ Configuration

### Email Settings

Update the Email Trigger node:
```javascript
{
  "mailbox": "INBOX",
  "email": "finance@yourcompany.com",
  "pollInterval": "every 1 minute"
}
```

### Known Suppliers List

Edit the "Validate Sender" node to add your suppliers:
```javascript
const knownSuppliers = [
  'your-supplier.com',
  'another-vendor.com',
  'trusted-partner.com'
];
```

### GL Account Mapping

Update `supplier_gl_mapping` table or edit "Map GL Account" node:
```javascript
const glAccountMapping = {
  'microsoft': '4410',    // Software
  'amazon': '4500',       // Infrastructure
  'office-supplier': '6400',  // Office Supplies
  // Add your mappings
};
```

### Payment Matching Tolerance

Adjust in "Match Payments" node:
```javascript
const amountMatch = Math.abs(txAmount - amount) <= 0.50; // €0.50 tolerance
```

## 📊 Workflow Details

### 1. Invoice Email Intake & AI Processing

**Trigger:** Real-time email monitoring  
**Frequency:** Continuous  
**Purpose:** Extract and validate invoice data

**Steps:**
1. Monitor incoming emails
2. Filter for valid attachments (PDF, JPG, PNG, XML)
3. Validate sender domain
4. Check document type (digital vs scanned)
5. Apply OCR if needed
6. Extract data with AI
7. Validate extracted JSON
8. Generate structured filename
9. Save to cloud storage
10. Insert into staging database
11. Send notifications

**Sample Filename:**
```
2025-10-31__Amazon-Web-Services__INV-2024-12345__1234.56.pdf
```

### 2. Payment Verification & Auto-Posting

**Trigger:** Scheduled (hourly)  
**Frequency:** Every hour  
**Purpose:** Match invoices with bank payments and auto-post

**Steps:**
1. Fetch pending invoices from staging
2. Retrieve recent bank transactions
3. Match payments (amount + description)
4. Mark matched invoices as "paid"
5. Map supplier to GL account
6. Post to accounting system
7. Update status to "booked"
8. Send success notifications
9. Alert for manual review if needed

**Matching Logic:**
- Amount tolerance: ±€0.50
- Description matching: Supplier name OR invoice number OR payment reference
- Fuzzy matching for supplier names

### 3. Weekly Bank Reconciliation

**Trigger:** Scheduled (cron)  
**Frequency:** Every Monday at 08:00  
**Purpose:** Identify unmatched bank withdrawals

**Steps:**
1. Fetch bank withdrawals (last 30 days)
2. Get all invoices from staging + accounting system
3. Find unmatched transactions
4. Exclude whitelisted subscriptions
5. Generate Excel report
6. Save to cloud storage
7. Send Teams/Slack notification
8. Email finance team

**Report Includes:**
- Date and amount of unmatched transactions
- Supplier/counterparty
- Reason for mismatch
- Suggested action

## 🗄️ Database Schema

### invoice_staging Table

| Column | Type | Description |
|--------|------|-------------|
| id | SERIAL | Primary key |
| supplier_name | VARCHAR(255) | Supplier name |
| invoice_number | VARCHAR(100) | Invoice number |
| invoice_date | DATE | Invoice date |
| total_incl_vat | DECIMAL(10,2) | Total amount including VAT |
| status | VARCHAR(50) | awaiting_payment / paid / booked |
| confidence | DECIMAL(3,2) | AI extraction confidence (0.00-1.00) |
| storage_path | TEXT | Cloud storage path |
| wefact_id | VARCHAR(100) | Accounting system ID |
| created_at | TIMESTAMP | Record creation time |

**Full schema:** See `database/schema.sql`

## 🔧 Customization

### Add Custom Validation Rules

Edit the "Validate Extraction" node:
```javascript
// Add custom validation
if (invoiceData.total_incl_vat > 10000) {
  return [{ json: {
    status: 'requires_approval',
    reason: 'High-value invoice requires manager approval'
  }}];
}
```

### Change AI Provider

Replace Mistral.ai node with OpenAI:
```javascript
// In AI Invoice Extraction node
{
  "model": "gpt-4",
  "temperature": 0.1,
  "response_format": { "type": "json_object" }
}
```

### Add Additional Notifications

Add webhook nodes for:
- Discord
- Microsoft Teams
- Email
- SMS (Twilio)
- Telegram

### Modify Report Format

Edit "Prepare Excel Report" node to customize:
- Column order
- Formatting
- Additional sheets
- Charts/summaries

## 📈 Expected Results

| KPI | Target |
|-----|--------|
| Automatic invoice processing | ≥ 90% |
| AI recognition accuracy | ≥ 95% |
| GL account classification | ≥ 90% |
| Unresolved mismatches | < 5% weekly |
| Auto-posting speed | ≥ 90% within 24h |
| Complete audit trail | 100% |

## 🛡️ Security & Compliance

### GDPR Compliance

- All data stored within EU (configure cloud storage accordingly)
- Complete audit trail with timestamps
- Data retention policies configurable
- Right to deletion supported

### Security Best Practices

- Store credentials in n8n's secure credential storage
- Use environment variables for sensitive data
- Enable 2FA on all connected services
- Regular backup of database
- Monitor webhook endpoints
- Implement rate limiting

### Access Control

```sql
-- Create read-only user for reporting
CREATE USER reporting_user WITH PASSWORD 'secure_password';
GRANT SELECT ON ALL TABLES IN SCHEMA public TO reporting_user;
```

## 🐛 Troubleshooting

### Common Issues

**Issue: Invoices not being detected**
- Check email IMAP settings
- Verify attachment file types
- Review email trigger logs

**Issue: AI extraction failing**
- Check API key validity
- Verify PDF contains text (not image-only)
- Review OCR node configuration
- Check token limits

**Issue: Payments not matching**
- Adjust tolerance threshold
- Review bank transaction description format
- Add fuzzy matching patterns
- Check date range

**Issue: GL account always 9999**
- Update supplier_gl_mapping table
- Review supplier name matching logic
- Add new patterns to mapping

### Debug Mode

Enable debug mode in n8n to see detailed execution logs:
```
Settings → Executions → Save manual executions → ON
Settings → Executions → Save execution progress → ON
```

## 📚 Additional Resources

### n8n Documentation
- [Official Documentation](https://docs.n8n.io)
- [Community Forum](https://community.n8n.io)
- [Node Reference](https://docs.n8n.io/nodes/)

### AI/OCR Services
- [Mistral AI](https://mistral.ai/news/mistral-large-2407/)
- [OpenAI GPT-4](https://platform.openai.com/docs/)
- [Google Cloud Vision](https://cloud.google.com/vision/docs/ocr)
- [Tesseract OCR](https://github.com/tesseract-ocr/tesseract)

### Banking APIs
- [Rows.com](https://rows.com)
- [Plaid](https://plaid.com)
- [TrueLayer](https://truelayer.com)

## 🤝 Contributing

Contributions are welcome! Please:

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests if applicable
5. Submit a pull request

## 📝 License

This project is licensed under the MIT License - see LICENSE file for details.

## 🙏 Acknowledgments

- n8n community for workflow automation platform
- Mistral AI for intelligent data extraction
- All open-source contributors

## 📧 Support

For questions or issues:
- Open a GitHub issue
- Join the [n8n community](https://community.n8n.io)
- Contact: your-email@example.com

## 🗺️ Roadmap

### Phase 2 (Future Enhancements)
- [ ] Payment batch integration
- [ ] Expense management module
- [ ] Multi-currency support
- [ ] Mobile app for approvals
- [ ] Advanced analytics dashboard
- [ ] Machine learning for GL categorization
- [ ] Integration with more accounting systems
- [ ] Historical data migration tools

---

**Built with ❤️ using n8n, AI, and automation magic**
