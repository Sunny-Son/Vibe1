/**
 * Tests for GuestCheckInTriggerHandler via the GuestCheckInTrigger.
 * Covers: insert, update, bulk (251+ records), edge cases, and terminal status preservation.
 */
@IsTest
private class GuestCheckInTriggerHandlerTest {

    private static final String STATUS_CHECKED_IN = 'Checked In';
    private static final String STATUS_CHECKED_OUT = 'Checked Out';
    private static final String STATUS_NO_SHOW = 'No Show';
    private static final String STATUS_CANCELLED = 'Cancelled';

    @TestSetup
    static void setupTestData() {
        User testUser = [SELECT Id FROM User WHERE IsActive = true LIMIT 1];
        TestDataFactory.createGuestCheckIns(1, testUser.Id);
    }

    // ─── INSERT: Check_In_Time populated ────────────────────────────────────

    @isTest
    static void shouldSetCheckedIn_WhenCheckInTimePopulatedOnInsert() {
        // Given
        User testUser = [SELECT Id FROM User WHERE IsActive = true LIMIT 1];
        DateTime checkIn = DateTime.now().addHours(-2);
        Guest_Check_In__c record = new Guest_Check_In__c(
            Host__c = testUser.Id,
            Check_In_Time__c = checkIn,
            Purpose_of_Visit__c = 'Meeting'
        );

        // When
        Test.startTest();
        insert record;
        Test.stopTest();

        // Then
        Guest_Check_In__c result = [SELECT Status__c FROM Guest_Check_In__c WHERE Id = :record.Id];
        Assert.areEqual(STATUS_CHECKED_IN, result.Status__c, 'Status should be Checked In when only Check_In_Time is set');
    }

    // ─── INSERT: Check_Out_Time populated (both times set) ──────────────────

    @isTest
    static void shouldSetCheckedOut_WhenBothTimesPopulatedOnInsert() {
        // Given
        User testUser = [SELECT Id FROM User WHERE IsActive = true LIMIT 1];
        DateTime checkIn = DateTime.now().addHours(-3);
        DateTime checkOut = DateTime.now().addHours(-1);
        Guest_Check_In__c record = new Guest_Check_In__c(
            Host__c = testUser.Id,
            Check_In_Time__c = checkIn,
            Check_Out_Time__c = checkOut,
            Purpose_of_Visit__c = 'Meeting'
        );

        // When
        Test.startTest();
        insert record;
        Test.stopTest();

        // Then
        Guest_Check_In__c result = [SELECT Status__c FROM Guest_Check_In__c WHERE Id = :record.Id];
        Assert.areEqual(STATUS_CHECKED_OUT, result.Status__c, 'Status should be Checked Out when both times are set');
    }

    // ─── INSERT: Neither time populated ─────────────────────────────────────

    @isTest
    static void shouldKeepDefault_WhenNeitherTimePopulatedOnInsert() {
        // Given
        User testUser = [SELECT Id FROM User WHERE IsActive = true LIMIT 1];
        Guest_Check_In__c record = new Guest_Check_In__c(
            Host__c = testUser.Id,
            Purpose_of_Visit__c = 'Meeting'
        );

        // When
        Test.startTest();
        insert record;
        Test.stopTest();

        // Then
        Guest_Check_In__c result = [SELECT Status__c FROM Guest_Check_In__c WHERE Id = :record.Id];
        Assert.areEqual(STATUS_CHECKED_IN, result.Status__c, 'Status should remain at picklist default when no times are set');
    }

    // ─── INSERT: Check_Out_Time without Check_In_Time ───────────────────────

    @isTest
    static void shouldSetCheckedOutAndBackfillCheckInTime_WhenOnlyCheckOutPopulatedOnInsert() {
        // Given
        User testUser = [SELECT Id FROM User WHERE IsActive = true LIMIT 1];
        DateTime checkOut = DateTime.now().addHours(-1);
        Guest_Check_In__c record = new Guest_Check_In__c(
            Host__c = testUser.Id,
            Check_Out_Time__c = checkOut,
            Purpose_of_Visit__c = 'Delivery'
        );

        // When
        Test.startTest();
        insert record;
        Test.stopTest();

        // Then
        Guest_Check_In__c result = [SELECT Status__c, Check_In_Time__c, Check_Out_Time__c FROM Guest_Check_In__c WHERE Id = :record.Id];
        Assert.areEqual(STATUS_CHECKED_OUT, result.Status__c, 'Status should be Checked Out');
        Assert.areEqual(checkOut, result.Check_In_Time__c, 'Check_In_Time should be backfilled from Check_Out_Time');
    }

