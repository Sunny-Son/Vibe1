# Partner Performance Dashboard — Project Plan

## 1) Scope

The goal is to build a Partner Performance Dashboard as a standalone Lightning Web Component that gives partner managers an at-a-glance view of how each partner account is performing across leads, pipeline, and closed revenue. The dashboard surfaces high-level KPI tiles at the top and a sortable partner detail table below, all backed by a single Apex service class that handles all aggregation server-side.

**Main deliverables:**

- **One new LWC** — `partnerPerformanceDashboard`, a `lightning__Tab`-exposed component with KPI summary tiles and a sortable `lightning-datatable`
- **One new Apex service class** — `PartnerPerformanceService`, a `with sharing` class with a single `@AuraEnabled(cacheable=true)` method that queries Account, Lead, and Opportunity data and returns aggregated partner metrics
- **One new Custom Tab** — label "Partner Performance", using a chart-style icon, pointing to the new LWC
- **Updates to the existing `Partner_Management` permission set** — add access to the LWC, the Apex class, the new tab, and field-level security for all fields consumed by the dashboard

---

## 2) Data Model

The dashboard treats **Account** records with `Type = 'Partner'` as the unit of analysis. Leads and Opportunities are related to partner accounts via standard lookup relationships. No new custom fields are created; the plan uses only standard fields confirmed to exist on these standard objects.

**Account (partner rows in the table)**

| Field | API Name | Use |
|---|---|---|
| Account Name | `Name` | Partner column label |
| Account Type | `Type` | Filter: only rows where `Type = 'Partner'` |
| Partner Tier | `Partner_Track` or `AccountSource` | Tier column — see assumption below |
| Owner | `OwnerId` / `Owner.Name` | Contextual; not surfaced in table but available for filtering |

**Lead (sourced by partner)**

| Field | API Name | Use |
|---|---|---|
| Lead Source | `LeadSource` | Identify partner-originated leads |
| Partner Account lookup | `Partner__c` (if present) or aggregate via `ConvertedAccountId` | Join leads to partner account — see assumption |
| Status | `Status` | Distinguish open vs. converted leads |

**Opportunity (partner pipeline and wins)**

| Field | API Name | Use |
|---|---|---|
| Account | `AccountId` | Join: Opps on the partner's own Account record |
| Stage | `StageName` | Identify Closed Won vs. all other stages |
| Amount | `Amount` | Sum for Revenue column |
| Close Date | `CloseDate` | Scope to current or rolling fiscal year |
| Is Closed / Is Won | `IsClosed`, `IsWon` | Boolean flags used in aggregation for Won count |

**Assumptions (no new fields will be created):**

- **Partner Tier:** The standard `Account` object does not include a dedicated "Partner Tier" field out of the box. If the org has a custom field such as `Partner_Tier__c` or uses `Rating` or `AccountSource` to encode tier, the Apex query will reference whichever field is confirmed to exist in the org. This must be validated against the connected org before implementation and is called out here as a field-resolution assumption.
- **Lead-to-Partner join:** Standard `Lead` has no guaranteed lookup to `Account` before conversion. The plan assumes either (a) a custom `Lead.Partner_Account__c` lookup field exists in this org, or (b) lead counts are derived from `ConvertedOpportunity.AccountId` on converted leads. If neither exists, the Leads column will reflect Opportunities only and the "Leads" KPI tile will be omitted or sourced differently. This is called out as a data-availability assumption.
- **Partner_Account record type:** The `Guest_Check_In__c` object and its metadata are the only local object definitions in this project. There is no local Account object metadata to confirm a `Partner_Account` record type. Whether that record type exists must be verified in the connected org; see Section 5.

---

## 3) LWC

**Component:** `partnerPerformanceDashboard`

**Metadata target:** `lightning__Tab` only. The `.js-meta.xml` will expose `isExposed: true` with a single `<target>lightning__Tab</target>` entry and no custom property definitions.

**KPI Tiles (top of page)**

Four `lightning-card` tiles rendered in a horizontal grid using SLDS utility classes (`slds-grid slds-wrap`). Each tile is one `slds-col slds-size_1-of-4` column:

