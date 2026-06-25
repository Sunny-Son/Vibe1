/**
 * Trigger for Guest_Check_In__c.
 * All logic is delegated to GuestCheckInTriggerHandler.
 */
trigger GuestCheckInTrigger on Guest_Check_In__c(before insert, before update) {
    GuestCheckInTriggerHandler handler = new GuestCheckInTriggerHandler();
    if (Trigger.isBefore) {
        if (Trigger.isInsert) {
            handler.onBeforeInsert(Trigger.new);
        } else if (Trigger.isUpdate) {
            handler.onBeforeUpdate(Trigger.new, Trigger.oldMap);
        }
    }
}
