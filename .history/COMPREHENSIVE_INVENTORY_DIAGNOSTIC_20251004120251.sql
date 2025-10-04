-- =====================================================
-- COMPREHENSIVE INVENTORY DIAGNOSTIC SCRIPT
-- =====================================================
-- Run this in Supabase SQL Editor to diagnose inventory issues

-- 1. CHECK TABLE STRUCTURE AND COLUMNS
-- =====================================================
SELECT '=== TABLE STRUCTURE CHECK ===' as section;

-- Check if lats_products table exists and its structure
SELECT 
    column_name,
    data_type,
    is_nullable,
    column_default
FROM information_schema.columns 
WHERE table_name = 'lats_products' 
AND table_schema = 'public'
ORDER BY ordinal_position;

-- Check if lats_product_variants table exists and its structure
SELECT 
    column_name,
    data_type,
    is_nullable,
    column_default
FROM information_schema.columns 
WHERE table_name = 'lats_product_variants' 
AND table_schema = 'public'
ORDER BY ordinal_position;

-- 2. CHECK RLS POLICIES
-- =====================================================
SELECT '=== RLS POLICIES CHECK ===' as section;

-- Check RLS policies on lats_products
SELECT 
    schemaname,
    tablename,
    policyname,
    permissive,
    roles,
    cmd,
    qual,
    with_check
FROM pg_policies 
WHERE tablename = 'lats_products'
ORDER BY policyname;

-- Check RLS policies on lats_product_variants
SELECT 
    schemaname,
    tablename,
    policyname,
    permissive,
    roles,
    cmd,
    qual,
    with_check
FROM pg_policies 
WHERE tablename = 'lats_product_variants'
ORDER BY policyname;

-- 3. CHECK DATA INTEGRITY
-- =====================================================
SELECT '=== DATA INTEGRITY CHECK ===' as section;

-- Count products and variants
SELECT 
    'Products' as table_name,
    COUNT(*) as record_count
FROM lats_products
UNION ALL
SELECT 
    'Product Variants' as table_name,
    COUNT(*) as record_count
FROM lats_product_variants
UNION ALL
SELECT 
    'Categories' as table_name,
    COUNT(*) as record_count
FROM lats_categories
UNION ALL
SELECT 
    'Suppliers' as table_name,
    COUNT(*) as record_count
FROM lats_suppliers;

-- Check for products without variants
SELECT 
    'Products without variants' as issue,
    COUNT(*) as count
FROM lats_products p
LEFT JOIN lats_product_variants pv ON p.id = pv.product_id
WHERE pv.id IS NULL;

-- Check for variants without products
SELECT 
    'Variants without products' as issue,
    COUNT(*) as count
FROM lats_product_variants pv
LEFT JOIN lats_products p ON pv.product_id = p.id
WHERE p.id IS NULL;

-- 4. CHECK MISSING REQUIRED FIELDS
-- =====================================================
SELECT '=== MISSING FIELDS CHECK ===' as section;

-- Products with missing names
SELECT 
    'Products with missing names' as issue,
    COUNT(*) as count
FROM lats_products
WHERE name IS NULL OR name = '';

-- Products with missing SKUs
SELECT 
    'Products with missing SKUs' as issue,
    COUNT(*) as count
FROM lats_products
WHERE sku IS NULL OR sku = '';

-- Variants with missing SKUs
SELECT 
    'Variants with missing SKUs' as issue,
    COUNT(*) as count
FROM lats_product_variants
WHERE sku IS NULL OR sku = '';

-- 5. CHECK PRICING DATA
-- =====================================================
SELECT '=== PRICING DATA CHECK ===' as section;

-- Products with zero or negative prices
SELECT 
    'Products with zero/negative prices' as issue,
    COUNT(*) as count
FROM lats_products
WHERE cost_price <= 0 OR selling_price <= 0;

-- Variants with zero or negative prices
SELECT 
    'Variants with zero/negative prices' as issue,
    COUNT(*) as count
FROM lats_product_variants
WHERE cost_price <= 0 OR selling_price <= 0;

-- 6. CHECK STOCK LEVELS
-- =====================================================
SELECT '=== STOCK LEVELS CHECK ===' as section;

-- Products with negative stock
SELECT 
    'Products with negative stock' as issue,
    COUNT(*) as count
FROM lats_products
WHERE stock_quantity < 0;

-- Variants with negative stock
SELECT 
    'Variants with negative stock' as issue,
    COUNT(*) as count
FROM lats_product_variants
WHERE quantity < 0;

-- 7. CHECK FOREIGN KEY RELATIONSHIPS
-- =====================================================
SELECT '=== FOREIGN KEY RELATIONSHIPS CHECK ===' as section;

-- Check for orphaned variants
SELECT 
    'Orphaned variants' as issue,
    COUNT(*) as count
FROM lats_product_variants pv
LEFT JOIN lats_products p ON pv.product_id = p.id
WHERE p.id IS NULL;

-- Check for products with invalid category references
SELECT 
    'Products with invalid category references' as issue,
    COUNT(*) as count
FROM lats_products p
LEFT JOIN lats_categories c ON p.category_id = c.id
WHERE p.category_id IS NOT NULL AND c.id IS NULL;

