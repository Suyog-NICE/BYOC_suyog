# Database Schema: `be_brands`

**Master brand/tenant registry** for the Digital platform.

| Property | Value |
|----------|-------|
| **Database** | `be_com` |
| **Host** | `platform` |
| **Purpose** | CXone integration mappings, brand configuration, status management |

## Key Fields

### Identifiers & Lookups

| Column | Type | Index | Description |
|--------|------|-------|-------------|
| `brands_id` | `int` | PRIMARY KEY | Internal brand identifier |
| `name` | `varchar(255)` | - | Brand display name |
| `tenant_id` | `varchar(255)` | UNIQUE | **CXone tenant UUID** (e.g., `11f0f6c8-56b0-92f0-aff5-0242ac110002`) |
| `business_unit_id` | `int` | INDEX | **CXone business unit ID** (e.g., `1222000557`) |
| `acd_cluster` | `varchar(16)` | - | ACD cluster prefix (e.g., `so31`, `do32`, `to42`) |
| `cell_id` | `int` | - | Cell deployment identifier |

### Status & Lifecycle

| Column | Type | Values | Description |
|--------|------|--------|-------------|
| `status` | `enum` | `'trial'`, `'paid'`, `'internal'`, `'sandbox'` | Brand subscription status |
| `active` | `tinyint(1)` | `0`/`1` | Is brand active? |
| `deleted` | `tinyint(1)` | `0`/`1` | Soft delete flag |

### Other Active Fields

| Column | Type | Description |
|--------|------|-------------|
| `timezone` | `varchar(200)` | PHP timezone identifier (default: `'Europe/London'`) |
| `es_cluster` | `varchar(255)` | Active Elasticsearch cluster (e.g., `c02`, `c01`) |
| `created_datetime` | `timestamp` | Brand creation timestamp |
| `created_users_id` | `int` | User who created the brand |

## Common Query Patterns

### 1. Lookup by Brand Name
```sql
SELECT name, tenant_id, brands_id, business_unit_id, acd_cluster
FROM be_brands
WHERE name = 'perm_ts_stg'
```

### 2. Lookup by Tenant ID
```sql
SELECT brands_id, name, business_unit_id, acd_cluster, status
FROM be_brands
WHERE tenant_id = '11f0f6c8-56b0-92f0-aff5-0242ac110002'
```

### 3. Lookup by Business Unit ID
```sql
SELECT name, tenant_id, brands_id, acd_cluster
FROM be_brands
WHERE business_unit_id = 1222000557
```

### 4. Batch Lookup by Business Unit IDs
```sql
SELECT name, tenant_id, brands_id, business_unit_id, acd_cluster
FROM be_brands
WHERE business_unit_id IN (1222000557, 1226070349, 7623872)
ORDER BY business_unit_id
```

### 5. Find Active Brands in Cluster
```sql
SELECT brands_id, name, tenant_id, business_unit_id
FROM be_brands
WHERE acd_cluster = 'so31'
  AND active = 1
  AND deleted = 0
```

### 6. Count Brands by Status
```sql
SELECT status, COUNT(*) as count
FROM be_brands
WHERE active = 1 AND deleted = 0
GROUP BY status
```

## Important Notes

### ⚠️ Critical Filtering Rules
- **Always filter active brands** with: `active = 1 AND deleted = 0`
- `tenant_id` is **UNIQUE** - one brand per CXone tenant
- Use `brands_id` for internal lookups, `tenant_id` for CXone integration

### Digital vs Legacy Brands
- **Digital-integrated brands** have `tenant_id`, `business_unit_id`, and `acd_cluster` populated
- **Legacy BE brands** have these fields NULL (not integrated with CXone)

### Timezone Handling
- All brands have a timezone (default: `Europe/London`)
- Format is PHP timezone identifier (e.g., `Europe/Belgrade`, `Asia/Kolkata`, `US/Pacific`)

### Relationships
- `created_users_id` → `be_users.users_id`
- Referenced by: `be_channels`, `be_users_brands`, `be_posts`, and various config tables

---

## Appendix: Additional Fields

### Obsolete Fields (Do Not Use)
- ~~`brands_hash`~~ - Unique brand hash
- ~~`location`~~ - Geographic location code
- ~~`country`~~ - ISO country code
- ~~`language`~~ - Language code
- ~~`domain`~~ - Custom domain
- ~~`image`~~ - Brand logo/image path
- ~~`availability`~~ - Brand availability status
- ~~`account_manager_users_id`~~ - Assigned account manager

### Elasticsearch Fields (Advanced)
- `es_cluster_for_visitors` - Dedicated cluster for visitor data
- `es_cluster_for_visitor_events` - Dedicated cluster for visitor events
- `es_migration_target_cluster` - Target cluster during migration
- `es_migration_target_cluster_for_visitors` - Target visitor cluster during migration
- `es_migration_target_cluster_for_visitor_events` - Target visitor events cluster during migration

### Index Version Tracking (Internal)
- `index_posts_version` - Posts index schema version
- `index_reports_version` - Reports index schema version
- `index_customers_version` - Customers index schema version
- `index_page_views_version` - Page views index schema version

### Contract & Licensing
- `license_expires` - License expiration date
- `contract_number_channels` - Contracted channel count
- `contract_number_users` - Contracted user count

### Migration & Legacy
- `migration` - Migration flag
- `prepared_for_migration` - Ready for migration?
- `data_center` - Legacy data center (enum: `'gogrid'`, `'ams01'`)
- `is_online` - Legacy online status

---

## See Also
- [SQL Select API Usage Skill](../skills/sql-select-api-usage/)
- [Environment Configuration](https://github.com/BrandEmbassy/developers-manifest/blob/master/devops/environments.yml)
