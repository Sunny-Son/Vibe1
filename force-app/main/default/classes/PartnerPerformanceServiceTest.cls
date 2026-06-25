/**
 * Test suite for PartnerPerformanceService.
 */
@IsTest
private class PartnerPerformanceServiceTest {

    // ─── Constants ────────────────────────────────────────────────────────────

    private static final Integer PARTNER_COUNT = 5;
    private static final String  PARTNER_TYPE  = 'Partner';
    private static final String  ACCOUNT_SOURCE = 'Partner';

    // ─── Test Setup ───────────────────────────────────────────────────────────

    @TestSetup
    static void setupTestData() {
        // Create partner and non-partner accounts
        List<Account> accounts = new List<Account>();
        for (Integer i = 0; i < PARTNER_COUNT; i++) {
            accounts.add(new Account(
                Name          = 'Partner Account ' + i,
                Type          = PARTNER_TYPE,
                AccountSource = ACCOUNT_SOURCE
            ));
        }
        // One non-partner — must NOT appear in results
        accounts.add(new Account(Name = 'Non-Partner Account', Type = 'Customer'));
        insert accounts;

        // Build opportunities on the first 3 partner accounts
        List<Opportunity> opps = new List<Opportunity>();
        Integer insertedPartnerCount = 0;
        for (Account acc : accounts) {
            if (acc.Type != PARTNER_TYPE) continue;
            if (insertedPartnerCount >= 3) break;

            // One won opp (revenue = 1000 * (i+1)) — IsWon is set by the platform when StageName='Closed Won'
            opps.add(new Opportunity(
                AccountId   = acc.Id,
                Name        = 'Won Opp for ' + acc.Name,
                StageName   = 'Closed Won',
                Amount      = 1000 * (insertedPartnerCount + 1),
                CloseDate   = Date.today().addDays(-10)
            ));
            // One open opp (no amount)
            opps.add(new Opportunity(
                AccountId   = acc.Id,
                Name        = 'Open Opp for ' + acc.Name,
                StageName   = 'Prospecting',
                Amount      = 500,
                CloseDate   = Date.today().addDays(30)
            ));
            insertedPartnerCount++;
        }
        if (!opps.isEmpty()) {
            insert opps;
        }

        // Note: Lead.ConvertedAccountId and Lead.IsConverted are system-managed fields that
        // cannot be set via Apex DML. Lead counts are validated via the zero-lead test below.
    }

    // ─── Happy path ───────────────────────────────────────────────────────────

    @IsTest
    static void shouldReturnOneRowPerPartnerAccount() {
        // Given — PARTNER_COUNT partner accounts inserted in @TestSetup

        // When
        Test.startTest();
        List<PartnerPerformanceService.PartnerMetric> metrics =
            PartnerPerformanceService.getPartnerMetrics();
        Test.stopTest();

        // Then
        Assert.areEqual(
            PARTNER_COUNT,
            metrics.size(),
            'Should return exactly one metric per partner account'
        );
    }

    @IsTest
    static void shouldExcludeNonPartnerAccounts() {
        // Given — one non-partner account in @TestSetup

        // When
        Test.startTest();
        List<PartnerPerformanceService.PartnerMetric> metrics =
            PartnerPerformanceService.getPartnerMetrics();
        Test.stopTest();

        // Then — no metric should reference the non-partner account name
        for (PartnerPerformanceService.PartnerMetric metric : metrics) {
            Assert.isFalse(
                metric.partnerName.contains('Non-Partner'),
                'Non-partner accounts must not appear in results'
            );
        }
    }

    @IsTest
    static void shouldPopulateRankStartingAtOne() {
        // When
        Test.startTest();
        List<PartnerPerformanceService.PartnerMetric> metrics =
            PartnerPerformanceService.getPartnerMetrics();
        Test.stopTest();

        // Then
        Assert.areEqual(1, metrics[0].rank, 'First ranked metric should have rank 1');
        for (Integer i = 0; i < metrics.size(); i++) {
            Assert.areEqual(i + 1, metrics[i].rank, 'Rank at index ' + i + ' should be ' + (i + 1));
        }
    }

    @IsTest
    static void shouldSortByRevenueDescending() {
        // When
        Test.startTest();
        List<PartnerPerformanceService.PartnerMetric> metrics =
            PartnerPerformanceService.getPartnerMetrics();
        Test.stopTest();

        // Then — revenue should be non-increasing
        for (Integer i = 0; i < metrics.size() - 1; i++) {
            Assert.isTrue(
                metrics[i].revenue >= metrics[i + 1].revenue,
                'Metrics should be sorted by revenue descending at index ' + i
            );
        }
    }

    @IsTest
    static void shouldAggregateOppCountsCorrectly() {
        // Given — 3 partner accounts have 2 opps each (1 won + 1 open)
        // The remaining 2 partner accounts have 0 opps

        // When
        Test.startTest();
        List<PartnerPerformanceService.PartnerMetric> metrics =
            PartnerPerformanceService.getPartnerMetrics();
        Test.stopTest();

        // Then — total opp count across all partner metrics should be 6
        Integer totalOpps = 0;
        for (PartnerPerformanceService.PartnerMetric metric : metrics) {
            totalOpps += metric.oppCount;
        }
        Assert.areEqual(6, totalOpps, 'Total opp count across all partners should be 6');
    }

    @IsTest
    static void shouldAggregateWonCountsCorrectly() {
        // Given — 3 partner accounts each have 1 won opp
        Test.startTest();
        List<PartnerPerformanceService.PartnerMetric> metrics =
            PartnerPerformanceService.getPartnerMetrics();
        Test.stopTest();

        Integer totalWon = 0;
        for (PartnerPerformanceService.PartnerMetric metric : metrics) {
            totalWon += metric.wonCount;
        }
        Assert.areEqual(3, totalWon, 'Total won count across all partners should be 3');
    }

