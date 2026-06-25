/**
 * Central factory for creating test records. All test setup must use this class.
 */
@IsTest
public class TestDataFactory {

    /**
     * Creates Guest_Check_In__c records without inserting them.
     *
     * @param count   Number of records to create
     * @param hostId  Id of the User to assign as Host__c
     * @return List of unsaved Guest_Check_In__c records
     */
    public static List<Guest_Check_In__c> buildGuestCheckIns(Integer count, Id hostId) {
        List<Guest_Check_In__c> records = new List<Guest_Check_In__c>();
        for (Integer i = 0; i < count; i++) {
            records.add(new Guest_Check_In__c(
                Host__c = hostId,
                Purpose_of_Visit__c = 'Meeting',
                Company__c = 'Test Company ' + i
            ));
        }
        return records;
    }

    /**
     * Creates and inserts Guest_Check_In__c records.
     *
     * @param count   Number of records to insert
     * @param hostId  Id of the User to assign as Host__c
     * @return List of inserted Guest_Check_In__c records with Ids populated
     */
    public static List<Guest_Check_In__c> createGuestCheckIns(Integer count, Id hostId) {
        List<Guest_Check_In__c> records = buildGuestCheckIns(count, hostId);
        insert records;
        return records;
    }
}
