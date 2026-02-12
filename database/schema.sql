-- Invoice Staging Database Schema
-- PostgreSQL / MySQL compatible

CREATE TABLE IF NOT EXISTS invoice_staging (
    id SERIAL PRIMARY KEY,
    
    -- Invoice Details
    supplier_name VARCHAR(255) NOT NULL,
    supplier_vat VARCHAR(50),
    invoice_number VARCHAR(100) NOT NULL,
    invoice_date DATE NOT NULL,
    
    -- Amounts
    total_incl_vat DECIMAL(10, 2) NOT NULL,
    total_excl_vat DECIMAL(10, 2),
    vat_amount DECIMAL(10, 2),
    currency VARCHAR(3) DEFAULT 'EUR',
    
    -- Payment Info
    iban VARCHAR(50),
    payment_reference VARCHAR(255),
    
    -- AI & Processing
    confidence DECIMAL(3, 2), -- 0.00 to 1.00
    is_scanned BOOLEAN DEFAULT FALSE,
    document_type VARCHAR(50), -- 'digital' or 'scanned'
    
    -- Status Tracking
    status VARCHAR(50) DEFAULT 'awaiting_payment', 
    -- Possible values: 'awaiting_payment', 'paid', 'booked', 'error', 'manual_review'
    payment_verified BOOLEAN DEFAULT FALSE,
    payment_date DATE,
    bank_transaction_id VARCHAR(100),
    
    -- Storage
    storage_path TEXT,
    json_metadata_path TEXT,
    
    -- Integration
    wefact_id VARCHAR(100),
    gl_account VARCHAR(50),
    posted_at TIMESTAMP,
    
    -- Source
    sender_email VARCHAR(255),
    email_subject TEXT,
    email_received_at TIMESTAMP,
    
    -- Audit
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    processed_by VARCHAR(100) DEFAULT 'n8n-automation',
    
    -- Indexes for performance
    CONSTRAINT unique_invoice UNIQUE (supplier_name, invoice_number, invoice_date)
);

-- Index for common queries
CREATE INDEX idx_status ON invoice_staging(status);
CREATE INDEX idx_payment_verified ON invoice_staging(payment_verified);
CREATE INDEX idx_invoice_date ON invoice_staging(invoice_date);
CREATE INDEX idx_supplier_name ON invoice_staging(supplier_name);
CREATE INDEX idx_created_at ON invoice_staging(created_at);

-- Supplier GL Account Mapping Table
CREATE TABLE IF NOT EXISTS supplier_gl_mapping (
    id SERIAL PRIMARY KEY,
    supplier_name VARCHAR(255) UNIQUE NOT NULL,
    supplier_pattern VARCHAR(255), -- For fuzzy matching
    gl_account VARCHAR(50) NOT NULL,
    account_description VARCHAR(255),
    auto_approve BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Insert default GL mappings
INSERT INTO supplier_gl_mapping (supplier_name, supplier_pattern, gl_account, account_description) VALUES
('Microsoft', '%microsoft%', '4410', 'Software & Subscriptions'),
('Google', '%google%', '4420', 'Cloud Services'),
('Amazon', '%amazon%', '4500', 'IT Infrastructure'),
('Apple', '%apple%', '4410', 'Software & Hardware'),
('Unknown', '%', '9999', 'Unknown Expenses - Requires Review')
ON CONFLICT (supplier_name) DO NOTHING;

-- Audit Log Table
CREATE TABLE IF NOT EXISTS invoice_audit_log (
    id SERIAL PRIMARY KEY,
    invoice_id INTEGER REFERENCES invoice_staging(id),
    action VARCHAR(100) NOT NULL,
    old_status VARCHAR(50),
    new_status VARCHAR(50),
    performed_by VARCHAR(100),
    notes TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Create trigger to update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ language 'plpgsql';

CREATE TRIGGER update_invoice_staging_updated_at BEFORE UPDATE
    ON invoice_staging FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_supplier_gl_mapping_updated_at BEFORE UPDATE
    ON supplier_gl_mapping FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- Views for reporting

-- Pending Invoices View
CREATE OR REPLACE VIEW v_pending_invoices AS
SELECT 
    id,
    supplier_name,
    invoice_number,
    invoice_date,
    total_incl_vat,
    status,
    CURRENT_DATE - invoice_date AS days_pending,
    created_at
FROM invoice_staging
WHERE status = 'awaiting_payment'
ORDER BY invoice_date DESC;

-- Monthly Summary View
CREATE OR REPLACE VIEW v_monthly_summary AS
SELECT 
    DATE_TRUNC('month', invoice_date) AS month,
    COUNT(*) AS total_invoices,
    SUM(total_incl_vat) AS total_amount,
    COUNT(CASE WHEN status = 'booked' THEN 1 END) AS booked_count,
    COUNT(CASE WHEN status = 'awaiting_payment' THEN 1 END) AS pending_count,
    AVG(confidence) AS avg_confidence
FROM invoice_staging
GROUP BY DATE_TRUNC('month', invoice_date)
ORDER BY month DESC;

-- Supplier Summary View
CREATE OR REPLACE VIEW v_supplier_summary AS
SELECT 
    supplier_name,
    COUNT(*) AS invoice_count,
    SUM(total_incl_vat) AS total_spent,
    AVG(confidence) AS avg_confidence,
    MAX(invoice_date) AS last_invoice_date,
    COUNT(CASE WHEN status = 'booked' THEN 1 END) AS auto_processed_count
FROM invoice_staging
GROUP BY supplier_name
ORDER BY total_spent DESC;

-- Comments
COMMENT ON TABLE invoice_staging IS 'Staging table for invoice processing before posting to accounting system';
COMMENT ON COLUMN invoice_staging.confidence IS 'AI extraction confidence score (0.00 to 1.00)';
COMMENT ON COLUMN invoice_staging.status IS 'Processing status: awaiting_payment, paid, booked, error, manual_review';
COMMENT ON COLUMN invoice_staging.gl_account IS 'General Ledger account code for expense categorization';