    @IsTest
    static void shouldComputeWinRateAsZero_WhenNoOpps() {
        // Given — last 2 partners have no opps

        Test.startTest();
        List<PartnerPerformanceService.PartnerMetric> metrics =
            PartnerPerformanceService.getPartnerMetrics();
        Test.stopTest();

        // Partners ranked last (no opps) should have winRate = 0
        PartnerPerformanceService.PartnerMetric lastMetric = metrics[metrics.size() - 1];
        Assert.areEqual(0, lastMetric.oppCount, 'Last partner should have 0 opps');
        Assert.areEqual(0, lastMetric.winRate, 'Win rate should be 0 when no opps exist');
    }

    @IsTest
    static void shouldComputeWinRate_WhenOppsExist() {
        // Given — a partner with 1 won out of 2 opps => 50.0%

        Test.startTest();
        List<PartnerPerformanceService.PartnerMetric> metrics =
            PartnerPerformanceService.getPartnerMetrics();
        Test.stopTest();

        // Find a metric with 2 opps and 1 won
        PartnerPerformanceService.PartnerMetric target = null;
        for (PartnerPerformanceService.PartnerMetric metric : metrics) {
            if (metric.oppCount == 2 && metric.wonCount == 1) {
                target = metric;
                break;
            }
        }

        Assert.isNotNull(target, 'Should find a metric with 2 opps and 1 won');
        Assert.areEqual(50.0, target.winRate, 'Win rate should be 50.0% for 1 won out of 2 opps');
    }

    @IsTest
    static void shouldReturn_ZeroLeads_WhenNoConvertedLeads() {
        // Lead.ConvertedAccountId is system-managed — cannot be set in Apex DML.
        // This test verifies the lead aggregation path returns 0 gracefully.
        Test.startTest();
        List<PartnerPerformanceService.PartnerMetric> metrics =
            PartnerPerformanceService.getPartnerMetrics();
        Test.stopTest();

        Integer totalLeads = 0;
        for (PartnerPerformanceService.PartnerMetric metric : metrics) {
            totalLeads += metric.leadCount;
        }
        Assert.areEqual(0, totalLeads, 'Lead count should be 0 when no converted leads exist');
    }

    @IsTest
    static void shouldReturnEmptyList_WhenNoPartnerAccounts() {
        // Given — delete opps first (closed-won opps block account deletion), then accounts
        List<Account> partnerAccounts = [SELECT Id FROM Account WHERE Type = :PARTNER_TYPE];
        List<Id> partnerIds = new List<Id>();
        for (Account acc : partnerAccounts) {
            partnerIds.add(acc.Id);
        }
        delete [SELECT Id FROM Opportunity WHERE AccountId IN :partnerIds];
        delete partnerAccounts;

        // When
        Test.startTest();
        List<PartnerPerformanceService.PartnerMetric> metrics =
            PartnerPerformanceService.getPartnerMetrics();
        Test.stopTest();

        // Then
        Assert.areEqual(0, metrics.size(), 'Should return empty list when no partner accounts exist');
    }

    @IsTest
    static void shouldPopulateTierFromAccountSource() {
        // When
        Test.startTest();
        List<PartnerPerformanceService.PartnerMetric> metrics =
            PartnerPerformanceService.getPartnerMetrics();
        Test.stopTest();

        // Then — every metric should have tier from AccountSource
        for (PartnerPerformanceService.PartnerMetric metric : metrics) {
            Assert.isFalse(
                String.isBlank(metric.tier),
                'Tier should be populated for partner: ' + metric.partnerName
            );
        }
    }

    @IsTest
    static void shouldHandleBulkPartnerAccounts() {
        // Given — 251 additional partner accounts (crosses bulk boundary)
        List<Account> bulkAccounts = new List<Account>();
        for (Integer i = 0; i < 251; i++) {
            bulkAccounts.add(new Account(
                Name          = 'Bulk Partner ' + i,
                Type          = PARTNER_TYPE,
                AccountSource = ACCOUNT_SOURCE
            ));
        }
        insert bulkAccounts;

        // When
        Test.startTest();
        List<PartnerPerformanceService.PartnerMetric> metrics =
            PartnerPerformanceService.getPartnerMetrics();
        Test.stopTest();

        // Then — should return PARTNER_COUNT (from setup) + 251 bulk accounts
        Assert.areEqual(
            PARTNER_COUNT + 251,
            metrics.size(),
            'Should handle 251+ partner accounts without governor limit failures'
        );
    }

    @IsTest
    static void shouldPopulateAllRequiredFields() {
        // When
        Test.startTest();
        List<PartnerPerformanceService.PartnerMetric> metrics =
            PartnerPerformanceService.getPartnerMetrics();
        Test.stopTest();

        // Then
        Assert.isFalse(metrics.isEmpty(), 'Should have at least one metric');
        PartnerPerformanceService.PartnerMetric first = metrics[0];
        Assert.isNotNull(first.accountId,   'accountId must be populated');
        Assert.isNotNull(first.partnerName, 'partnerName must be populated');
        Assert.isNotNull(first.tier,        'tier must be populated');
        Assert.isNotNull(first.leadCount,   'leadCount must be populated');
        Assert.isNotNull(first.oppCount,    'oppCount must be populated');
        Assert.isNotNull(first.wonCount,    'wonCount must be populated');
        Assert.isNotNull(first.revenue,     'revenue must be populated');
        Assert.isNotNull(first.winRate,     'winRate must be populated');
        Assert.isNotNull(first.rank,        'rank must be populated');
    }
}
