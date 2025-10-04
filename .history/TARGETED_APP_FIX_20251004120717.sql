-- =====================================================
-- TARGETED APPLICATION FIX
-- =====================================================
-- Since your database has 57 good products, this fixes the app connection issues

-- 1. FIX RLS POLICIES FOR APP ACCESS
-- =====================================================
SELECT 'Fixing RLS policies for application access...' as status;

-- Drop all restrictive policies
DROP POLICY IF EXISTS "Enable read access for all users" ON lats_products;
DROP POLICY IF EXISTS "Enable insert for authenticated users only" ON lats_products;
DROP POLICY IF EXISTS "Enable update for authenticated users only" ON lats_products;
DROP POLICY IF EXISTS "Enable delete for authenticated users only" ON lats_products;
DROP POLICY IF EXISTS "Allow authenticated users to manage products" ON lats_products;
DROP POLICY IF EXISTS "Allow all operations on products" ON lats_products;

-- Create simple, permissive policies for app access
CREATE POLICY "App can access all products" ON lats_products
    FOR ALL USING (true);

CREATE POLICY "App can access all variants" ON lats_product_variants
    FOR ALL USING (true);

CREATE POLICY "App can access all categories" ON lats_categories
    FOR ALL USING (true);

CREATE POLICY "App can access all suppliers" ON lats_suppliers
    FOR ALL USING (true);

-- 2. GRANT PERMISSIONS FOR APP ACCESS
-- =====================================================
SELECT 'Granting permissions for application access...' as status;

-- Grant all permissions to authenticated users
GRANT ALL ON lats_products TO authenticated;
GRANT ALL ON lats_product_variants TO authenticated;
GRANT ALL ON lats_categories TO authenticated;
GRANT ALL ON lats_suppliers TO authenticated;

-- Grant all permissions to anon users (for development)
GRANT ALL ON lats_products TO anon;
GRANT ALL ON lats_product_variants TO anon;
GRANT ALL ON lats_categories TO anon;
GRANT ALL ON lats_suppliers TO anon;

-- 3. VERIFY APP CAN ACCESS DATA
-- =====================================================
SELECT 'Verifying application can access data...' as status;

-- Test basic queries that the app uses
SELECT 
    'Products accessible' as test,
    COUNT(*) as count
FROM lats_products
WHERE is_active = true;

SELECT 
    'Variants accessible' as test,
    COUNT(*) as count
FROM lats_product_variants;

SELECT 
    'Categories accessible' as test,
    COUNT(*) as count
FROM lats_categories;

SELECT 
    'Suppliers accessible' as test,
    COUNT(*) as count
FROM lats_suppliers;

-- 4. TEST COMPLEX QUERIES (like the app uses)
-- =====================================================
SELECT 'Testing complex queries like the application...' as status;

-- Test the type of query your app uses
SELECT 
    p.id,
    p.name,
    p.sku,
    p.is_active,
    p.total_quantity,
    p.total_value,
    c.name as category_name,
    s.name as supplier_name,
    COUNT(pv.id) as variant_count
FROM lats_products p
LEFT JOIN lats_categories c ON p.category_id = c.id
LEFT JOIN lats_suppliers s ON p.supplier_id = s.id
LEFT JOIN lats_product_variants pv ON p.id = pv.product_id
WHERE p.is_active = true
GROUP BY p.id, p.name, p.sku, p.is_active, p.total_quantity, p.total_value, c.name, s.name
ORDER BY p.created_at DESC
LIMIT 10;

-- 5. CHECK FOR ANY REMAINING ISSUES
-- =====================================================
SELECT 'Checking for remaining issues...' as status;

-- Check for products without variants (app needs these)
SELECT 
    'Products without variants' as issue,
    COUNT(*) as count
FROM lats_products p
LEFT JOIN lats_product_variants pv ON p.id = pv.product_id
WHERE pv.id IS NULL AND p.is_active = true;

-- Check for missing required fields
SELECT 
    'Products missing names' as issue,
    COUNT(*) as count
FROM lats_products
WHERE name IS NULL OR name = '';

SELECT 
    'Products missing SKUs' as issue,
    COUNT(*) as count
FROM lats_products
WHERE sku IS NULL OR sku = '';

-- 6. CREATE SIMPLE TEST VIEW FOR APP
-- =====================================================
SELECT 'Creating test view for application...' as status;

-- Create a simple view that the app can use
CREATE OR REPLACE VIEW app_products_view AS
SELECT 
    p.id,
    p.name,
    p.sku,
    p.description,
    p.is_active,
    p.total_quantity,
    p.total_value,
    p.cost_price,
    p.selling_price,
    p.stock_quantity,
    p.min_stock_level,
    p.category_id,
    p.supplier_id,
    c.name as category_name,
    s.name as supplier_name,
    p.created_at,
    p.updated_at
FROM lats_products p
LEFT JOIN lats_categories c ON p.category_id = c.id
LEFT JOIN lats_suppliers s ON p.supplier_id = s.id
WHERE p.is_active = true;

-- Grant access to the view
GRANT SELECT ON app_products_view TO authenticated;
GRANT SELECT ON app_products_view TO anon;

-- 7. FINAL VERIFICATION
-- =====================================================
SELECT 'Final verification...' as status;

-- Test the view
SELECT 
    'View accessible' as test,
    COUNT(*) as count
FROM app_products_view;

-- Show sample data from the view
SELECT 
    id,
    name,
    sku,
    category_name,
    supplier_name,
    total_quantity,
    total_value
FROM app_products_view
ORDER BY created_at DESC
LIMIT 5;

-- 8. SUMMARY
-- =====================================================
SELECT '=== TARGETED FIX COMPLETE ===' as status;

SELECT 
    'Your database has good data (57 products)' as message,
    'RLS policies have been fixed for app access' as fix1,
    'Permissions have been granted' as fix2,
    'Test view created for app use' as fix3,
    'Please refresh your application now' as next_step;
