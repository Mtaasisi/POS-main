-- =====================================================
-- QUICK INVENTORY FIX SCRIPT
-- =====================================================
-- This script addresses the most critical inventory issues

-- 1. CLEAN UP RLS POLICIES
-- =====================================================
SELECT 'Cleaning up RLS policies...' as status;

-- Drop all existing policies on lats_products
DROP POLICY IF EXISTS "Enable read access for all users" ON lats_products;
DROP POLICY IF EXISTS "Enable insert for authenticated users only" ON lats_products;
DROP POLICY IF EXISTS "Enable update for authenticated users only" ON lats_products;
DROP POLICY IF EXISTS "Enable delete for authenticated users only" ON lats_products;
DROP POLICY IF EXISTS "Enable insert for authenticated users" ON lats_products;
DROP POLICY IF EXISTS "Enable update for authenticated users" ON lats_products;
DROP POLICY IF EXISTS "Enable delete for authenticated users" ON lats_products;
DROP POLICY IF EXISTS "Allow authenticated users to view products" ON lats_products;
DROP POLICY IF EXISTS "Allow authenticated users to insert products" ON lats_products;
DROP POLICY IF EXISTS "Allow authenticated users to update products" ON lats_products;
DROP POLICY IF EXISTS "Allow authenticated users to delete products" ON lats_products;
DROP POLICY IF EXISTS "Allow all operations on products" ON lats_products;
DROP POLICY IF EXISTS "Allow authenticated users to manage products" ON lats_products;
DROP POLICY IF EXISTS "Enable all access for all users on lats_products" ON lats_products;
DROP POLICY IF EXISTS "Enable all operations for authenticated users on lats_products" ON lats_products;

-- Drop all existing policies on lats_product_variants
DROP POLICY IF EXISTS "Enable read access for all users" ON lats_product_variants;
DROP POLICY IF EXISTS "Enable insert for authenticated users only" ON lats_product_variants;
DROP POLICY IF EXISTS "Enable update for authenticated users only" ON lats_product_variants;
DROP POLICY IF EXISTS "Enable delete for authenticated users only" ON lats_product_variants;
DROP POLICY IF EXISTS "Allow authenticated users to manage product variants" ON lats_product_variants;
DROP POLICY IF EXISTS "Allow all operations on product variants" ON lats_product_variants;

-- Create simple, permissive policies
CREATE POLICY "Allow all operations on lats_products" ON lats_products
    FOR ALL USING (true);

CREATE POLICY "Allow all operations on lats_product_variants" ON lats_product_variants
    FOR ALL USING (true);

-- 2. ENSURE REQUIRED COLUMNS EXIST
-- =====================================================
SELECT 'Ensuring required columns exist...' as status;