    // ─── UPDATE: Adding Check_Out_Time to a checked-in record ───────────────

    @isTest
    static void shouldSetCheckedOut_WhenCheckOutTimeAddedOnUpdate() {
        // Given
        User testUser = [SELECT Id FROM User WHERE IsActive = true LIMIT 1];
        DateTime checkIn = DateTime.now().addHours(-3);
        Guest_Check_In__c record = new Guest_Check_In__c(
            Host__c = testUser.Id,
            Check_In_Time__c = checkIn,
            Purpose_of_Visit__c = 'Interview'
        );
        insert record;

        // When
        Test.startTest();
        record.Check_Out_Time__c = DateTime.now().addHours(-1);
        update record;
        Test.stopTest();

        // Then
        Guest_Check_In__c result = [SELECT Status__c FROM Guest_Check_In__c WHERE Id = :record.Id];
        Assert.areEqual(STATUS_CHECKED_OUT, result.Status__c, 'Status should be Checked Out after adding Check_Out_Time');
    }

    // ─── UPDATE: Removing Check_Out_Time reverts to Checked In ───────────────

    @isTest
    static void shouldSetCheckedIn_WhenCheckOutTimeRemovedOnUpdate() {
        // Given
        User testUser = [SELECT Id FROM User WHERE IsActive = true LIMIT 1];
        DateTime checkIn = DateTime.now().addHours(-3);
        DateTime checkOut = DateTime.now().addHours(-1);
        Guest_Check_In__c record = new Guest_Check_In__c(
            Host__c = testUser.Id,
            Check_In_Time__c = checkIn,
            Check_Out_Time__c = checkOut,
            Purpose_of_Visit__c = 'Event'
        );
        insert record;

        // When
        Test.startTest();
        record.Check_Out_Time__c = null;
        update record;
        Test.stopTest();

        // Then
        Guest_Check_In__c result = [SELECT Status__c FROM Guest_Check_In__c WHERE Id = :record.Id];
        Assert.areEqual(STATUS_CHECKED_IN, result.Status__c, 'Status should revert to Checked In when Check_Out_Time is cleared');
    }

    // ─── EDGE CASE: Check_Out_Time before Check_In_Time ─────────────────────

    @isTest
    static void shouldAddError_WhenCheckOutTimeIsBeforeCheckInTime() {
        // Given
        User testUser = [SELECT Id FROM User WHERE IsActive = true LIMIT 1];
        DateTime checkIn = DateTime.now().addHours(-1);
        DateTime checkOutBeforeIn = DateTime.now().addHours(-3);
        Guest_Check_In__c record = new Guest_Check_In__c(
            Host__c = testUser.Id,
            Check_In_Time__c = checkIn,
            Check_Out_Time__c = checkOutBeforeIn,
            Purpose_of_Visit__c = 'Meeting'
        );

        // When/Then
        Test.startTest();
        try {
            insert record;
            Assert.fail('Expected DmlException due to Check_Out_Time before Check_In_Time');
        } catch (DmlException e) {
            Assert.isTrue(
                e.getMessage().contains('Check-Out Time cannot be before Check-In Time'),
                'Error message should indicate invalid time ordering'
            );
        }
        Test.stopTest();
    }

    // ─── EDGE CASE: No Show status is never overwritten ──────────────────────

    @isTest
    static void shouldPreserveNoShow_WhenCheckInTimeSetOnUpdate() {
        // Given
        User testUser = [SELECT Id FROM User WHERE IsActive = true LIMIT 1];
        Guest_Check_In__c record = new Guest_Check_In__c(
            Host__c = testUser.Id,
            Status__c = STATUS_NO_SHOW,
            Purpose_of_Visit__c = 'Delivery'
        );
        insert record;

        // When
        Test.startTest();
        record.Check_In_Time__c = DateTime.now().addHours(-1);
        update record;
        Test.stopTest();

        // Then
        Guest_Check_In__c result = [SELECT Status__c FROM Guest_Check_In__c WHERE Id = :record.Id];
        Assert.areEqual(STATUS_NO_SHOW, result.Status__c, 'No Show status must not be overwritten by automation');
    }