| Tile | Value Source |
|---|---|
| Total Partners | `partnerMetrics.length` |
| Total Leads | Sum of `leadCount` across all rows |
| Total Won Deals | Sum of `wonCount` across all rows |
| Total Revenue | Sum of `revenue` across all rows, formatted as currency |

**Detail Table**

A `lightning-datatable` below the tiles with `key-field="accountId"` and `sorted-by` / `sorted-direction` wired to reactive properties. Columns:

| Column Label | Field Key | Type |
|---|---|---|
| Rank | `rank` | number |
| Partner | `partnerName` | text (with url link to Account record) |
| Tier | `tier` | text |
| Leads | `leadCount` | number |
| Opps | `oppCount` | number |
| Won | `wonCount` | number |
| Revenue | `revenue` | currency |
| Win Rate | `winRate` | percent |

The `sortable: true` attribute is set on all numeric columns. A `handleSort` handler updates `sortedBy` and `sortedDirection` reactive properties, then re-sorts a local copy of the data in JavaScript — no additional Apex call is needed for client-side re-sorting.

**State Handling**

- **Loading:** While the `@wire` result is pending (`isLoading === true`), a `lightning-spinner` with `alternative-text="Loading partner data"` replaces the tile and table areas. The spinner is rendered using `lwc:if={isLoading}`.
- **Error:** If `result.error` is set, the spinner is hidden and a `lightning-icon` (utility:error) plus a formatted error message string are shown inside a `lightning-card`. The error message defaults to `result.error.body.message` or a static fallback string.
- **Empty:** If `result.data` is an empty array, the table is hidden and a `p` tag with class `slds-text-align_center slds-p-around_medium` and the text "No partner data found." is rendered via `lwc:if={isEmpty}`.

**Wire call:**

```js
import getPartnerMetrics from '@salesforce/apex/PartnerPerformanceService.getPartnerMetrics';

@wire(getPartnerMetrics)
wiredMetrics({ data, error }) { ... }
```

The component does not use `@track` on primitive properties (not needed in modern LWC reactivity); it uses `@track` only on the `columns` array and the derived `rows` array since those are objects mutated after wire delivery.

---

## 4) Custom Tab

**File:** `force-app/main/default/tabs/Partner_Performance.tab-meta.xml`

| Property | Value |
|---|---|
| Label | `Partner Performance` |
| `lwcComponent` | `partnerPerformanceDashboard` |
| Icon / Motif | `Custom79: Bar Chart` — a standard Salesforce tab motif that renders a bar chart icon, appropriate for a performance dashboard |
| Description | `Displays partner KPIs and ranked performance metrics.` |

The tab uses the `lwcComponent` element (not `flexiPage` or `url`) because the target is a raw LWC bundle exposed on `lightning__Tab`, consistent with the pattern used for the existing `Guest_Check_In_Dashboard` tab which points directly to a flexipage. For an LWC tab the metadata element is `lwcComponent`.

The tab will be surfaced in the app navigation by adding it to `Guest_Management_App.app-meta.xml` (or a new partner-specific app) alongside existing tabs.

---

## 5) Permission Set

**Target file:** The existing `Partner_Management` permission set — expected at `force-app/main/default/permissionsets/Partner_Management.permissionset-meta.xml`.

Note: This file does not currently exist in the local project source. It is present in the connected org (`orgFarm4Vibe1`) and must be retrieved with `sf project retrieve start --metadata PermissionSet:Partner_Management` before editing.

**Changes to apply:**

**LWC access**

LWC bundles do not have a dedicated permission set XML element — access is controlled through tab visibility (see below).

**Apex class access**

```xml
<classAccesses>
    <apexClass>PartnerPerformanceService</apexClass>
    <enabled>true</enabled>
</classAccesses>
```

**Tab visibility**

```xml
<tabSettings>
    <tab>Partner_Performance</tab>
    <visibility>Visible</visibility>
</tabSettings>
```

**Field-level security** — read access (not editable, since this is a read-only dashboard) for each field queried by `PartnerPerformanceService`:

