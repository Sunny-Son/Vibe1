/**
 * Provides aggregated partner performance metrics for the Partner Performance Dashboard.
 *
 * Data model assumptions (confirmed against org):
 *  - Partner rows: Account WHERE Type = 'Partner'
 *  - Tier field: Account.AccountSource (no Partner_Tier__c exists in this org)
 *  - Opp counts/revenue: Opportunity aggregated by AccountId
 *  - Lead counts: Lead WHERE IsConverted = true AND ConvertedAccountId IN partnerIds
 *    (Lead has no Partner_Account__c lookup in this org)
 */
public with sharing class PartnerPerformanceService {

    // ─── Inner DTO ────────────────────────────────────────────────────────────

    /**
     * Holds pre-aggregated KPI data for a single partner account row.
     */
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

    // ─── Public API ───────────────────────────────────────────────────────────

    /**
     * Returns aggregated partner metrics sorted by revenue descending.
     * Suitable for use as a cacheable @wire target.
     *
     * @return List of PartnerMetric, one per partner Account, ranked by revenue.
     */
    @AuraEnabled(cacheable=true)
    public static List<PartnerMetric> getPartnerMetrics() {
        try {
            // 1. Fetch all partner accounts
            List<Account> partnerAccounts = [
                SELECT Id, Name, AccountSource
                FROM Account
                WHERE Type = 'Partner'
                WITH USER_MODE
                ORDER BY Name
                LIMIT 2000
            ];

            if (partnerAccounts.isEmpty()) {
                return new List<PartnerMetric>();
            }

            Map<Id, Account> accountsById = new Map<Id, Account>(partnerAccounts);
            Set<Id> partnerIds = accountsById.keySet();

            // 2. Aggregate all opps per partner account
            Map<Id, Integer> oppCountByAccountId = new Map<Id, Integer>();
            Map<Id, Decimal>  revenueByAccountId  = new Map<Id, Decimal>();

            for (AggregateResult ar : [
                SELECT AccountId, COUNT(Id) oppCount, SUM(Amount) totalRevenue
                FROM Opportunity
                WHERE AccountId IN :partnerIds
                WITH USER_MODE
                GROUP BY AccountId
            ]) {
                Id accountId = (Id) ar.get('AccountId');
                oppCountByAccountId.put(accountId, (Integer) ar.get('oppCount'));
                Decimal rev = (Decimal) ar.get('totalRevenue');
                revenueByAccountId.put(accountId, rev ?? 0);
            }

            // 3. Aggregate won opps per partner account
            Map<Id, Integer> wonCountByAccountId = new Map<Id, Integer>();

            for (AggregateResult ar : [
                SELECT AccountId, COUNT(Id) wonCount
                FROM Opportunity
                WHERE AccountId IN :partnerIds
                    AND IsWon = true
                WITH USER_MODE
                GROUP BY AccountId
            ]) {
                wonCountByAccountId.put((Id) ar.get('AccountId'), (Integer) ar.get('wonCount'));
            }

            // 4. Count converted leads per partner account via ConvertedAccountId
            Map<Id, Integer> leadCountByAccountId = new Map<Id, Integer>();

            for (AggregateResult ar : [
                SELECT ConvertedAccountId, COUNT(Id) leadCount
                FROM Lead
                WHERE ConvertedAccountId IN :partnerIds
                    AND IsConverted = true
                WITH USER_MODE
                GROUP BY ConvertedAccountId
            ]) {
                leadCountByAccountId.put((Id) ar.get('ConvertedAccountId'), (Integer) ar.get('leadCount'));
            }

            // 5. Build metric list
            List<PartnerMetric> metrics = new List<PartnerMetric>();

            for (Account account : partnerAccounts) {
                PartnerMetric metric = new PartnerMetric();
                metric.accountId   = account.Id;
                metric.partnerName = account.Name;
                metric.tier        = String.isBlank(account.AccountSource) ? '—' : account.AccountSource;
                metric.leadCount   = leadCountByAccountId.get(account.Id) ?? 0;
                metric.oppCount    = oppCountByAccountId.get(account.Id)  ?? 0;
                metric.wonCount    = wonCountByAccountId.get(account.Id)  ?? 0;
                metric.revenue     = revenueByAccountId.get(account.Id)   ?? 0;
                metric.winRate     = computeWinRate(metric.wonCount, metric.oppCount);
                metrics.add(metric);
            }

            // 6. Sort descending by revenue, then by wonCount
            metrics.sort(new PartnerMetricComparator());

            // 7. Assign rank
            Integer rankIndex = 1;
            for (PartnerMetric metric : metrics) {
                metric.rank = rankIndex++;
            }

            return metrics;

        } catch (Exception e) {
            throw new AuraHandledException('Unable to load partner metrics: ' + e.getMessage());
        }
    }

    // ─── Private helpers ──────────────────────────────────────────────────────

    private static Decimal computeWinRate(Integer wonCount, Integer oppCount) {
        if (oppCount == null || oppCount == 0) {
            return 0;
        }
        return ((Decimal) wonCount / oppCount * 100).setScale(1, RoundingMode.HALF_UP);
    }

    // ─── Comparator ───────────────────────────────────────────────────────────

    private class PartnerMetricComparator implements Comparator<PartnerMetric> {
        public Integer compare(PartnerMetric a, PartnerMetric b) {
            // Primary: revenue descending
            if (a.revenue > b.revenue) return -1;
            if (a.revenue < b.revenue) return  1;
            // Secondary: wonCount descending
            if (a.wonCount > b.wonCount) return -1;
            if (a.wonCount < b.wonCount) return  1;
            return 0;
        }
    }
}
