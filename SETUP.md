# 🚀 Step-by-Step Setup Guide

This guide will walk you through setting up the invoice automation system from scratch.

## Table of Contents

1. [Prerequisites](#prerequisites)
2. [Environment Setup](#environment-setup)
3. [Database Setup](#database-setup)
4. [n8n Installation](#n8n-installation)
5. [Workflow Configuration](#workflow-configuration)
6. [Service Integration](#service-integration)
7. [Testing](#testing)
8. [Going Live](#going-live)

---

## Prerequisites

### Required Services

- [ ] **n8n instance** (self-hosted or cloud)
  - Cloud: [n8n.cloud](https://n8n.cloud) (easiest)
  - Self-hosted: Docker or npm installation
  
- [ ] **PostgreSQL database** (version 12+)
  - Can use managed service (AWS RDS, Google Cloud SQL, etc.)
  - Or self-hosted
  
- [ ] **Email account with IMAP**
  - Gmail (recommended - create app-specific password)
  - Microsoft 365
  - Any IMAP-enabled email

- [ ] **AI API Key**
  - [Mistral AI](https://console.mistral.ai/) (recommended, free tier available)
  - Or [OpenAI](https://platform.openai.com/)

### Optional but Recommended

- [ ] Cloud storage (NextCloud, Google Drive, OneDrive, or S3)
- [ ] Notification service (Slack, Teams, or Discord)
- [ ] Bank feed integration (rows.com or Plaid)

---

## Environment Setup

### 1. Clone the Repository

```bash
git clone https://github.com/yourusername/invoice-automation.git
cd invoice-automation
```

### 2. Configure Environment Variables

```bash
# Copy template
cp .env.template .env

# Edit with your values
nano .env  # or use your preferred editor
```

Fill in at minimum:
- Database credentials
- Email credentials
- AI API key
- Storage paths

---

## Database Setup

### Option A: Local PostgreSQL

1. **Install PostgreSQL**
```bash
# Ubuntu/Debian
sudo apt update
sudo apt install postgresql postgresql-contrib

# macOS
brew install postgresql
brew services start postgresql

# Windows
# Download from https://www.postgresql.org/download/windows/
```

2. **Create Database**
```bash
# Connect to PostgreSQL
sudo -u postgres psql

# In PostgreSQL prompt
CREATE DATABASE invoice_automation;
CREATE USER invoice_user WITH ENCRYPTED PASSWORD 'your_secure_password';
GRANT ALL PRIVILEGES ON DATABASE invoice_automation TO invoice_user;
\q
```

3. **Import Schema**
```bash
psql -U invoice_user -d invoice_automation -f database/schema.sql
```

### Option B: Cloud Database

1. **Create managed database** on:
   - AWS RDS
   - Google Cloud SQL
   - Azure Database
   - DigitalOcean Managed Databases

2. **Import schema** via cloud console or psql

3. **Update .env** with connection details

### Verify Database

```bash
psql -U invoice_user -d invoice_automation

# Check tables
\dt

# Should see:
# - invoice_staging
# - supplier_gl_mapping
# - invoice_audit_log
```

---

## n8n Installation

### Option A: n8n Cloud (Easiest)

1. Sign up at [n8n.cloud](https://n8n.cloud)
2. Create a new instance
3. Skip to [Workflow Configuration](#workflow-configuration)

### Option B: Docker (Recommended for Self-Hosting)

1. **Install Docker**
```bash
# Ubuntu
curl -fsSL https://get.docker.com -o get-docker.sh
sudo sh get-docker.sh

# macOS/Windows: Download Docker Desktop
```

2. **Create docker-compose.yml**
```yaml
version: '3'
services:
  n8n:
    image: n8nio/n8n
    restart: always
    ports:
      - "5678:5678"
    environment:
      - N8N_BASIC_AUTH_ACTIVE=true
      - N8N_BASIC_AUTH_USER=admin
      - N8N_BASIC_AUTH_PASSWORD=change_this_password
      - WEBHOOK_URL=https://your-domain.com/
    volumes:
      - n8n_data:/home/node/.n8n
volumes:
  n8n_data:
```

3. **Start n8n**
```bash
docker-compose up -d
```

4. **Access n8n**
```
http://localhost:5678
```

### Option C: npm Installation

```bash
# Install globally
npm install n8n -g

# Run n8n
n8n start --tunnel
```

---

## Workflow Configuration

### 1. Import Workflows

1. **Open n8n** interface
2. Click **"Workflows"** in sidebar
3. Click **"Import from File"**
4. Import each workflow:
   - `workflows/1-invoice-email-intake.json`
   - `workflows/2-payment-verification.json`
   - `workflows/3-weekly-reconciliation.json`

### 2. Set Up Credentials

For each workflow, configure:

#### Database Credentials
1. Click on any database node
2. Click **"Create New"** credential
3. Enter your PostgreSQL details from .env
4. Test connection

#### Email Credentials (IMAP)
1. Click on Email Trigger node
2. Create new IMAP credential
3. For Gmail:
   - Email: your-email@gmail.com
   - Password: [App-specific password](https://support.google.com/accounts/answer/185833)
   - Host: imap.gmail.com
   - Port: 993
   - Enable SSL/TLS

#### Mistral AI Credentials
1. Get API key from [Mistral Console](https://console.mistral.ai/)
2. In n8n, create HTTP Header Auth credential
3. Header Name: `Authorization`
4. Header Value: `Bearer YOUR_API_KEY`

#### Cloud Storage Credentials
Choose one:
- **NextCloud**: Username + Password
- **Google Drive**: OAuth2 (follow n8n prompts)
- **OneDrive**: OAuth2
- **S3**: Access Key + Secret

#### Slack/Teams Webhook
1. Create webhook in Slack/Teams
2. Paste URL in HTTP Request nodes
3. No authentication needed

### 3. Update Node Configurations

#### Update Known Suppliers List
In **"Validate Sender"** node:
```javascript
const knownSuppliers = [
  'yoursupp lier.com',  // Add your actual suppliers
  'vendor.com',
  'partner.com'
];
```

#### Update GL Account Mapping
In **"Map GL Account"** node:
```javascript
const glAccountMapping = {
  'your-supplier': '4100',  // Add your GL codes
  'microsoft': '4410',
  'amazon': '4500'
};
```

Or update the database:
```sql
INSERT INTO supplier_gl_mapping (supplier_name, supplier_pattern, gl_account, account_description)
VALUES ('Your Supplier', '%your-supplier%', '4100', 'IT Services');
```

#### Update File Paths
Update storage paths in nodes to match your structure:
```javascript
path: "/Finance/Inbox/{{ $now.toFormat('yyyy') }}/{{ $now.toFormat('MM') }}/"
```

---

## Service Integration

### Bank Integration (rows.com)

1. **Sign up** at [rows.com](https://rows.com)
2. Create spreadsheet with bank transactions
3. Get API key from Settings
4. **Update workflow nodes:**
   - Spreadsheet ID
   - Table name
   - API key

**Expected columns:**
- `date` (YYYY-MM-DD)
- `amount` (negative for withdrawals)
- `description`
- `counterparty`
- `transaction_id`

### Accounting System Integration

#### WeFact API
1. Get API key from WeFact settings
2. Update credential in "Post to Accounting System" node
3. Test with sample invoice

#### Alternative: QuickBooks/Xero
Replace "Post to Accounting System" node with OAuth2 node:
- QuickBooks: Use n8n QuickBooks node
- Xero: Use n8n Xero node

---

## Testing

### 1. Test Database Connection

```sql
-- Insert test invoice
INSERT INTO invoice_staging (
    supplier_name, invoice_number, invoice_date,
    total_incl_vat, status, confidence
) VALUES (
    'Test Supplier', 'TEST-001', CURRENT_DATE,
    100.00, 'awaiting_payment', 0.95
);

-- Verify
SELECT * FROM invoice_staging WHERE invoice_number = 'TEST-001';
```

### 2. Test Email Workflow

1. **Send test email** to your finance inbox:
   - Subject: "Invoice TEST-001"
   - Attach sample PDF invoice
   
2. **Monitor n8n execution**
   - Go to Executions
   - Watch workflow run
   - Check for errors

3. **Verify results:**
   - Check database for new record
   - Check cloud storage for saved file
   - Verify notification received

### 3. Test Payment Verification

1. **Add test bank transaction** in rows.com:
   - Amount: -100.00
   - Description: "Test Supplier INV TEST-001"
   - Date: today

2. **Run "Payment Verification" workflow** manually

3. **Verify:**
   - Invoice marked as "paid"
   - Posted to accounting system
   - Notification sent

### 4. Test Reconciliation Report

1. **Run "Weekly Reconciliation" workflow** manually

2. **Check:**
   - Excel report generated
   - Report saved to cloud
   - Notification sent

---

## Going Live

### Pre-Launch Checklist

- [ ] All credentials tested and working
- [ ] Database backup configured
- [ ] Test emails processed successfully
- [ ] Payment matching works correctly
- [ ] Reports generate without errors
- [ ] Notifications reach correct channels
- [ ] GL account mappings complete
- [ ] Supplier whitelist updated
- [ ] Error handling tested

### Activation Steps

1. **Enable all workflows** in n8n

2. **Set email to production** address
   - Update Email Trigger node
   - Change from test to production inbox

3. **Configure schedule triggers**
   - Payment verification: Every 1 hour
   - Reconciliation: Monday 08:00

4. **Monitor for first week**
   - Check executions daily
   - Review any errors
   - Adjust matching logic if needed

5. **Fine-tune settings**
   - Adjust confidence threshold
   - Update supplier mappings
   - Refine GL categorization

### Monitoring

**Daily:**
- Check execution logs
- Review flagged invoices
- Verify notifications

**Weekly:**
- Review reconciliation report
- Update supplier mappings
- Check success rates

**Monthly:**
- Database performance
- Storage usage
- API usage/costs
- Accuracy metrics

---

## Troubleshooting

### Email Not Triggering

**Problem:** Invoices not being detected

**Solutions:**
1. Check IMAP credentials
2. Verify folder name (INBOX vs Inbox)
3. Check n8n execution log
4. Test with manual execution

```bash
# Test IMAP connection
telnet imap.gmail.com 993
```

### AI Extraction Failing

**Problem:** JSON parsing errors

**Solutions:**
1. Check API key validity
2. Verify PDF is text-based
3. Try with different invoice
4. Check API quotas

```javascript
// Debug: Log raw AI response
console.log($json.response);
```

### Payment Not Matching

**Problem:** Valid payments showing as unmatched

**Solutions:**
1. Check amount tolerance
2. Verify description format
3. Add fuzzy matching
4. Review bank feed data

```javascript
// Debug matching logic
console.log('Invoice amount:', invoiceAmount);
console.log('Bank amount:', bankAmount);
console.log('Description:', description);
```

### Database Connection Issues

**Problem:** "Connection refused" errors

**Solutions:**
1. Verify database is running
2. Check firewall rules
3. Confirm credentials
4. Test connection from n8n host

```bash
# Test database connection
psql -h your-db-host -U invoice_user -d invoice_automation
```

---

## Support

For help:
1. Check execution logs in n8n
2. Review database records
3. Search [n8n community](https://community.n8n.io)
4. Open GitHub issue

---

## Next Steps

Once live:
- [ ] Set up daily monitoring
- [ ] Create dashboard (Power BI/Tableau)
- [ ] Document any customizations
- [ ] Train finance team
- [ ] Plan Phase 2 features

**Congratulations! Your invoice automation is now live! 🎉**
