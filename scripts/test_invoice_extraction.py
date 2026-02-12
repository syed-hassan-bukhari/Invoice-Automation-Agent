#!/usr/bin/env python3
"""
Invoice Extraction Test Script

This script tests the AI invoice extraction independently of n8n.
Useful for debugging and validating invoice parsing logic.

Usage:
    python test_invoice_extraction.py path/to/invoice.pdf
"""

import sys
import json
import os
from datetime import datetime
from typing import Dict, Optional
import requests

# Configuration
MISTRAL_API_KEY = os.getenv('MISTRAL_API_KEY', 'your-api-key-here')
MISTRAL_API_URL = 'https://api.mistral.ai/v1/chat/completions'

# Invoice JSON Schema
INVOICE_SCHEMA = {
    "supplier_name": "",
    "supplier_vat": "",
    "invoice_number": "",
    "invoice_date": "",
    "total_incl_vat": 0,
    "total_excl_vat": 0,
    "vat_amount": 0,
    "currency": "EUR",
    "iban": "",
    "payment_reference": "",
    "confidence": 0.0
}


def extract_text_from_pdf(pdf_path: str) -> str:
    """Extract text from PDF file using PyPDF2."""
    try:
        import PyPDF2
        
        with open(pdf_path, 'rb') as file:
            pdf_reader = PyPDF2.PdfReader(file)
            text = ""
            for page in pdf_reader.pages:
                text += page.extract_text()
            return text
    except ImportError:
        print("Error: PyPDF2 not installed. Install with: pip install PyPDF2")
        sys.exit(1)
    except Exception as e:
        print(f"Error extracting text from PDF: {e}")
        sys.exit(1)


def extract_invoice_data(text: str) -> Optional[Dict]:
    """Extract invoice data using Mistral AI."""
    
    prompt = f"""Extract invoice information from the following document and return ONLY a valid JSON object with this exact schema:

{{
  "supplier_name": "string",
  "supplier_vat": "string",
  "invoice_number": "string",
  "invoice_date": "YYYY-MM-DD",
  "total_incl_vat": number,
  "total_excl_vat": number,
  "vat_amount": number,
  "currency": "EUR",
  "iban": "string",
  "payment_reference": "string",
  "confidence": number (0.0 to 1.0)
}}

Document text:
{text}

Return ONLY the JSON, no other text."""

    headers = {
        'Authorization': f'Bearer {MISTRAL_API_KEY}',
        'Content-Type': 'application/json'
    }
    
    payload = {
        'model': 'mistral-large-latest',
        'messages': [
            {
                'role': 'user',
                'content': prompt
            }
        ],
        'temperature': 0.1,
        'response_format': {'type': 'json_object'}
    }
    
    try:
        response = requests.post(MISTRAL_API_URL, headers=headers, json=payload)
        response.raise_for_status()
        
        result = response.json()
        content = result['choices'][0]['message']['content']
        
        # Parse JSON response
        invoice_data = json.loads(content)
        return invoice_data
        
    except requests.exceptions.RequestException as e:
        print(f"API request error: {e}")
        return None
    except (KeyError, json.JSONDecodeError) as e:
        print(f"Error parsing response: {e}")
        return None


def validate_invoice_data(data: Dict) -> bool:
    """Validate extracted invoice data."""
    required_fields = ['supplier_name', 'invoice_number', 'total_incl_vat', 'invoice_date']
    missing_fields = [field for field in required_fields if not data.get(field)]
    
    if missing_fields:
        print(f"❌ Validation failed: Missing required fields: {', '.join(missing_fields)}")
        return False
    
    # Validate date format
    try:
        datetime.strptime(data['invoice_date'], '%Y-%m-%d')
    except ValueError:
        print(f"❌ Invalid date format: {data['invoice_date']} (expected YYYY-MM-DD)")
        return False
    
    # Validate amounts
    if not isinstance(data['total_incl_vat'], (int, float)) or data['total_incl_vat'] <= 0:
        print(f"❌ Invalid total amount: {data['total_incl_vat']}")
        return False
    
    print("✅ Validation passed!")
    return True


def generate_filename(data: Dict) -> str:
    """Generate standardized filename."""
    date = data['invoice_date']
    supplier = data['supplier_name'].replace(' ', '-').replace('/', '-')[:30]
    invoice_no = data['invoice_number'].replace(' ', '-').replace('/', '-')
    amount = f"{data['total_incl_vat']:.2f}"
    
    return f"{date}__{supplier}__{invoice_no}__{amount}.pdf"


def main():
    """Main function."""
    if len(sys.argv) < 2:
        print("Usage: python test_invoice_extraction.py <path/to/invoice.pdf>")
        sys.exit(1)
    
    pdf_path = sys.argv[1]
    
    if not os.path.exists(pdf_path):
        print(f"Error: File not found: {pdf_path}")
        sys.exit(1)
    
    print(f"📄 Processing invoice: {pdf_path}")
    print("=" * 60)
    
    # Step 1: Extract text
    print("\n1️⃣ Extracting text from PDF...")
    text = extract_text_from_pdf(pdf_path)
    print(f"   Extracted {len(text)} characters")
    
    # Step 2: Extract invoice data
    print("\n2️⃣ Extracting invoice data with AI...")
    invoice_data = extract_invoice_data(text)
    
    if not invoice_data:
        print("❌ Failed to extract invoice data")
        sys.exit(1)
    
    # Step 3: Display results
    print("\n3️⃣ Extracted Data:")
    print("-" * 60)
    print(json.dumps(invoice_data, indent=2))
    
    # Step 4: Validate
    print("\n4️⃣ Validating data...")
    is_valid = validate_invoice_data(invoice_data)
    
    # Step 5: Generate filename
    if is_valid:
        print("\n5️⃣ Generated filename:")
        filename = generate_filename(invoice_data)
        print(f"   {filename}")
        
        # Save JSON metadata
        json_filename = filename.replace('.pdf', '_metadata.json')
        with open(json_filename, 'w') as f:
            json.dump({
                'invoice_data': invoice_data,
                'extracted_at': datetime.now().isoformat(),
                'source_file': pdf_path,
                'text_length': len(text)
            }, f, indent=2)
        
        print(f"\n✅ Metadata saved to: {json_filename}")
    
    print("\n" + "=" * 60)
    print("✨ Extraction complete!")


if __name__ == '__main__':
    main()