    // ─── EDGE CASE: Cancelled status is never overwritten ────────────────────

    @isTest
    static void shouldPreserveCancelled_WhenCheckOutTimeSetOnUpdate() {
        // Given
        User testUser = [SELECT Id FROM User WHERE IsActive = true LIMIT 1];
        Guest_Check_In__c record = new Guest_Check_In__c(
            Host__c = testUser.Id,
            Status__c = STATUS_CANCELLED,
            Purpose_of_Visit__c = 'Meeting'
        );
        insert record;

        // When
        Test.startTest();
        record.Check_In_Time__c = DateTime.now().addHours(-3);
        record.Check_Out_Time__c = DateTime.now().addHours(-1);
        update record;
        Test.stopTest();

        // Then
        Guest_Check_In__c result = [SELECT Status__c FROM Guest_Check_In__c WHERE Id = :record.Id];
        Assert.areEqual(STATUS_CANCELLED, result.Status__c, 'Cancelled status must not be overwritten by automation');
    }

    // ─── BULK: 251+ records on insert ────────────────────────────────────────

    @isTest
    static void shouldDeriveStatusCorrectly_WhenBulkInsertWith251Records() {
        // Given
        User testUser = [SELECT Id FROM User WHERE IsActive = true LIMIT 1];
        DateTime checkIn = DateTime.now().addHours(-2);
        DateTime checkOut = DateTime.now().addHours(-1);

        List<Guest_Check_In__c> records = new List<Guest_Check_In__c>();
        for (Integer i = 0; i < 251; i++) {
            records.add(new Guest_Check_In__c(
                Host__c = testUser.Id,
                Check_In_Time__c = checkIn,
                Check_Out_Time__c = checkOut,
                Purpose_of_Visit__c = 'Meeting',
                Company__c = 'Bulk Corp ' + i
            ));
        }

        // When
        Test.startTest();
        insert records;
        Test.stopTest();

        // Then
        List<Guest_Check_In__c> results = [
            SELECT Status__c
            FROM Guest_Check_In__c
            WHERE Company__c LIKE 'Bulk Corp %'
        ];
        Assert.areEqual(251, results.size(), 'All 251 records should be inserted');
        for (Guest_Check_In__c result : results) {
            Assert.areEqual(STATUS_CHECKED_OUT, result.Status__c, 'All bulk records should be Checked Out');
        }
    }

    // ─── BULK: 251+ records on update ────────────────────────────────────────

    @isTest
    static void shouldDeriveStatusCorrectly_WhenBulkUpdateWith251Records() {
        // Given
        User testUser = [SELECT Id FROM User WHERE IsActive = true LIMIT 1];
        List<Guest_Check_In__c> records = new List<Guest_Check_In__c>();
        for (Integer i = 0; i < 251; i++) {
            records.add(new Guest_Check_In__c(
                Host__c = testUser.Id,
                Check_In_Time__c = DateTime.now().addHours(-3),
                Purpose_of_Visit__c = 'Event',
                Company__c = 'UpdateBulk ' + i
            ));
        }
        insert records;

        // When
        Test.startTest();
        DateTime checkOut = DateTime.now().addHours(-1);
        for (Guest_Check_In__c record : records) {
            record.Check_Out_Time__c = checkOut;
        }
        update records;
        Test.stopTest();

        // Then
        List<Guest_Check_In__c> results = [
            SELECT Status__c
            FROM Guest_Check_In__c
            WHERE Company__c LIKE 'UpdateBulk %'
        ];
        Assert.areEqual(251, results.size(), 'All 251 updated records should be present');
        for (Guest_Check_In__c result : results) {
            Assert.areEqual(STATUS_CHECKED_OUT, result.Status__c, 'All bulk updated records should be Checked Out');
        }
    }
}
