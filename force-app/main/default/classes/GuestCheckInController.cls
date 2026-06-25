/**
 * Apex controller for the guestCheckInDashboard LWC.
 * Returns Guest_Check_In__c records for display at the front desk.
 */
public with sharing class GuestCheckInController {

    private static final Integer DEFAULT_LIMIT = 200;

    /**
     * Returns all active and recent guest check-in records ordered by check-in time descending.
     * Cacheable so the wire adapter can cache and refresh reactively.
     *
     * @return List of Guest_Check_In__c with fields needed by the dashboard
     */
    /**
     * Sets Check_Out_Time__c to now for the given record.
     * The GuestCheckInTrigger will automatically set Status to 'Checked Out'.
     *
     * @param recordId Id of the Guest_Check_In__c record to check out
     * @throws AuraHandledException if the record is not found or update fails
     */
    @AuraEnabled
    public static void checkOutGuest(Id recordId) {
        if (recordId == null) {
            throw new AuraHandledException('Record ID is required.');
        }
        List<Guest_Check_In__c> records = [
            SELECT Id, Status__c
            FROM Guest_Check_In__c
            WHERE Id = :recordId
            WITH USER_MODE
            LIMIT 1
        ];
        if (records.isEmpty()) {
            throw new AuraHandledException('Guest check-in record not found.');
        }
        Guest_Check_In__c record = records[0];
        record.Check_Out_Time__c = DateTime.now();
        try {
            update record;
        } catch (DmlException e) {
            throw new AuraHandledException('Check-out failed: ' + e.getDmlMessage(0));
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<Guest_Check_In__c> getGuestCheckIns() {
        return [
            SELECT
                Id,
                Name,
                Host__c,
                Host__r.Name,
                Check_In_Time__c,
                Check_Out_Time__c,
                Purpose_of_Visit__c,
                Status__c,
                Company__c,
                Phone__c,
                Badge_Number__c
            FROM Guest_Check_In__c
            WITH USER_MODE
            ORDER BY Check_In_Time__c DESC NULLS LAST
            LIMIT :DEFAULT_LIMIT
        ];
    }
}
