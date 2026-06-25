/**
 * Handles before-insert and before-update logic for Guest_Check_In__c.
 *
 * Status derivation rules (applied in priority order):
 *   1. Check_Out_Time__c populated → Status = 'Checked Out'
 *   2. Check_In_Time__c populated → Status = 'Checked In'
 *   3. Neither populated            → Status left unchanged (insert keeps default; update preserves existing value)
 *
 * Edge cases handled:
 *   - Check_Out_Time before Check_In_Time: sets 'Checked Out' and adds a field error to Check_Out_Time__c
 *   - Check_Out_Time populated without Check_In_Time: sets Check_In_Time to Check_Out_Time, then sets 'Checked Out'
 *   - Explicit manual Status values of 'No Show' and 'Cancelled' are never overwritten by automation
 */
public with sharing class GuestCheckInTriggerHandler {

    private static final String STATUS_CHECKED_IN = 'Checked In';
    private static final String STATUS_CHECKED_OUT = 'Checked Out';
    private static final String STATUS_NO_SHOW = 'No Show';
    private static final String STATUS_CANCELLED = 'Cancelled';

    /**
     * @param newRecords Records from Trigger.new on before insert
     */
    public void onBeforeInsert(List<Guest_Check_In__c> newRecords) {
        deriveStatuses(newRecords, null);
    }

    /**
     * @param newRecords Records from Trigger.new on before update
     * @param oldRecordsById Records from Trigger.oldMap on before update
     */
    public void onBeforeUpdate(
        List<Guest_Check_In__c> newRecords,
        Map<Id, Guest_Check_In__c> oldRecordsById
    ) {
        deriveStatuses(newRecords, oldRecordsById);
    }

    /**
     * Core status derivation logic applied across a bulk list of records.
     *
     * @param records     New/updated records to evaluate
     * @param oldRecordsById Previous state map; null on insert
     */
    private void deriveStatuses(
        List<Guest_Check_In__c> records,
        Map<Id, Guest_Check_In__c> oldRecordsById
    ) {
        for (Guest_Check_In__c record : records) {
            if (isManuallyTerminalStatus(record.Status__c)) {
                continue;
            }

            Boolean hasCheckIn = record.Check_In_Time__c != null;
            Boolean hasCheckOut = record.Check_Out_Time__c != null;

            if (hasCheckOut && hasCheckIn) {
                if (record.Check_Out_Time__c < record.Check_In_Time__c) {
                    record.Check_Out_Time__c.addError(
                        'Check-Out Time cannot be before Check-In Time.'
                    );
                    continue;
                }
                record.Status__c = STATUS_CHECKED_OUT;
            } else if (hasCheckOut && !hasCheckIn) {
                record.Check_In_Time__c = record.Check_Out_Time__c;
                record.Status__c = STATUS_CHECKED_OUT;
            } else if (hasCheckIn) {
                record.Status__c = STATUS_CHECKED_IN;
            }
        }
    }

    /**
     * Returns true when a status value should never be overwritten by automation.
     * 'No Show' and 'Cancelled' are terminal states set intentionally by users.
     *
     * @param status Current Status__c value
     * @return True if status is terminal and should be preserved
     */
    private Boolean isManuallyTerminalStatus(String status) {
        return status == STATUS_NO_SHOW || status == STATUS_CANCELLED;
    }
}