-- Check for products with invalid supplier references
SELECT 
    'Products with invalid supplier references' as issue,
    COUNT(*) as count
FROM lats_products p
LEFT JOIN lats_suppliers s ON p.supplier_id = s.id
WHERE p.supplier_id IS NOT NULL AND s.id IS NULL;

-- 8. CHECK RECENT DATA
-- =====================================================
SELECT '=== RECENT DATA CHECK ===' as section;

-- Recent products (last 30 days)
SELECT 
    'Recent products (last 30 days)' as info,
    COUNT(*) as count
FROM lats_products
WHERE created_at >= NOW() - INTERVAL '30 days';

-- Recent variants (last 30 days)
SELECT 
    'Recent variants (last 30 days)' as info,
    COUNT(*) as count
FROM lats_product_variants
WHERE created_at >= NOW() - INTERVAL '30 days';

-- 9. CHECK PERFORMANCE ISSUES
-- =====================================================
SELECT '=== PERFORMANCE CHECK ===' as section;

-- Check for missing indexes
SELECT 
    'Missing indexes on lats_products' as issue,
    COUNT(*) as missing_indexes
FROM information_schema.columns c
LEFT JOIN pg_indexes i ON i.tablename = c.table_name AND i.schemaname = c.table_schema
WHERE c.table_name = 'lats_products' 
AND c.column_name IN ('id', 'name', 'sku', 'category_id', 'supplier_id')
AND i.indexname IS NULL;

-- 10. SUMMARY REPORT
-- =====================================================
SELECT '=== SUMMARY REPORT ===' as section;

WITH summary AS (
    SELECT 
        (SELECT COUNT(*) FROM lats_products) as total_products,
        (SELECT COUNT(*) FROM lats_product_variants) as total_variants,
        (SELECT COUNT(*) FROM lats_categories) as total_categories,
        (SELECT COUNT(*) FROM lats_suppliers) as total_suppliers,
        (SELECT COUNT(*) FROM lats_products WHERE name IS NULL OR name = '') as products_missing_names,
        (SELECT COUNT(*) FROM lats_products WHERE sku IS NULL OR sku = '') as products_missing_sku,
        (SELECT COUNT(*) FROM lats_product_variants WHERE sku IS NULL OR sku = '') as variants_missing_sku,
        (SELECT COUNT(*) FROM lats_products WHERE cost_price <= 0 OR selling_price <= 0) as products_bad_pricing,
        (SELECT COUNT(*) FROM lats_product_variants WHERE cost_price <= 0 OR selling_price <= 0) as variants_bad_pricing,
        (SELECT COUNT(*) FROM lats_products WHERE stock_quantity < 0) as products_negative_stock,
        (SELECT COUNT(*) FROM lats_product_variants WHERE quantity < 0) as variants_negative_stock
)
SELECT 
    total_products,
    total_variants,
    total_categories,
    total_suppliers,
    products_missing_names,
    products_missing_sku,
    variants_missing_sku,
    products_bad_pricing,
    variants_bad_pricing,
    products_negative_stock,
    variants_negative_stock,
    CASE 
        WHEN products_missing_names > 0 OR products_missing_sku > 0 OR variants_missing_sku > 0 
        THEN '❌ DATA QUALITY ISSUES'
        ELSE '✅ DATA QUALITY OK'
    END as data_quality_status,
    CASE 
        WHEN products_bad_pricing > 0 OR variants_bad_pricing > 0 
        THEN '❌ PRICING ISSUES'
        ELSE '✅ PRICING OK'
    END as pricing_status,
    CASE 
        WHEN products_negative_stock > 0 OR variants_negative_stock > 0 
        THEN '❌ STOCK ISSUES'
        ELSE '✅ STOCK OK'
    END as stock_status
FROM summary;

-- 11. RECOMMENDATIONS
-- =====================================================
SELECT '=== RECOMMENDATIONS ===' as section;

SELECT 
    'If you see data quality issues:' as recommendation,
    'Run data cleanup scripts to fix missing fields' as action
UNION ALL
SELECT 
    'If you see pricing issues:' as recommendation,
    'Update pricing data to have realistic values' as action
UNION ALL
SELECT 
    'If you see stock issues:' as recommendation,
    'Adjust stock levels to be non-negative' as action
UNION ALL
SELECT 
    'If you see RLS policy issues:' as recommendation,
    'Run the RLS policy cleanup migration' as action
UNION ALL
SELECT 
    'If you see foreign key issues:' as recommendation,
    'Fix broken relationships between tables' as action;

-- 12. SAMPLE DATA CHECK
-- =====================================================
SELECT '=== SAMPLE DATA CHECK ===' as section;

-- Check if we're seeing sample data instead of real data
SELECT 
    'Sample products detected' as issue,
    COUNT(*) as count
FROM lats_products
WHERE name LIKE '%Sample%' OR name LIKE '%Test%' OR sku LIKE '%SAMPLE%';

-- Check for products with unrealistic values
SELECT 
    'Products with unrealistic values' as issue,
    COUNT(*) as count
FROM lats_products
WHERE cost_price > 10000000 OR selling_price > 10000000 OR stock_quantity > 10000;

-- Final status
SELECT '=== DIAGNOSTIC COMPLETE ===' as status;