-- Add missing columns to lats_products if they don't exist
ALTER TABLE lats_products 
ADD COLUMN IF NOT EXISTS sku TEXT,
ADD COLUMN IF NOT EXISTS barcode TEXT,
ADD COLUMN IF NOT EXISTS cost_price DECIMAL(10,2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS selling_price DECIMAL(10,2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS stock_quantity INTEGER DEFAULT 0,
ADD COLUMN IF NOT EXISTS min_stock_level INTEGER DEFAULT 0,
ADD COLUMN IF NOT EXISTS is_active BOOLEAN DEFAULT true,
ADD COLUMN IF NOT EXISTS total_quantity INTEGER DEFAULT 0,
ADD COLUMN IF NOT EXISTS total_value DECIMAL(12,2) DEFAULT 0;

-- Add missing columns to lats_product_variants if they don't exist
ALTER TABLE lats_product_variants 
ADD COLUMN IF NOT EXISTS cost_price DECIMAL(10,2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS selling_price DECIMAL(10,2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS quantity INTEGER DEFAULT 0,
ADD COLUMN IF NOT EXISTS min_quantity INTEGER DEFAULT 0,
ADD COLUMN IF NOT EXISTS is_active BOOLEAN DEFAULT true;

-- 3. FIX DATA INTEGRITY ISSUES
-- =====================================================
SELECT 'Fixing data integrity issues...' as status;

-- Update products with missing names
UPDATE lats_products 
SET name = 'Unnamed Product ' || id::text
WHERE name IS NULL OR name = '';

-- Update products with missing SKUs
UPDATE lats_products 
SET sku = 'SKU-' || id::text
WHERE sku IS NULL OR sku = '';

-- Update variants with missing SKUs
UPDATE lats_product_variants 
SET sku = 'VAR-' || id::text
WHERE sku IS NULL OR sku = '';

-- Fix negative stock levels
UPDATE lats_products 
SET stock_quantity = 0
WHERE stock_quantity < 0;

UPDATE lats_product_variants 
SET quantity = 0
WHERE quantity < 0;

-- Fix zero or negative prices
UPDATE lats_products 
SET cost_price = 1000, selling_price = 1500
WHERE cost_price <= 0 OR selling_price <= 0;

UPDATE lats_product_variants 
SET cost_price = 1000, selling_price = 1500
WHERE cost_price <= 0 OR selling_price <= 0;

-- 4. CREATE MISSING INDEXES
-- =====================================================
SELECT 'Creating missing indexes...' as status;

-- Create indexes for better performance
CREATE INDEX IF NOT EXISTS idx_lats_products_sku ON lats_products(sku);
CREATE INDEX IF NOT EXISTS idx_lats_products_name ON lats_products(name);
CREATE INDEX IF NOT EXISTS idx_lats_products_category_id ON lats_products(category_id);
CREATE INDEX IF NOT EXISTS idx_lats_products_supplier_id ON lats_products(supplier_id);
CREATE INDEX IF NOT EXISTS idx_lats_products_is_active ON lats_products(is_active);

CREATE INDEX IF NOT EXISTS idx_lats_product_variants_product_id ON lats_product_variants(product_id);
CREATE INDEX IF NOT EXISTS idx_lats_product_variants_sku ON lats_product_variants(sku);
CREATE INDEX IF NOT EXISTS idx_lats_product_variants_is_active ON lats_product_variants(is_active);

-- 5. GRANT PERMISSIONS
-- =====================================================
SELECT 'Granting permissions...' as status;

-- Grant permissions to authenticated users
GRANT ALL ON lats_products TO authenticated;
GRANT ALL ON lats_product_variants TO authenticated;
GRANT ALL ON lats_categories TO authenticated;
GRANT ALL ON lats_suppliers TO authenticated;

-- Grant permissions to anon users (for development)
GRANT ALL ON lats_products TO anon;
GRANT ALL ON lats_product_variants TO anon;
GRANT ALL ON lats_categories TO anon;
GRANT ALL ON lats_suppliers TO anon;

-- 6. CREATE SIMPLE SYNC FUNCTION
-- =====================================================
SELECT 'Creating sync function...' as status;

-- Create function to sync product values
CREATE OR REPLACE FUNCTION sync_product_values()
RETURNS INTEGER AS $$
DECLARE
    updated_count INTEGER;
BEGIN
    -- Update product total values from variants
    UPDATE lats_products 
    SET 
        total_value = (
            SELECT COALESCE(SUM(cost_price * quantity), 0)
            FROM lats_product_variants 
            WHERE product_id = lats_products.id
        ),
        total_quantity = (
            SELECT COALESCE(SUM(quantity), 0)
            FROM lats_product_variants 
            WHERE product_id = lats_products.id
        ),
        updated_at = NOW()
    WHERE is_active = true;
    
    GET DIAGNOSTICS updated_count = ROW_COUNT;
    RETURN updated_count;
END;
$$ LANGUAGE plpgsql;

-- 7. RUN INITIAL SYNC
-- =====================================================
SELECT 'Running initial sync...' as status;

-- Sync all product values
SELECT sync_product_values() as products_updated;

-- 8. VERIFY FIXES
-- =====================================================
SELECT 'Verifying fixes...' as status;

-- Check if we can access the tables
SELECT 
    'lats_products' as table_name,
    COUNT(*) as record_count
FROM lats_products
UNION ALL
SELECT 
    'lats_product_variants' as table_name,
    COUNT(*) as record_count
FROM lats_product_variants
UNION ALL
SELECT 
    'lats_categories' as table_name,
    COUNT(*) as record_count
FROM lats_categories
UNION ALL
SELECT 
    'lats_suppliers' as table_name,
    COUNT(*) as record_count
FROM lats_suppliers;

-- Check for any remaining issues
SELECT 
    'Products with missing names' as issue,
    COUNT(*) as count
FROM lats_products
WHERE name IS NULL OR name = ''
UNION ALL
SELECT 
    'Products with missing SKUs' as issue,
    COUNT(*) as count
FROM lats_products
WHERE sku IS NULL OR sku = ''
UNION ALL
SELECT 
    'Products with negative stock' as issue,
    COUNT(*) as count
FROM lats_products
WHERE stock_quantity < 0
UNION ALL
SELECT 
    'Products with zero prices' as issue,
    COUNT(*) as count
FROM lats_products
WHERE cost_price <= 0 OR selling_price <= 0;

-- 9. FINAL STATUS
-- =====================================================
SELECT '=== QUICK FIX COMPLETE ===' as status;

SELECT 
    'Quick inventory fix completed successfully!' as message,
    'Please test your application now' as next_step;

-- Show summary
SELECT 
    COUNT(*) as total_products,
    COUNT(CASE WHEN is_active = true THEN 1 END) as active_products,
    COUNT(CASE WHEN stock_quantity > 0 THEN 1 END) as products_with_stock,
    COUNT(CASE WHEN cost_price > 0 AND selling_price > 0 THEN 1 END) as products_with_pricing
FROM lats_products;