```xml
<!-- Account fields -->
<fieldPermissions>
    <field>Account.Type</field>
    <readable>true</readable>
    <editable>false</editable>
</fieldPermissions>
<fieldPermissions>
    <field>Account.Name</field>
    <readable>true</readable>
    <editable>false</editable>
</fieldPermissions>

<!-- Opportunity fields -->
<fieldPermissions>
    <field>Opportunity.StageName</field>
    <readable>true</readable>
    <editable>false</editable>
</fieldPermissions>
<fieldPermissions>
    <field>Opportunity.Amount</field>
    <readable>true</readable>
    <editable>false</editable>
</fieldPermissions>
<fieldPermissions>
    <field>Opportunity.CloseDate</field>
    <readable>true</readable>
    <editable>false</editable>
</fieldPermissions>
<fieldPermissions>
    <field>Opportunity.IsClosed</field>
    <readable>true</readable>
    <editable>false</editable>
</fieldPermissions>
<fieldPermissions>
    <field>Opportunity.IsWon</field>
    <readable>true</readable>
    <editable>false</editable>
</fieldPermissions>
```

The Tier field (`Partner_Tier__c` or equivalent) must be added here once its API name is confirmed in the org (see Data Model assumption).

**Record Type Visibility**

The `Partner_Account` record type on Account has not been confirmed in this project's local metadata. If it exists in the connected org, add:

```xml
<recordTypeVisibilities>
    <recordType>Account.Partner_Account</recordType>
    <visible>true</visible>
    <default>false</default>
</recordTypeVisibilities>
```

If it does not exist, this entry is omitted. This must be verified before the permission set is modified.

---

## 6) Apex Service

**File:** `force-app/main/default/classes/PartnerPerformanceService.cls`

**Class signature:** `public with sharing class PartnerPerformanceService`

`with sharing` is used because this dashboard runs in user context inside Lightning Experience — the sharing model must respect org-level record visibility rules for partner accounts and opportunities.

**Inner DTO class**

A single public inner class `PartnerMetric` holds the aggregated row data. All properties are `@AuraEnabled` so the wire adapter can serialize them to the component:

```apex
public class PartnerMetric {
    @AuraEnabled public String  accountId;
    @AuraEnabled public String  partnerName;
    @AuraEnabled public String  tier;
    @AuraEnabled public Integer leadCount;
    @AuraEnabled public Integer oppCount;
    @AuraEnabled public Integer wonCount;
    @AuraEnabled public Decimal revenue;
    @AuraEnabled public Decimal winRate;
    @AuraEnabled public Integer rank;
}
```

**Method signature**

```apex
@AuraEnabled(cacheable=true)
public static List<PartnerMetric> getPartnerMetrics()
```

**Query strategy**

The method executes two queries, then aggregates in Apex to stay within SOQL governor limits and avoid nested subqueries that exceed row limits.

1. **Account query** — fetch all Accounts where `Type = 'Partner'` with `Id`, `Name`, and the Tier field. Results are loaded into a `Map<Id, Account>`.

2. **Opportunity aggregate queries** — two separate aggregate queries grouped by `AccountId`:
   - All opps: `SELECT AccountId, COUNT(Id) oppCount, SUM(Amount) revenue FROM Opportunity WHERE AccountId IN :partnerIds GROUP BY AccountId`
   - Won opps only: `SELECT AccountId, COUNT(Id) wonCount FROM Opportunity WHERE AccountId IN :partnerIds AND IsWon = true GROUP BY AccountId`

3. **Lead count query** (conditional on data model assumption) — if `Lead.Partner_Account__c` exists: `SELECT Partner_Account__c, COUNT(Id) leadCount FROM Lead WHERE Partner_Account__c IN :partnerIds GROUP BY Partner_Account__c`. If the field does not exist, `leadCount` defaults to 0.

**Aggregation and sorting**

After the queries, the method iterates the `Map<Id, Account>` and builds one `PartnerMetric` per partner account, joining in the opportunity and lead aggregate values. Win rate is computed as `wonCount / oppCount * 100`, guarded against divide-by-zero. The resulting `List<PartnerMetric>` is sorted descending by `revenue` (primary) and then by `wonCount` (secondary) using a Comparable sort or an explicit Comparator-style sort in Apex. After sorting, each row's `rank` property is assigned sequentially (1, 2, 3...).

**Return value:** `List<PartnerMetric>` — one element per partner account, sorted by revenue descending, with rank pre-assigned. The LWC receives this list directly via `@wire` and renders it into both the KPI tile aggregations and the datatable rows.
